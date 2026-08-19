//
//  MainWindowView.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

/// Sidebar + detail shell for the on-demand window.
///
/// The sidebar is built by hand rather than with `NavigationSplitView`: this
/// window is a five-page utility panel, not a browsable hierarchy, and a plain
/// sidebar keeps the same visual language (gradient badges, brand accents) as
/// the rest of the app while staying predictable at every window size.
struct MainWindowView: View {
    @EnvironmentObject private var controller: AppController
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var permissions: PermissionsManager
    @EnvironmentObject private var windows: WindowManager

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detail
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(nsColor: .windowBackgroundColor))
        }
        .alert(item: Binding(get: { controller.alert }, set: { controller.alert = $0 })) { item in
            Alert(title: Text(item.title),
                  message: Text(item.message),
                  dismissButton: .default(Text("OK")))
        }
        .onAppear {
            controller.refreshLaunchAtLogin()
            permissions.refresh()
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 0) {
            brandHeader

            VStack(spacing: 2) {
                ForEach(WindowSection.allCases) { section in
                    sidebarRow(section)
                }
            }
            .padding(.horizontal, 8)

            Spacer(minLength: 12)

            Divider().padding(.horizontal, 12)
            masterSwitch
        }
        .frame(width: 208)
        .background(Color(nsColor: .underPageBackgroundColor))
    }

    private var brandHeader: some View {
        HStack(spacing: 9) {
            GlyphBadge(symbol: "keyboard.fill", size: 32, active: controller.status == .on)
            VStack(alignment: .leading, spacing: 1) {
                Text("ShotGun Keyboard")
                    .font(.system(size: 12.5, weight: .semibold))
                Text(controller.status.title)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.top, 18)
        .padding(.bottom, 14)
    }

    private func sidebarRow(_ section: WindowSection) -> some View {
        let selected = windows.section == section
        // Warn only when the app wants to listen and genuinely cannot. The TCC
        // queries alone are not a reliable signal — see `AppController.isListening`.
        let warn = section == .permissions && prefs.soundsEnabled && !controller.isListening

        return Button {
            windows.section = section
        } label: {
            HStack(spacing: 9) {
                Image(systemName: section.symbol)
                    .font(.system(size: 12.5))
                    .frame(width: 18)
                    .foregroundStyle(selected ? Color.white : Color.secondary)
                Text(section.title)
                    .font(.system(size: 12.5, weight: selected ? .semibold : .regular))
                    .foregroundStyle(selected ? Color.white : Color.primary)
                Spacer(minLength: 4)
                if warn {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(selected ? Color.white : Color.orange)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? AnyShapeStyle(Brand.gradient) : AnyShapeStyle(Color.clear))
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Always-reachable master control, so the window is never a dead end.
    private var masterSwitch: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text("Keyboard Sounds").font(.system(size: 12, weight: .medium))
                Text(prefs.soundsEnabled ? "Playing on every key" : "Silent")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 4)
            Toggle("", isOn: Binding(get: { prefs.soundsEnabled },
                                     set: { controller.setEnabled($0) }))
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        switch windows.section {
        case .library:     LibraryView()
        case .settings:    SettingsView()
        case .permissions: PermissionsView()
        case .privacy:     PrivacyView()
        case .about:       AboutView()
        }
    }
}
