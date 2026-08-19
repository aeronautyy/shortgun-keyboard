#!/usr/bin/env swift
//
// Draws the ShotGun Keyboard app icon and writes a full .appiconset.
//
// Author: Adeel Ahsan — https://aeronautyy.com
//
//     swift Tools/make_icon.swift
//
// Keeping the icon as code means it can be tweaked without a design tool and
// re-rendered at every size from one source of truth.

import AppKit
import Foundation

let root = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
let iconset = root
    .appendingPathComponent("ShotGunKeyboard/Resources/Assets.xcassets/AppIcon.appiconset")
try? FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

// MARK: - Drawing

func squircle(in rect: NSRect) -> NSBezierPath {
    // Approximates the macOS icon shape closely enough at every size we render.
    NSBezierPath(roundedRect: rect,
                 xRadius: rect.width * 0.2237,
                 yRadius: rect.width * 0.2237)
}

func drawIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    guard let ctx = NSGraphicsContext.current?.cgContext else { image.unlockFocus(); return image }
    ctx.setShouldAntialias(true)
    ctx.interpolationQuality = .high

    // Big Sur icons sit inside the canvas with room for their shadow.
    let inset = size * 0.098
    let plate = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let shape = squircle(in: plate)

    // Drop shadow
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.012),
                  blur: size * 0.035,
                  color: NSColor.black.withAlphaComponent(0.28).cgColor)
    NSColor.black.setFill()
    shape.fill()
    ctx.restoreGState()

    // Gradient body
    ctx.saveGState()
    shape.addClip()
    NSGradient(colors: [
        NSColor(srgbRed: 0.42, green: 0.34, blue: 0.99, alpha: 1),
        NSColor(srgbRed: 0.62, green: 0.31, blue: 0.93, alpha: 1),
        NSColor(srgbRed: 0.90, green: 0.31, blue: 0.66, alpha: 1),
    ])?.draw(in: plate, angle: -68)

    // Top sheen
    NSGradient(starting: NSColor.white.withAlphaComponent(0.26),
               ending: NSColor.white.withAlphaComponent(0.0))?
        .draw(in: NSRect(x: plate.minX, y: plate.midY, width: plate.width, height: plate.height / 2),
              angle: -90)
    ctx.restoreGState()

    // Inner hairline
    ctx.saveGState()
    NSColor.white.withAlphaComponent(0.22).setStroke()
    let hairline = squircle(in: plate.insetBy(dx: size * 0.006, dy: size * 0.006))
    hairline.lineWidth = max(1, size * 0.004)
    hairline.stroke()
    ctx.restoreGState()

    // MARK: Keycap

    let capSide = plate.width * 0.42
    let cap = NSRect(x: plate.minX + plate.width * 0.125,
                     y: plate.minY + plate.height * 0.29,
                     width: capSide,
                     height: capSide)

    // Skirt: a slightly larger, darker plate behind the cap reads as the
    // moulded side of a keycap rather than a flat square.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.010),
                  blur: size * 0.026,
                  color: NSColor.black.withAlphaComponent(0.32).cgColor)
    let skirt = NSBezierPath(roundedRect: cap.insetBy(dx: -capSide * 0.035, dy: -capSide * 0.035)
                                            .offsetBy(dx: 0, dy: -capSide * 0.035),
                             xRadius: capSide * 0.26, yRadius: capSide * 0.26)
    NSColor(srgbRed: 0.80, green: 0.80, blue: 0.87, alpha: 1).setFill()
    skirt.fill()
    ctx.restoreGState()

    let capPath = NSBezierPath(roundedRect: cap,
                               xRadius: capSide * 0.24, yRadius: capSide * 0.24)
    NSColor.white.setFill()
    capPath.fill()

    // Recessed top face
    let face = cap.insetBy(dx: capSide * 0.11, dy: capSide * 0.11)
        .offsetBy(dx: 0, dy: capSide * 0.03)
    let facePath = NSBezierPath(roundedRect: face,
                                xRadius: capSide * 0.16, yRadius: capSide * 0.16)
    NSGradient(starting: NSColor(srgbRed: 0.88, green: 0.88, blue: 0.94, alpha: 1),
               ending: NSColor(srgbRed: 0.99, green: 0.99, blue: 1.00, alpha: 1))?
        .draw(in: face, angle: -90)
    facePath.setClip()
    facePath.stroke()
    ctx.resetClip()

    // Legend. Below ~32px it turns to mush, so the cap is left blank there.
    if size >= 32 {
        let glyph = "K" as NSString
        let fontSize = face.height * 0.66
        let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor(srgbRed: 0.45, green: 0.33, blue: 0.86, alpha: 1),
        ]
        let bounds = glyph.size(withAttributes: attributes)
        glyph.draw(at: NSPoint(x: face.midX - bounds.width / 2,
                               y: face.midY - bounds.height / 2),
                   withAttributes: attributes)
    }

    // MARK: Sound waves

    let originX = cap.maxX + plate.width * 0.035
    let originY = cap.midY
    let lineWidth = plate.width * 0.052

    for (index, radiusFactor) in [0.13, 0.225, 0.32].enumerated() {
        let radius = plate.width * radiusFactor
        let arc = NSBezierPath()
        arc.appendArc(withCenter: NSPoint(x: originX, y: originY),
                      radius: radius,
                      startAngle: -46,
                      endAngle: 46)
        arc.lineWidth = lineWidth
        arc.lineCapStyle = .round
        NSColor.white.withAlphaComponent(1.0 - Double(index) * 0.26).setStroke()
        arc.stroke()
    }

    image.unlockFocus()
    return image
}

// MARK: - Export

func writePNG(_ image: NSImage, pixels: Int, to url: URL) throws {
    guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil,
                                     pixelsWide: pixels, pixelsHigh: pixels,
                                     bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0) else { return }
    rep.size = NSSize(width: pixels, height: pixels)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    image.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
    NSGraphicsContext.restoreGraphicsState()
    guard let data = rep.representation(using: .png, properties: [:]) else { return }
    try data.write(to: url)
}

struct Entry {
    let size: Int
    let scale: Int
    var pixels: Int { size * scale }
    var filename: String { "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png" }
    var json: String {
        """
            {
              "filename" : "\(filename)",
              "idiom" : "mac",
              "scale" : "\(scale)x",
              "size" : "\(size)x\(size)"
            }
        """
    }
}

let entries: [Entry] = [16, 32, 128, 256, 512].flatMap { [Entry(size: $0, scale: 1), Entry(size: $0, scale: 2)] }

var rendered: [Int: NSImage] = [:]
for entry in entries {
    let image = rendered[entry.pixels] ?? drawIcon(size: CGFloat(entry.pixels))
    rendered[entry.pixels] = image
    try writePNG(image, pixels: entry.pixels, to: iconset.appendingPathComponent(entry.filename))
    print("  \(entry.filename)  \(entry.pixels)px")
}

let contents = """
{
  "images" : [
\(entries.map(\.json).joined(separator: ",\n"))
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""
try contents.write(to: iconset.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
print("\nWrote \(entries.count) images to \(iconset.path)")
