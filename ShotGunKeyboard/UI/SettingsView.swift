//
//  SettingsView.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var controller: AppController
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var permissions: PermissionsManager
    @EnvironmentObject private var windows: WindowManager

    @State private var confirmingReset = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(get: { prefs.soundsEnabled },
                                     set: { controller.setEnabled($0) })) {
                    Text("Keyboard sounds")
                    Text("Play a sound on every key press, in every app.")
                }

                LabeledContent("Volume") {
                    HStack(spacing: 10) {
                        Slider(value: $prefs.volume, in: 0...1) { editing in
                            if !editing { controller.previewCurrent() }
                        }
                        .frame(width: 220)
                        Text("\(Int((prefs.volume * 100).rounded()))%")
                            .font(.system(size: 12).monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 38, alignment: .trailing)
                    }
                }

                LabeledContent("Current sound") {
                    HStack(spacing: 8) {
                        Text(controller.currentSoundLabel)
                            .foregroundStyle(.secondary)
                        Button {
                            controller.previewCurrent()
                        } label: {
                            Image(systemName: "play.circle.fill")
                        }
                        .buttonStyle(.borderless)
                        Button("Choose…") { windows.section = .library }
                            .controlSize(.small)
                    }
                }
            } header: {
                Text("Sound")
            } footer: {
                Text("This volume is separate from your Mac's system volume and only affects keyboard sounds.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }

            Section("Behaviour") {
                Toggle(isOn: $prefs.randomMode) {
                    Text("Random mode")
                    Text("Choose a different sound from the active pack on every key press.")
                }
                Toggle(isOn: $prefs.pitchVariation) {
                    Text("Subtle pitch variation")
                    Text("Slightly detunes each hit so fast typing doesn't sound like a loop.")
                }
                Toggle(isOn: $prefs.playForModifiers) {
                    Text("Sound for modifier keys")
                    Text("Shift, Control, Option, Command, Caps Lock and Fn.")
                }
                Toggle(isOn: $prefs.playOnKeyRepeat) {
                    Text("Sound while a key repeats")
                    Text("Off by default — holding a key would otherwise machine-gun.")
                }
            }

            Section("Startup") {
                Toggle(isOn: Binding(get: { controller.launchAtLogin },
                                     set: { controller.setLaunchAtLogin($0) })) {
                    Text("Launch at login")
                    Text("Start ShotGun Keyboard automatically when you log in.")
                }
                LabeledContent("Login items") {
                    Button("Open System Settings…") { LaunchAtLogin.openLoginItemsSettings() }
                        .controlSize(.small)
                }
            }

            Section("Permissions") {
                LabeledContent("Keyboard access") {
                    HStack(spacing: 8) {
                        StatusPill(ok: controller.isListening || permissions.isAuthorized,
                                   okText: "Granted",
                                   badText: "Not granted")
                        Button("Manage…") { windows.section = .permissions }
                            .controlSize(.small)
                    }
                }
            }

            Section("Appearance") {
                Toggle("Show volume percentage in the menu", isOn: $prefs.showVolumePercentage)
            }

            Section {
                LabeledContent("Reset") {
                    Button("Restore Defaults…", role: .destructive) { confirmingReset = true }
                        .controlSize(.small)
                }
            } footer: {
                Text("Imported sounds are never removed by a reset.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .confirmationDialog("Restore all settings to their defaults?",
                            isPresented: $confirmingReset) {
            Button("Restore Defaults", role: .destructive) {
                prefs.resetToDefaults()
                controller.normalizeSelection()
                controller.syncRunState()
            }
            Button("Cancel", role: .cancel) { }
        }
    }
}

struct StatusPill: View {
    let ok: Bool
    var okText = "On"
    var badText = "Off"

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                .font(.system(size: 11))
            Text(ok ? okText : badText)
                .font(.system(size: 11, weight: .medium))
        }
        .foregroundStyle(ok ? Color.green : Color.orange)
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(
            Capsule().fill((ok ? Color.green : Color.orange).opacity(0.12))
        )
    }
}
