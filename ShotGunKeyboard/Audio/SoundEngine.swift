//
//  SoundEngine.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import AVFoundation
import Foundation
import OSLog

/// Real-time playback of keystroke sounds.
///
/// Design notes, all of them in service of "one key press = one sound, right now":
///
/// * A single long-lived `AVAudioEngine` with a fixed pool of `AVAudioPlayerNode`
///   voices. The nodes are started once and left running, so triggering a sound
///   is just `scheduleBuffer` — no engine or node start-up on the hot path.
/// * Every sound is decoded once into a PCM buffer in one canonical format, so
///   no decoding, file I/O or format conversion ever happens while typing.
/// * Voices are handed out round-robin by "which one is free soonest", which is
///   what lets sounds overlap during fast typing instead of cutting each other off.
/// * All engine work happens on one serial, user-interactive queue. The keyboard
///   tap callback only does a `queue.async`, so it can never stall input.
final class SoundEngine {

    /// One decoded sound, plus its pre-rendered pitch variants.
    ///
    /// The per-sound gain is baked into the samples at load time rather than set
    /// on the player node: node volume is capped at 1.0, which would make it
    /// impossible to lift a quiet imported file up to the level of the built-ins.
    private struct LoadedSound {
        /// Index 0 is always the unshifted buffer.
        let variants: [AVAudioPCMBuffer]
    }

    private final class Voice {
        let player = AVAudioPlayerNode()
        /// Uptime (ns) at which this voice is expected to be silent again.
        var freeAt: UInt64 = 0
    }

    // MARK: - Configuration

    /// Simultaneous sounds. Sixteen covers ~200 WPM on the longest built-in sound.
    private static let voiceCount = 16
    /// Imported files are clipped to this length; a keystroke sound is a transient.
    private static let maxSoundDuration: Double = 5.0
    /// Ignore triggers closer together than this (hardware key chatter, key repeat storms).
    private static let minimumInterval: UInt64 = 4_000_000  // 4 ms
    /// Pre-rendered playback-rate offsets (±5%) used when pitch variation is on.
    private static let pitchRatios: [Double] = [1.0, 0.955, 0.977, 1.024, 1.048]
    /// Sounds longer than this keep a single buffer — see `loadIfNeeded`.
    private static let maxPitchVariantDuration: Double = 1.0

