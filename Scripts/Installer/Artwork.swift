import AppKit

// Finder draws the icons and filenames. The drawing reserves space for
// the title, path and status bars, which can reduce the visible height.
let width = 660, height = 462
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let app = CommandLine.arguments[2]
let size = NSSize(width: width, height: height)
let white = NSColor(srgbRed: 1, green: 0.975, blue: 0.94, alpha: 1)
let gold = NSColor(srgbRed: 1, green: 0.77, blue: 0.46, alpha: 1)

func field(_ bitmap: NSBitmapImageRep, scale: Int) {
    // Two narrow folds of light meet at the gesture, falling away into charcoal.
    var seed: UInt32 = 1979
    func channel(_ value: Double) -> UInt8 { UInt8(max(0, min(255, value))) }
    for column in 0..<bitmap.pixelsWide {
        let x = (Double(column) + 0.5) / Double(scale)
        let u = (x - 330) / 330
        let side = abs(u)
        let lobe = sin(u * .pi * 1.44)
        let strength = 0.25 + 0.64 * pow(side, 1.8)
        let first = 176 + 67 * lobe + 26 * u
        let second = 176 - 55 * lobe - 8 * u
        for row in 0..<bitmap.pixelsHigh {
            let y = (Double(row) + 0.5) / Double(scale)
            let d = y - first
            let e = y - second
            let s = side + 0.12
            let flare = exp(-pow((y - 176) / 19, 2) - pow(u * 5, 2))
            let broad = exp(-pow((y - 176) / 104, 2))
            let a = exp(-abs(d) / ((d > 0 ? 39 : 8) * s))
            let b = exp(-abs(e) / ((e < 0 ? 34 : 6) * s))
            let shine = strength * (0.68 * a + 0.48 * b + 0.20 * exp(-abs(d) / 1.2)) + 0.14 * flare
            let haze = broad * (0.07 + side * 0.08) + 0.18 * exp(-pow((y - 176) / 93, 2) - pow(u * 4, 2))
            seed = 1664525 &* seed &+ 1013904223
            let grain = (Double(seed >> 24) / 255 - 0.5) * (4 + 8 * haze + 6 * shine)
            let base = 10 + 5 * (1 - y / Double(height)) + grain
            let p = bitmap.bitmapData! + row * bitmap.bytesPerRow + column * 4
            p[0] = channel(base + 201 * shine + 132 * haze)
            p[1] = channel(base + 109 * shine + 66 * haze)
            p[2] = channel(base + 2 + 47 * shine + 23 * haze)
            p[3] = 255
        }
    }
}

func label(_ value: String, x: CGFloat = 330, y: CGFloat, font: NSFont,
           color: NSColor = white, kern: CGFloat = 0) {
    let text = NSAttributedString(string: value, attributes: [
        .font: font, .foregroundColor: color, .kern: kern
    ])
    let sz = text.size()
    text.draw(at: NSPoint(x: x - sz.width / 2, y: CGFloat(height) - y - sz.height / 2))
}

func arrow() {
    NSGraphicsContext.saveGraphicsState()
    let glow = NSShadow()
    glow.shadowColor = gold.withAlphaComponent(0.8)
    glow.shadowBlurRadius = 12
    glow.set()
    let line = NSBezierPath()
    line.lineWidth = 2.6
    line.lineCapStyle = .round
    line.lineJoinStyle = .round
    line.move(to: NSPoint(x: 309, y: height - 176))
    line.line(to: NSPoint(x: 366, y: height - 176))
    line.move(to: NSPoint(x: 354, y: height - 164))
    line.line(to: NSPoint(x: 366, y: height - 176))
    line.line(to: NSPoint(x: 354, y: height - 188))
    gold.setStroke()
    line.stroke()
    for i in 0...2 {
        gold.withAlphaComponent(0.2 + CGFloat(i) * 0.25).setFill()
        NSBezierPath(ovalIn: NSRect(x: 289 + i * 6, y: height - 178, width: 4, height: 4)).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
}

func artwork(scale: Int, proof: Bool) throws {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: scale * width,
        pixelsHigh: scale * height, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 32)!
    bitmap.size = size
    field(bitmap, scale: scale)
    let context = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = context
    context.imageInterpolation = .high
    label("Afterglow", y: 56, font: .systemFont(ofSize: 34, weight: .semibold), kern: -1.35)
    arrow()
    // Finder can use black filenames even with macOS in dark mode.
    for x in [166, 494] {
        let pad = NSRect(x: x - 69, y: height - 266, width: 138, height: 28)
        let fill = NSGradient(starting: NSColor(srgbRed: 0.88, green: 0.80, blue: 0.72, alpha: 0.94),
                              ending: white.withAlphaComponent(0.94))!
        fill.draw(in: NSBezierPath(roundedRect: pad, xRadius: 14, yRadius: 14), angle: 90)
    }
    label("将余晖拖入「应用程序」", y: 312, font: .systemFont(ofSize: 17, weight: .medium))
    label("Drag Afterglow to Applications", y: 338, font: .systemFont(ofSize: 14),
          color: white.withAlphaComponent(0.72))
    if proof {
        let folder = "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/ApplicationsFolderIcon.icns"
        for (x, path, caption) in [(166, app + "/Contents/Resources/AppIcon.icns", "Afterglow.app"),
                                   (494, folder, "Applications")] {
            let icon = NSImage(contentsOfFile: path) ?? NSWorkspace.shared.icon(forFile: "/Applications")
            icon.size = NSSize(width: 116, height: 116)
            icon.draw(in: NSRect(x: x - 58, y: height - 234, width: 116, height: 116))
            label(caption, x: CGFloat(x), y: 252, font: .systemFont(ofSize: 13), color: .black)
        }
    }
    NSGraphicsContext.restoreGraphicsState()
    let name = proof ? "Layout.png" : "Background-\(scale).tiff"
    let bytes = bitmap.representation(using: proof ? .png : .tiff, properties: [:])!
    try bytes.write(to: output.appendingPathComponent(name))
}

try artwork(scale: 1, proof: false)
try artwork(scale: 2, proof: false)
try artwork(scale: 2, proof: true)
