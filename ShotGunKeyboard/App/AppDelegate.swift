//
//  AppDelegate.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import AppKit
import SwiftUI

final class AppDelegate: NSObject, NSApplicationDelegate {

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Menu bar only: no Dock icon, no window, until the user asks for one.
        NSApp.setActivationPolicy(.accessory)

        let controller = AppController.shared
        controller.bootstrap()

        // Walk first-time users straight to the permission they will need.
        if controller.prefs.isFirstLaunch {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                WindowManager.shared.show(controller.permissions.isAuthorized ? .library : .permissions)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        AppController.shared.shutdown()
    }

    /// Clicking the app in the Dock or Finder while it is already running should
    /// bring the window back rather than do nothing.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { WindowManager.shared.show(.library) }
        return true
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
