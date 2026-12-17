import SwiftUI

/// Minimal, high-craft acoustic bar visualizer for live meeting recording.
struct WaveformView: View {
    let samples: [Float]
    let isActive: Bool
    var accentColor: Color = SoraTheme.recordCrimson

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let count = max(1, samples.count)
            let spacing: CGFloat = 3
            let totalSpacing = spacing * CGFloat(count - 1)
            let barWidth = max(2.0, (geo.size.width - totalSpacing) / CGFloat(count))

            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(samples.enumerated()), id: \.offset) { index, level in
                    let normalized = isActive ? CGFloat(max(0.08, min(1.0, level))) : 0.12
                    let height = max(4, normalized * geo.size.height)
                    let opacity = 0.35 + (Double(index) / Double(count)) * 0.65

                    RoundedRectangle(cornerRadius: barWidth / 2, style: .continuous)
                        .fill(isActive ? accentColor.opacity(opacity) : SoraTheme.inkTertiary.opacity(0.35))
                        .frame(width: barWidth, height: height)
                        .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: height)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
        }
    }
}

/// Sora Brand Mark: Golden-ratio Conch / Nautilus Spiral inside a cobalt ocean squircle.
/// Visually unified with `AppIcon.icns`.
struct SoraLogoMark: View {
    var size: CGFloat = 22

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            Color(red: 0.255, green: 0.515, blue: 0.985),
                            Color(red: 0.120, green: 0.310, blue: 0.780)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            ConchShellSilhouetteShape()
                .fill(
                    LinearGradient(
                        colors: [
                            .white,
                            Color(red: 0.85, green: 0.92, blue: 1.0)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            ConchSpiralCoreShape()
                .stroke(
                    Color(red: 0.11, green: 0.34, blue: 0.82).opacity(0.92),
                    style: StrokeStyle(lineWidth: max(1.0, size * 0.055), lineCap: .round)
                )
        }
        .frame(width: size, height: size)
        .overlay(
            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                .strokeBorder(.white.opacity(0.18), lineWidth: 0.75)
        )
    }
}

private enum ConchGeometry {
    static let growthB: CGFloat = 0.172
    static let mouthAngle: CGFloat = 0.28 * .pi

    static func metrics(in rect: CGRect) -> (center: CGPoint, maxRadius: CGFloat) {
        let maxR = rect.width * 0.435
        let center = CGPoint(
            x: rect.midX + maxR * 0.015,
            y: rect.midY + maxR * 0.175
        )
        return (center, maxR)
    }

    static func point(center: CGPoint, maxRadius: CGFloat, t: CGFloat) -> CGPoint {
        let r = maxRadius * exp(growthB * (t - 2 * .pi))
        let angle = mouthAngle + (2 * .pi - t)
        return CGPoint(
            x: center.x + r * cos(angle),
            y: center.y - r * sin(angle)
        )
    }
}

private struct ConchShellSilhouetteShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let (center, maxR) = ConchGeometry.metrics(in: rect)
        let steps = 110

        for i in 0...steps {
            let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
            let p = ConchGeometry.point(center: center, maxRadius: maxR, t: t)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }

        let outerLip = ConchGeometry.point(center: center, maxRadius: maxR, t: 2 * .pi)
        let innerLip = ConchGeometry.point(center: center, maxRadius: maxR, t: 0)
        let dx = innerLip.x - outerLip.x
        let dy = innerLip.y - outerLip.y
        // Flip perpendicular sign for SwiftUI top-down coordinates
        let perpX = dy
        let perpY = -dx

        let ctrl1 = CGPoint(
            x: outerLip.x + dx * 0.36 - perpX * 0.16,
            y: outerLip.y + dy * 0.36 - perpY * 0.16
        )
        let ctrl2 = CGPoint(
            x: outerLip.x + dx * 0.72 - perpX * 0.09,
            y: outerLip.y + dy * 0.72 - perpY * 0.09
        )
        path.addCurve(to: innerLip, control1: ctrl1, control2: ctrl2)
        path.closeSubpath()
        return path
    }
}

private struct ConchSpiralCoreShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        let (center, maxR) = ConchGeometry.metrics(in: rect)
        let tStart: CGFloat = 0.0
        let tEnd: CGFloat = -3.8 * .pi
        let steps = 90

        for i in 0...steps {
            let frac = CGFloat(i) / CGFloat(steps)
            let t = tStart + frac * (tEnd - tStart)
            let p = ConchGeometry.point(center: center, maxRadius: maxR, t: t)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }
}
