//
//  MenuBarPanel.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

/// The compact interface shown when the menu bar icon is clicked.
struct MenuBarPanel: View {
    @EnvironmentObject private var controller: AppController
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var catalog: SoundCatalog
    @EnvironmentObject private var permissions: PermissionsManager

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            ScrollView {
                VStack(spacing: 12) {
                    if controller.status == .needsPermission {
                        permissionCard
                    }
                    soundCard
                    volumeCard
                    actions
                }
                .padding(12)
            }

            Divider()
            footer
        }
        .frame(width: 328)
        .frame(maxHeight: 640)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 10) {
            GlyphBadge(symbol: "keyboard.fill", size: 30, active: controller.status == .on)

            VStack(alignment: .leading, spacing: 1) {
                Text("Keyboard Sounds")
                    .font(.system(size: 13, weight: .semibold))
                HStack(spacing: 5) {
                    Circle()
                        .fill(statusColor)
                        .frame(width: 6, height: 6)
                    Text(controller.status.title)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            Toggle("", isOn: Binding(get: { prefs.soundsEnabled },
                                     set: { controller.setEnabled($0) }))
                .toggleStyle(.switch)
                .labelsHidden()
                .accessibilityLabel("Keyboard sounds")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    private var statusColor: Color {
        switch controller.status {
        case .on:              return .green
        case .off:             return .secondary
        case .needsPermission: return .orange
        }
    }

    // MARK: - Permission

    private var permissionCard: some View {
        Card(padding: 10) {
            VStack(alignment: .leading, spacing: 8) {
                Label("Permission required", systemImage: "exclamationmark.triangle.fill")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.orange)
                Text("macOS needs to allow ShotGun Keyboard to see key presses before it can play sounds.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Setup…") {
                    WindowManager.shared.show(.permissions)
                }
                .controlSize(.small)
            }
        }
    }

    // MARK: - Sound

    private var soundCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 9) {
                    GlyphBadge(symbol: controller.selectedPack?.symbol ?? "waveform",
                               size: 26,
                               active: controller.status == .on)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(controller.currentSoundLabel)
                            .font(.system(size: 12, weight: .medium))
                            .lineLimit(1)
                        Text(controller.selectedPack?.name ?? "—")
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        controller.previewCurrent()
                    } label: {
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(Brand.start)
                    }
                    .buttonStyle(.plain)
                    .help("Preview the current sound")
                }

                Divider()

                SettingRow(title: "Sound Pack") {
                    Picker("", selection: Binding(get: { prefs.selectedPackID },
                                                  set: { controller.selectPack($0) })) {
                        ForEach(catalog.packs) { pack in
                            Text(pack.name).tag(pack.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 158)
                }

                SettingRow(title: "Sound") {
                    Picker("", selection: Binding(get: { prefs.selectedSoundID },
                                                  set: { controller.selectSound($0) })) {
                        ForEach(controller.selectedPack?.sounds ?? []) { sound in
                            Text(sound.name).tag(sound.id)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 158)
                    .disabled(prefs.randomMode)
                }

                SettingRow(title: "Random Mode",
                           subtitle: "Pick a different sound from the pack on every key") {
                    Toggle("", isOn: $prefs.randomMode)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }
            }
        }
    }

    // MARK: - Volume

    private var volumeCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Volume").font(.system(size: 13))
                    Spacer()
                    if prefs.showVolumePercentage {
                        Text("\(Int((prefs.volume * 100).rounded()))%")
                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 8) {
                    Image(systemName: "speaker.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                    Slider(value: $prefs.volume, in: 0...1) { editing in
                        if !editing { controller.previewCurrent() }
                    }
                    Image(systemName: "speaker.wave.3.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
                Text("Independent of your Mac's system volume.")
                    .font(.system(size: 10.5))
                    .foregroundStyle(.tertiary)
            }
        }
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(spacing: 2) {
            Button {
                WindowManager.shared.show(.library)
            } label: {
                Label("Choose Sound…", systemImage: "square.grid.2x2")
            }
            .buttonStyle(PanelButtonStyle())

            Button {
                controller.presentImportPanel()
            } label: {
                Label("Import Custom Sound…", systemImage: "square.and.arrow.down")
            }
            .buttonStyle(PanelButtonStyle())

            HStack(spacing: 10) {
                Image(systemName: "power")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .frame(width: 16)
                Text("Launch at Login").font(.system(size: 13))
                Spacer()
                Toggle("", isOn: Binding(get: { controller.launchAtLogin },
                                         set: { controller.setLaunchAtLogin($0) }))
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
        }
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 4) {
            Button {
                WindowManager.shared.show(.settings)
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12))
            }
            .buttonStyle(.borderless)

            Spacer()

            Button {
                controller.quit()
            } label: {
                Label("Quit", systemImage: "xmark.circle")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12))
            }
            .buttonStyle(.borderless)
            .keyboardShortcut("q")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.quaternary.opacity(0.35))
    }
}
