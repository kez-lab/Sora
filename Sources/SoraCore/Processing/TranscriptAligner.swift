import Foundation

/// Aligns transcribed speech chunks/words with speaker diarization turns.
public enum TranscriptAligner {
    public struct RawSpeechChunk: Sendable {
        public var text: String
        public var startTime: TimeInterval
        public var endTime: TimeInterval
        public var words: [TranscriptWord]

        public init(
            text: String,
            startTime: TimeInterval,
            endTime: TimeInterval,
            words: [TranscriptWord] = []
        ) {
            self.text = text
            self.startTime = startTime
            self.endTime = endTime
            self.words = words
        }
    }

    public struct AlignmentOutput: Sendable {
        public var speakers: [SpeakerProfile]
        public var segments: [TranscriptSegment]

        public init(speakers: [SpeakerProfile], segments: [TranscriptSegment]) {
            self.speakers = speakers
            self.segments = segments
        }
    }

    /// Assigns the best-matching speaker to each transcribed chunk or word group and merges consecutive turns.
    public static func align(
        chunks: [RawSpeechChunk],
        diarizationTurns: [DiarizationTurn],
        mergeGapThreshold: TimeInterval = 1.4
    ) -> AlignmentOutput {
        let nonEmptyChunks = chunks
            .map { chunk in
                RawSpeechChunk(
                    text: chunk.text.trimmingCharacters(in: .whitespacesAndNewlines),
                    startTime: chunk.startTime,
                    endTime: max(chunk.startTime, chunk.endTime),
                    words: chunk.words
                )
            }
            .filter { !$0.text.isEmpty }

        guard !nonEmptyChunks.isEmpty else {
            return AlignmentOutput(speakers: [], segments: [])
        }

        var speakerIndexMap: [String: Int] = [:]
        var orderedSpeakerIDs: [String] = []

        func registerSpeaker(_ rawID: String) -> String {
            if speakerIndexMap[rawID] == nil {
                speakerIndexMap[rawID] = orderedSpeakerIDs.count
                orderedSpeakerIDs.append(rawID)
            }
            return rawID
        }

        var rawSegments: [TranscriptSegment] = []

        for chunk in nonEmptyChunks {
            if !chunk.words.isEmpty && !diarizationTurns.isEmpty {
                var currentSpeaker: String?
                var currentWords: [TranscriptWord] = []

                for word in chunk.words {
                    let speaker = registerSpeaker(
                        bestSpeaker(forStart: word.startTime, end: word.endTime, in: diarizationTurns)
                    )
                    if let active = currentSpeaker, active != speaker, !currentWords.isEmpty {
                        rawSegments.append(makeSegment(speakerID: active, words: currentWords))
                        currentWords = [word]
                        currentSpeaker = speaker
                    } else {
                        currentSpeaker = speaker
                        currentWords.append(word)
                    }
                }
                if let active = currentSpeaker, !currentWords.isEmpty {
                    rawSegments.append(makeSegment(speakerID: active, words: currentWords))
                }
            } else {
                let speaker = registerSpeaker(
                    bestSpeaker(forStart: chunk.startTime, end: chunk.endTime, in: diarizationTurns)
                )
                rawSegments.append(
                    TranscriptSegment(
                        speakerID: speaker,
                        startTime: chunk.startTime,
                        endTime: chunk.endTime,
                        text: chunk.text,
                        words: chunk.words
                    )
                )
            }
        }

        var merged: [TranscriptSegment] = []
        for segment in rawSegments {
            if var last = merged.last,
               last.speakerID == segment.speakerID,
               (segment.startTime - last.endTime) <= mergeGapThreshold {
                last.endTime = max(last.endTime, segment.endTime)
                last.text = joinText(last.text, segment.text)
                last.words.append(contentsOf: segment.words)
                merged[merged.count - 1] = last
            } else {
                merged.append(segment)
            }
        }

        let profiles = orderedSpeakerIDs.enumerated().map { idx, rawID in
            SpeakerProfile(
                id: rawID,
                displayName: "화자 \(idx + 1)",
                colorIndex: idx
            )
        }

        return AlignmentOutput(speakers: profiles, segments: merged)
    }

    private static func bestSpeaker(
        forStart start: TimeInterval,
        end: TimeInterval,
        in turns: [DiarizationTurn]
    ) -> String {
        guard !turns.isEmpty else { return "SPEAKER_00" }

        var overlapBySpeaker: [String: TimeInterval] = [:]
        for turn in turns {
            let overlapStart = max(start, turn.startTime)
            let overlapEnd = min(end, turn.endTime)
            if overlapEnd > overlapStart {
                overlapBySpeaker[turn.speakerID, default: 0] += (overlapEnd - overlapStart)
            }
        }

        if let best = overlapBySpeaker.max(by: { $0.value < $1.value }) {
            return best.key
        }

        let midpoint = (start + end) * 0.5
        if let nearest = turns.min(by: { distance(from: midpoint, to: $0) < distance(from: midpoint, to: $1) }) {
            return nearest.speakerID
        }

        return "SPEAKER_00"
    }

    private static func distance(from point: TimeInterval, to turn: DiarizationTurn) -> TimeInterval {
        if point < turn.startTime { return turn.startTime - point }
        if point > turn.endTime { return point - turn.endTime }
        return 0
    }

    private static func makeSegment(speakerID: String, words: [TranscriptWord]) -> TranscriptSegment {
        let start = words.first?.startTime ?? 0
        let end = words.last?.endTime ?? start
        let text = words.map(\.text).joined(separator: " ")
            .replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return TranscriptSegment(
            speakerID: speakerID,
            startTime: start,
            endTime: end,
            text: text,
            words: words
        )
    }

    private static func joinText(_ lhs: String, _ rhs: String) -> String {
        let a = lhs.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = rhs.trimmingCharacters(in: .whitespacesAndNewlines)
        if a.isEmpty { return b }
        if b.isEmpty { return a }
        return "\(a) \(b)"
    }
}
