//
//  SoundImporter.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import AVFoundation
import Foundation
import UniformTypeIdentifiers

/// Copies user-supplied audio into the app's own storage and works out a
/// sensible playback level for it.
enum SoundImporter {

    /// What the open panel offers. `UTType.audio` is the umbrella type, so
    /// anything Core Audio can decode is accepted, including formats not
    /// listed here explicitly.
    static let allowedTypes: [UTType] = [
        .audio, .wav, .aiff, .mp3, .mpeg4Audio,
        UTType("com.apple.coreaudio-format") ?? .audio,
        UTType("org.xiph.flac") ?? .audio,
        UTType("public.ogg") ?? .audio,
    ]

    enum ImportError: LocalizedError {
        case unreadable(String)
        case tooQuiet(String)
        case copyFailed(String)

        var errorDescription: String? {
            switch self {
            case .unreadable(let name):  return "\(name) could not be decoded as audio."
            case .tooQuiet(let name):    return "\(name) appears to be silent."
            case .copyFailed(let name):  return "\(name) could not be copied into the sound library."
            }
        }
    }

    /// Longer files are clipped on playback; warn rather than refuse.
    static let recommendedMaxDuration: Double = 5.0

    static func importSound(from source: URL) throws -> CustomSoundRecord {
        let displayName = source.deletingPathExtension().lastPathComponent
        let format = AVAudioFormat(standardFormatWithSampleRate: 48_000, channels: 2)!

        // Decode first: no point copying a file that cannot be played.
        guard let buffer = SoundEngine.decode(url: source, to: format,
                                              maxDuration: recommendedMaxDuration) else {
            throw ImportError.unreadable(source.lastPathComponent)
        }
        let (peak, rms) = SoundEngine.measure(buffer)
        guard peak > 0.0005 else { throw ImportError.tooQuiet(source.lastPathComponent) }

        let destination = uniqueDestination(for: source)
        do {
            try FileManager.default.copyItem(at: source, to: destination)
        } catch {
            throw ImportError.copyFailed(source.lastPathComponent)
        }

        return CustomSoundRecord(
            id: CustomSoundRecord.makeID(),
            name: displayName.isEmpty ? "Imported Sound" : displayName,
            fileName: destination.lastPathComponent,
            duration: Double(buffer.frameLength) / format.sampleRate,
            gain: levelMatchedGain(peak: peak, onsetRMS: rms),
            importedAt: Date())
    }

    static func delete(_ record: CustomSoundRecord) {
        let url = SoundCatalog.customSoundsDirectory.appendingPathComponent(record.fileName)
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Helpers

    /// Same loudness target the built-in generator uses: bring the file close to
    /// full scale, then correct part of the way towards a reference onset level.
    private static func levelMatchedGain(peak: Float, onsetRMS: Float) -> Float {
        let target: Float = 0.155
        let strength: Float = 0.6

        let peakGain = 0.95 / max(peak, 0.0001)
        let normalizedRMS = max(onsetRMS * peakGain, 0.0001)
        var deltaDB = 20 * log10(target / normalizedRMS) * strength
        deltaDB = min(max(deltaDB, -6), 9)

        let gain = peakGain * pow(10, deltaDB / 20)
        return min(gain, 0.99 / max(peak, 0.0001))
    }

    private static func uniqueDestination(for source: URL) -> URL {
        let directory = SoundCatalog.customSoundsDirectory
        let ext = source.pathExtension.isEmpty ? "wav" : source.pathExtension
        let base = source.deletingPathExtension().lastPathComponent
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        let stem = base.isEmpty ? "sound" : String(base.prefix(60))

        var candidate = directory.appendingPathComponent("\(stem).\(ext)")
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(stem)-\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }
}
