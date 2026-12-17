#!/usr/bin/env swift
import Foundation
import AppKit
import CoreGraphics

guard CommandLine.arguments.count > 1 else {
    fputs("Usage: generate_icon.swift <output.iconset>\n", stderr)
    exit(1)
}

let iconsetPath = CommandLine.arguments[1]
let fm = FileManager.default
try? fm.removeItem(atPath: iconsetPath)
try fm.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)

/// Clockwise logarithmic Nautilus / Conch spiral:
/// As `t` increases from negative values up to `2π`, the shell grows smoothly clockwise,
/// forming a plump rounded left/top dome with the wide acoustic mouth opening toward lower-right / right.
private let spiralGrowthB: CGFloat = 0.172
private let mouthAngle: CGFloat = 0.28 * .pi // ~50 deg (upper-right lip)

func nautilusPoint(center: CGPoint, maxRadius: CGFloat, t: CGFloat) -> CGPoint {
    // At t = 2π, r = maxRadius.
    let r = maxRadius * exp(spiralGrowthB * (t - 2 * .pi))
    let angle = mouthAngle + (2 * .pi - t) // clockwise growth as t increases
    return CGPoint(
        x: center.x + r * cos(angle),
        y: center.y + r * sin(angle)
    )
}

/// Outer closed silhouette of the conch / nautilus shell (1 full outer whorl + smooth concave aperture lip).
func makeNautilusOuterPath(center: CGPoint, maxRadius: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let steps = 220

    // Trace outer whorl from t = 0 (inner lip) around 360° to t = 2π (outer lip)
    for i in 0...steps {
        let frac = CGFloat(i) / CGFloat(steps)
        let t = frac * 2 * .pi
        let pt = nautilusPoint(center: center, maxRadius: maxRadius, t: t)
        if i == 0 {
            path.move(to: pt)
        } else {
            path.addLine(to: pt)
        }
    }

    // Smooth, organic concave conch aperture lip returning from outer lip (t = 2π) to inner lip (t = 0)
    let outerLip = nautilusPoint(center: center, maxRadius: maxRadius, t: 2 * .pi)
    let innerLip = nautilusPoint(center: center, maxRadius: maxRadius, t: 0)
    let dx = innerLip.x - outerLip.x
    let dy = innerLip.y - outerLip.y
    let perpX = -dy // inward toward the spiral belly
    let perpY = dx
    let ctrl1 = CGPoint(
        x: outerLip.x + dx * 0.34 - perpX * 0.17,
        y: outerLip.y + dy * 0.34 - perpY * 0.17
    )
    let ctrl2 = CGPoint(
        x: outerLip.x + dx * 0.72 - perpX * 0.09,
        y: outerLip.y + dy * 0.72 - perpY * 0.09
    )
    path.addCurve(to: innerLip, control1: ctrl1, control2: ctrl2)
    path.closeSubpath()
    return path
}

/// Builds a filled tapered ribbon along the inner spiral seam (from t = 0 winding inward ~2.2 turns).
/// Using a tapered polygon instead of a fixed-width stroke ensures crisp, sculptural geometry at all sizes.
func makeTaperedSpiralGroovePath(center: CGPoint, maxRadius: CGFloat, baseWidth: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let tStart: CGFloat = 0.0
    let tEnd: CGFloat = -4.25 * .pi
    let steps = 240

    var leftPts: [CGPoint] = []
    var rightPts: [CGPoint] = []
    leftPts.reserveCapacity(steps + 1)
    rightPts.reserveCapacity(steps + 1)

    for i in 0...steps {
        let frac = CGFloat(i) / CGFloat(steps)
        let t = tStart + frac * (tEnd - tStart)
        let p = nautilusPoint(center: center, maxRadius: maxRadius, t: t)

        // Approximate tangent via small delta
        let dt: CGFloat = -0.02
        let pNext = nautilusPoint(center: center, maxRadius: maxRadius, t: t + dt)
        let tx = pNext.x - p.x
        let ty = pNext.y - p.y
        let len = max(0.0001, hypot(tx, ty))
        let nx = -ty / len
        let ny = tx / len

        // Radius ratio tapers groove width smoothly toward the spiral eye
        let radiusRatio = exp(spiralGrowthB * (t - 2 * .pi)) / exp(spiralGrowthB * (tStart - 2 * .pi))
        let halfW = max(baseWidth * 0.11, baseWidth * 0.5 * pow(radiusRatio, 0.78))

        leftPts.append(CGPoint(x: p.x + nx * halfW, y: p.y + ny * halfW))
        rightPts.append(CGPoint(x: p.x - nx * halfW, y: p.y - ny * halfW))
    }

    path.move(to: leftPts[0])
    for pt in leftPts.dropFirst() {
        path.addLine(to: pt)
    }
    for pt in rightPts.reversed() {
        path.addLine(to: pt)
    }
    path.closeSubpath()
    return path
}

