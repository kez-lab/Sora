import SwiftUI
import SoraCore

/// Modern Type A calibrated playback scrubber (waveform-free).
/// Combines a sleek vermilion progress rail, interactive bookmark pins above the track,
/// precision time ruler ticks below, and a floating obsidian hover tooltip.
struct SpeakerTimelineScrubber: View {
    let duration: TimeInterval
    let currentTime: TimeInterval
    let segments: [TranscriptSegment]
    let speakers: [SpeakerProfile]
    var recordingMarkers: [TimeInterval] = []
    let onSeek: (TimeInterval) -> Void

    @State private var hoverRatio: CGFloat?
    @State private var isDragging = false

    private var speakerLookup: [String: SpeakerProfile] {
        Dictionary(uniqueKeysWithValues: speakers.map { ($0.id, $0) })
    }

    private var bookmarkTimestamps: [TimeInterval] {
        let segStamps = segments.filter(\.isBookmarked).map(\.startTime)
        let combined = (segStamps + recordingMarkers).sorted()
        // Deduplicate within 1.0s
        var unique: [TimeInterval] = []
        for t in combined {
            if let last = unique.last, abs(t - last) < 1.0 { continue }
            unique.append(t)
        }
        return unique
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let safeDuration = max(0.1, duration)
            let progressRatio = CGFloat(min(1, max(0, currentTime / safeDuration)))
            let isInteractive = isDragging || hoverRatio != nil
            let majorStep = rulerStep(for: safeDuration, availableWidth: width)

            ZStack(alignment: .topLeading) {
                VStack(spacing: 0) {
                    // 1. Bookmark pins lane
                    ZStack(alignment: .leading) {
                        Color.clear.frame(height: 16)
                        ForEach(Array(bookmarkTimestamps.enumerated()), id: \.offset) { _, stamp in
                            let ratio = CGFloat(min(1, max(0, stamp / safeDuration)))
                            let pinX = min(max(8, ratio * width), width - 8)
                            Button {
                                onSeek(stamp)
                            } label: {
                                Image(systemName: "bookmark.fill")
                                    .font(.system(size: 10))
                                    .foregroundStyle(abs(currentTime - stamp) < 1.5 ? SoraTheme.accent : SoraTheme.inkPrimary)
                                    .frame(width: 18, height: 16)
                            }
                            .buttonStyle(.plain)
                            .position(x: pinX, y: 8)
                            .help("표시 시점으로 이동 (\(TimeFormatter.mmss(stamp)))")
                        }
                    }
                    .frame(height: 16)

                    // 2. Modern sleek progress rail + diamond/circle playhead (zero waveform)
                    Canvas { context, size in
                        let trackHeight: CGFloat = isInteractive ? 6.0 : 4.5
                        let trackY = (size.height - trackHeight) / 2
                        let trackRect = CGRect(x: 0, y: trackY, width: size.width, height: trackHeight)
                        let trackPath = Path(roundedRect: trackRect, cornerRadius: trackHeight / 2)

                        // Base rail
                        context.fill(trackPath, with: .color(SoraTheme.lowline))

                        // Subtle speech presence regions along rail (isolated in drawLayer so clip never leaks)
                        if !segments.isEmpty {
                            context.drawLayer { layer in
                                layer.clip(to: trackPath)
                                for seg in segments {
                                    let startX = CGFloat(max(0, seg.startTime / safeDuration)) * size.width
                                    let endX = CGFloat(min(1, max(seg.endTime, seg.startTime + 0.25) / safeDuration)) * size.width
                                    let segRect = CGRect(x: startX, y: trackY, width: max(2, endX - startX), height: trackHeight)
                                    layer.fill(Path(segRect), with: .color(SoraTheme.hairline))
                                }
                            }
                        }

                        // Signature vermilion played fill
                        let fillWidth = max(progressRatio > 0 ? trackHeight : 0, size.width * progressRatio)
                        if fillWidth > 0 {
                            let fillRect = CGRect(x: 0, y: trackY, width: fillWidth, height: trackHeight)
                            context.fill(
                                Path(roundedRect: fillRect, cornerRadius: trackHeight / 2),
                                with: .color(SoraTheme.accent)
                            )
                        }

                        // Hover preview hairline
                        if let hoverRatio {
                            let hx = hoverRatio * size.width
                            let hoverRect = CGRect(x: hx - 0.75, y: 2, width: 1.5, height: size.height - 4)
                            context.fill(Path(hoverRect), with: .color(SoraTheme.inkTertiary.opacity(0.45)))
                        }

                        // Tactile circular playhead thumb
                        let thumbSize: CGFloat = isInteractive ? 13.0 : 10.5
                        let px = min(size.width - thumbSize / 2, max(thumbSize / 2, progressRatio * size.width))
                        let thumbRect = CGRect(
                            x: px - thumbSize / 2,
                            y: (size.height - thumbSize) / 2,
                            width: thumbSize,
                            height: thumbSize
                        )
                        context.fill(Path(ellipseIn: thumbRect), with: .color(SoraTheme.accent))
                        let innerRect = thumbRect.insetBy(dx: 2.5, dy: 2.5)
                        context.fill(Path(ellipseIn: innerRect), with: .color(SoraTheme.canvas))
                    }
                    .frame(height: 18)
                    .contentShape(Rectangle())
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                isDragging = true
                                let ratio = min(1, max(0, value.location.x / width))
                                hoverRatio = ratio
                                onSeek(TimeInterval(ratio) * safeDuration)
                            }
                            .onEnded { value in
                                let ratio = min(1, max(0, value.location.x / width))
                                onSeek(TimeInterval(ratio) * safeDuration)
                                isDragging = false
                            }
                    )
                    .onContinuousHover { phase in
                        switch phase {
                        case .active(let location):
                            hoverRatio = min(1, max(0, location.x / width))
                        case .ended:
                            if !isDragging {
                                hoverRatio = nil
                            }
                        }
                    }

                    // 3. Calibrated Precision Time Ruler
                    rulerView(width: width, safeDuration: safeDuration, majorStep: majorStep)
                        .frame(height: 22)
                }

