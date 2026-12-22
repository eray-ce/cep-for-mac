import AppKit
import CoreGraphics
import Foundation

/// İki modda çalışır:
/// 1) generate_icon <logo.png> <out_appicon.icns> <menubar_out.png>
///    -> Kişisel PNG logosundan AppIcon.icns + MenuBarLogo.png üretir.
/// 2) generate_icon --pocket <out_appicon.icns> <menubar_out.png> [preview_512.png]
///    -> Açık kaynak "CEp for Mac" için elma içinde açılmış cep ikonunu vektörel çizer.
guard CommandLine.arguments.count >= 4 else {
    fputs("Kullanım: generate_icon <logo.png | --pocket> <out_appicon.icns> <menubar_out.png> [preview.png]\n", stderr)
    exit(1)
}

let modeArg = CommandLine.arguments[1]
let icnsOutPath = CommandLine.arguments[2]
let menuBarOut = CommandLine.arguments[3]
let previewOutPath = CommandLine.arguments.count >= 5 ? CommandLine.arguments[4] : nil

func makeBitmapContext(size: Int) -> (NSBitmapImageRep, CGContext)? {
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: size,
        pixelsHigh: size,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    NSGraphicsContext.saveGraphicsState()
    guard let nsCtx = NSGraphicsContext(bitmapImageRep: rep) else {
        NSGraphicsContext.restoreGraphicsState()
        return nil
    }
    NSGraphicsContext.current = nsCtx
    let ctx = nsCtx.cgContext
    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)
    return (rep, ctx)
}

func writeICNS(renderSize: (Int) -> Data?, to path: String) throws {
    let icnsEntries: [(fourCC: String, size: Int)] = [
        ("icp4", 16), ("icp5", 32), ("ic11", 32),
        ("icp6", 64), ("ic12", 64), ("ic07", 128),
        ("ic13", 256), ("ic08", 256), ("ic14", 512),
        ("ic09", 512), ("ic10", 1024)
    ]

    var pngCache: [Int: Data] = [:]
    var body = Data()

    func appendBE32(_ value: UInt32, to data: inout Data) {
        var be = value.bigEndian
        withUnsafeBytes(of: &be) { data.append(contentsOf: $0) }
    }

    for entry in icnsEntries {
        let pngData: Data
        if let cached = pngCache[entry.size] {
            pngData = cached
        } else if let rendered = renderSize(entry.size) {
            pngCache[entry.size] = rendered
            pngData = rendered
        } else {
            continue
        }
        body.append(contentsOf: entry.fourCC.utf8)
        appendBE32(UInt32(8 + pngData.count), to: &body)
        body.append(pngData)
    }

    var icnsFile = Data()
    icnsFile.append(contentsOf: "icns".utf8)
    appendBE32(UInt32(8 + body.count), to: &icnsFile)
    icnsFile.append(body)
    try icnsFile.write(to: URL(fileURLWithPath: path))
}

/// SVG koordinatını (y aşağı) CoreGraphics koordinatına (y yukarı, 512 ölçekli) çevirir.
func pt(_ x: CGFloat, _ y: CGFloat, scale: CGFloat) -> CGPoint {
    CGPoint(x: x * scale, y: (512.0 - y) * scale)
}

func applePath(scale s: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: pt(256, 154, scale: s))
    p.addCurve(to: pt(156, 168, scale: s), control1: pt(233, 136, scale: s), control2: pt(186, 136, scale: s))
    p.addCurve(to: pt(146, 354, scale: s), control1: pt(116, 210, scale: s), control2: pt(114, 292, scale: s))
    p.addCurve(to: pt(224, 422, scale: s), control1: pt(166, 392, scale: s), control2: pt(194, 422, scale: s))
    p.addCurve(to: pt(256, 413, scale: s), control1: pt(241, 422, scale: s), control2: pt(248, 413, scale: s))
    p.addCurve(to: pt(288, 422, scale: s), control1: pt(264, 413, scale: s), control2: pt(271, 422, scale: s))
    p.addCurve(to: pt(366, 354, scale: s), control1: pt(318, 422, scale: s), control2: pt(346, 392, scale: s))
    p.addCurve(to: pt(356, 168, scale: s), control1: pt(398, 292, scale: s), control2: pt(396, 210, scale: s))
    p.addCurve(to: pt(256, 154, scale: s), control1: pt(326, 136, scale: s), control2: pt(279, 136, scale: s))
    p.closeSubpath()
    return p
}

