import AppKit

func render(pixels: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    let graphics = NSGraphicsContext(bitmapImageRep: bitmap)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = graphics
    let context = graphics.cgContext
    let scale = CGFloat(pixels) / 1024
    context.scaleBy(x: scale, y: scale)
    context.clear(CGRect(x: 0, y: 0, width: 1024, height: 1024))

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824),
                            xRadius: 188, yRadius: 188)
    context.saveGState()
    context.setShadow(offset: CGSize(width: 0, height: -15), blur: 28,
                      color: NSColor.black.withAlphaComponent(0.32).cgColor)
    NSColor.black.setFill()
    tile.fill()
    context.restoreGState()
    NSGradient(colors: [
        NSColor(srgbRed: 0.50, green: 0.44, blue: 1, alpha: 1),
        NSColor(srgbRed: 0.28, green: 0.22, blue: 0.83, alpha: 1),
        NSColor(srgbRed: 0.10, green: 0.08, blue: 0.42, alpha: 1)
    ])!.draw(in: tile, angle: -60)
    tile.addClip()
    NSColor.white.withAlphaComponent(0.22).setStroke()
    tile.lineWidth = 10
    tile.stroke()

    // Keep the gaps legible at menu-bar scale.
    let small = pixels <= 32
    let heights: [CGFloat] = small ? [160, 448, 288, 544, 160] : [132, 314, 528, 272, 438, 238, 108]
    let stride: CGFloat = small ? 128 : 94
    let width: CGFloat = small ? 76 : 62
    let mint = NSColor(srgbRed: 0.32, green: 1, blue: 0.81, alpha: 1)
    for (index, height) in heights.enumerated() {
        let x = 512 + CGFloat(index - heights.count / 2) * stride
        let bar = NSRect(x: x - width / 2, y: 512 - height / 2, width: width, height: height)
        (index < heights.count / 2 ? NSColor.white : mint).setFill()
        NSBezierPath(roundedRect: bar, xRadius: width / 2, yRadius: width / 2).fill()
    }
    return bitmap.representation(using: .png, properties: [:])!
}

guard CommandLine.arguments.count == 2 else {
    fatalError("Usage: swift make-icon.swift output.iconset")
}
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 2 ? "@2x" : ""
        let name = "icon_\(points)x\(points)\(suffix).png"
        try render(pixels: points * scale).write(to: output.appendingPathComponent(name))
    }
}
