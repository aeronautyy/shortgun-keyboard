//
//  LibraryView.swift
//  ShotGun Keyboard
//
//  Created by Adeel Ahsan
//  https://aeronautyy.com
//

import SwiftUI

/// Browse packs, preview every sound, pick the one keystrokes should make.
struct LibraryView: View {
    @EnvironmentObject private var controller: AppController
    @EnvironmentObject private var prefs: Preferences
    @EnvironmentObject private var catalog: SoundCatalog

    @State private var browsingPackID: String?
    @State private var renaming: CustomSoundRecord?
    @State private var renameText = ""

    private var browsingPack: SoundPack? {
        catalog.pack(id: browsingPackID ?? prefs.selectedPackID) ?? catalog.packs.first
    }

    var body: some View {
        HStack(spacing: 0) {
            packList
            Divider()
            soundList
        }
        .onAppear { browsingPackID = prefs.selectedPackID }
        .alert("Rename Sound", isPresented: Binding(get: { renaming != nil },
                                                    set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $renameText)
            Button("Cancel", role: .cancel) { renaming = nil }
            Button("Save") {
                if let record = renaming { controller.renameCustomSound(record, to: renameText) }
                renaming = nil
            }
        }
    }

    // MARK: - Packs

    private var packList: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(catalog.packs) { pack in
                        packRow(pack)
                    }
                }
                .padding(8)
            }

            Divider()

            Button {
                controller.presentImportPanel()
            } label: {
                Label("Import Sound…", systemImage: "plus")
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .center)
            }
            .buttonStyle(.borderless)
            .padding(.vertical, 8)
        }
        .frame(width: 232)
        .background(Color(nsColor: .underPageBackgroundColor).opacity(0.5))
    }

    private func packRow(_ pack: SoundPack) -> some View {
        let isBrowsing = pack.id == (browsingPackID ?? prefs.selectedPackID)
        let isActive = pack.id == prefs.selectedPackID

        return Button {
            browsingPackID = pack.id
        } label: {
            HStack(spacing: 9) {
                GlyphBadge(symbol: pack.symbol, size: 26, active: isActive)
                VStack(alignment: .leading, spacing: 1) {
                    Text(pack.name)
                        .font(.system(size: 12.5, weight: isActive ? .semibold : .regular))
                        .lineLimit(1)
                    Text("\(pack.sounds.count) sound\(pack.sounds.count == 1 ? "" : "s")")
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 4)
                if isActive {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(Brand.start)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isBrowsing ? Color.primary.opacity(0.08) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sounds

    @ViewBuilder
    private var soundList: some View {
        if let pack = browsingPack {
            VStack(spacing: 0) {
                packHeader(pack)
                Divider()
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(pack.sounds) { sound in
                            SoundRow(sound: sound,
                                     isSelected: sound.id == prefs.selectedSoundID
                                                 && pack.id == prefs.selectedPackID,
                                     onPlay: { controller.preview(sound) },
                                     onUse: { controller.selectAndPreview(sound) },
                                     onRename: sound.isCustom ? { beginRename(sound) } : nil,
                                     onDelete: sound.isCustom ? { deleteCustom(sound) } : nil)
                        }
                    }
                    .padding(12)
                }
            }
        } else {
            ContentUnavailableFallback(
                symbol: "waveform.slash",
                title: "No sounds available",
                message: "The bundled sound library could not be loaded.")
        }
    }

    private func packHeader(_ pack: SoundPack) -> some View {
        HStack(alignment: .center, spacing: 12) {
            GlyphBadge(symbol: pack.symbol, size: 38, active: true)

            VStack(alignment: .leading, spacing: 2) {
                Text(pack.name).font(.system(size: 16, weight: .semibold))
                Text(pack.blurb).font(.system(size: 12)).foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            VStack(alignment: .trailing, spacing: 6) {
                // Label and switch are laid out by hand so the caption never
                // wraps when the window is narrow.
                HStack(spacing: 8) {
                    Text("Random from pack")
                        .font(.system(size: 12))
                        .fixedSize()
                    Toggle("", isOn: Binding(
                        get: { prefs.randomMode && prefs.selectedPackID == pack.id },
                        set: { on in
                            if on {
                                controller.selectPack(pack.id)
                                prefs.randomMode = true
                            } else {
                                prefs.randomMode = false
                            }
                        }))
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }

                if pack.isCustom {
                    Button("Show in Finder") { controller.revealCustomSoundsFolder() }
                        .buttonStyle(.link)
                        .font(.system(size: 11))
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    // MARK: - Custom sound actions

    private func beginRename(_ sound: SoundDescriptor) {
        guard let record = prefs.customSounds.first(where: { $0.id == sound.id }) else { return }
        renameText = record.name
        renaming = record
    }

    private func deleteCustom(_ sound: SoundDescriptor) {
        guard let record = prefs.customSounds.first(where: { $0.id == sound.id }) else { return }
        controller.deleteCustomSound(record)
        if catalog.pack(id: SoundCatalog.customPackID) == nil {
            browsingPackID = prefs.selectedPackID
        }
    }
}

// MARK: - Row

private struct SoundRow: View {
    let sound: SoundDescriptor
    let isSelected: Bool
    let onPlay: () -> Void
    let onUse: () -> Void
    var onRename: (() -> Void)?
    var onDelete: (() -> Void)?

    @State private var hovering = false

    var body: some View {
        HStack(spacing: 11) {
            Button(action: onPlay) {
                Image(systemName: "play.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(isSelected ? Color.white : Color.primary.opacity(0.75))
                    .frame(width: 26, height: 26)
                    .background(
                        Circle().fill(isSelected
                                      ? AnyShapeStyle(Brand.gradient)
                                      : AnyShapeStyle(Color.primary.opacity(0.08))))
            }
            .buttonStyle(.plain)
            .help("Preview")

            VStack(alignment: .leading, spacing: 1) {
                Text(sound.name)
                    .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                    .lineLimit(1)
                Text(String(format: "%.0f ms", sound.duration * 1000))
                    .font(.system(size: 10.5).monospacedDigit())
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            if isSelected {
                Label("In use", systemImage: "checkmark.circle.fill")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Brand.start)
            } else if hovering {
                Button("Use", action: onUse)
                    .controlSize(.small)
            }

            if onRename != nil || onDelete != nil {
                Menu {
                    if let onRename { Button("Rename…", action: onRename) }
                    if let onDelete { Button("Delete", role: .destructive, action: onDelete) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 12))
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .frame(width: 22)
                .opacity(hovering ? 1 : 0.35)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isSelected ? AnyShapeStyle(Brand.softGradient)
                                 : AnyShapeStyle(hovering ? Color.primary.opacity(0.05) : Color.clear))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isSelected ? Brand.start.opacity(0.35) : Color.clear)
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture { onUse() }
        .animation(.easeOut(duration: 0.12), value: hovering)
        .animation(.easeOut(duration: 0.15), value: isSelected)
    }
}

/// Tiny stand-in so the app keeps a macOS 13 deployment target
/// (`ContentUnavailableView` is macOS 14+).
struct ContentUnavailableFallback: View {
    let symbol: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: symbol)
                .font(.system(size: 34))
                .foregroundStyle(.tertiary)
            Text(title).font(.system(size: 14, weight: .semibold))
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(40)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
