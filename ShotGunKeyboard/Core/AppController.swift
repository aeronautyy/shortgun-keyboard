//
//  AppController.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import AppKit
import Combine
import Foundation
import SwiftUI

/// Everything the app is, in one place: settings, the sound catalog, the
/// keyboard tap and the audio engine, kept consistent with each other.
@MainActor
final class AppController: ObservableObject {

    enum Status {
        case on
        case off
        case needsPermission

        var title: String {
            switch self {
            case .on:              return "On"
            case .off:             return "Off"
            case .needsPermission: return "Permission needed"
            }
        }
    }

    static let shared = AppController()

    let prefs = Preferences()
    let catalog = SoundCatalog()
    let permissions = PermissionsManager()

    private let engine = SoundEngine()
    private let monitor = KeyboardMonitor()
    private var cancellables: Set<AnyCancellable> = []

    /// Keeps re-attempting the tap until macOS allows it.
    private var retryTimer: Timer?
    private var retryTicks = 0

    /// Surfaced by the UI as a transient banner.
    @Published var alert: AlertItem?
    @Published private(set) var launchAtLogin: Bool = LaunchAtLogin.isEnabled

    struct AlertItem: Identifiable {
        let id = UUID()
        let title: String
        let message: String
    }

    // MARK: - Derived state

    /// Whether the keyboard tap is actually installed and receiving events.
    ///
    /// This — not `AXIsProcessTrusted()` — is the truth. Those TCC queries can
    /// report "not granted" for an app macOS will happily give a tap to, and
    /// vice versa. Creating the tap is the capability we actually need, so
    /// succeeding at it is what "on" means.
    var isListening: Bool { monitor.state == .running }

    var status: Status {
        guard prefs.soundsEnabled else { return .off }
        return isListening ? .on : .needsPermission
    }

    var selectedPack: SoundPack? {
        catalog.pack(id: prefs.selectedPackID) ?? catalog.packs.first
    }

    var selectedSound: SoundDescriptor? {
        catalog.sound(id: prefs.selectedSoundID) ?? selectedPack?.sounds.first
    }

    /// What the menu bar shows as the current sound.
    var currentSoundLabel: String {
        if prefs.randomMode { return "Random · \(selectedPack?.name ?? "—")" }
        return selectedSound?.name ?? "—"
    }

    var menuBarSymbol: String {
        switch status {
        case .on:              return "keyboard.fill"
        case .off:             return "keyboard"
        case .needsPermission: return "keyboard.badge.ellipsis"
        }
    }

    // MARK: - Setup

    private init() {
        monitor.onKeyPress = { [engine] in engine.playKeystroke() }
        observePreferences()
    }

    /// Called once from the app delegate after launch.
    func bootstrap() {
        reloadCustomSounds()
        normalizeSelection()
        engine.setVolume(prefs.volume)
        engine.setPitchVariation(prefs.pitchVariation)
        pushSelectionToEngine()
        monitor.update(playForModifiers: prefs.playForModifiers,
                       playOnKeyRepeat: prefs.playOnKeyRepeat)
        syncRunState()
    }

    func shutdown() {
        monitor.stop()
        engine.stop()
        stopRetrying()
        permissions.endPolling()
    }