func leafPath(scale s: CGFloat) -> CGPath {
    let p = CGMutablePath()
    p.move(to: pt(258, 136, scale: s))
    p.addCurve(to: pt(316, 74, scale: s), control1: pt(258, 102, scale: s), control2: pt(282, 76, scale: s))
    p.addCurve(to: pt(258, 136, scale: s), control1: pt(318, 108, scale: s), control2: pt(294, 136, scale: s))
    p.closeSubpath()
    return p
}

/// Açık kaynak CEp for Mac: Elma gövdesi içinde açılmış mavi dikişli cep + içinden uzanan pano kartı.
func renderPocketAppleIcon(size: Int) -> Data? {
    guard let (rep, ctx) = makeBitmapContext(size: size) else { return nil }
    defer { NSGraphicsContext.restoreGraphicsState() }

    let s = CGFloat(size) / 512.0
    let cardRect = CGRect(x: 32 * s, y: 32 * s, width: 448 * s, height: 448 * s)
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: 102 * s, cornerHeight: 102 * s, transform: nil)

    // Arka plan koyu mavi squircle
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    let bgColors = [
        NSColor(calibratedRed: 0.098, green: 0.173, blue: 0.306, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.055, green: 0.094, blue: 0.176, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.027, green: 0.051, blue: 0.098, alpha: 1.0).cgColor
    ] as CFArray
    if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bgColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawLinearGradient(g, start: pt(48, 36, scale: s), end: pt(464, 476, scale: s), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    let glowColors = [
        NSColor(calibratedRed: 0.369, green: 0.639, blue: 1.0, alpha: 0.34).cgColor,
        NSColor(calibratedRed: 0.369, green: 0.639, blue: 1.0, alpha: 0.0).cgColor
    ] as CFArray
    if let rg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: glowColors, locations: [0.0, 1.0]) {
        let c = pt(150, 115, scale: s)
        ctx.drawRadialGradient(rg, startCenter: c, startRadius: 0, endCenter: c, endRadius: 310 * s, options: [])
    }
    ctx.restoreGState()

    // Kenarlık
    ctx.addPath(cardPath)
    ctx.setStrokeColor(NSColor(calibratedRed: 0.494, green: 0.722, blue: 1.0, alpha: 0.32).cgColor)
    ctx.setLineWidth(max(1.0, 5.0 * s))
    ctx.strokePath()

    // Yaprak
    let leaf = leafPath(scale: s)
    ctx.saveGState()
    ctx.addPath(leaf)
    ctx.clip()
    let leafColors = [
        NSColor(calibratedRed: 0.537, green: 0.753, blue: 1.0, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.231, green: 0.510, blue: 0.965, alpha: 1.0).cgColor
    ] as CFArray
    if let lg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: leafColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(lg, start: pt(255, 74, scale: s), end: pt(318, 146, scale: s), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()

    // Elma gövdesi + içindeki açık cep
    let apple = applePath(scale: s)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10 * s), blur: 16 * s, color: NSColor.black.withAlphaComponent(0.38).cgColor)
    ctx.addPath(apple)
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(apple)
    ctx.clip()

    // Elma üst arka yüzü
    let bodyColors = [
        NSColor.white.cgColor,
        NSColor(calibratedRed: 0.851, green: 0.918, blue: 1.0, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.659, green: 0.800, blue: 0.980, alpha: 1.0).cgColor
    ] as CFArray
    if let bg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: bodyColors, locations: [0.0, 0.65, 1.0]) {
        ctx.drawLinearGradient(bg, start: pt(160, 125, scale: s), end: pt(355, 410, scale: s), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }

    // Açık cep koyu iç boşluğu
    let pocketInner = CGMutablePath()
    pocketInner.move(to: pt(120, 264, scale: s))
    pocketInner.addQuadCurve(to: pt(392, 264, scale: s), control: pt(256, 238, scale: s))
    pocketInner.addLine(to: pt(392, 342, scale: s))
    pocketInner.addLine(to: pt(120, 342, scale: s))
    pocketInner.closeSubpath()
    ctx.addPath(pocketInner)
    ctx.setFillColor(NSColor(calibratedRed: 0.045, green: 0.090, blue: 0.180, alpha: 1.0).cgColor)
    ctx.fillPath()

    // Cep içinden uzanan mavi pano kartı
    let clipRect = CGRect(x: 194 * s, y: (512 - 304) * s, width: 124 * s, height: 86 * s)
    let clipCardPath = CGPath(roundedRect: clipRect, cornerWidth: 16 * s, cornerHeight: 16 * s, transform: nil)
    ctx.saveGState()
    ctx.addPath(clipCardPath)
    ctx.clip()
    let cardColors = [
        NSColor(calibratedRed: 0.463, green: 0.714, blue: 1.0, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.231, green: 0.510, blue: 0.965, alpha: 1.0).cgColor
    ] as CFArray
    if let cg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: cardColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(cg, start: pt(205, 224, scale: s), end: pt(305, 296, scale: s), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()

    // Pano kartı üzerindeki iki mini metin çizgisi
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.92).cgColor)
    ctx.addPath(CGPath(roundedRect: CGRect(x: 214 * s, y: (512 - 246) * s, width: 60 * s, height: 8 * s), cornerWidth: 4 * s, cornerHeight: 4 * s, transform: nil))
    ctx.fillPath()
    ctx.setFillColor(NSColor.white.withAlphaComponent(0.62).cgColor)
    ctx.addPath(CGPath(roundedRect: CGRect(x: 214 * s, y: (512 - 262) * s, width: 84 * s, height: 7 * s), cornerWidth: 3.5 * s, cornerHeight: 3.5 * s, transform: nil))
    ctx.fillPath()

    // Cep ön katmanı
    let pocketFront = CGMutablePath()
    pocketFront.move(to: pt(112, 276, scale: s))
    pocketFront.addQuadCurve(to: pt(400, 276, scale: s), control: pt(256, 312, scale: s))
    pocketFront.addLine(to: pt(400, 436, scale: s))
    pocketFront.addLine(to: pt(112, 436, scale: s))
    pocketFront.closeSubpath()

    ctx.saveGState()
    ctx.addPath(pocketFront)
    ctx.clip()
    let frontColors = [
        NSColor(calibratedRed: 0.902, green: 0.945, blue: 1.0, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.710, green: 0.831, blue: 0.988, alpha: 1.0).cgColor
    ] as CFArray
    if let fg = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: frontColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(fg, start: pt(170, 274, scale: s), end: pt(340, 412, scale: s), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    }
    ctx.restoreGState()

    // Cep ağzı üst beyaz vurgu çizgisi
    let rim = CGMutablePath()
    rim.move(to: pt(126, 279, scale: s))
    rim.addQuadCurve(to: pt(386, 279, scale: s), control: pt(256, 314, scale: s))
    ctx.addPath(rim)
    ctx.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
    ctx.setLineWidth(max(1.0, 5.0 * s))
    ctx.setLineCap(.round)
    ctx.strokePath()

    // Dikiş çizgisi
    let stitch = CGMutablePath()
    stitch.move(to: pt(138, 297, scale: s))
    stitch.addQuadCurve(to: pt(374, 297, scale: s), control: pt(256, 330, scale: s))
    ctx.addPath(stitch)
    ctx.setStrokeColor(NSColor(calibratedRed: 0.231, green: 0.510, blue: 0.965, alpha: 0.62).cgColor)
    ctx.setLineWidth(max(1.0, 4.0 * s))
    ctx.setLineCap(.round)
    ctx.setLineDash(phase: 0, lengths: [9 * s, 9 * s])
    ctx.strokePath()

    ctx.restoreGState()
    return rep.representation(using: .png, properties: [:])
}

