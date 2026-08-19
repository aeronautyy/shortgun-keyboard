//
//  PrivacyView.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

/// A plain statement of what the app does and does not do with key presses.
struct PrivacyView: View {
    private let guarantees = [
        "Key presses are never saved to disk, in any form.",
        "Nothing typed is ever transmitted — the app makes no network connections at all.",
        "No history, buffer or log of keyboard activity is kept, not even in memory.",
        "Words and sentences are never reconstructed, counted or analysed.",
        "The app never reads which key was pressed — only that a key went down.",
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    GlyphBadge(symbol: "hand.raised.fill", size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("This is not a keylogger")
                            .font(.system(size: 15, weight: .semibold))
                        Text("Keyboard activity is observed only for as long as it takes to start a sound.")
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Brand.softGradient))

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        ForEach(guarantees, id: \.self) { line in
                            HStack(alignment: .top, spacing: 9) {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.system(size: 12))
                                    .foregroundStyle(.green)
                                    .padding(.top, 1)
                                Text(line)
                                    .font(.system(size: 12.5))
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }

                SectionHeader(title: "How it actually works",
                              subtitle: "For anyone who wants to check the claim.")

                Card {
                    VStack(alignment: .leading, spacing: 9) {
                        bullet("The app installs a **listen-only** event tap. macOS marks it as unable "
                               + "to modify or block events, so your typing is passed through untouched.")
                        bullet("For each event the callback reads exactly two things: the event **type** "
                               + "(key down or modifier change) and the **auto-repeat flag**. It never asks "
                               + "for the key code or the characters the event carries.")
                        bullet("The callback's only action is to hand a sound to the audio engine. "
                               + "Nothing is stored, appended to, or sent anywhere.")
                        bullet("Turning keyboard sounds off removes the event tap entirely — the app "
                               + "stops receiving anything at all.")
                        bullet("The relevant code is about eighty lines, in `KeyboardMonitor.swift`.")
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: 680, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    private func bullet(_ markdown: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle()
                .fill(Color.secondary.opacity(0.5))
                .frame(width: 4, height: 4)
                .padding(.top, 6)
            Text(.init(markdown))
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
