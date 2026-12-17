import XCTest
import SoraCore
@testable import Sora

// MARK: - Protocol Mocks verifying SoraCore DI Architecture
private struct MockAudioResampler: AudioResamplerProtocol {
    let samples: [Float]
    func resampleToMono16k(url: URL) throws -> [Float] { samples }
}

private struct MockDiarizationEngine: SpeakerDiarizationEngineProtocol {
    let turns: [DiarizationTurn]
    func prepare(onStatus: @escaping @Sendable (String) -> Void) async throws {
        onStatus("Mock Diarizer Ready")
    }
    func diarize(samples: [Float], sampleRate: Int, options: DiarizationOptions) async throws -> [DiarizationTurn] {
        turns
    }
}

private actor MockTranscriptionEngine: SpeechTranscriptionEngineProtocol {
    private var responses: [String]
    private var index = 0

    init(responses: [String]) {
        self.responses = responses
    }

    func prepare(variant: SoraModelVariant, onStatus: @escaping @Sendable (String) -> Void) async throws {
        onStatus("Mock STT Ready")
    }

    func transcribe(samples: [Float], sampleRate: Int, options: SpeechTranscriptionOptions) async throws -> String {
        defer { index += 1 }
        return index < responses.count ? responses[index] : ""
    }
}

private actor MockAudioCaptureService: AudioCaptureServiceProtocol {
    private var activeURL: URL?

    nonisolated func permissionStatus() -> AudioPermissionStatus { .authorized }
    func requestPermission() async -> Bool { true }
    nonisolated func availableInputDevices() -> [AudioInputDevice] {
        [AudioInputDevice(deviceID: 1, uid: "mock-mic", name: "Mock Studio Mic")]
    }
    func startCapture(
        to destinationURL: URL,
        configuration: AudioCaptureConfiguration,
        onEvent: @escaping @Sendable (AudioCaptureEvent) -> Void
    ) async throws {
        activeURL = destinationURL
        onEvent(.stateChanged(.recording))
        onEvent(.level(0.65))
        onEvent(.elapsed(4.2))
    }
    func pauseCapture() async {}
    func resumeCapture() async throws {}
    func stopCapture() async -> AudioCaptureResult? {
        guard let url = activeURL else { return nil }
        activeURL = nil
        return AudioCaptureResult(url: url, duration: 4.2, sampleRate: 16_000)
    }
}

final class SoraCoreTests: XCTestCase {
    func testOnDeviceMeetingPipelineComposesInjectedInterfaces() async throws {
        // 10 seconds of synthetic 16kHz audio
        let syntheticSamples = [Float](repeating: 0.05, count: 16_000 * 10)
        let turns = [
            DiarizationTurn(speakerID: "SPK_1", startTime: 0.0, endTime: 4.5),
            DiarizationTurn(speakerID: "SPK_2", startTime: 5.0, endTime: 9.5)
        ]

        let pipeline = OnDeviceMeetingPipeline(
            resampler: MockAudioResampler(samples: syntheticSamples),
            diarizer: MockDiarizationEngine(turns: turns),
            transcriber: MockTranscriptionEngine(responses: [
                "소라 코어 아키텍처 리뷰를 시작합니다.",
                "녹음, STT, 화자 분리가 깔끔하게 분리됐네요."
            ])
        )

        let dummyURL = URL(fileURLWithPath: "/tmp/mock-meeting.wav")
        let result = try await pipeline.transcribeAndDiarize(
            audioURL: dummyURL,
            modelVariant: .transcribe2_8bit,
            language: .korean,
            enableDiarization: true,
            onStageChange: { _ in }
        )

        XCTAssertEqual(result.detectedDuration, 10.0, accuracy: 0.01)
        XCTAssertEqual(result.speakers.count, 2)
        XCTAssertEqual(result.segments.count, 2)
        XCTAssertEqual(result.segments[0].speakerID, "SPK_1")
        XCTAssertEqual(result.segments[0].text, "소라 코어 아키텍처 리뷰를 시작합니다.")
        XCTAssertEqual(result.segments[1].speakerID, "SPK_2")
        XCTAssertEqual(result.segments[1].text, "녹음, STT, 화자 분리가 깔끔하게 분리됐네요.")
    }

    @MainActor
    func testAudioRecorderAdapterWorksWithMockCaptureProtocol() async throws {
        let mockService = MockAudioCaptureService()
        let recorder = AudioRecorder(captureService: mockService)
        XCTAssertEqual(recorder.availableInputDevices.first?.name, "Mock Studio Mic")

        let url = URL(fileURLWithPath: "/tmp/mock-capture.wav")
        try await recorder.startRecording(to: url)
        XCTAssertTrue(recorder.isRecording)

        let result = await recorder.stopRecording()
        XCTAssertEqual(result?.url, url)
        XCTAssertEqual(result?.duration ?? 0, 4.2, accuracy: 0.01)
        XCTAssertFalse(recorder.isRecording)
    }

