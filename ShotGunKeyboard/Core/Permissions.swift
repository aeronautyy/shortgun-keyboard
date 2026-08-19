//
//  Permissions.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import AppKit
import ApplicationServices
import Combine
import Foundation
import IOKit.hid

/// Tracks the two privacy permissions that can authorise a keyboard event tap.
///
/// macOS accepts either one: a process trusted for **Accessibility** may create
/// a keyboard tap, and so may one granted **Input Monitoring**. Accessibility is
/// the one users are most likely to have used before, so it is presented first,
/// but the app is happy with either.
@MainActor
final class PermissionsManager: ObservableObject {

    @Published private(set) var accessibility = false
    @Published private(set) var inputMonitoring = false

    /// True when macOS will let the app observe key presses.
    var isAuthorized: Bool { accessibility || inputMonitoring }

    private var pollTimer: Timer?

    init() { refresh() }

    // MARK: - Status

    func refresh() {
        let ax = AXIsProcessTrusted()
        let hid = IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted
        if ax != accessibility { accessibility = ax }
        if hid != inputMonitoring { inputMonitoring = hid }
    }

    /// Keeps the two status rows live while the setup page is on screen.
    ///
    /// Whether the app can actually observe the keyboard is decided by
    /// `AppController.isListening`, which retries the tap itself; this polling
    /// only drives the informational display.
    func beginPolling(interval: TimeInterval = 1.0) {
        guard pollTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer.tolerance = interval / 2
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    func endPolling() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    // MARK: - Requests

    /// Shows the standard "grant Accessibility access" alert.
    func requestAccessibility() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        refresh()
    }

    /// Asks macOS for Input Monitoring, which shows its own system prompt the
    /// first time and silently does nothing afterwards.
    func requestInputMonitoring() {
        _ = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        refresh()
    }

    // MARK: - Deep links into System Settings

    func openAccessibilitySettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
    }

    func openInputMonitoringSettings() {
        open("x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent")
    }

    private func open(_ string: String) {
        guard let url = URL(string: string) else { return }
        NSWorkspace.shared.open(url)
    }
}
