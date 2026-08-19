//
//  main.swift
//  ShotGun Keyboard — functional tests
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//
//  Headless checks over the audio pipeline, the sound catalogue, custom-sound
//  importing and the keyboard event filtering. Run with:
//
//      ./Scripts/run_tests.sh
//
//  No audio is played and no keyboard events are ever posted to the system —
//  the filtering tests drive the handler with synthetic events, so nothing is
//  injected into whatever application happens to be frontmost.
//

import AVFoundation
import AppKit
import CoreGraphics
import SwiftUI

let app = NSApplication.shared
app.setActivationPolicy(.prohibited)

var failures = 0
func check(_ ok: Bool, _ label: String, _ detail: String = "") {
    print("\(ok ? "PASS" : "FAIL")  \(label)\(detail.isEmpty ? "" : "  — \(detail)")")
    if !ok { failures += 1 }
}

let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)!

MainActor.assumeIsolated {
    // ---------------------------------------------------------------- catalog
    let catalog = SoundCatalog()
    check(catalog.packs.count == 10, "catalog loads 10 packs", "got \(catalog.packs.count)")
    check(catalog.allSounds.count == 34, "catalog loads 34 sounds", "got \(catalog.allSounds.count)")

    // ------------------------------------------------------- decode every file
    var totalDecode = 0.0
    var worstPeak: Float = 0
    var missing: [String] = []
    for sound in catalog.allSounds {
        let t0 = CFAbsoluteTimeGetCurrent()
        guard let buf = SoundEngine.decode(url: sound.url, to: format, maxDuration: 5) else {
            missing.append(sound.id); continue
        }
        totalDecode += CFAbsoluteTimeGetCurrent() - t0

        SoundEngine.applyGain(buf, gain: sound.gain)
        let (peak, _) = SoundEngine.measure(buf)
        worstPeak = max(worstPeak, peak)

        if buf.format.channelCount != 2 || buf.format.sampleRate != 48_000 {
            missing.append(sound.id + " (format)")
        }
        // both channels must carry the mono source
        if let d = buf.floatChannelData, buf.frameLength > 100 {
            var l: Float = 0, r: Float = 0
            for i in 0..<Int(buf.frameLength) { l = max(l, abs(d[0][i])); r = max(r, abs(d[1][i])) }
            if l < 0.01 || r < 0.01 { missing.append(sound.id + " (silent channel)") }
        }
    }
    check(missing.isEmpty, "every sound decodes to 48k stereo with both channels", missing.joined(separator: ", "))
    check(worstPeak <= 1.0, "gain never clips", String(format: "worst peak %.3f", worstPeak))
    check(totalDecode < 0.5, "decoding the whole library is fast",
          String(format: "%.1f ms total, %.1f ms avg", totalDecode * 1000, totalDecode * 1000 / 34))

    // ------------------------------------------------------------- resampling
    if let base = SoundEngine.decode(url: catalog.allSounds[0].url, to: format, maxDuration: 5) {
        let up = SoundEngine.resample(base, ratio: 1.048)!
        let down = SoundEngine.resample(base, ratio: 0.955)!
        check(up.frameLength < base.frameLength && down.frameLength > base.frameLength,
              "pitch variants change length in the right direction",
              "\(down.frameLength) > \(base.frameLength) > \(up.frameLength)")
        check(SoundEngine.measure(up).peak > 0.1, "pitch variant keeps its signal")
    }

    // ------------------------------------------------------------- importing
    let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("quiet-test.wav")
    // A deliberately very quiet 44.1 kHz mono file: exercises resampling and the
    // level matching that lifts imports up to the built-ins.
    let srcFormat = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1)!
    let quiet = AVAudioPCMBuffer(pcmFormat: srcFormat, frameCapacity: 4410)!
    quiet.frameLength = 4410
    for i in 0..<4410 {
        quiet.floatChannelData![0][i] = 0.02 * sinf(Float(i) * 0.05) * expf(-Float(i) / 800)
    }
    try? FileManager.default.removeItem(at: tmp)
    // Scoped so the file is closed and flushed before it is read back.
    do {
        let outFile = try! AVAudioFile(forWriting: tmp, settings: srcFormat.settings)
        try! outFile.write(from: quiet)
    }

    do {
        let record = try SoundImporter.importSound(from: tmp)
        check(record.gain > 4, "quiet import is boosted to a usable level",
              String(format: "gain %.1fx", record.gain))
        check(abs(record.duration - 0.1) < 0.01, "import duration is measured",
              String(format: "%.3f s", record.duration))
        if let buf = SoundEngine.decode(url: SoundCatalog.customSoundsDirectory
                                            .appendingPathComponent(record.fileName),
                                        to: format, maxDuration: 5) {
            SoundEngine.applyGain(buf, gain: record.gain)
            let peak = SoundEngine.measure(buf).peak
            check(peak > 0.5 && peak <= 1.0, "boosted import lands near full scale",
                  String(format: "peak %.3f", peak))
        }
        SoundImporter.delete(record)
    } catch {
        check(false, "custom sound import", "\(error)")
    }

    // ------------------------------------------------- rapid-fire stress test
    // Note: on a headless CI runner there is no output device, so the engine
    // will not actually start. That is fine — what is under test here is that
    // triggering stays cheap and nothing crashes either way.
    let engine = SoundEngine()
    engine.setVolume(0.0)          // silent: this is a stress test, not a demo
    engine.setActiveSounds(catalog.packs[0].sounds, random: true)
    RunLoop.main.run(until: Date().addingTimeInterval(0.6))

    let t0 = CFAbsoluteTimeGetCurrent()
    for _ in 0..<400 { engine.playKeystroke() }
    let elapsed = CFAbsoluteTimeGetCurrent() - t0
    check(elapsed < 0.05, "400 back-to-back triggers cost almost nothing on the caller",
          String(format: "%.2f ms total, %.1f µs per key", elapsed * 1000, elapsed * 1_000_000 / 400))

    // sustained typing for two seconds at ~15 keys/second
    for _ in 0..<30 {
        engine.playKeystroke()
        RunLoop.main.run(until: Date().addingTimeInterval(0.066))
    }
    check(true, "sustained typing ran without crashing")
    engine.stop()

    // --------------------------------------------------- keyboard tap safety
    let monitor = KeyboardMonitor()
    var pressed = 0
    monitor.onKeyPress = { pressed += 1 }
    let started = monitor.start()
    check(monitor.state == (started ? .running : .permissionDenied),
          "monitor reports a coherent state without permission",
          "state = \(monitor.state)")
    monitor.stop()
    check(monitor.state == .stopped, "monitor stops cleanly")

    // ------------------------------------------- event filtering behaviour
    // Synthetic events only; nothing is posted to the system, so no keystrokes
    // are injected into whatever app happens to be frontmost.
    let filter = KeyboardMonitor()
    var hits = 0
    filter.onKeyPress = { hits += 1 }
    let source = CGEventSource(stateID: .privateState)

    func keyDown(repeating: Bool) -> CGEvent {
        let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true)!
        e.setIntegerValueField(.keyboardEventAutorepeat, value: repeating ? 1 : 0)
        return e
    }
    func flags(_ f: CGEventFlags) -> CGEvent {
        let e = CGEvent(keyboardEventSource: source, virtualKey: 56, keyDown: true)!
        e.type = .flagsChanged
        e.flags = f
        return e
    }

    filter.update(playForModifiers: true, playOnKeyRepeat: false)

    hits = 0
    filter.handle(type: .keyDown, event: keyDown(repeating: false))
    check(hits == 1, "a normal key press makes one sound", "hits = \(hits)")

    hits = 0
    for _ in 0..<10 { filter.handle(type: .keyDown, event: keyDown(repeating: true)) }
    check(hits == 0, "auto-repeat is silent by default", "hits = \(hits)")

    filter.update(playForModifiers: true, playOnKeyRepeat: true)
    hits = 0
    for _ in 0..<10 { filter.handle(type: .keyDown, event: keyDown(repeating: true)) }
    check(hits == 10, "auto-repeat sounds when the setting is on", "hits = \(hits)")

    filter.update(playForModifiers: true, playOnKeyRepeat: false)
    hits = 0
    filter.handle(type: .flagsChanged, event: flags([]))          // baseline
    filter.handle(type: .flagsChanged, event: flags(.maskShift))  // press
    check(hits == 1, "pressing a modifier makes a sound", "hits = \(hits)")
    filter.handle(type: .flagsChanged, event: flags([]))          // release
    check(hits == 1, "releasing a modifier stays silent", "hits = \(hits)")

    filter.update(playForModifiers: false, playOnKeyRepeat: false)
    hits = 0
    filter.handle(type: .flagsChanged, event: flags(.maskCommand))
    check(hits == 0, "modifiers are silent when the setting is off", "hits = \(hits)")

    print(failures == 0 ? "\nALL CHECKS PASSED" : "\n\(failures) CHECK(S) FAILED")
    exit(failures == 0 ? 0 : 1)
}
