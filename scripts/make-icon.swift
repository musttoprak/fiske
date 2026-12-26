// Draws the app icon. Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

// Drawn on a 1024-point canvas with Apple's standard icon margins.
func draw() {
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: color(0xD93A25), ending: color(0xF86A4B))!.draw(in: tile, angle: 90)
    tile.addClip()

    let body = NSRect(x: 322, y: 168, width: 380, height: 668)
    let mouse = NSBezierPath(roundedRect: body, xRadius: 178, yRadius: 178)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0x5A0F05, 0.45)
    shadow.shadowBlurRadius = 60
    shadow.shadowOffset = NSSize(width: 0, height: -26)
    shadow.set()
    color(0xFFFFFF).setFill()
    mouse.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGradient(starting: color(0xE9E6E4), ending: color(0xFFFFFF))!.draw(in: mouse, angle: 90)

    // Three fingertips, arched like a hand.
    color(0xE8452F).setFill()
    for (x, y) in [(412.0, 600.0), (512, 650), (612, 600)] {
        NSBezierPath(ovalIn: NSRect(x: x - 39, y: y - 39, width: 78, height: 78)).fill()
    }
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = size * scale
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                   samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                   bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let transform = NSAffineTransform()
        transform.scale(by: CGFloat(pixels) / 1024)
        transform.concat()
        draw()
        NSGraphicsContext.restoreGraphicsState()
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