/// Builds a smooth curved nautilus septum (chamber wall) connecting the outer whorl at `t`
/// to the previous whorl at `t - 2π`, with realistic graceful backward curvature.
func makeSeptumPath(center: CGPoint, maxRadius: CGFloat, t: CGFloat) -> CGPath {
    let outer = nautilusPoint(center: center, maxRadius: maxRadius, t: t)
    let inner = nautilusPoint(center: center, maxRadius: maxRadius, t: t - 2 * .pi)

    let mx = (outer.x + inner.x) * 0.5
    let my = (outer.y + inner.y) * 0.5
    let dx = inner.x - outer.x
    let dy = inner.y - outer.y

    // Curve gently clockwise (in the direction of shell growth) for authentic nautilus septa
    let ctrl = CGPoint(
        x: mx - dy * 0.24,
        y: my + dx * 0.24
    )
    let path = CGMutablePath()
    path.move(to: outer)
    path.addQuadCurve(to: inner, control: ctrl)
    return path
}

func renderIcon(size: Int) -> Data? {
    let cgSize = CGSize(width: size, height: size)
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

    ctx.setShouldAntialias(true)
    ctx.setAllowsAntialiasing(true)

    let s = CGFloat(size)
    let inset = s * 0.085
    let cardRect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let cornerRadius = cardRect.width * 0.225
    let cardPath = CGPath(roundedRect: cardRect, cornerWidth: cornerRadius, cornerHeight: cornerRadius, transform: nil)

    // 1. Soft macOS icon drop shadow
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.015),
        blur: s * 0.034,
        color: CGColor(red: 0.02, green: 0.07, blue: 0.20, alpha: 0.28)
    )
    ctx.addPath(cardPath)
    ctx.setFillColor(CGColor(red: 0.13, green: 0.34, blue: 0.82, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // 2. Luminous Ocean-Cobalt macOS Squircle Background
    ctx.saveGState()
    ctx.addPath(cardPath)
    ctx.clip()

    let bgColors = [
        CGColor(red: 0.275, green: 0.565, blue: 0.995, alpha: 1.0), // Bright sky-cerulean top
        CGColor(red: 0.140, green: 0.375, blue: 0.880, alpha: 1.0), // Rich cobalt mid
        CGColor(red: 0.075, green: 0.210, blue: 0.590, alpha: 1.0)  // Deep ocean sapphire bottom
    ] as CFArray
    if let bgGrad = CGGradient(colorsSpace: colorSpace, colors: bgColors, locations: [0.0, 0.52, 1.0]) {
        ctx.drawLinearGradient(
            bgGrad,
            start: CGPoint(x: cardRect.midX - cardRect.width * 0.12, y: cardRect.maxY),
            end: CGPoint(x: cardRect.midX + cardRect.width * 0.12, y: cardRect.minY),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    // Smooth upper-left radial ocean luminescence (no hard edges)
    let topGlowColors = [
        CGColor(red: 0.62, green: 0.88, blue: 1.00, alpha: 0.34),
        CGColor(red: 0.32, green: 0.68, blue: 1.00, alpha: 0.08),
        CGColor(red: 0.15, green: 0.40, blue: 0.90, alpha: 0.00)
    ] as CFArray
    if let topGlow = CGGradient(colorsSpace: colorSpace, colors: topGlowColors, locations: [0.0, 0.5, 1.0]) {
        let glowCenter = CGPoint(x: cardRect.minX + cardRect.width * 0.32, y: cardRect.maxY - cardRect.height * 0.24)
        ctx.drawRadialGradient(
            topGlow,
            startCenter: glowCenter,
            startRadius: 0,
            endCenter: glowCenter,
            endRadius: cardRect.width * 0.68,
            options: []
        )
    }

    // 3. Nautilus / Conch Shell (소라고동) — optically centered inside squircle
    // Shell bounds span x: [-0.66R, +0.64R], y: [-0.50R, +0.87R]
    // Optical center offset: x + 0.01R, y - 0.16R
    let maxRadius = cardRect.width * 0.445
    let spiralCenter = CGPoint(
        x: cardRect.midX + maxRadius * 0.015,
        y: cardRect.midY - maxRadius * 0.175
    )

    let outerPath = makeNautilusOuterPath(center: spiralCenter, maxRadius: maxRadius)

    // 3a. Soft elevation shadow behind pearl shell
    ctx.saveGState()
    ctx.setShadow(
        offset: CGSize(width: 0, height: -s * 0.020),
        blur: s * 0.044,
        color: CGColor(red: 0.02, green: 0.09, blue: 0.30, alpha: 0.40)
    )
    ctx.addPath(outerPath)
    ctx.setFillColor(CGColor(red: 0.97, green: 0.985, blue: 1.0, alpha: 1.0))
    ctx.fillPath()
    ctx.restoreGState()

    // 3b. Pearl-white nacre shading clipped inside shell silhouette
    ctx.saveGState()
    ctx.addPath(outerPath)
    ctx.clip()

    let shellColors = [
        CGColor(red: 1.000, green: 1.000, blue: 1.000, alpha: 1.0), // Luminous top pearl
        CGColor(red: 0.935, green: 0.968, blue: 1.000, alpha: 1.0), // Soft aqua-pearl mid
        CGColor(red: 0.790, green: 0.885, blue: 0.995, alpha: 1.0)  // Sculpted nacre belly
    ] as CFArray
    if let shellGrad = CGGradient(colorsSpace: colorSpace, colors: shellColors, locations: [0.0, 0.58, 1.0]) {
        ctx.drawLinearGradient(
            shellGrad,
            start: CGPoint(x: spiralCenter.x - maxRadius * 0.55, y: spiralCenter.y + maxRadius * 0.85),
            end: CGPoint(x: spiralCenter.x + maxRadius * 0.55, y: spiralCenter.y - maxRadius * 0.55),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    // Subtle recessed acoustic shading near the open conch aperture (right/upper-right chamber)
    let mouthShadowColors = [
        CGColor(red: 0.10, green: 0.30, blue: 0.76, alpha: 0.24),
        CGColor(red: 0.16, green: 0.42, blue: 0.88, alpha: 0.06),
        CGColor(red: 0.16, green: 0.42, blue: 0.88, alpha: 0.00)
    ] as CFArray
    if let mouthShadow = CGGradient(colorsSpace: colorSpace, colors: mouthShadowColors, locations: [0.0, 0.55, 1.0]) {
        let mouthCenter = CGPoint(
            x: spiralCenter.x + maxRadius * 0.58,
            y: spiralCenter.y + maxRadius * 0.42
        )
        ctx.drawRadialGradient(
            mouthShadow,
            startCenter: mouthCenter,
            startRadius: 0,
            endCenter: mouthCenter,
            endRadius: maxRadius * 0.58,
            options: []
        )
    }

    // 3c. Graceful curved Nautilus chamber septa (acoustic resonance ribs)
    let septaAngles: [CGFloat] = [
        0.58 * .pi,
        0.86 * .pi,
        1.14 * .pi,
        1.42 * .pi,
        1.68 * .pi
    ]
    ctx.setLineCap(.round)
    for (idx, t) in septaAngles.enumerated() {
        let septum = makeSeptumPath(center: spiralCenter, maxRadius: maxRadius, t: t)
        let thickness = max(1.0, s * (0.011 + CGFloat(idx) * 0.0022))
        let alpha = 0.20 + CGFloat(idx) * 0.045

        ctx.addPath(septum)
        ctx.setStrokeColor(CGColor(red: 0.12, green: 0.36, blue: 0.84, alpha: alpha))
        ctx.setLineWidth(thickness)
        ctx.strokePath()
    }

    // Inner whorl subtle secondary septa for fine detail at larger icon sizes
    if size >= 64 {
        let innerSepta: [CGFloat] = [-0.65 * .pi, -0.25 * .pi, 0.15 * .pi]
        for t in innerSepta {
            let septum = makeSeptumPath(center: spiralCenter, maxRadius: maxRadius, t: t)
            ctx.addPath(septum)
            ctx.setStrokeColor(CGColor(red: 0.14, green: 0.38, blue: 0.84, alpha: 0.16))
            ctx.setLineWidth(max(1.0, s * 0.009))
            ctx.strokePath()
        }
    }

    // 3d. Tapered deep-ocean logarithmic spiral groove winding cleanly into the center eye
    let groovePath = makeTaperedSpiralGroovePath(
        center: spiralCenter,
        maxRadius: maxRadius,
        baseWidth: max(2.2, s * 0.036)
    )
    ctx.addPath(groovePath)
    let grooveGradColors = [
        CGColor(red: 0.09, green: 0.28, blue: 0.74, alpha: 0.94),
        CGColor(red: 0.16, green: 0.44, blue: 0.92, alpha: 0.92)
    ] as CFArray
    ctx.saveGState()
    ctx.clip()
    if let gGrad = CGGradient(colorsSpace: colorSpace, colors: grooveGradColors, locations: [0.0, 1.0]) {
        ctx.drawLinearGradient(
            gGrad,
            start: CGPoint(x: spiralCenter.x - maxRadius * 0.4, y: spiralCenter.y + maxRadius * 0.4),
            end: CGPoint(x: spiralCenter.x + maxRadius * 0.4, y: spiralCenter.y - maxRadius * 0.4),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }
    ctx.restoreGState()

    // Crisp center spiral eye dot aligned seamlessly with spiral origin
    let eyeRadius = max(1.0, s * 0.0155)
    let eyeRect = CGRect(
        x: spiralCenter.x - eyeRadius,
        y: spiralCenter.y - eyeRadius,
        width: eyeRadius * 2,
        height: eyeRadius * 2
    )
    ctx.addEllipse(in: eyeRect)
    ctx.setFillColor(CGColor(red: 0.10, green: 0.31, blue: 0.78, alpha: 0.94))
    ctx.fillPath()

    // Inner pearl bevel highlight clipped inside the shell for a razor-crisp outer silhouette
    ctx.addPath(outerPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.60))
    ctx.setLineWidth(max(1.2, s * 0.010))
    ctx.strokePath()

    ctx.restoreGState() // end shell clip

    // Subtle glass inner rim around squircle
    ctx.addPath(cardPath)
    ctx.setStrokeColor(CGColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.22))
    ctx.setLineWidth(max(1.4, s * 0.010))
    ctx.strokePath()

    ctx.restoreGState() // end card clip

    guard let image = ctx.makeImage() else { return nil }
    let rep = NSBitmapImageRep(cgImage: image)
    rep.size = cgSize
    return rep.representation(using: .png, properties: [:])
}

let specs: [(name: String, px: Int)] = [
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

for spec in specs {
    if let data = renderIcon(size: spec.px) {
        let url = URL(fileURLWithPath: iconsetPath).appendingPathComponent(spec.name)
        try data.write(to: url)
    }
}