    private let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)!
    private let log = Logger(subsystem: "com.forzuna.ShotGunKeyboard", category: "audio")

    private let queue = DispatchQueue(label: "com.forzuna.ShotGunKeyboard.audio",
                                      qos: .userInteractive)

    // MARK: - Queue-confined state

    private let engine = AVAudioEngine()
    private var voices: [Voice] = []
    private var cache: [String: LoadedSound] = [:]
    private var activeSounds: [SoundDescriptor] = []
    private var randomMode = false
    private var pitchVariation = true
    private var volume: Float = 0.7
    private var lastTrigger: UInt64 = 0
    private var nextVoice = 0
    private var isRunning = false
    private var graphReady = false
    private var configObserver: NSObjectProtocol?

    // MARK: - Lifecycle

    init() {
        configObserver = NotificationCenter.default.addObserver(
            forName: .AVAudioEngineConfigurationChange,
            object: engine,
            queue: nil
        ) { [weak self] _ in
            // Output device changed (headphones, display speakers, sample-rate
            // switch). The graph has been torn down; rebuild it.
            self?.queue.async { self?.handleConfigurationChange() }
        }
    }

    deinit {
        if let configObserver { NotificationCenter.default.removeObserver(configObserver) }
    }

    /// Brings the engine up. Safe to call repeatedly.
    func start() {
        queue.async { [weak self] in self?.startLocked() }
    }

    /// Tears the engine down so a disabled app costs no audio CPU at all.
    func stop() {
        queue.async { [weak self] in
            guard let self, self.isRunning else { return }
            for voice in self.voices { voice.player.stop() }
            self.engine.stop()
            self.isRunning = false
        }
    }

    // MARK: - Settings

    func setVolume(_ value: Double) {
        let clamped = Float(min(max(value, 0), 1))
        queue.async { [weak self] in
            guard let self else { return }
            self.volume = clamped
            if self.graphReady { self.engine.mainMixerNode.outputVolume = clamped }
        }
    }

    func setPitchVariation(_ enabled: Bool) {
        queue.async { [weak self] in self?.pitchVariation = enabled }
    }

    /// Sets what a keystroke should play and warms the buffers for it.
    ///
    /// - Parameters:
    ///   - sounds: the candidate pool — one entry in single-sound mode, the whole
    ///     pack in random mode.
    ///   - random: pick a different member of `sounds` on every key press.
    func setActiveSounds(_ sounds: [SoundDescriptor], random: Bool) {
        queue.async { [weak self] in
            guard let self else { return }
            self.activeSounds = sounds
            self.randomMode = random
            for sound in sounds { _ = self.loadIfNeeded(sound) }
            self.pruneCache(keeping: Set(sounds.map(\.id)))
        }
    }

    // MARK: - Playback

    /// Called for every key press. Must stay cheap: this hop is the whole cost
    /// paid on the keyboard tap thread.
    func playKeystroke() {
        queue.async { [weak self] in
            guard let self, !self.activeSounds.isEmpty else { return }

            let now = DispatchTime.now().uptimeNanoseconds
            guard now &- self.lastTrigger >= Self.minimumInterval else { return }
            self.lastTrigger = now

            let sound = self.randomMode
                ? (self.activeSounds.randomElement() ?? self.activeSounds[0])
                : self.activeSounds[0]
            self.fire(sound, at: now, allowPitchVariation: self.pitchVariation)
        }
    }

    /// Plays a sound once, ignoring the active selection — used by the library UI.
    func preview(_ sound: SoundDescriptor) {
        queue.async { [weak self] in
            guard let self else { return }
            self.fire(sound, at: DispatchTime.now().uptimeNanoseconds, allowPitchVariation: false)
        }
    }

    private func fire(_ sound: SoundDescriptor, at now: UInt64, allowPitchVariation: Bool) {
        startLocked()
        guard isRunning, let loaded = loadIfNeeded(sound) else { return }

        let buffer = allowPitchVariation
            ? (loaded.variants.randomElement() ?? loaded.variants[0])
            : loaded.variants[0]

        let voice = checkoutVoice(now: now)
        voice.player.scheduleBuffer(buffer, at: nil, options: [], completionHandler: nil)
        if !voice.player.isPlaying { voice.player.play() }

        let playbackNanos = UInt64(Double(buffer.frameLength) / format.sampleRate * 1_000_000_000)
        voice.freeAt = now &+ playbackNanos
    }

    /// Picks the voice that has been silent longest, so overlapping sounds only
    /// interrupt each other once every voice is genuinely busy.
    private func checkoutVoice(now: UInt64) -> Voice {
        for _ in 0..<voices.count {
            let voice = voices[nextVoice]
            nextVoice = (nextVoice + 1) % voices.count
            if voice.freeAt <= now { return voice }
        }
        // Everything is busy: steal the one finishing soonest.
        let victim = voices.min { $0.freeAt < $1.freeAt } ?? voices[0]
        victim.player.stop()
        victim.player.play()
        return victim
    }

    // MARK: - Engine graph

    private func startLocked() {
        guard !isRunning else { return }
        buildGraphIfNeeded()
        do {
            engine.prepare()
            try engine.start()
            isRunning = true
            // Leave every voice in the playing state so a later scheduleBuffer
            // reaches the speakers on the next render cycle.
            for voice in voices {
                voice.freeAt = 0
                if !voice.player.isPlaying { voice.player.play() }
            }
        } catch {
            log.error("Audio engine failed to start: \(error.localizedDescription, privacy: .public)")
            isRunning = false
        }
    }

    private func buildGraphIfNeeded() {
        guard !graphReady else { return }
        let mixer = engine.mainMixerNode
        mixer.outputVolume = volume

        voices = (0..<Self.voiceCount).map { _ in Voice() }
        for voice in voices {
            engine.attach(voice.player)
            engine.connect(voice.player, to: mixer, format: format)
        }
        graphReady = true
    }

    private func handleConfigurationChange() {
        log.debug("Audio configuration changed — rebuilding graph")
        let wasRunning = isRunning
        for voice in voices { voice.player.stop() }
        engine.stop()
        isRunning = false

        // Reconnect: a configuration change invalidates the existing connections.
        let mixer = engine.mainMixerNode
        mixer.outputVolume = volume
        for voice in voices {
            engine.connect(voice.player, to: mixer, format: format)
        }
        if wasRunning { startLocked() }
    }

    // MARK: - Buffer loading

    private func loadIfNeeded(_ sound: SoundDescriptor) -> LoadedSound? {
        if let cached = cache[sound.id] { return cached }
        guard let base = Self.decode(url: sound.url, to: format, maxDuration: Self.maxSoundDuration) else {
            log.error("Could not decode \(sound.url.lastPathComponent, privacy: .public)")
            return nil
        }
        Self.applyGain(base, gain: sound.gain)

        var variants = [base]
        // Only short transients get pre-rendered pitch variants: they are what
        // repetition makes obvious, and a long imported sound would multiply
        // memory use for very little benefit.
        if Double(base.frameLength) / format.sampleRate <= Self.maxPitchVariantDuration {
            for ratio in Self.pitchRatios.dropFirst() {
                if let shifted = Self.resample(base, ratio: ratio) { variants.append(shifted) }
            }
        }

        let loaded = LoadedSound(variants: variants)
        cache[sound.id] = loaded
        return loaded
    }

    private func pruneCache(keeping ids: Set<String>) {
        guard cache.count > 96 else { return }
        for key in cache.keys where !ids.contains(key) { cache.removeValue(forKey: key) }
    }

    /// Reads any format Core Audio understands and returns it as the canonical
    /// 48 kHz stereo float buffer the graph is wired for.
    static func decode(url: URL, to format: AVAudioFormat, maxDuration: Double) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url) else { return nil }
        let source = file.processingFormat
        let maxFrames = AVAudioFramePosition(maxDuration * source.sampleRate)
        let frameCount = AVAudioFrameCount(min(file.length, maxFrames))
        guard frameCount > 0,
              let input = AVAudioPCMBuffer(pcmFormat: source, frameCapacity: frameCount) else { return nil }
        do { try file.read(into: input, frameCount: frameCount) } catch { return nil }

        if source == format { return input }

        guard let converter = AVAudioConverter(from: source, to: format) else { return nil }
        let ratio = format.sampleRate / source.sampleRate
        let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 4096
        guard let output = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: capacity) else { return nil }

        var supplied = false
        var conversionError: NSError?
        converter.convert(to: output, error: &conversionError) { _, status in
            if supplied {
                status.pointee = .endOfStream
                return nil
            }
            supplied = true
            status.pointee = .haveData
            return input
        }
        if conversionError != nil || output.frameLength == 0 { return nil }
        return output
    }

    /// Scales a buffer in place, never past digital full scale.
    static func applyGain(_ buffer: AVAudioPCMBuffer, gain: Float) {
        guard let data = buffer.floatChannelData else { return }
        let channels = Int(buffer.format.channelCount)
        let frames = Int(buffer.frameLength)

        var peak: Float = 0
        for channel in 0..<channels {
            let samples = data[channel]
            for i in 0..<frames { peak = max(peak, abs(samples[i])) }
        }
        guard peak > 0 else { return }

        let safe = min(max(gain, 0), 0.99 / peak)
        guard abs(safe - 1.0) > 0.001 else { return }
        for channel in 0..<channels {
            let samples = data[channel]
            for i in 0..<frames { samples[i] *= safe }
        }
    }

    /// Measures a decoded buffer the same way the asset generator does, so an
    /// imported file can be levelled against the built-in sounds.
    static func measure(_ buffer: AVAudioPCMBuffer) -> (peak: Float, onsetRMS: Float) {
        guard let data = buffer.floatChannelData, buffer.frameLength > 0 else { return (0, 0) }
        let channels = Int(buffer.format.channelCount)
        let frames = Int(buffer.frameLength)
        let window = min(frames, Int(buffer.format.sampleRate * 0.06))

        var peak: Float = 0
        var energy: Double = 0
        for channel in 0..<channels {
            let samples = data[channel]
            for i in 0..<frames { peak = max(peak, abs(samples[i])) }
            for i in 0..<window { energy += Double(samples[i] * samples[i]) }
        }
        let rms = Float((energy / Double(window * channels)).squareRoot())
        return (peak, rms)
    }

    /// Linear-interpolating resampler used to pre-render pitch variants.
    /// Ratios above 1 play back faster and higher, exactly like tape speed.
    static func resample(_ buffer: AVAudioPCMBuffer, ratio: Double) -> AVAudioPCMBuffer? {
        guard ratio > 0, let source = buffer.floatChannelData else { return nil }
        let channels = Int(buffer.format.channelCount)
        let inFrames = Int(buffer.frameLength)
        let outFrames = Int(Double(inFrames) / ratio)
        guard inFrames > 1, outFrames > 1,
              let out = AVAudioPCMBuffer(pcmFormat: buffer.format,
                                         frameCapacity: AVAudioFrameCount(outFrames)),
              let dest = out.floatChannelData else { return nil }

        for channel in 0..<channels {
            let src = source[channel]
            let dst = dest[channel]
            for i in 0..<outFrames {
                let pos = Double(i) * ratio
                let idx = Int(pos)
                let frac = Float(pos - Double(idx))
                let a = src[idx]
                let b = idx + 1 < inFrames ? src[idx + 1] : 0
                dst[i] = a + (b - a) * frac
            }
        }
        out.frameLength = AVAudioFrameCount(outFrames)
        return out
    }
}
