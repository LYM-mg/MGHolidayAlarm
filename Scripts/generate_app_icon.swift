import AppKit
import CoreGraphics

// Run from the repository root: swift Scripts/generate_app_icon.swift
// Full-bleed square artwork: iOS applies its own icon mask.
let size = 1024
let destination = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
    .appendingPathComponent("MGHolidayAlarm/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 255) / 255,
            green: CGFloat((hex >> 8) & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: 1)
}

func gradient(_ path: NSBezierPath, _ top: NSColor, _ bottom: NSColor) {
    NSGradient(starting: bottom, ending: top)!.draw(in: path, angle: 90)
}

func stroke(_ points: [NSPoint], color: NSColor, width: CGFloat) {
    let path = NSBezierPath()
    path.move(to: points[0])
    for point in points.dropFirst() { path.line(to: point) }
    path.lineWidth = width
    path.lineCapStyle = .round
    path.lineJoinStyle = .round
    color.setStroke()
    path.stroke()
}

func withShadow(blur: CGFloat, offset: NSSize, opacity: CGFloat, draw: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.black.withAlphaComponent(opacity)
    shadow.shadowBlurRadius = blur
    shadow.shadowOffset = offset
    shadow.set()
    draw()
    NSGraphicsContext.restoreGraphicsState()
}

func transformed(_ path: NSBezierPath, x: CGFloat, y: CGFloat, angle: CGFloat) -> NSBezierPath {
    let copy = path.copy() as! NSBezierPath
    let transform = AffineTransform(translationByX: x, byY: y)
    var rotation = AffineTransform()
    rotation.rotate(byDegrees: angle)
    copy.transform(using: rotation)
    copy.transform(using: transform)
    return copy
}

enum Appearance: String, CaseIterable {
    case light, dark, tinted
    var gray: Bool { self == .tinted }
}

