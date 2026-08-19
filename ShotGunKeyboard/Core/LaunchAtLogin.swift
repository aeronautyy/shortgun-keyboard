//
//  LaunchAtLogin.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import Foundation
import OSLog
import ServiceManagement

/// Thin wrapper over `SMAppService`, the supported way to register a login item
/// since macOS 13 (no helper bundle, no deprecated `LSSharedFileList`).
enum LaunchAtLogin {

    private static let log = Logger(subsystem: "com.forzuna.ShotGunKeyboard", category: "login")

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    /// True when the user disabled the item in System Settings › Login Items.
    /// The app cannot override that; it can only point the user at it.
    static var requiresApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    @discardableResult
    static func set(_ enabled: Bool) -> Bool {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            return true
        } catch {
            log.error("Login item update failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    static func openLoginItemsSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}
