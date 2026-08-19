//
//  AboutView.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

struct AboutView: View {
    @EnvironmentObject private var controller: AppController
    @EnvironmentObject private var catalog: SoundCatalog

    private var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "1.0"
        let build = info?["CFBundleVersion"] as? String ?? "1"
        return "Version \(short) (\(build))"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                VStack(spacing: 10) {
                    GlyphBadge(symbol: "keyboard.fill", size: 72)
                        .shadow(color: Brand.start.opacity(0.35), radius: 14, y: 6)
                    Text("ShotGun Keyboard")
                        .font(.system(size: 20, weight: .semibold))
                    Text(version)
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 12)

                Text("A menu bar utility that gives every key press a sound effect, "
                     + "system-wide, without getting in the way of your typing.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 420)

                HStack(spacing: 10) {
                    statTile("\(catalog.packs.count)", "Packs")
                    statTile("\(catalog.allSounds.count)", "Sounds")
                    statTile("16", "Voices")
                }

                Card {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("About the sounds").font(.system(size: 12.5, weight: .semibold))
                        Text("Every built-in effect is synthesised from scratch by a script in the "
                             + "repository (`Tools/generate_sounds.py`) — no sampled recordings, no "
                             + "licensing to worry about. Run the script to tweak them or add your own pack.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: 480)

                HStack(spacing: 10) {
                    Button("Imported Sounds Folder") { controller.revealCustomSoundsFolder() }
                    Button("Privacy") { WindowManager.shared.show(.privacy) }
                }
                .controlSize(.regular)

                Spacer(minLength: 10)
            }
            .padding(24)
            .frame(maxWidth: .infinity)
        }
    }

    private func statTile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 19, weight: .semibold).monospacedDigit())
            Text(label).font(.system(size: 10.5)).foregroundStyle(.secondary)
        }
        .frame(width: 88, height: 58)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Brand.softGradient))
    }
}
