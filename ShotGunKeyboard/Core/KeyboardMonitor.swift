//
//  KeyboardMonitor.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import ApplicationServices
import CoreGraphics
import Foundation
import OSLog
import os

/// Watches for key presses system-wide and reports *that* one happened.
///
/// # Privacy
///
/// This type is deliberately incapable of keylogging. The tap is created with
/// `.listenOnly`, so it cannot alter or swallow input, and the callback reads
/// exactly two things from each event:
///
/// * the event **type** (key down / modifier change), and
/// * the `keyboardEventAutorepeat` flag, so held keys can be filtered.
///
/// It never reads the key code, the characters, the target application, or the
/// event's Unicode payload; nothing is stored, buffered, counted or forwarded.
/// The only output of this class is a `()` callback.
final class KeyboardMonitor {

    enum State: Equatable {
        case stopped
        case running
        /// Tap creation was refused — the process is not trusted yet.
        case permissionDenied
    }

    /// Settings the tap thread reads on every event. Kept behind a lock because
    /// it is written from the main actor and read from the tap's own thread.
    private struct Config {
        var playForModifiers = true
        var playOnKeyRepeat = false
        /// Previous modifier mask, used to tell a modifier press from a release.
        var previousFlags: UInt64 = 0
    }

    /// Invoked on the monitor's own thread for every qualifying key press.
    var onKeyPress: (() -> Void)?

    private(set) var state: State = .stopped

    private let config = OSAllocatedUnfairLock(initialState: Config())
    private let log = Logger(subsystem: "com.forzuna.ShotGunKeyboard", category: "keyboard")

    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var thread: Thread?
    private var threadRunLoop: CFRunLoop?

    // MARK: - Settings

    func update(playForModifiers: Bool, playOnKeyRepeat: Bool) {
        config.withLock {
            $0.playForModifiers = playForModifiers
            $0.playOnKeyRepeat = playOnKeyRepeat
        }
    }

    // MARK: - Lifecycle

    /// Starts observing. Returns `false` if macOS refused the tap, which always
    /// means the permission has not been granted yet.
    @discardableResult
    func start() -> Bool {
        guard state != .running else { return true }

        let mask = (1 << CGEventType.keyDown.rawValue) | (1 << CGEventType.flagsChanged.rawValue)
        let context = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,          // cannot modify or block key events
            eventsOfInterest: CGEventMask(mask),
            callback: keyboardTapCallback,
            userInfo: context
        ) else {
            log.notice("Event tap refused — missing Accessibility / Input Monitoring permission")
            state = .permissionDenied
            return false
        }

        self.tap = tap
        source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)

        // The tap lives on its own high-priority thread. If it shared the main
        // run loop, a busy UI could delay callbacks far enough for macOS to
        // disable the tap for being unresponsive.
        let thread = Thread { [weak self] in
            guard let self, let source = self.source else { return }
            self.threadRunLoop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            while !Thread.current.isCancelled {
                CFRunLoopRunInMode(.defaultMode, 1.0, false)
            }
            CFRunLoopRemoveSource(CFRunLoopGetCurrent(), source, .commonModes)
        }
        thread.name = "com.forzuna.ShotGunKeyboard.keytap"
        thread.qualityOfService = .userInteractive
        thread.stackSize = 128 * 1024
        self.thread = thread

        config.withLock { $0.previousFlags = currentModifierMask() }
        thread.start()
        state = .running
        log.debug("Keyboard tap running")
        return true
    }

    func stop() {
        guard state == .running else {
            state = .stopped
            return
        }
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        thread?.cancel()
        if let runLoop = threadRunLoop { CFRunLoopWakeUp(runLoop) }
        if let source { CFRunLoopSourceInvalidate(source) }
        if let tap { CFMachPortInvalidate(tap) }
        source = nil
        tap = nil
        thread = nil
        threadRunLoop = nil
        state = .stopped
        log.debug("Keyboard tap stopped")
    }

    deinit { stop() }

    // MARK: - Event handling (called on the tap thread)

    func handle(type: CGEventType, event: CGEvent) {
        switch type {
        case .keyDown:
            let isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            let allowRepeat = config.withLock { $0.playOnKeyRepeat }
            if isRepeat && !allowRepeat { return }
            onKeyPress?()

        case .flagsChanged:
            // Only the modifier bit-mask is inspected — never which physical key
            // produced it. A press is a mask that gained bits; a release is one
            // that lost them, and releases stay silent.
            let mask = event.flags.rawValue & Self.modifierMask
            let isPress = config.withLock { state -> Bool in
                let pressed = (mask & ~state.previousFlags) != 0
                state.previousFlags = mask
                return pressed && state.playForModifiers
            }
            if isPress { onKeyPress?() }

        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            // macOS switches a tap off if it ever misbehaves; switch it back on.
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            log.notice("Event tap was disabled by the system — re-enabled")

        default:
            break
        }
    }

    private static let modifierMask: UInt64 = UInt64(
        CGEventFlags.maskShift.rawValue | CGEventFlags.maskControl.rawValue |
        CGEventFlags.maskAlternate.rawValue | CGEventFlags.maskCommand.rawValue |
        CGEventFlags.maskAlphaShift.rawValue | CGEventFlags.maskSecondaryFn.rawValue |
        CGEventFlags.maskHelp.rawValue | CGEventFlags.maskNumericPad.rawValue)

    private func currentModifierMask() -> UInt64 {
        CGEventSource.flagsState(.combinedSessionState).rawValue & Self.modifierMask
    }
}

/// C entry point for the tap. Kept minimal — anything slow here risks the
/// system disabling the tap.
private func keyboardTapCallback(proxy: CGEventTapProxy,
                                 type: CGEventType,
                                 event: CGEvent,
                                 refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    if let refcon {
        let monitor = Unmanaged<KeyboardMonitor>.fromOpaque(refcon).takeUnretainedValue()
        monitor.handle(type: type, event: event)
    }
    // The event is always passed straight through, untouched.
    return Unmanaged.passUnretained(event)
}