/// Açık cep elma siluetli monokrom menü bar şablon ikonu (36x36 @2x).
func renderPocketMenuBarIcon(size: Int = 36) -> Data? {
    guard let (rep, ctx) = makeBitmapContext(size: size) else { return nil }
    defer { NSGraphicsContext.restoreGraphicsState() }

    let s = CGFloat(size) / 512.0
    ctx.setFillColor(NSColor.white.cgColor)
    ctx.addPath(leafPath(scale: s))
    ctx.fillPath()

    ctx.addPath(applePath(scale: s))
    ctx.fillPath()

    // Cep ağzını şeffaf kesik olarak aç
    ctx.setBlendMode(.clear)
    let cut = CGMutablePath()
    cut.move(to: pt(145, 274, scale: s))
    cut.addQuadCurve(to: pt(367, 274, scale: s), control: pt(256, 306, scale: s))
    ctx.addPath(cut)
    ctx.setLineWidth(max(2.0, 26.0 * s))
    ctx.setLineCap(.round)
    ctx.strokePath()

    return rep.representation(using: .png, properties: [:])
}

// MARK: - Kişisel PNG Modu
func extractWhiteMonogram(from cg: CGImage) -> CGImage? {
    let w = cg.width
    let h = cg.height
    let bytesPerRow = w * 4
    var pixels = [UInt8](repeating: 0, count: h * bytesPerRow)

    guard let ctx = CGContext(
        data: &pixels, width: w, height: h, bitsPerComponent: 8,
        bytesPerRow: bytesPerRow, space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    for i in stride(from: 0, to: pixels.count, by: 4) {
        let lum = (0.299 * Double(pixels[i])) + (0.587 * Double(pixels[i + 1])) + (0.114 * Double(pixels[i + 2]))
        let alpha = UInt8(max(0.0, min(1.0, (lum - 70.0) / 145.0)) * 255.0)
        pixels[i] = alpha; pixels[i + 1] = alpha; pixels[i + 2] = alpha; pixels[i + 3] = alpha
    }
    return ctx.makeImage()
}

func renderMonogramAppIcon(monogram: CGImage, size: Int) -> Data? {
    guard let (rep, ctx) = makeBitmapContext(size: size) else { return nil }
    defer { NSGraphicsContext.restoreGraphicsState() }

    let s = CGFloat(size)
    let inset = s * 0.095
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let path = CGPath(roundedRect: cardRect, cornerWidth: cardRect.width * 0.225, cornerHeight: cardRect.width * 0.225, transform: nil)

    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let colors = [
        NSColor(calibratedRed: 0.11, green: 0.18, blue: 0.31, alpha: 1.0).cgColor,
        NSColor(calibratedRed: 0.05, green: 0.08, blue: 0.15, alpha: 1.0).cgColor
    ] as CFArray
    if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(gradient, start: CGPoint(x: cardRect.minX, y: cardRect.maxY), end: CGPoint(x: cardRect.maxX, y: cardRect.minY), options: [])
    }

    let pad = cardRect.width * 0.11
    let availW = cardRect.width - pad * 2
    let availH = cardRect.height - pad * 2
    let aspect = CGFloat(monogram.width) / CGFloat(monogram.height)
    let drawH = (availW / availH > aspect) ? availH : (availW / aspect)
    let drawW = drawH * aspect
    ctx.draw(monogram, in: CGRect(x: cardRect.midX - drawW / 2, y: cardRect.midY - drawH / 2, width: drawW, height: drawH))
    ctx.restoreGState()

    ctx.addPath(path)
    ctx.setStrokeColor(NSColor(calibratedRed: 0.55, green: 0.78, blue: 1.0, alpha: 0.34).cgColor)
    ctx.setLineWidth(max(1.0, s * 0.012))
    ctx.strokePath()

    return rep.representation(using: .png, properties: [:])
}

