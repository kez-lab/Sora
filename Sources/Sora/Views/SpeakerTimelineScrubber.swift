import SwiftUI
import SoraCore

/// Option A bottom-deck acoustic waveform scrubber.
/// Renders played/unplayed symmetric bars (cobalt blue vs slate), a crisp vertical playhead line,
/// deduplicated bookmark pins above the waveform, and a dark hover timestamp tooltip.
struct SpeakerTimelineScrubber: View {
    let duration: TimeInterval
    let currentTime: TimeInterval
    let segments: [TranscriptSegment]
    let speakers: [SpeakerProfile]
    var bookmarks: [ResolvedBookmark] = []
    var waveformPeaks: [Float] = []
    let onSeek: (TimeInterval) -> Void

    @State private var hoverRatio: CGFloat?
    @State private var isDragging = false

    private var speakerLookup: [String: SpeakerProfile] {
        Dictionary(uniqueKeysWithValues: speakers.map { ($0.id, $0) })
    }

    var body: some View {
        GeometryReader { geo in
            let width = max(1, geo.size.width)
            let safeDuration = max(0.1, duration)
            let progressRatio = CGFloat(min(1, max(0, currentTime / safeDuration)))

            ZStack(alignment: .topLeading) {
                VStack(spacing: 2) {
                    // 1. Bookmark pins lane (deduplicated via ResolvedBookmark)
                    ZStack(alignment: .leading) {
                        Color.clear.frame(height: 14)
                        ForEach(bookmarks) { item in
                            let ratio = CGFloat(min(1, max(0, item.timestamp / safeDuration)))
                            let pinX = min(max(8, ratio * width), width - 8)
                            Button {
                                onSeek(item.timestamp)
                            } label: {
                                Image(systemName: "bookmark.fill")
                                    .font(.system(size: 10.5))
                                    .foregroundStyle(SoraTheme.accent)
                                    .frame(width: 20, height: 14)
                            }
                            .buttonStyle(.plain)
                            .position(x: pinX, y: 7)
                            .help("\(TimeFormatter.mmss(item.timestamp)) 표시로 이동")
                            .accessibilityLabel("\(TimeFormatter.mmss(item.timestamp)) 표시로 이동")
                        }
                    }
                    .frame(height: 14)

                    // 2. Option A symmetric waveform bars + cobalt vertical seekline
                    Canvas { context, size in
                        let barWidth: CGFloat = 2.0
                        let barGap: CGFloat = 2.0
                        let stride = barWidth + barGap
                        let barCount = max(12, Int(floor((size.width + barGap) / stride)))
                        let totalWidth = CGFloat(barCount) * stride - barGap
                        let originX = (size.width - totalWidth) / 2
                        let centerY = size.height / 2
                        let maxBarHeight = max(8, size.height - 6)
                        let playheadX = progressRatio * size.width

                        let bars = sampledBars(count: barCount, safeDuration: safeDuration)

                        for idx in 0..<barCount {
                            let x = originX + CGFloat(idx) * stride
                            let amp = CGFloat(bars[idx])
                            let barH = max(2.5, amp * maxBarHeight)
                            let rect = CGRect(
                                x: x,
                                y: centerY - barH / 2,
                                width: barWidth,
                                height: barH
                            )
                            let isPlayed = (x + barWidth / 2) <= playheadX
                            let color = isPlayed ? SoraTheme.accent : SoraTheme.waveformMuted.opacity(0.88)
                            context.fill(
                                Path(roundedRect: rect, cornerRadius: barWidth / 2),
                                with: .color(color)
                            )
                        }

                        // Subtle hover preview line
                        if let hoverRatio {
                            let hx = min(size.width - 1, max(1, hoverRatio * size.width))
                            let hoverRect = CGRect(x: hx - 0.5, y: 2, width: 1, height: size.height - 4)
                            context.fill(Path(hoverRect), with: .color(SoraTheme.inkTertiary.opacity(0.45)))
                        }

                        // Crisp 2pt vertical cobalt playhead line (seekline)
                        let px = min(size.width - 1, max(1, playheadX))
                        let lineRect = CGRect(x: px - 1, y: 0, width: 2, height: size.height)
                        context.fill(
                            Path(roundedRect: lineRect, cornerRadius: 1),
                            with: .color(SoraTheme.accent)
                        )
                    }
                    .frame(height: 40)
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
                    .accessibilityLabel("재생 위치")
                }

                // Floating dark hover tooltip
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
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        Text(TimeFormatter.mmss(hoverTime))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.white.opacity(0.88))
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(SoraTheme.darkPillSurface, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(SoraTheme.darkPillBorder, lineWidth: 0.75)
                    )
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                    .position(x: tooltipX, y: -6)
                    .allowsHitTesting(false)
                }
            }
        }
        .frame(height: 56)
    }

    private func sampledBars(count: Int, safeDuration: TimeInterval) -> [Float] {
        if !waveformPeaks.isEmpty {
            return (0..<count).map { idx in
                let src = Double(idx) / Double(max(1, count - 1)) * Double(waveformPeaks.count - 1)
                let lo = Int(floor(src))
                let hi = min(waveformPeaks.count - 1, lo + 1)
                let frac = Float(src - Double(lo))
                let val = waveformPeaks[lo] * (1 - frac) + waveformPeaks[hi] * frac
                return max(0.08, min(1.0, val))
            }
        }

        // Deterministic speech-derived envelope fallback when audio file is silent or unavailable.
        return (0..<count).map { idx in
            let t = (Double(idx) + 0.5) / Double(max(1, count)) * safeDuration
            let activeSeg = segments.first(where: { t >= $0.startTime && t <= max($0.endTime, $0.startTime + 0.35) })
            if let seg = activeSeg {
                let segDur = max(0.4, seg.endTime - seg.startTime)
                let local = (t - seg.startTime) / segDur
                let edgeFade = sin(min(1, max(0, local)) * .pi)
                let wave1 = abs(sin(Double(idx) * 0.78 + seg.startTime * 0.41))
                let wave2 = abs(cos(Double(idx) * 1.43 + seg.endTime * 0.27))
                let energy = 0.24 + (0.48 * wave1 + 0.28 * wave2) * (0.45 + 0.55 * edgeFade)
                return Float(min(0.96, max(0.18, energy)))
            } else {
                // Quiet breath / pause between utterances
                let quiet = 0.08 + 0.04 * abs(sin(Double(idx) * 0.9))
                return Float(quiet)
            }
        }
    }

    private func speakerAt(time: TimeInterval) -> SpeakerProfile? {
        guard let seg = segments.first(where: { time >= $0.startTime && time <= max($0.endTime, $0.startTime + 0.35) }) else {
            return nil
        }
        return speakerLookup[seg.speakerID]
    }
}
