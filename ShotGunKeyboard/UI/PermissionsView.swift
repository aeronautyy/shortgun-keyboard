//
//  PermissionsView.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

/// Explains, in plain language, why macOS is asking and what to click.
struct PermissionsView: View {
    @EnvironmentObject private var controller: AppController
    @EnvironmentObject private var permissions: PermissionsManager

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                banner

                // `Text(.init(_:))` so the inline markdown is parsed — a
                // concatenated string is not a literal and would render the
                // asterisks verbatim.
                Text(.init("macOS protects the keyboard. To play a sound when you type in other "
                           + "apps, ShotGun Keyboard needs permission to be told that a key was "
                           + "pressed. **Either** of the two permissions below is enough."))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                permissionCard(
                    title: "Accessibility",
                    subtitle: "Recommended. System Settings › Privacy & Security › Accessibility.",
                    granted: permissions.accessibility,
                    request: { permissions.requestAccessibility() },
                    open: { permissions.openAccessibilitySettings() })

                permissionCard(
                    title: "Input Monitoring",
                    subtitle: "Alternative. System Settings › Privacy & Security › Input Monitoring.",
                    granted: permissions.inputMonitoring,
                    request: { permissions.requestInputMonitoring() },
                    open: { permissions.openInputMonitoringSettings() })

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("If the toggle is already on but sounds don't play")
                            .font(.system(size: 12.5, weight: .semibold))
                        ForEach(Array(troubleshooting.enumerated()), id: \.offset) { index, line in
                            HStack(alignment: .top, spacing: 8) {
                                Text("\(index + 1).")
                                    .font(.system(size: 12).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                Text(line)
                                    .font(.system(size: 12))
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                HStack(spacing: 10) {
                    Button("Check Again") {
                        permissions.refresh()
                        controller.syncRunState()
                    }
                    Button("Quit & Reopen") { controller.restartApp() }
                    Spacer()
                    Button("Privacy Details") { WindowManager.shared.show(.privacy) }
                        .buttonStyle(.link)
                }
            }
            .padding(20)
            .frame(maxWidth: 680, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .onAppear {
            permissions.refresh()
            permissions.beginPolling()
        }
        .onDisappear { permissions.endPolling() }
    }

    private var troubleshooting: [String] {
        [
            "Quit and reopen the app. macOS often only gives a freshly launched process the access granted while an older one was running.",
            "Remove ShotGun Keyboard from the list with the “−” button, then add it back with “+”, picking it from /Applications. A stale entry is the usual cause after the app has been rebuilt or moved.",
            "Make sure the entry points at the copy you are actually running — a build inside DerivedData and a copy in /Applications count as two different apps.",
            "Unsigned or ad-hoc signed builds are the most common culprit: macOS often will not honour an Accessibility grant for them. Building with a real signing certificate makes the grant stick.",
        ]
    }

    private var banner: some View {
        // Keyed off whether the tap is actually running — the only thing that
        // decides if sounds work.
        let live = controller.isListening

        return HStack(spacing: 12) {
            GlyphBadge(symbol: live ? "checkmark.shield.fill" : "lock.shield.fill",
                       size: 40,
                       active: live)
            VStack(alignment: .leading, spacing: 2) {
                Text(live ? "Keyboard access is working" : "Keyboard access needed")
                    .font(.system(size: 15, weight: .semibold))
                Text(live
                     ? "Everything is set up. Start typing anywhere."
                     : "Grant one of the permissions below to enable global keyboard sounds.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(live ? AnyShapeStyle(Color.green.opacity(0.10))
                           : AnyShapeStyle(Brand.softGradient))
        )
    }

    private func permissionCard(title: String,
                                subtitle: String,
                                granted: Bool,
                                request: @escaping () -> Void,
                                open: @escaping () -> Void) -> some View {
        Card {
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(title).font(.system(size: 13.5, weight: .semibold))
                        StatusPill(ok: granted, okText: "Granted", badText: "Not granted")
                    }
                    Text(subtitle)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 12)
                if !granted {
                    Button("Request", action: request)
                        .controlSize(.small)
                }
                Button("Open Settings", action: open)
                    .controlSize(.small)
            }
        }
    }
}