func renderMonogramMenuBar(monogram: CGImage, size: Int = 36) -> Data? {
    guard let (rep, ctx) = makeBitmapContext(size: size) else { return nil }
    defer { NSGraphicsContext.restoreGraphicsState() }
    let s = CGFloat(size)
    let drawH = s * 0.88
    let drawW = drawH * (CGFloat(monogram.width) / CGFloat(monogram.height))
    ctx.draw(monogram, in: CGRect(x: (s - drawW) / 2, y: (s - drawH) / 2, width: drawW, height: drawH))
    return rep.representation(using: .png, properties: [:])
}

if modeArg == "--pocket" {
    try writeICNS(renderSize: { renderPocketAppleIcon(size: $0) }, to: icnsOutPath)
    if let menuData = renderPocketMenuBarIcon(size: 36) {
        try menuData.write(to: URL(fileURLWithPath: menuBarOut))
    }
    if let previewPath = previewOutPath, let pData = renderPocketAppleIcon(size: 512) {
        try pData.write(to: URL(fileURLWithPath: previewPath))
    }
    print("✓ CEp for Mac açık cep ikonu (AppIcon.icns + MenuBarLogo.png) üretildi.")
} else {
    guard let src = NSImage(contentsOfFile: modeArg),
          let cg = src.cgImage(forProposedRect: nil, context: nil, hints: nil),
          let monogram = extractWhiteMonogram(from: cg) else {
        fputs("Logo okunamadı: \(modeArg)\n", stderr)
        exit(1)
    }
    try writeICNS(renderSize: { renderMonogramAppIcon(monogram: monogram, size: $0) }, to: icnsOutPath)
    if let menuData = renderMonogramMenuBar(monogram: monogram, size: 36) {
        try menuData.write(to: URL(fileURLWithPath: menuBarOut))
    }
    print("✓ Kişisel logo ikonu (AppIcon.icns + MenuBarLogo.png) üretildi.")
}
