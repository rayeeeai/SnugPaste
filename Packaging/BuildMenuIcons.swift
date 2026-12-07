import AppKit
import CoreImage

// Generates crisp macOS menu bar template icons (and warm colored in-app emblems)
// directly from Packaging/Icons/Stack.png and Classic.png so 100% of the original
// kawaii sheep proportions are preserved with zero runtime cost.

guard CommandLine.arguments.count >= 4 else {
    fputs("Usage: BuildMenuIcons.swift <outputDir> <stackPNG> <classicPNG>\n", stderr)
    exit(1)
}

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let stackPath = CommandLine.arguments[2]
let classicPath = CommandLine.arguments[3]

try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

struct ParsedLineArt {
    let width: Int
    let height: Int
    let ink: [UInt8]
    let isExterior: [Bool]
    let cropRect: CGRect
}

func parseLineArt(_ path: String) -> ParsedLineArt {
    guard let src = NSImage(contentsOfFile: path),
          let tiff = src.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff),
          let cg = rep.cgImage else {
        fputs("Failed to read source icon: \(path)\n", stderr)
        exit(1)
    }
    let w = cg.width
    let h = cg.height
    var raw = [UInt8](repeating: 0, count: w * h * 4)
    let cs = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(data: &raw, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                              space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else {
        exit(1)
    }
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))

    var ink = [UInt8](repeating: 0, count: w * h)
    var minX = w, minY = h, maxX = 0, maxY = 0
    for y in 0..<h {
        for x in 0..<w {
            let i = y * w + x
            let idx = i * 4
            let a = Int(raw[idx + 3])
            if a < 16 { continue }
            let r = min(255, Int(raw[idx]) * 255 / max(1, a))
            let g = min(255, Int(raw[idx + 1]) * 255 / max(1, a))
            let b = min(255, Int(raw[idx + 2]) * 255 / max(1, a))
            let lum = (r * 299 + g * 587 + b * 114) / 1000
            let darkness = max(0, min(255, (255 - lum) * a / 255))
            ink[i] = UInt8(darkness)
            if darkness > 40 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }

    var isExterior = [Bool](repeating: false, count: w * h)
    var queue = [Int]()
    queue.reserveCapacity(w * 4)
    func enqueue(_ x: Int, _ y: Int) {
        let p = y * w + x
        if !isExterior[p] && ink[p] < 90 {
            isExterior[p] = true
            queue.append(p)
        }
    }
    for x in 0..<w { enqueue(x, 0); enqueue(x, h - 1) }
    for y in 0..<h { enqueue(0, y); enqueue(w - 1, y) }
    var head = 0
    while head < queue.count {
        let p = queue[head]; head += 1
        let x = p % w, y = p / w
        if x > 0 { enqueue(x - 1, y) }
        if x + 1 < w { enqueue(x + 1, y) }
        if y > 0 { enqueue(x, y - 1) }
        if y + 1 < h { enqueue(x, y + 1) }
    }

    let pad = 16
    let crop = CGRect(
        x: max(0, minX - pad),
        y: max(0, minY - pad),
        width: min(w, maxX + pad) - max(0, minX - pad),
        height: min(h, maxY + pad) - max(0, minY - pad)
    )
    return ParsedLineArt(width: w, height: h, ink: ink, isExterior: isExterior, cropRect: crop)
}

func savePNG(_ cg: CGImage, targetHeightPx: Int, to url: URL) throws {
    let aspect = CGFloat(cg.width) / CGFloat(cg.height)
    let outW = max(1, Int((CGFloat(targetHeightPx) * aspect).rounded()))
    let outH = targetHeightPx
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: outW, pixelsHigh: outH,
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    NSImage(cgImage: cg, size: NSSize(width: outW, height: outH))
        .draw(in: NSRect(x: 0, y: 0, width: outW, height: outH))
    NSGraphicsContext.restoreGraphicsState()
    try rep.representation(using: .png, properties: [:])!.write(to: url)
}

func renderOutline(_ art: ParsedLineArt, thicken: CGFloat, targetHeightPx: Int, to url: URL) throws {
    let w = art.width, h = art.height
    var pixels = [UInt8](repeating: 0, count: w * h * 4)
    for i in 0..<(w * h) {
        pixels[i * 4 + 3] = art.ink[i]
    }
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    var cropped = ctx.makeImage()!.cropping(to: art.cropRect)!
    if thicken > 0 {
        let ci = CIImage(cgImage: cropped)
        if let f = CIFilter(name: "CIMorphologyMaximum") {
            f.setValue(ci, forKey: kCIInputImageKey)
            f.setValue(thicken, forKey: kCIInputRadiusKey)
            if let out = f.outputImage, let rendered = CIContext().createCGImage(out, from: ci.extent) {
                cropped = rendered
            }
        }
    }
    try savePNG(cropped, targetHeightPx: targetHeightPx, to: url)
}

