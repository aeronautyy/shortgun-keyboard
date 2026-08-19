//
//  Preferences.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import Combine
import Foundation

/// A single user-imported audio file, as remembered between launches.
struct CustomSoundRecord: Codable, Identifiable, Hashable {
    let id: String
    var name: String
    /// File name inside `Application Support/ShotGun Keyboard/CustomSounds`.
    var fileName: String
    var duration: Double
    var gain: Float
    var importedAt: Date

    static func makeID() -> String { "custom.\(UUID().uuidString)" }
}

/// Every persisted user preference.
///
/// Values are written straight through to `UserDefaults` on change, so a crash
/// or a force-quit never loses settings and there is nothing to flush on exit.
@MainActor
final class Preferences: ObservableObject {

    private enum Key {
        static let soundsEnabled     = "soundsEnabled"
        static let selectedPackID    = "selectedPackID"
        static let selectedSoundID   = "selectedSoundID"
        static let randomMode        = "randomMode"
        static let volume            = "volume"
        static let pitchVariation    = "pitchVariation"
        static let playOnKeyRepeat   = "playOnKeyRepeat"
        static let playForModifiers  = "playForModifiers"
        static let customSounds      = "customSounds"
        static let hasLaunchedBefore = "hasLaunchedBefore"
        static let showPercentage    = "showVolumePercentage"
    }

    static let defaultPackID  = "shotgun"
    static let defaultSoundID = "shotgun.shotgun_blast"

    private let defaults: UserDefaults

    // MARK: - Stored state

    @Published var soundsEnabled: Bool          { didSet { write(soundsEnabled, Key.soundsEnabled) } }
    @Published var selectedPackID: String       { didSet { write(selectedPackID, Key.selectedPackID) } }
    @Published var selectedSoundID: String      { didSet { write(selectedSoundID, Key.selectedSoundID) } }
    @Published var randomMode: Bool             { didSet { write(randomMode, Key.randomMode) } }
    @Published var volume: Double               { didSet { write(volume.clamped(0, 1), Key.volume) } }
    @Published var pitchVariation: Bool         { didSet { write(pitchVariation, Key.pitchVariation) } }
    @Published var playOnKeyRepeat: Bool        { didSet { write(playOnKeyRepeat, Key.playOnKeyRepeat) } }
    @Published var playForModifiers: Bool       { didSet { write(playForModifiers, Key.playForModifiers) } }
    @Published var showVolumePercentage: Bool   { didSet { write(showVolumePercentage, Key.showPercentage) } }

    @Published var customSounds: [CustomSoundRecord] {
        didSet {
            guard let data = try? JSONEncoder().encode(customSounds) else { return }
            defaults.set(data, forKey: Key.customSounds)
        }
    }

    /// False only on the very first run — used to show the welcome screen once.
    let isFirstLaunch: Bool

    // MARK: - Init

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults

        defaults.register(defaults: [
            Key.soundsEnabled: true,
            Key.selectedPackID: Preferences.defaultPackID,
            Key.selectedSoundID: Preferences.defaultSoundID,
            Key.randomMode: false,
            Key.volume: 0.7,
            Key.pitchVariation: true,
            Key.playOnKeyRepeat: false,
            Key.playForModifiers: true,
            Key.showPercentage: true,
        ])

        soundsEnabled        = defaults.bool(forKey: Key.soundsEnabled)
        selectedPackID       = defaults.string(forKey: Key.selectedPackID) ?? Preferences.defaultPackID
        selectedSoundID      = defaults.string(forKey: Key.selectedSoundID) ?? Preferences.defaultSoundID
        randomMode           = defaults.bool(forKey: Key.randomMode)
        volume               = defaults.double(forKey: Key.volume).clamped(0, 1)
        pitchVariation       = defaults.bool(forKey: Key.pitchVariation)
        playOnKeyRepeat      = defaults.bool(forKey: Key.playOnKeyRepeat)
        playForModifiers     = defaults.bool(forKey: Key.playForModifiers)
        showVolumePercentage = defaults.bool(forKey: Key.showPercentage)

        if let data = defaults.data(forKey: Key.customSounds),
           let decoded = try? JSONDecoder().decode([CustomSoundRecord].self, from: data) {
            customSounds = decoded
        } else {
            customSounds = []
        }

        isFirstLaunch = !defaults.bool(forKey: Key.hasLaunchedBefore)
        defaults.set(true, forKey: Key.hasLaunchedBefore)
    }

    private func write(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }

    /// Restores everything except imported sounds, which the user owns.
    func resetToDefaults() {
        soundsEnabled = true
        selectedPackID = Preferences.defaultPackID
        selectedSoundID = Preferences.defaultSoundID
        randomMode = false
        volume = 0.7
        pitchVariation = true
        playOnKeyRepeat = false
        playForModifiers = true
    }
}

extension Double {
    func clamped(_ lo: Double, _ hi: Double) -> Double { min(max(self, lo), hi) }
}