    func testTranscriptAlignerAssignsAndMergesSpeakers() {
        let chunks: [TranscriptAligner.RawSpeechChunk] = [
            .init(text: "안녕하세요 오늘 회의를 시작하겠습니다.", startTime: 0.0, endTime: 3.0, words: []),
            .init(text: "첫 번째 안건은 온디바이스 STT입니다.", startTime: 3.5, endTime: 7.0, words: []),
            .init(text: "네, Cohere Transcribe 2 성능이 아주 좋네요.", startTime: 7.5, endTime: 11.0, words: [])
        ]
        let turns: [DiarizationTurn] = [
            .init(speakerID: "SPK_A", startTime: 0.0, endTime: 7.1),
            .init(speakerID: "SPK_B", startTime: 7.4, endTime: 11.2)
        ]

        let output = TranscriptAligner.align(chunks: chunks, diarizationTurns: turns)
        XCTAssertEqual(output.speakers.count, 2)
        XCTAssertEqual(output.speakers[0].displayName, "화자 1")
        XCTAssertEqual(output.speakers[1].displayName, "화자 2")
        XCTAssertEqual(output.segments.count, 2)
        XCTAssertEqual(output.segments[0].speakerID, "SPK_A")
        XCTAssertTrue(output.segments[0].text.contains("온디바이스 STT"))
        XCTAssertEqual(output.segments[1].speakerID, "SPK_B")
    }

    func testTranscriptExporterMarkdownHighlightsAndSRT() {
        let speaker = SpeakerProfile(id: "SPK_0", displayName: "김민수", colorIndex: 0)
        let segment = TranscriptSegment(
            speakerID: "SPK_0",
            startTime: 1.5,
            endTime: 4.25,
            text: "회의를 시작합니다.",
            isBookmarked: true
        )
        let meeting = Meeting(
            title: "주간 제품 회의",
            duration: 65,
            audioFileName: "test.wav",
            speakers: [speaker],
            segments: [segment],
            notes: "핵심 결정사항 정리",
            status: .completed
        )

        let md = TranscriptExporter.export(meeting, format: .markdown)
        XCTAssertTrue(md.contains("# 주간 제품 회의"))
        XCTAssertTrue(md.contains("## 핵심 하이라이트"))
        XCTAssertTrue(md.contains("**김민수** `00:01` ★"))
        XCTAssertTrue(md.contains("핵심 결정사항 정리"))

        let srt = TranscriptExporter.export(meeting, format: .srt)
        XCTAssertTrue(srt.contains("00:00:01,500 --> 00:00:04,250"))
        XCTAssertTrue(srt.contains("[김민수] 회의를 시작합니다."))
    }

    func testSpeakerTalkStatsAndClosestSegmentMarker() {
        let s1 = SpeakerProfile(id: "A", displayName: "지영", colorIndex: 0)
        let s2 = SpeakerProfile(id: "B", displayName: "민호", colorIndex: 1)
        let segments = [
            TranscriptSegment(speakerID: "A", startTime: 0, endTime: 30, text: "발표 시작"),
            TranscriptSegment(speakerID: "B", startTime: 30, endTime: 40, text: "질문 있습니다")
        ]
        let meeting = Meeting(title: "리뷰", duration: 40, audioFileName: "a.wav", speakers: [s1, s2], segments: segments, status: .completed)
        let stats = meeting.speakerTalkStats()
        XCTAssertEqual(stats.count, 2)
        XCTAssertEqual(stats[0].speaker.id, "A")
        XCTAssertEqual(stats[0].ratio, 0.75, accuracy: 0.01)
        XCTAssertEqual(stats[1].ratio, 0.25, accuracy: 0.01)

        XCTAssertEqual(SoraViewModel.closestSegmentIndex(in: segments, to: 12.0), 0)
        XCTAssertEqual(SoraViewModel.closestSegmentIndex(in: segments, to: 34.0), 1)
    }

    func testLocalMeetingRepositoryRoundTrip() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("SoraTest-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let repo = LocalMeetingRepository(baseDirectory: tempDir)
        let meeting = Meeting(
            title: "테스트 회의",
            duration: 120,
            audioFileName: "sample.wav",
            status: .completed,
            isPinned: true,
            recordingMarkers: [15.0, 42.5]
        )
        try repo.saveMeetings([meeting])

        let loaded = repo.loadMeetings()
        XCTAssertEqual(loaded.count, 1)
        XCTAssertEqual(loaded.first?.title, "테스트 회의")
        XCTAssertEqual(loaded.first?.isPinned, true)
        XCTAssertEqual(loaded.first?.recordingMarkers, [15.0, 42.5])
    }

    func testTimeFormatter() {
        XCTAssertEqual(TimeFormatter.mmss(0), "00:00")
        XCTAssertEqual(TimeFormatter.mmss(75), "01:15")
        XCTAssertEqual(TimeFormatter.mmss(3661), "1:01:01")
        XCTAssertEqual(TimeFormatter.srtTimestamp(61.234), "00:01:01,234")
    }
}