    private func observePreferences() {
        prefs.$soundsEnabled
            .dropFirst()
            .sink { [weak self] _ in
                DispatchQueue.main.async { self?.syncRunState() }
            }
            .store(in: &cancellables)

        prefs.$volume
            .dropFirst()
            .sink { [weak self] value in self?.engine.setVolume(value) }
            .store(in: &cancellables)

        prefs.$pitchVariation
            .dropFirst()
            .sink { [weak self] value in self?.engine.setPitchVariation(value) }
            .store(in: &cancellables)

        Publishers.Merge(prefs.$playForModifiers, prefs.$playOnKeyRepeat)
            .dropFirst()
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    guard let self else { return }
                    self.monitor.update(playForModifiers: self.prefs.playForModifiers,
                                        playOnKeyRepeat: self.prefs.playOnKeyRepeat)
                }
            }
            .store(in: &cancellables)

        Publishers.Merge3(prefs.$selectedSoundID.map { _ in () },
                          prefs.$selectedPackID.map { _ in () },
                          prefs.$randomMode.map { _ in () })
            .dropFirst()
            .sink { [weak self] in
                DispatchQueue.main.async { self?.pushSelectionToEngine() }
            }
            .store(in: &cancellables)
    }

    // MARK: - Run state

    /// Starts or stops the keyboard tap and audio engine to match the settings.
    func syncRunState() {
        permissions.refresh()

        guard prefs.soundsEnabled else {
            monitor.stop()
            engine.stop()
            stopRetrying()
            objectWillChange.send()
            return
        }

        engine.start()
        if monitor.start() {
            stopRetrying()
        } else if retryTimer == nil {
            retryTicks = 0
            startRetrying(interval: 2)
        }
        objectWillChange.send()
    }

    private func startRetrying(interval: TimeInterval) {
        retryTimer?.invalidate()
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.retryTick(interval: interval) }
        }
        timer.tolerance = interval / 3
        RunLoop.main.add(timer, forMode: .common)
        retryTimer = timer
    }

    private func retryTick(interval: TimeInterval) {
        retryTicks += 1
        permissions.refresh()

        guard prefs.soundsEnabled else { stopRetrying(); return }

        engine.start()
        if monitor.start() {
            stopRetrying()
        } else if interval < 10, retryTicks >= 15 {
            // Half a minute of quick retries is plenty to catch someone ticking
            // the box in System Settings. After that, ease off so an app left
            // sitting unauthorised costs nothing.
            startRetrying(interval: 10)
        }
        objectWillChange.send()
    }

    private func stopRetrying() {
        retryTimer?.invalidate()
        retryTimer = nil
    }

    func setEnabled(_ enabled: Bool) {
        prefs.soundsEnabled = enabled
        if enabled && !permissions.isAuthorized {
            permissions.requestAccessibility()
        }
    }

    // MARK: - Selection

    /// Keeps pack and sound pointing at things that actually exist.
    func normalizeSelection() {
        if catalog.pack(id: prefs.selectedPackID) == nil {
            prefs.selectedPackID = catalog.packs.first?.id ?? Preferences.defaultPackID
        }
        if let owner = catalog.packContaining(soundID: prefs.selectedSoundID) {
            if owner.id != prefs.selectedPackID { prefs.selectedPackID = owner.id }
        } else if let fallback = catalog.pack(id: prefs.selectedPackID)?.sounds.first {
            prefs.selectedSoundID = fallback.id
        }
    }

    func selectPack(_ packID: String) {
        guard let pack = catalog.pack(id: packID) else { return }
        prefs.selectedPackID = packID
        if !pack.sounds.contains(where: { $0.id == prefs.selectedSoundID }),
           let first = pack.sounds.first {
            prefs.selectedSoundID = first.id
        }
    }

    func selectSound(_ soundID: String) {
        guard let sound = catalog.sound(id: soundID) else { return }
        prefs.selectedPackID = sound.packID
        prefs.selectedSoundID = sound.id
    }

    /// Selects a sound and plays it, so the library feels immediate.
    func selectAndPreview(_ sound: SoundDescriptor) {
        selectSound(sound.id)
        engine.preview(sound)
    }

    func preview(_ sound: SoundDescriptor) {
        engine.preview(sound)
    }

    /// Plays whatever a key press would currently produce.
    func previewCurrent() {
        if prefs.randomMode, let pack = selectedPack, let random = pack.sounds.randomElement() {
            engine.preview(random)
        } else if let sound = selectedSound {
            engine.preview(sound)
        }
    }

    private func pushSelectionToEngine() {
        normalizeSelection()
        if prefs.randomMode, let pack = selectedPack, !pack.sounds.isEmpty {
            engine.setActiveSounds(pack.sounds, random: true)
        } else if let sound = selectedSound {
            engine.setActiveSounds([sound], random: false)
        } else {
            engine.setActiveSounds([], random: false)
        }
    }

    // MARK: - Custom sounds

    private func reloadCustomSounds() {
        let alive = catalog.refreshCustomPack(with: prefs.customSounds)
        if alive.count != prefs.customSounds.count { prefs.customSounds = alive }
    }

    /// Shows the import panel and adds whatever the user picked.
    func presentImportPanel() {
        let panel = NSOpenPanel()
        panel.title = "Import Keyboard Sounds"
        panel.message = "Choose one or more short audio files to use as keyboard sounds."
        panel.prompt = "Import"
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = SoundImporter.allowedTypes

        NSApp.activate(ignoringOtherApps: true)
        guard panel.runModal() == .OK else { return }
        importSounds(from: panel.urls)
    }

    func importSounds(from urls: [URL]) {
        var imported: [CustomSoundRecord] = []
        var failures: [String] = []
        var clipped: [String] = []

        for url in urls {
            do {
                let record = try SoundImporter.importSound(from: url)
                if record.duration >= SoundImporter.recommendedMaxDuration - 0.01 {
                    clipped.append(record.name)
                }
                imported.append(record)
            } catch {
                failures.append(error.localizedDescription)
            }
        }

        if !imported.isEmpty {
            prefs.customSounds.append(contentsOf: imported)
            reloadCustomSounds()
            if let first = imported.first, let descriptor = catalog.sound(id: first.id) {
                selectAndPreview(descriptor)
            }
        }

        if !failures.isEmpty {
            alert = AlertItem(title: "Some files could not be imported",
                              message: failures.joined(separator: "\n"))
        } else if !clipped.isEmpty {
            alert = AlertItem(
                title: "Long sounds were shortened",
                message: "\(clipped.joined(separator: ", ")) — keyboard sounds play only the "
                       + "first \(Int(SoundImporter.recommendedMaxDuration)) seconds.")
        }
    }

    func deleteCustomSound(_ record: CustomSoundRecord) {
        SoundImporter.delete(record)
        prefs.customSounds.removeAll { $0.id == record.id }
        reloadCustomSounds()
        normalizeSelection()
        pushSelectionToEngine()
    }

    func renameCustomSound(_ record: CustomSoundRecord, to newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = prefs.customSounds.firstIndex(where: { $0.id == record.id }) else { return }
        prefs.customSounds[index].name = trimmed
        reloadCustomSounds()
    }

    func revealCustomSoundsFolder() {
        NSWorkspace.shared.activateFileViewerSelecting([SoundCatalog.customSoundsDirectory])
    }

    // MARK: - Login item

    func setLaunchAtLogin(_ enabled: Bool) {
        let ok = LaunchAtLogin.set(enabled)
        launchAtLogin = LaunchAtLogin.isEnabled
        if !ok {
            alert = AlertItem(
                title: "Could not update Launch at Login",
                message: LaunchAtLogin.requiresApproval
                    ? "macOS needs you to allow ShotGun Keyboard in System Settings › General › Login Items."
                    : "macOS refused the change. Try again after moving the app to /Applications.")
        }
    }

    func refreshLaunchAtLogin() {
        launchAtLogin = LaunchAtLogin.isEnabled
    }

    // MARK: - Permissions

    /// Quits and reopens the app.
    ///
    /// macOS sometimes only hands a freshly launched process the access that was
    /// granted while an older one was running, so this is a real fix and not
    /// just a "have you tried turning it off and on again".
    func restartApp() {
        let bundleURL = Bundle.main.bundleURL
        shutdown()

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        NSWorkspace.shared.openApplication(at: bundleURL, configuration: configuration) { _, _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) {
                NSApp.terminate(nil)
            }
        }
    }

    func quit() {
        shutdown()
        NSApp.terminate(nil)
    }
}