                // Floating Hover Tooltip
                if let hoverRatio {
                    let hoverTime = TimeInterval(hoverRatio) * safeDuration
                    let hoveredSpeaker = speakerAt(time: hoverTime)
                    let tooltipX = min(max(44, hoverRatio * width), width - 44)

                    HStack(spacing: 5) {
                        if let spk = hoveredSpeaker {
                            Circle()
                                .fill(SoraTheme.speakerColor(index: spk.colorIndex))
                                .frame(width: 6, height: 6)
                            Text(spk.displayName)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        Text(TimeFormatter.mmss(hoverTime))
                            .font(.system(size: 10.5, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.82))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(SoraTheme.darkPillSurface, in: Capsule())
                    .overlay(Capsule().strokeBorder(SoraTheme.darkPillBorder, lineWidth: 0.75))
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                    .position(x: tooltipX, y: -4)
                    .allowsHitTesting(false)
                }
            }
        }
        .frame(height: 56)
    }

    @ViewBuilder
    private func rulerView(width: CGFloat, safeDuration: TimeInterval, majorStep: TimeInterval) -> some View {
        let minorStep = majorStep / 2.0
        let tickCount = Int(floor(safeDuration / max(1, minorStep)))

        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                for i in 0...tickCount {
                    let t = TimeInterval(i) * minorStep
                    guard t <= safeDuration + 0.01 else { break }
                    let x = CGFloat(min(1, t / safeDuration)) * size.width
                    let isMajor = (i % 2 == 0)
                    let h: CGFloat = isMajor ? 5.5 : 3.5
                    let rect = CGRect(x: max(0, min(size.width - 1, x)), y: 2, width: 1, height: h)
                    context.fill(Path(rect), with: .color(isMajor ? SoraTheme.inkTertiary.opacity(0.65) : SoraTheme.hairline))
                }
            }

            let majorCount = Int(floor(safeDuration / max(1, majorStep)))
            ForEach(0...majorCount, id: \.self) { idx in
                let t = TimeInterval(idx) * majorStep
                let ratio = CGFloat(min(1, t / safeDuration))
                let rawX = ratio * width
                // Skip last label if too close to right edge overlap
                if idx == 0 || (width - rawX) > 26 {
                    Text(TimeFormatter.mmss(t))
                        .font(.system(size: 10.5, weight: .regular))
                        .monospacedDigit()
                        .foregroundStyle(SoraTheme.inkSecondary)
                        .fixedSize()
                        .position(x: idx == 0 ? 16 : rawX, y: 15)
                }
            }
        }
    }

    private func rulerStep(for duration: TimeInterval, availableWidth: CGFloat) -> TimeInterval {
        let maxLabels = max(2, Int(availableWidth / 96))
        let candidates: [TimeInterval] = [2, 5, 10, 15, 30, 60, 120, 300, 600, 1200]
        for step in candidates {
            if duration / step <= Double(maxLabels) {
                return step
            }
        }
        return 1800
    }

    private func speakerAt(time: TimeInterval) -> SpeakerProfile? {
        guard let seg = segments.first(where: { time >= $0.startTime && time <= max($0.endTime, $0.startTime + 0.35) }) else {
            return nil
        }
        return speakerLookup[seg.speakerID]
    }
}
