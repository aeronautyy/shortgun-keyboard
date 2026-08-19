//
//  WindowManager.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import AppKit
import SwiftUI

enum WindowSection: String, CaseIterable, Identifiable {
    case library
    case settings
    case permissions
    case privacy
    case about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .library:     return "Sound Library"
        case .settings:    return "Settings"
        case .permissions: return "Permissions"
        case .privacy:     return "Privacy"
        case .about:       return "About"
        }
    }

    var symbol: String {
        switch self {
        case .library:     return "square.grid.2x2"
        case .settings:    return "gearshape"
        case .permissions: return "lock.shield"
        case .privacy:     return "hand.raised"
        case .about:       return "info.circle"
        }
    }
}

/// Owns the app's single real window.
///
/// The window is created by hand rather than declared as a SwiftUI `Window`
/// scene so it never opens by itself at launch — this is a menu bar app, and
/// the window is strictly on demand.
@MainActor
final class WindowManager: NSObject, ObservableObject, NSWindowDelegate {

    static let shared = WindowManager()

    @Published var section: WindowSection = .library

    private var window: NSWindow?

    func show(_ section: WindowSection) {
        self.section = section
        let window = window ?? makeWindow()

        // Become a regular app while a window is up: the user gets a Dock icon,
        // a menu bar with Edit commands, and normal window focus behaviour.
        if NSApp.activationPolicy() != .regular {
            NSApp.setActivationPolicy(.regular)
        }
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    func closeWindow() { window?.close() }

    private func makeWindow() -> NSWindow {
        let root = MainWindowView()
            .injectingAppObjects(AppController.shared)
            .environmentObject(self)

        let controller = NSHostingController(rootView: root)
        let window = NSWindow(contentViewController: controller)
        window.title = "ShotGun Keyboard"
        window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
        window.setContentSize(NSSize(width: 900, height: 600))
        window.contentMinSize = NSSize(width: 760, height: 500)
        window.isReleasedWhenClosed = false
        window.delegate = self
        window.center()
        window.setFrameAutosaveName("ShotGunKeyboardMainWindow")
        self.window = window
        return window
    }

    // MARK: - NSWindowDelegate

    func windowWillClose(_ notification: Notification) {
        // Slip back to being an accessory app so the Dock icon disappears again.
        DispatchQueue.main.async {
            NSApp.setActivationPolicy(.accessory)
        }
    }
}
