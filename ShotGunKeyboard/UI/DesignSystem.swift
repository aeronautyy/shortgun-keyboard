//
//  DesignSystem.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

/// Small shared vocabulary so the menu bar panel and the window look related.
enum Brand {
    static let start = Color(red: 0.36, green: 0.31, blue: 0.96)
    static let end   = Color(red: 0.85, green: 0.31, blue: 0.72)

    static var gradient: LinearGradient {
        LinearGradient(colors: [start, end], startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    static var softGradient: LinearGradient {
        LinearGradient(colors: [start.opacity(0.16), end.opacity(0.16)],
                       startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

/// Rounded gradient tile with a symbol in it — used for the app mark and for
/// every pack row.
struct GlyphBadge: View {
    let symbol: String
    var size: CGFloat = 28
    var active: Bool = true

    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
            .fill(active ? AnyShapeStyle(Brand.gradient)
                         : AnyShapeStyle(Color.secondary.opacity(0.18)))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: symbol)
                    .font(.system(size: size * 0.46, weight: .semibold))
                    .foregroundStyle(active ? Color.white : Color.secondary)
            )
    }
}

/// Grouped container matching the inset style used across modern macOS apps.
struct Card<Content: View>: View {
    var padding: CGFloat = 12
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.07))
            )
    }
}

/// Label + trailing control, the workhorse of both settings surfaces.
struct SettingRow<Control: View>: View {
    let title: String
    var subtitle: String?
    var symbol: String?
    @ViewBuilder var control: Control

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 13))
                    .foregroundStyle(.secondary)
                    .frame(width: 18)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(title).font(.system(size: 13))
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 12)
            control
        }
        .padding(.vertical, 3)
    }
}

/// Section heading used inside the window.
struct SectionHeader: View {
    let title: String
    var subtitle: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 15, weight: .semibold))
            if let subtitle {
                Text(subtitle).font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Borderless row button that highlights on hover — used for the menu-style
/// actions at the bottom of the panel.
struct PanelButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: Configuration) -> some View {
        HoverRow(configuration: configuration, prominent: prominent)
    }

    /// A nested `View` so hover state can live in `@State`, which a
    /// `ButtonStyle` itself cannot hold. Deliberately not named `Body` — that
    /// would be taken as the protocol's associated type.
    private struct HoverRow: View {
        let configuration: Configuration
        let prominent: Bool
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(.system(size: 13, weight: prominent ? .semibold : .regular))
                .foregroundStyle(prominent ? Color.white : Color.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(background)
                )
                .contentShape(Rectangle())
                .onHover { hovering = $0 }
                .animation(.easeOut(duration: 0.12), value: hovering)
        }

        private var background: AnyShapeStyle {
            if prominent {
                return AnyShapeStyle(Brand.gradient.opacity(configuration.isPressed ? 0.8 : 1))
            }
            if configuration.isPressed { return AnyShapeStyle(Color.primary.opacity(0.14)) }
            return AnyShapeStyle(hovering ? Color.primary.opacity(0.07) : Color.clear)
        }
    }
}

extension View {
    /// Injects the shared observable objects so each view can observe exactly
    /// the ones it renders from.
    func injectingAppObjects(_ controller: AppController) -> some View {
        self.environmentObject(controller)
            .environmentObject(controller.prefs)
            .environmentObject(controller.catalog)
            .environmentObject(controller.permissions)
    }
}