func render(_ appearance: Appearance) throws {
    let dark = appearance == .dark
    let gray = appearance.gray
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                            bytesPerRow: size * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    context.setAllowsAntialiasing(true)
    context.setShouldAntialias(true)

    let background = NSBezierPath(rect: NSRect(x: 0, y: 0, width: size, height: size))
    gradient(background, color(gray ? 0x343434 : dark ? 0x263F39 : 0x83A99A),
             color(gray ? 0x141414 : dark ? 0x122722 : 0x416D5F))

    // Soft daylight, kept broad enough to remain quiet at home-screen scale.
    let glow = NSBezierPath(ovalIn: NSRect(x: 75, y: 130, width: 874, height: 874))
    NSGradient(starting: NSColor.white.withAlphaComponent(dark ? 0.045 : 0.10),
               ending: NSColor.white.withAlphaComponent(0))!
        .draw(in: glow, relativeCenterPosition: NSPoint(x: -0.22, y: 0.48))

    let ivory = color(gray ? 0xE9E9E9 : dark ? 0xDEDCCD : 0xFAF5E7)
    let ivoryShade = color(gray ? 0xB8B8B8 : dark ? 0xADBAAA : 0xDCE4D5)
    let ink = color(gray ? 0x414141 : 0x365D50)
    let accent = color(gray ? 0xBDBDBD : 0xDAA566)

    // Slightly splayed feet and a short crown give the silhouette its alarm identity.
    stroke([NSPoint(x: 351, y: 257), NSPoint(x: 314, y: 194)], color: ivoryShade, width: 43)
    stroke([NSPoint(x: 673, y: 257), NSPoint(x: 710, y: 194)], color: ivoryShade, width: 43)
    stroke([NSPoint(x: 512, y: 750), NSPoint(x: 512, y: 795)], color: ivoryShade, width: 28)
    let crown = NSBezierPath(roundedRect: NSRect(x: 474, y: 788, width: 76, height: 25), xRadius: 12, yRadius: 12)
    ivory.setFill()
    crown.fill()

    // Classic left bell, a botanical right bell: workday precision meets a day off.
    let bell = NSBezierPath()
    bell.move(to: NSPoint(x: -99, y: -25))
    bell.curve(to: NSPoint(x: 99, y: -25), controlPoint1: NSPoint(x: -100, y: 99), controlPoint2: NSPoint(x: 100, y: 99))
    bell.close()
    withShadow(blur: 16, offset: NSSize(width: 0, height: -8), opacity: 0.12) {
        gradient(transformed(bell, x: 311, y: 731, angle: 36), ivory, ivoryShade)
    }

    let leaf = NSBezierPath()
    leaf.move(to: NSPoint(x: 638, y: 711))
    leaf.curve(to: NSPoint(x: 808, y: 818), controlPoint1: NSPoint(x: 629, y: 805), controlPoint2: NSPoint(x: 715, y: 838))
    leaf.curve(to: NSPoint(x: 638, y: 711), controlPoint1: NSPoint(x: 811, y: 724), controlPoint2: NSPoint(x: 730, y: 685))
    leaf.close()
    withShadow(blur: 16, offset: NSSize(width: 0, height: -8), opacity: 0.12) {
        gradient(leaf, color(gray ? 0xFFFFFF : 0xE2EACE), color(gray ? 0xBEBEBE : dark ? 0x90AF93 : 0xBFCEA9))
    }
    let vein = NSBezierPath()
    vein.move(to: NSPoint(x: 662, y: 730))
    vein.curve(to: NSPoint(x: 778, y: 798), controlPoint1: NSPoint(x: 696, y: 758), controlPoint2: NSPoint(x: 741, y: 782))
    vein.lineWidth = 9
    vein.lineCapStyle = .round
    color(gray ? 0x757575 : 0x6E9478).withAlphaComponent(0.65).setStroke()
    vein.stroke()

    let body = NSBezierPath(ovalIn: NSRect(x: 237, y: 207, width: 550, height: 550))
    withShadow(blur: 40, offset: NSSize(width: 0, height: -23), opacity: dark ? 0.32 : 0.20) {
        gradient(body, ivory, ivoryShade)
    }
    let face = NSBezierPath(ovalIn: NSRect(x: 259, y: 229, width: 506, height: 506))
    gradient(face, color(gray ? 0xFBFBFB : dark ? 0xF0EDDF : 0xFFFCF3), ivory)
    let rim = NSBezierPath(ovalIn: NSRect(x: 261, y: 231, width: 502, height: 502))
    rim.lineWidth = 2
    NSColor.white.withAlphaComponent(0.5).setStroke()
    rim.stroke()

    let center = NSPoint(x: 512, y: 482)
    // Only four hour markers: intentionally legible at 40–60 pt.
    for index in 0..<4 {
        let angle = CGFloat(index) * .pi / 2
        let inner = NSPoint(x: center.x + cos(angle) * 207, y: center.y + sin(angle) * 207)
        let outer = NSPoint(x: center.x + cos(angle) * 221, y: center.y + sin(angle) * 221)
        stroke([inner, outer], color: ink.withAlphaComponent(0.32), width: 10)
    }

    // 10:10 — open, balanced hands rather than a dense miniature clock face.
    withShadow(blur: 5, offset: NSSize(width: 0, height: -3), opacity: 0.09) {
        stroke([NSPoint(x: 411, y: 556), center], color: ink, width: 29)
        stroke([center, NSPoint(x: 635, y: 585)], color: ink, width: 24)
    }
    let hub = NSBezierPath(ovalIn: NSRect(x: 494, y: 464, width: 36, height: 36))
    accent.setFill()
    hub.fill()

    NSGraphicsContext.restoreGraphicsState()
    let bitmap = NSBitmapImageRep(cgImage: context.makeImage()!)
    let data = bitmap.representation(using: .png, properties: [:])!
    let filename = "AppIcon-\(appearance.rawValue).png"
    try data.write(to: destination.appendingPathComponent(filename), options: .atomic)
    print("Created \(filename) · \(size) × \(size) · opaque sRGB")
}

try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
for appearance in Appearance.allCases { try render(appearance) }