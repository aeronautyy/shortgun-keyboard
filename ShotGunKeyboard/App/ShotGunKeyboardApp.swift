//
//  ShotGunKeyboardApp.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

@main
struct ShotGunKeyboardApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @ObservedObject private var controller = AppController.shared

    var body: some Scene {
        MenuBarExtra {
            MenuBarPanel()
                .injectingAppObjects(controller)
                .environmentObject(WindowManager.shared)
        } label: {
            // Symbol changes with state so the menu bar itself shows whether
            // keyboard sounds are on, off, or waiting for permission.
            Image(systemName: controller.menuBarSymbol)
                .accessibilityLabel("ShotGun Keyboard — \(controller.status.title)")
        }
        .menuBarExtraStyle(.window)
    }
}
