import AppKit
import CoreGraphics
import Foundation

func superellipsePath(in rect: CGRect, radius: CGFloat) -> CGPath {
    // Continuous-curvature macOS-style squircle approximation
    return CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
}

func renderLoomBxIcon(size: Int) -> CGImage? {
    let scale: CGFloat = CGFloat(size) / 1024.0
    let colorSpace = CGColorSpaceCreateDeviceRGB()
    guard let ctx = CGContext(
        data: nil,
        width: size,
        height: size,
        bitsPerComponent: 8,
        bytesPerRow: 0,
        space: colorSpace,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }

    ctx.interpolationQuality = .high
    ctx.setAllowsAntialiasing(true)
    ctx.setShouldAntialias(true)
    ctx.scaleBy(x: scale, y: scale)

    let center = CGPoint(x: 512, y: 512)
    let tileRect = CGRect(x: 96, y: 96, width: 832, height: 832)
    let tilePath = superellipsePath(in: tileRect, radius: 186)

    // 1. Soft macOS drop shadow underneath squircle
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -24), blur: 42, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.45))
    ctx.addPath(tilePath)
    ctx.setFillColor(CGColor(red: 0.04, green: 0.06, blue: 0.12, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // Clip everything inside the squircle
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.clip()

    // 2. Deep Obsidian-Sapphire base gradient
    let baseColors = [
        CGColor(red: 0.10, green: 0.13, blue: 0.25, alpha: 1.0),
        CGColor(red: 0.05, green: 0.07, blue: 0.14, alpha: 1.0),
        CGColor(red: 0.025, green: 0.032, blue: 0.07, alpha: 1.0)
    ] as CFArray
    if let baseGrad = CGGradient(colorsSpace: colorSpace, colors: baseColors, locations: [0.0, 0.55, 1.0]) {
        ctx.drawRadialGradient(
            baseGrad,
            startCenter: CGPoint(x: 512, y: 660),
            startRadius: 20,
            endCenter: CGPoint(x: 512, y: 480),
            endRadius: 620,
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    // 3. Ambient Aurora Light Blooms (Liquid Glass atmospheric depth)
    let cyanGlow = [
        CGColor(red: 0.10, green: 0.85, blue: 0.96, alpha: 0.28),
        CGColor(red: 0.10, green: 0.85, blue: 0.96, alpha: 0.0)
    ] as CFArray
    if let g = CGGradient(colorsSpace: colorSpace, colors: cyanGlow, locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: 260, y: 760), startRadius: 0, endCenter: CGPoint(x: 260, y: 760), endRadius: 420, options: [.drawsBeforeStartLocation])
    }

    let violetGlow = [
        CGColor(red: 0.68, green: 0.25, blue: 0.96, alpha: 0.28),
        CGColor(red: 0.68, green: 0.25, blue: 0.96, alpha: 0.0)
    ] as CFArray
    if let g = CGGradient(colorsSpace: colorSpace, colors: violetGlow, locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: 770, y: 280), startRadius: 0, endCenter: CGPoint(x: 770, y: 280), endRadius: 430, options: [.drawsBeforeStartLocation])
    }

    let amberGlow = [
        CGColor(red: 0.98, green: 0.62, blue: 0.18, alpha: 0.20),
        CGColor(red: 0.98, green: 0.62, blue: 0.18, alpha: 0.0)
    ] as CFArray
    if let g = CGGradient(colorsSpace: colorSpace, colors: amberGlow, locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: CGPoint(x: 720, y: 720), startRadius: 0, endCenter: CGPoint(x: 720, y: 720), endRadius: 310, options: [.drawsBeforeStartLocation])
    }

    // 4. Precision subtle concentric glass tracks
    for r in [CGFloat(332), 268, 204] {
        ctx.saveGState()
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: r == 268 ? 0.09 : 0.045))
        ctx.setLineWidth(r == 268 ? 2.0 : 1.5)
        ctx.addEllipse(in: CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // 5. Interwoven Luminous Orbital Loom Threads (3 subtle tilted glowing ellipses)
    let orbitalSpecs: [(angle: CGFloat, rx: CGFloat, ry: CGFloat, color: CGColor, glow: CGColor)] = [
        (0.55, 316, 152, CGColor(red: 0.22, green: 0.88, blue: 0.98, alpha: 0.62), CGColor(red: 0.13, green: 0.83, blue: 0.95, alpha: 0.55)),
        (-0.55, 316, 152, CGColor(red: 0.78, green: 0.36, blue: 0.99, alpha: 0.62), CGColor(red: 0.72, green: 0.28, blue: 0.98, alpha: 0.55)),
        (1.5708, 312, 148, CGColor(red: 0.99, green: 0.68, blue: 0.26, alpha: 0.44), CGColor(red: 0.98, green: 0.58, blue: 0.16, alpha: 0.40))
    ]
    for spec in orbitalSpecs {
        ctx.saveGState()
        ctx.translateBy(x: center.x, y: center.y)
        ctx.rotate(by: spec.angle)
        ctx.setShadow(offset: .zero, blur: 18, color: spec.glow)
        ctx.setStrokeColor(spec.color)
        ctx.setLineWidth(6.5)
        ctx.addEllipse(in: CGRect(x: -spec.rx, y: -spec.ry, width: spec.rx * 2, height: spec.ry * 2))
        ctx.strokePath()
        ctx.restoreGState()
    }

    // 6. Signature 8-Segment Radial Loom Ring (representing the 8-petal context radial menu)
    let ringRadius: CGFloat = 278
    let segmentCount = 8
    let gapAngle: CGFloat = 0.14
    let segmentArc = (2 * .pi / CGFloat(segmentCount)) - gapAngle

    let palette: [(CGFloat, CGFloat, CGFloat)] = [
        (0.18, 0.86, 0.98), // Cyan
        (0.28, 0.64, 1.00), // Azure
        (0.45, 0.44, 0.99), // Indigo
        (0.70, 0.36, 0.98), // Violet
        (0.92, 0.34, 0.74), // Orchid
        (0.99, 0.48, 0.44), // Coral
        (0.99, 0.70, 0.22), // Amber
        (0.22, 0.90, 0.76)  // Mint
    ]

    for i in 0..<segmentCount {
        let startA = CGFloat(i) * (2 * .pi / CGFloat(segmentCount)) + gapAngle / 2
        let endA = startA + segmentArc
        let c = palette[i]
        let segColor = CGColor(red: c.0, green: c.1, blue: c.2, alpha: 0.95)
        let glowColor = CGColor(red: c.0, green: c.1, blue: c.2, alpha: 0.65)

        // Outer neon stroke
        ctx.saveGState()
        ctx.setShadow(offset: .zero, blur: 20, color: glowColor)
        ctx.setLineCap(.round)
        ctx.setLineWidth(20)
        ctx.setStrokeColor(segColor)
        ctx.addArc(center: center, radius: ringRadius, startAngle: startA, endAngle: endA, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()

        // Inner specular glass highlight on each arc
        ctx.saveGState()
        ctx.setLineCap(.round)
        ctx.setLineWidth(5)
        ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.55))
        ctx.addArc(center: center, radius: ringRadius + 3.5, startAngle: startA + 0.04, endAngle: endA - 0.04, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()

        // Precision micro-node dot between segments
        let midGap = startA - gapAngle / 2
        let dotPt = CGPoint(x: center.x + cos(midGap) * ringRadius, y: center.y + sin(midGap) * ringRadius)
        ctx.saveGState()
        ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.78))
        ctx.setShadow(offset: .zero, blur: 8, color: CGColor(red: 1, green: 1, blue: 1, alpha: 0.7))
        ctx.fillEllipse(in: CGRect(x: dotPt.x - 5.5, y: dotPt.y - 5.5, width: 11, height: 11))
        ctx.restoreGState()
    }

    // 7. Frosted Dark Core Disc behind the Isometric Prism "Bx" Cube
    let coreRadius: CGFloat = 178
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 34, color: CGColor(red: 0, green: 0, blue: 0, alpha: 0.7))
    ctx.addEllipse(in: CGRect(x: center.x - coreRadius, y: center.y - coreRadius, width: coreRadius * 2, height: coreRadius * 2))
    ctx.clip()

    let coreGradColors = [
        CGColor(red: 0.14, green: 0.19, blue: 0.34, alpha: 0.94),
        CGColor(red: 0.06, green: 0.08, blue: 0.16, alpha: 0.97)
    ] as CFArray
    if let cg = CGGradient(colorsSpace: colorSpace, colors: coreGradColors, locations: [0, 1]) {
        ctx.drawLinearGradient(cg, start: CGPoint(x: center.x, y: center.y + coreRadius), end: CGPoint(x: center.x, y: center.y - coreRadius), options: [])
    }
    ctx.restoreGState()

    // Core specular glass rim
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.25))
    ctx.setLineWidth(3.0)
    ctx.addEllipse(in: CGRect(x: center.x - coreRadius, y: center.y - coreRadius, width: coreRadius * 2, height: coreRadius * 2))
    ctx.strokePath()
    ctx.restoreGState()

    // 8. Sculptural Isometric Glass Prism Cube ("Bx") in Center
    let s: CGFloat = 122
    let dx = s * cos(.pi / 6)
    let dy = s * sin(.pi / 6)

    let pCenter = CGPoint(x: center.x, y: center.y - 4)
    let pTop    = CGPoint(x: pCenter.x, y: pCenter.y + s)
    let pTopR   = CGPoint(x: pCenter.x + dx, y: pCenter.y + dy)
    let pBotR   = CGPoint(x: pCenter.x + dx, y: pCenter.y - dy)
    let pBot    = CGPoint(x: pCenter.x, y: pCenter.y - s)
    let pBotL   = CGPoint(x: pCenter.x - dx, y: pCenter.y - dy)
    let pTopL   = CGPoint(x: pCenter.x - dx, y: pCenter.y + dy)

    func drawFacet(_ pts: [CGPoint], colors: [CGColor], start: CGPoint, end: CGPoint) {
        ctx.saveGState()
        let path = CGMutablePath()
        path.move(to: pts[0])
        for p in pts.dropFirst() { path.addLine(to: p) }
        path.closeSubpath()
        ctx.addPath(path)
        ctx.clip()
        if let g = CGGradient(colorsSpace: colorSpace, colors: colors as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(g, start: start, end: end, options: [])
        }
        ctx.restoreGState()
    }

    // Cube ambient halo
    let cubeHalo = [
        CGColor(red: 0.30, green: 0.80, blue: 1.0, alpha: 0.38),
        CGColor(red: 0.55, green: 0.32, blue: 0.98, alpha: 0.0)
    ] as CFArray
    if let g = CGGradient(colorsSpace: colorSpace, colors: cubeHalo, locations: [0, 1]) {
        ctx.drawRadialGradient(g, startCenter: pCenter, startRadius: 0, endCenter: pCenter, endRadius: 170, options: [.drawsBeforeStartLocation])
    }

    // Top facet — luminous crystalline cyan-white
    drawFacet(
        [pCenter, pTopL, pTop, pTopR],
        colors: [
            CGColor(red: 0.88, green: 0.98, blue: 1.00, alpha: 0.98),
            CGColor(red: 0.32, green: 0.85, blue: 0.99, alpha: 0.95)
        ],
        start: pTop,
        end: pCenter
    )

    // Left facet — deep electric cobalt → sapphire glass
    drawFacet(
        [pCenter, pTopL, pBotL, pBot],
        colors: [
            CGColor(red: 0.25, green: 0.62, blue: 1.00, alpha: 0.96),
            CGColor(red: 0.26, green: 0.24, blue: 0.78, alpha: 0.96)
        ],
        start: pTopL,
        end: pBot
    )

    // Right facet — vibrant prism violet → warm amber refraction
    drawFacet(
        [pCenter, pTopR, pBotR, pBot],
        colors: [
            CGColor(red: 0.76, green: 0.34, blue: 0.98, alpha: 0.96),
            CGColor(red: 0.98, green: 0.56, blue: 0.24, alpha: 0.96)
        ],
        start: pTopR,
        end: pBot
    )

    // Inner nested prism crystal (precision "Loom inside the Box" detail)
    let iscale: CGFloat = 0.44
    let innerPts: [CGPoint] = [pTop, pTopR, pBotR, pBot, pBotL, pTopL].map { pt in
        CGPoint(x: pCenter.x + (pt.x - pCenter.x) * iscale, y: pCenter.y + (pt.y - pCenter.y) * iscale)
    }
    ctx.saveGState()
    let innerHex = CGMutablePath()
    innerHex.move(to: innerPts[0])
    for p in innerPts.dropFirst() { innerHex.addLine(to: p) }
    innerHex.closeSubpath()
    ctx.addPath(innerHex)
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.20))
    ctx.fillPath()
    ctx.addPath(innerHex)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.65))
    ctx.setLineWidth(2.5)
    ctx.strokePath()
    ctx.restoreGState()

    // Crisp prism edge highlights
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.78))
    ctx.setLineWidth(3.5)
    ctx.setLineJoin(.round)
    ctx.setLineCap(.round)

    // Outer hexagon stroke
    ctx.move(to: pTop); ctx.addLine(to: pTopR); ctx.addLine(to: pBotR)
    ctx.addLine(to: pBot); ctx.addLine(to: pBotL); ctx.addLine(to: pTopL); ctx.closePath()
    ctx.strokePath()

    // Inner Y-ridges (brightest specular catches)
    ctx.setStrokeColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.92))
    ctx.setLineWidth(4.0)
    ctx.move(to: pTopL); ctx.addLine(to: pCenter); ctx.addLine(to: pTopR)
    ctx.move(to: pCenter); ctx.addLine(to: pBot)
    ctx.strokePath()
    ctx.restoreGState()

    // Optical star catchlight at center vertex
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 14, color: CGColor(red: 1, green: 1, blue: 1, alpha: 0.95))
    ctx.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 0.98))
    ctx.fillEllipse(in: CGRect(x: pCenter.x - 8, y: pCenter.y - 8, width: 16, height: 16))
    ctx.restoreGState()

    // 9. Top Liquid Glass curved sheen overlay
    ctx.saveGState()
    let sheenRect = CGRect(x: 96, y: 540, width: 832, height: 420)
    let sheenColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.14),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.0)
    ] as CFArray
    if let sg = CGGradient(colorsSpace: colorSpace, colors: sheenColors, locations: [0, 1]) {
        ctx.drawLinearGradient(sg, start: CGPoint(x: 512, y: 928), end: CGPoint(x: 512, y: 560), options: [])
    }
    _ = sheenRect
    ctx.restoreGState()

    ctx.restoreGState() // Unclip squircle

    // 10. Crisp Liquid Glass top-lit squircle rim bevel
    ctx.saveGState()
    ctx.addPath(tilePath)
    ctx.setLineWidth(4.0)
    ctx.replacePathWithStrokedPath()
    ctx.clip()
    let rimColors = [
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.42),
        CGColor(red: 0.65, green: 0.85, blue: 1.0, alpha: 0.14),
        CGColor(red: 1, green: 1, blue: 1, alpha: 0.06)
    ] as CFArray
    if let rg = CGGradient(colorsSpace: colorSpace, colors: rimColors, locations: [0.0, 0.45, 1.0]) {
        ctx.drawLinearGradient(rg, start: CGPoint(x: 512, y: 928), end: CGPoint(x: 512, y: 96), options: [])
    }
    ctx.restoreGState()

    return ctx.makeImage()
}

