import Foundation

/// Composable on-device meeting processing pipeline.
/// Orchestrates injected `AudioResamplerProtocol`, `SpeakerDiarizationEngineProtocol`, and `SpeechTranscriptionEngineProtocol`.
public actor OnDeviceMeetingPipeline: MeetingPipelineProtocol {
    private let resampler: any AudioResamplerProtocol
    private let diarizer: any SpeakerDiarizationEngineProtocol
    private let transcriber: any SpeechTranscriptionEngineProtocol
    private let diarizationOptions: DiarizationOptions

    public init(
        resampler: any AudioResamplerProtocol = FluidAudioResampler(),
        diarizer: any SpeakerDiarizationEngineProtocol = FluidAudioDiarizationEngine(),
        transcriber: any SpeechTranscriptionEngineProtocol = CohereMLXTranscriptionEngine(),
        diarizationOptions: DiarizationOptions = DiarizationOptions()
    ) {
        self.resampler = resampler
        self.diarizer = diarizer
        self.transcriber = transcriber
        self.diarizationOptions = diarizationOptions
    }

    public func preloadModels(
        modelVariant: SoraModelVariant,
        enableDiarization: Bool,
        onStageChange: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws {
        try await transcriber.prepare(variant: modelVariant) { detail in
            onStageChange(.loadingModels(detail: detail))
        }
        if enableDiarization {
            try await diarizer.prepare { detail in
                onStageChange(.loadingModels(detail: detail))
            }
        }
        onStageChange(.idle)
    }

    public func transcribeAndDiarize(
        audioURL: URL,
        modelVariant: SoraModelVariant,
        language: SoraLanguage,
        enableDiarization: Bool,
        onStageChange: @escaping @Sendable (ProcessingStage) -> Void
    ) async throws -> TranscriptionResult {
        try Task.checkCancellation()

        // 1. Load & resample audio to 16 kHz mono Float32 samples
        onStageChange(.loadingModels(detail: "오디오 파일 읽는 중..."))
        let sampleRate = 16_000
        let samples = try resampler.resampleToMono16k(url: audioURL)
        guard !samples.isEmpty else {
            throw NSError(
                domain: "SoraCore.Pipeline",
                code: 10,
                userInfo: [NSLocalizedDescriptionKey: "오디오 파일이 비어 있거나 읽을 수 없습니다."]
            )
        }
        let totalDuration = Double(samples.count) / Double(sampleRate)

        // 2. Prepare STT model
        try await transcriber.prepare(variant: modelVariant) { detail in
            onStageChange(.loadingModels(detail: detail))
        }
        try Task.checkCancellation()

        // 3. Run Speaker Diarization (if enabled)
        var diarizationTurns: [DiarizationTurn] = []
        if enableDiarization {
            try await diarizer.prepare { detail in
                onStageChange(.loadingModels(detail: detail))
            }
            try Task.checkCancellation()
            onStageChange(.diarizing)
            diarizationTurns = try await diarizer.diarize(
                samples: samples,
                sampleRate: sampleRate,
                options: diarizationOptions
            )
        }

        try Task.checkCancellation()

        // 4. Slice audio turns into optimal decoding windows (<= 28s)
        let slices = Self.buildTranscriptionSlices(
            totalDuration: totalDuration,
            diarizationTurns: diarizationTurns
        )

        // 5. Transcribe each slice via injected STT engine
        let options = SpeechTranscriptionOptions(modelVariant: modelVariant, language: language)
        var rawChunks: [TranscriptAligner.RawSpeechChunk] = []

        for (index, slice) in slices.enumerated() {
            try Task.checkCancellation()
            let progress = Double(index) / Double(max(1, slices.count))
            onStageChange(.transcribing(progress: progress))

            let startSample = max(0, min(samples.count, Int(slice.startTime * Double(sampleRate))))
            let endSample = max(startSample, min(samples.count, Int(slice.endTime * Double(sampleRate))))
            guard endSample - startSample > sampleRate / 10 else { continue }

            let audioSlice = Array(samples[startSample..<endSample])
            let text = try await transcriber.transcribe(
                samples: audioSlice,
                sampleRate: sampleRate,
                options: options
            ).trimmingCharacters(in: .whitespacesAndNewlines)

            if !text.isEmpty {
                rawChunks.append(
                    TranscriptAligner.RawSpeechChunk(
                        text: text,
                        startTime: slice.startTime,
                        endTime: slice.endTime,
                        words: []
                    )
                )
            }
        }

        onStageChange(.transcribing(progress: 1.0))
        try Task.checkCancellation()

        // 6. Align speakers & merge consecutive same-speaker turns
        onStageChange(.aligning)
        let aligned = TranscriptAligner.align(
            chunks: rawChunks,
            diarizationTurns: diarizationTurns
        )

        onStageChange(.completed)
        return TranscriptionResult(
            speakers: aligned.speakers,
            segments: aligned.segments,
            detectedDuration: totalDuration
        )
    }

    // MARK: - Slicing Logic
    public struct TimeSlice: Equatable, Sendable {
        public var startTime: TimeInterval
        public var endTime: TimeInterval

        public init(startTime: TimeInterval, endTime: TimeInterval) {
            self.startTime = startTime
            self.endTime = endTime
        }
    }

    /// Merges adjacent short same-speaker turns while capping each slice at 28s for optimal decoding.
    public static func buildTranscriptionSlices(
        totalDuration: TimeInterval,
        diarizationTurns: [DiarizationTurn],
        maxSliceDuration: TimeInterval = 28.0,
        padding: TimeInterval = 0.15
    ) -> [TimeSlice] {
        if diarizationTurns.isEmpty {
            var slices: [TimeSlice] = []
            var cursor: TimeInterval = 0
            while cursor < totalDuration {
                let end = min(totalDuration, cursor + maxSliceDuration)
                slices.append(TimeSlice(startTime: cursor, endTime: end))
                cursor = end
            }
            return slices
        }

        let sorted = diarizationTurns.sorted { $0.startTime < $1.startTime }
        var grouped: [DiarizationTurn] = []

        for turn in sorted {
            if var last = grouped.last,
               last.speakerID == turn.speakerID,
               (turn.startTime - last.endTime) <= 0.8,
               (turn.endTime - last.startTime) <= maxSliceDuration {
                last.endTime = max(last.endTime, turn.endTime)
                grouped[grouped.count - 1] = last
            } else {
                grouped.append(turn)
            }
        }

        var slices: [TimeSlice] = []
        for turn in grouped {
            var cursor = max(0, turn.startTime - padding)
            let limit = min(totalDuration, turn.endTime + padding)
            while cursor < limit {
                let end = min(limit, cursor + maxSliceDuration)
                if end - cursor >= 0.2 {
                    slices.append(TimeSlice(startTime: cursor, endTime: end))
                }
                cursor = end
            }
        }
        return slices
    }
}
