//
//  SoundCatalog.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import Foundation

/// One playable effect.
struct SoundDescriptor: Identifiable, Hashable {
    let id: String
    let name: String
    let packID: String
    /// Per-sound trim so a soft tick and a shotgun blast sit at similar levels.
    let gain: Float
    let duration: Double
    let url: URL
    let isCustom: Bool
}

/// A named group of related effects (the unit that random mode draws from).
struct SoundPack: Identifiable, Hashable {
    let id: String
    let name: String
    let symbol: String
    let blurb: String
    var sounds: [SoundDescriptor]

    var isCustom: Bool { id == SoundCatalog.customPackID }
}

// MARK: - Manifest decoding

private struct Manifest: Decodable {
    struct Pack: Decodable {
        struct Sound: Decodable {
            let id: String
            let name: String
            let file: String
            let duration: Double
            let gain: Float?
        }
        let id: String
        let name: String
        let symbol: String
        let blurb: String
        let sounds: [Sound]
    }
    let version: Int
    let packs: [Pack]
}

/// Loads the bundled packs and merges in the user's imported sounds.
@MainActor
final class SoundCatalog: ObservableObject {

    nonisolated static let customPackID = "custom"

    @Published private(set) var packs: [SoundPack] = []

    /// `Application Support/ShotGun Keyboard/CustomSounds`
    nonisolated static let customSoundsDirectory: URL = {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base
            .appendingPathComponent("ShotGun Keyboard", isDirectory: true)
            .appendingPathComponent("CustomSounds", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    private var builtInPacks: [SoundPack] = []

    init() {
        builtInPacks = Self.loadBuiltInPacks()
        packs = builtInPacks
    }

    // MARK: - Lookup

    func pack(id: String) -> SoundPack? { packs.first { $0.id == id } }

    func sound(id: String) -> SoundDescriptor? {
        for pack in packs {
            if let match = pack.sounds.first(where: { $0.id == id }) { return match }
        }
        return nil
    }

    /// The pack a sound belongs to, used to keep the two selections in sync.
    func packContaining(soundID: String) -> SoundPack? {
        packs.first { $0.sounds.contains { $0.id == soundID } }
    }

    var allSounds: [SoundDescriptor] { packs.flatMap(\.sounds) }

    // MARK: - Custom sounds

    /// Rebuilds the synthetic "My Sounds" pack from the persisted records.
    /// Records whose file has vanished are skipped and reported back so the
    /// caller can prune them.
    @discardableResult
    func refreshCustomPack(with records: [CustomSoundRecord]) -> [CustomSoundRecord] {
        var alive: [CustomSoundRecord] = []
        var sounds: [SoundDescriptor] = []

        for record in records {
            let url = Self.customSoundsDirectory.appendingPathComponent(record.fileName)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }
            alive.append(record)
            sounds.append(SoundDescriptor(id: record.id,
                                          name: record.name,
                                          packID: Self.customPackID,
                                          gain: record.gain,
                                          duration: record.duration,
                                          url: url,
                                          isCustom: true))
        }

        var result = builtInPacks
        if !sounds.isEmpty {
            result.append(SoundPack(id: Self.customPackID,
                                    name: "My Sounds",
                                    symbol: "folder.badge.person.crop",
                                    blurb: "Audio files you imported yourself.",
                                    sounds: sounds))
        }
        packs = result
        return alive
    }

    // MARK: - Bundle loading

    private static func loadBuiltInPacks() -> [SoundPack] {
        guard let manifestURL = Bundle.main.url(forResource: "packs", withExtension: "json", subdirectory: "Sounds")
                ?? Bundle.main.url(forResource: "packs", withExtension: "json") else {
            assertionFailure("packs.json is missing from the app bundle")
            return []
        }
        let soundsRoot = manifestURL.deletingLastPathComponent()

        do {
            let data = try Data(contentsOf: manifestURL)
            let manifest = try JSONDecoder().decode(Manifest.self, from: data)
            return manifest.packs.map { pack in
                SoundPack(id: pack.id,
                          name: pack.name,
                          symbol: pack.symbol,
                          blurb: pack.blurb,
                          sounds: pack.sounds.map { sound in
                              SoundDescriptor(id: sound.id,
                                              name: sound.name,
                                              packID: pack.id,
                                              gain: sound.gain ?? 1.0,
                                              duration: sound.duration,
                                              url: soundsRoot.appendingPathComponent(sound.file),
                                              isCustom: false)
                          })
            }
        } catch {
            assertionFailure("Could not read packs.json: \(error)")
            return []
        }
    }
}