func renderSolidSilhouette(_ art: ParsedLineArt, targetHeightPx: Int, to url: URL) throws {
    let w = art.width, h = art.height
    var pixels = [UInt8](repeating: 0, count: w * h * 4)
    for i in 0..<(w * h) {
        pixels[i * 4 + 3] = art.isExterior[i] ? 0 : 255
    }

    // Distance BFS from exterior so outer outline stays solid while interior eyes/mouth/forelock punch out cleanly
    var dist = [Int](repeating: -1, count: w * h)
    var q = [Int]()
    q.reserveCapacity(w * h / 4)
    for i in 0..<(w * h) where art.isExterior[i] {
        dist[i] = 0
        q.append(i)
    }
    var head = 0
    let borderThickness = 68
    while head < q.count {
        let p = q[head]; head += 1
        let d = dist[p]
        if d >= borderThickness { continue }
        let x = p % w, y = p / w
        let nbs = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
        for (nx, ny) in nbs where nx >= 0 && nx < w && ny >= 0 && ny < h {
            let np = ny * w + nx
            if dist[np] == -1 {
                dist[np] = d + 1
                q.append(np)
            }
        }
    }
    for i in 0..<(w * h) {
        if !art.isExterior[i] && dist[i] == -1 && art.ink[i] > 30 {
            let punch = min(255, Int(art.ink[i]) * 255 / 220)
            pixels[i * 4 + 3] = UInt8(max(0, 255 - punch))
        }
    }

    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let cropped = ctx.makeImage()!.cropping(to: art.cropRect)!
    try savePNG(cropped, targetHeightPx: targetHeightPx, to: url)
}

func renderWarmEmblem(_ art: ParsedLineArt, targetHeightPx: Int, to url: URL) throws {
    let w = art.width, h = art.height
    var pixels = [UInt8](repeating: 0, count: w * h * 4)
    // Warm cocoa ink (#5E3D2E) blended over creamy wool white (#FFF9F1)
    let fillR = 255.0, fillG = 249.0, fillB = 241.0
    let inkR = 94.0, inkG = 61.0, inkB = 46.0
    for i in 0..<(w * h) {
        if art.isExterior[i] && art.ink[i] == 0 { continue }
        let t = Double(art.ink[i]) / 255.0
        if art.isExterior[i] {
            // Antialiased outer edge of stroke
            let r = UInt8((inkR * t).rounded())
            let g = UInt8((inkG * t).rounded())
            let b = UInt8((inkB * t).rounded())
            pixels[i * 4] = r
            pixels[i * 4 + 1] = g
            pixels[i * 4 + 2] = b
            pixels[i * 4 + 3] = art.ink[i]
        } else {
            let r = UInt8((fillR * (1 - t) + inkR * t).rounded())
            let g = UInt8((fillG * (1 - t) + inkG * t).rounded())
            let b = UInt8((fillB * (1 - t) + inkB * t).rounded())
            pixels[i * 4] = r
            pixels[i * 4 + 1] = g
            pixels[i * 4 + 2] = b
            pixels[i * 4 + 3] = 255
        }
    }
    let cs = CGColorSpaceCreateDeviceRGB()
    let ctx = CGContext(data: &pixels, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let cropped = ctx.makeImage()!.cropping(to: art.cropRect)!
    try savePNG(cropped, targetHeightPx: targetHeightPx, to: url)
}

let stackArt = parseLineArt(stackPath)
let classicArt = parseLineArt(classicPath)

// 108px height gives crisp 3x Retina detail (for 18pt–36pt rendering) while keeping bundle tiny (~12KB total)
try renderOutline(stackArt, thicken: 5, targetHeightPx: 108, to: outputDir.appendingPathComponent("SheepStackOutline.png"))
try renderOutline(classicArt, thicken: 5, targetHeightPx: 108, to: outputDir.appendingPathComponent("SheepClassicOutline.png"))
try renderSolidSilhouette(stackArt, targetHeightPx: 108, to: outputDir.appendingPathComponent("SheepStackSolid.png"))
try renderWarmEmblem(stackArt, targetHeightPx: 128, to: outputDir.appendingPathComponent("SheepStackEmblem.png"))
try renderWarmEmblem(classicArt, targetHeightPx: 128, to: outputDir.appendingPathComponent("SheepClassicEmblem.png"))