func savePNG(_ image: CGImage, to url: URL) throws {
    let rep = NSBitmapImageRep(cgImage: image)
    guard let data = rep.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGen", code: 1)
    }
    try data.write(to: url)
}

let root = URL(fileURLWithPath: "/Users/chucklee/.gemini/antigravity/scratch/LoomBx/assets")
let iconset = root.appendingPathComponent("LoomBx.iconset")
let linuxDir = root.appendingPathComponent("linux")
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
try FileManager.default.createDirectory(at: linuxDir, withIntermediateDirectories: true)

// Master 1024px icon
guard let master = renderLoomBxIcon(size: 1024) else {
    fputs("Failed to render master icon\n", stderr)
    exit(1)
}
try savePNG(master, to: root.appendingPathComponent("LoomBx-1024.png"))

let iconsetSpecs: [(String, Int)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, px) in iconsetSpecs {
    if let img = renderLoomBxIcon(size: px) {
        try savePNG(img, to: iconset.appendingPathComponent(name))
    }
}

for px in [64, 128, 256, 512] {
    if let img = renderLoomBxIcon(size: px) {
        try savePNG(img, to: linuxDir.appendingPathComponent("loombx-\(px).png"))
    }
}

print("Generated LoomBx iconset and Linux PNGs successfully.")
