import AppKit

let output = URL(fileURLWithPath: CommandLine.arguments[1])
let source = NSImage(contentsOfFile: CommandLine.arguments[2])!
let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
    bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let tile = CGRect(x: 87, y: 87, width: 850, height: 850)
NSBezierPath(roundedRect: tile, xRadius: 211, yRadius: 211).addClip()
let crop = CGRect(x: source.size.width * 40 / 1254, y: source.size.height * 45 / 1254,
                  width: source.size.width * 1169 / 1254, height: source.size.height * 1174 / 1254)
NSGraphicsContext.current?.imageInterpolation = .high
source.draw(in: tile, from: crop, operation: .sourceOver, fraction: 1)
NSGraphicsContext.restoreGraphicsState()
try bitmap.representation(using: .png, properties: [:])!.write(to: output)
