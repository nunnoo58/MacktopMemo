import AppKit

// 사용법: swift make_icon.swift <출력 png 경로>
let out = CommandLine.arguments[1]
let px = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let body = NSRect(x: 100, y: 100, width: 824, height: 824)
let path = NSBezierPath(roundedRect: body, xRadius: 185, yRadius: 185)

NSGraphicsContext.saveGraphicsState()
let shadow = NSShadow()
shadow.shadowColor = NSColor(white: 0, alpha: 0.3)
shadow.shadowBlurRadius = 24
shadow.shadowOffset = NSSize(width: 0, height: -10)
shadow.set()
NSColor.white.setFill()
path.fill()
NSGraphicsContext.restoreGraphicsState()

NSGradient(starting: NSColor(srgbRed: 1, green: 0.95, blue: 0.62, alpha: 1),
           ending: NSColor(srgbRed: 1, green: 0.84, blue: 0.36, alpha: 1))!
    .draw(in: path, angle: -90)

NSColor(white: 0.2, alpha: 0.5).setFill()
for i in 0..<4 {
    let y = 640.0 - Double(i) * 120
    let w = i == 3 ? 340.0 : 560.0
    NSBezierPath(roundedRect: NSRect(x: 232, y: y, width: w, height: 44), xRadius: 22, yRadius: 22).fill()
}

NSGraphicsContext.current?.flushGraphics()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
