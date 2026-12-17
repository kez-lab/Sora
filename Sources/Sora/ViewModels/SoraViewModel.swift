import Foundation
import SwiftUI
import AppKit
import AVFoundation
import UniformTypeIdentifiers
import SoraCore

@MainActor
final class SoraViewModel: ObservableObject {
    // MARK: - Published State
    @Published var meetings: [Meeting] = []
    @Published var selectedMeetingID: UUID?
    @Published var searchQuery: String = ""
    @Published var sidebarFilter: SidebarMeetingFilter = .all
    @Published var selectedSpeakerFilterID: String?
    @Published var showBookmarkedOnly: Bool = false

    // Document UX State (Phase 1 & 2)
    @Published var layoutMode: SoraLayoutMode = .unified
    @Published var isDocumentSearchVisible: Bool = false
    @Published var inDocumentSearchQuery: String = ""
    @Published var currentSearchMatchIndex: Int = 0
    @Published var transcriptFontScale: Double = 1.0 {
        didSet {
            UserDefaults.standard.set(transcriptFontScale, forKey: "sora.transcriptFontScale")
        }
    }

    // Engine & System State (Phase 3 & 4)
    @Published var selectedModel: SoraModelVariant = .transcribe2_8bit
    @Published var selectedLanguage: SoraLanguage = .korean
    @Published var enableDiarization: Bool = true
    @Published var showFloatingHUD: Bool = true {
        didSet {
            UserDefaults.standard.set(showFloatingHUD, forKey: "sora.showFloatingHUD")
            if !showFloatingHUD {
                floatingHUD.close()
            } else if recorder.isRecording {
                floatingHUD.show(viewModel: self)
            }
        }
    }

    @Published var showModelManager: Bool = false
    @Published var showShortcutsHelp: Bool = false
    @Published var cachedModels: [CachedModelEntry] = []

    @Published var processingStage: ProcessingStage = .idle
    @Published var processingMeetingID: UUID?
    @Published var modelsReady: Bool = false
    @Published var bannerError: String?
    @Published var toastMessage: String?

    // Recording draft state
    @Published var activeRecordingMeetingID: UUID?
    @Published var liveNotesDraft: String = ""

    // Sub-controllers
    let recorder: AudioRecorder
    let player = AudioPlayer()
    let floatingHUD = FloatingRecorderPanelController()

    private let repository: any MeetingRepositoryProtocol
    private let pipeline: any MeetingPipelineProtocol
    private var activeTask: Task<Void, Never>?
    private var toastDismissWorkItem: DispatchWorkItem?

    init(
        repository: any MeetingRepositoryProtocol = LocalMeetingRepository(),
        pipeline: any MeetingPipelineProtocol = OnDeviceMeetingPipeline(),
        captureService: any AudioCaptureServiceProtocol = AVAudioCaptureService()
    ) {
        self.repository = repository
        self.pipeline = pipeline
        self.recorder = AudioRecorder(captureService: captureService)
        self.meetings = repository.loadMeetings()
        self.selectedMeetingID = meetings.first?.id

        if let savedScale = UserDefaults.standard.object(forKey: "sora.transcriptFontScale") as? Double {
            self.transcriptFontScale = max(0.85, min(1.4, savedScale))
        }
        if UserDefaults.standard.object(forKey: "sora.showFloatingHUD") != nil {
            self.showFloatingHUD = UserDefaults.standard.bool(forKey: "sora.showFloatingHUD")
        }

        refreshModelCacheStatus()
        if let first = selectedMeeting {
            player.load(url: repository.audioURL(for: first.audioFileName))
        }
    }

    // MARK: - Derived Properties
    var selectedMeeting: Meeting? {
        guard let id = selectedMeetingID else { return nil }
        return meetings.first(where: { $0.id == id })
    }

    var filteredMeetings: [Meeting] {
        let query = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return meetings.filter { meeting in
            switch sidebarFilter {
            case .all: break
            case .pinned:
                if !meeting.isPinned { return false }
            case .bookmarked:
                if meeting.bookmarkedCount == 0 { return false }
            }

            guard !query.isEmpty else { return true }
            if meeting.title.lowercased().contains(query) { return true }
            if meeting.notes.lowercased().contains(query) { return true }
            if meeting.speakers.contains(where: { $0.displayName.lowercased().contains(query) }) { return true }
            if meeting.segments.contains(where: { $0.text.lowercased().contains(query) }) { return true }
            return false
        }
    }

    var groupedMeetings: [(title: String, items: [Meeting])] {
        let calendar = Calendar.current
        let now = Date()
        var pinned: [Meeting] = []
        var today: [Meeting] = []
        var thisWeek: [Meeting] = []
        var earlier: [Meeting] = []

        for meeting in filteredMeetings {
            if meeting.isPinned && sidebarFilter == .all {
                pinned.append(meeting)
                continue
            }
            if calendar.isDateInToday(meeting.createdAt) {
                today.append(meeting)
            } else if let weekAgo = calendar.date(byAdding: .day, value: -7, to: now),
                      meeting.createdAt >= weekAgo {
                thisWeek.append(meeting)
            } else {
                earlier.append(meeting)
            }
        }

        var groups: [(String, [Meeting])] = []
        if !pinned.isEmpty { groups.append(("고정됨", pinned)) }
        if !today.isEmpty { groups.append(("오늘", today)) }
        if !thisWeek.isEmpty { groups.append(("최근 7일", thisWeek)) }
        if !earlier.isEmpty { groups.append(("이전 회의", earlier)) }
        return groups
    }

    /// Segments visible in the active document respecting speaker, bookmark, and search filters.
    func visibleSegments(for meeting: Meeting) -> [TranscriptSegment] {
        meeting.segments.filter { seg in
            if let filterID = selectedSpeakerFilterID, seg.speakerID != filterID {
                return false
            }
            if showBookmarkedOnly && !seg.isBookmarked {
                return false
            }
            return true
        }
    }

    /// Segment IDs matching `inDocumentSearchQuery` in current meeting.
    func searchMatchingSegmentIDs(for meeting: Meeting) -> [UUID] {
        let q = inDocumentSearchQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return [] }
        return visibleSegments(for: meeting)
            .filter { $0.text.lowercased().contains(q) || meeting.speaker(for: $0.speakerID).displayName.lowercased().contains(q) }
            .map(\.id)
    }

    func activeSearchMatchSegmentID(for meeting: Meeting) -> UUID? {
        let matches = searchMatchingSegmentIDs(for: meeting)
        guard !matches.isEmpty else { return nil }
        let safeIdx = ((currentSearchMatchIndex % matches.count) + matches.count) % matches.count
        return matches[safeIdx]
    }

    func stepDocumentSearch(delta: Int) {
        guard let meeting = selectedMeeting else { return }
        let matches = searchMatchingSegmentIDs(for: meeting)
        guard !matches.isEmpty else { return }
        currentSearchMatchIndex = ((currentSearchMatchIndex + delta) % matches.count + matches.count) % matches.count
    }

    func openDocumentSearch() {
        isDocumentSearchVisible = true
        currentSearchMatchIndex = 0
    }

    func closeDocumentSearch() {
        isDocumentSearchVisible = false
        inDocumentSearchQuery = ""
        currentSearchMatchIndex = 0
    }

    func selectMeeting(_ id: UUID?) {
        selectedMeetingID = id
        selectedSpeakerFilterID = nil
        showBookmarkedOnly = false
        currentSearchMatchIndex = 0
        if let meeting = selectedMeeting {
            let url = repository.audioURL(for: meeting.audioFileName)
            player.load(url: url)
        } else {
            player.stop()
        }
    }

    // MARK: - Playback & Keyboard Navigation
    func togglePlayback() {
        guard player.duration > 0 else { return }
        player.togglePlayPause()
    }

    func jumpToRelativeSegment(delta: Int) {
        guard let meeting = selectedMeeting else { return }
        let segs = visibleSegments(for: meeting)
        guard !segs.isEmpty else { return }

        let currentTime = player.currentTime
        let currentIdx = segs.firstIndex(where: { currentTime >= $0.startTime && currentTime <= max($0.endTime, $0.startTime + 0.4) })
            ?? segs.lastIndex(where: { $0.startTime <= currentTime })
            ?? 0

        let targetIdx = max(0, min(segs.count - 1, currentIdx + delta))
        player.seek(to: segs[targetIdx].startTime, autoPlay: player.isPlaying)
    }

    func adjustFontScale(delta: Double) {
        transcriptFontScale = max(0.85, min(1.4, (transcriptFontScale + delta * 100).rounded() / 100))
    }

    func resetFontScale() {
        transcriptFontScale = 1.0
    }

    // MARK: - Recording Flow
    func startNewRecording() {
        guard !recorder.isRecording else { return }
        bannerError = nil
        player.stop()

        let meetingID = UUID()
        let (fileName, url) = repository.makeNewRecordingURL(id: meetingID)
        let title = defaultMeetingTitle(for: Date())
        let meeting = Meeting(
            id: meetingID,
            title: title,
            createdAt: Date(),
            duration: 0,
            audioFileName: fileName,
            languageCode: selectedLanguage.rawValue,
            modelIdentifier: selectedModel.repoID,
            status: .recording
        )

        Task {
            do {
                try await recorder.startRecording(to: url)
                meetings.insert(meeting, at: 0)
                activeRecordingMeetingID = meetingID
                selectedMeetingID = meetingID
                liveNotesDraft = ""
                persist()
                if showFloatingHUD {
                    floatingHUD.show(viewModel: self)
                }
            } catch {
                bannerError = error.localizedDescription
            }
        }
    }

    func addRecordingBookmark() {
        guard recorder.isRecording, let meetingID = activeRecordingMeetingID else { return }
        let stamp = recorder.elapsedTime
        updateMeeting(id: meetingID) { meeting in
            meeting.recordingMarkers.append(stamp)
        }
        showToast("중요 시점 표시됨 (\(TimeFormatter.mmss(stamp)))")
    }

    func stopRecordingAndTranscribe() {
        guard let meetingID = activeRecordingMeetingID else { return }
        let notesSnapshot = liveNotesDraft

        Task {
            guard let result = await recorder.stopRecording() else { return }
            floatingHUD.close()
            activeRecordingMeetingID = nil
            updateMeeting(id: meetingID) { meeting in
                meeting.duration = result.duration
                meeting.notes = notesSnapshot
                meeting.status = .processing
            }
            player.load(url: result.url)
            runTranscription(for: meetingID)
        }
    }

    func cancelRecording() {
        guard let meetingID = activeRecordingMeetingID else { return }
        Task {
            _ = await recorder.stopRecording()
            floatingHUD.close()
            activeRecordingMeetingID = nil
            liveNotesDraft = ""
            deleteMeeting(meetingID)
            showToast("녹음이 취소되었습니다")
        }
    }

    func toggleBookmarkAtCurrentTime(for meeting: Meeting) {
        if let idx = Self.closestSegmentIndex(in: meeting.segments, to: player.currentTime) {
            let seg = meeting.segments[idx]
            toggleSegmentBookmark(meetingID: meeting.id, segmentID: seg.id)
            let isNowMarked = !seg.isBookmarked
            showToast(isNowMarked
                      ? "\(TimeFormatter.mmss(seg.startTime)) 발화를 표시했습니다"
                      : "\(TimeFormatter.mmss(seg.startTime)) 표시를 해제했습니다")
        } else {
            let stamp = player.currentTime
            updateMeeting(id: meeting.id) { m in
                m.recordingMarkers.append(stamp)
            }
            showToast("\(TimeFormatter.mmss(stamp)) 시점을 표시했습니다")
        }
    }

    func appendStampedNote(meetingID: UUID, timestamp: TimeInterval, text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let line = "[\(TimeFormatter.mmss(timestamp))] \(trimmed)"
        updateMeeting(id: meetingID) { m in
            if m.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                m.notes = line
            } else if m.notes.hasSuffix("\n") {
                m.notes += line
            } else {
                m.notes += "\n\(line)"
            }
        }
        showToast("\(TimeFormatter.mmss(timestamp))에 메모를 남겼습니다")
    }

    // MARK: - Audio Import Flow
    func importAudioFile() {
        let panel = NSOpenPanel()
        panel.title = "회의 오디오 파일 불러오기"
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.wav, .mpeg4Audio, .mp3, .aiff, .audio]

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }
        importAudioFile(from: sourceURL)
    }

    func importAudioFile(from sourceURL: URL) {
        bannerError = nil
        do {
            let (fileName, destURL) = try repository.importAudioFile(from: sourceURL)
            let audioFile = try? AVAudioFile(forReading: destURL)
            let duration: TimeInterval = {
                guard let af = audioFile, af.processingFormat.sampleRate > 0 else { return 0 }
                return Double(af.length) / af.processingFormat.sampleRate
            }()

            let title = sourceURL.deletingPathExtension().lastPathComponent
            let meeting = Meeting(
                title: title.isEmpty ? defaultMeetingTitle(for: Date()) : title,
                createdAt: Date(),
                duration: duration,
                audioFileName: fileName,
                languageCode: selectedLanguage.rawValue,
                modelIdentifier: selectedModel.repoID,
                status: .processing
            )

            meetings.insert(meeting, at: 0)
            selectedMeetingID = meeting.id
            persist()
            player.load(url: destURL)
            runTranscription(for: meeting.id)
        } catch {
            bannerError = "오디오 파일을 불러오지 못했습니다: \(error.localizedDescription)"
        }
    }

    // MARK: - Model Cache & Transcription Pipeline
    func refreshModelCacheStatus() {
        let scanned = ModelCacheService.scanAll()
        cachedModels = scanned
        let sttInstalled = scanned.first(where: { $0.variant == selectedModel })?.isInstalled ?? false
        let diarInstalled = scanned.first(where: { $0.id == "fluidaudio-diarizer" })?.isInstalled ?? false
        if sttInstalled && (!enableDiarization || diarInstalled) {
            modelsReady = true
        }
    }

    func deleteCachedModel(_ entry: CachedModelEntry) {
        do {
            try ModelCacheService.deleteCache(for: entry)
            refreshModelCacheStatus()
            if entry.variant == selectedModel {
                modelsReady = false
            }
            showToast("\(entry.title) 캐시가 삭제되었습니다")
        } catch {
            bannerError = "모델 캐시 삭제 실패: \(error.localizedDescription)"
        }
    }

    func preloadSelectedModels(variantOverride: SoraModelVariant? = nil) {
        guard !processingStage.isBusy else { return }
        bannerError = nil
        let model = variantOverride ?? selectedModel
        let diarization = enableDiarization

        activeTask = Task {
            do {
                try await pipeline.preloadModels(modelVariant: model, enableDiarization: diarization) { stage in
                    Task { @MainActor [weak self] in
                        self?.processingStage = stage
                    }
                }
                modelsReady = true
                processingStage = .idle
                refreshModelCacheStatus()
                showToast("온디바이스 모델 준비가 완료되었습니다")
            } catch {
                processingStage = .failed(error.localizedDescription)
                bannerError = error.localizedDescription
            }
        }
    }

    func runTranscription(for meetingID: UUID) {
        guard let meeting = meetings.first(where: { $0.id == meetingID }) else { return }
        let audioURL = repository.audioURL(for: meeting.audioFileName)
        guard FileManager.default.fileExists(atPath: audioURL.path) else {
            bannerError = "오디오 파일을 찾을 수 없습니다."
            return
        }

        activeTask?.cancel()
        bannerError = nil
        processingMeetingID = meetingID
        let model = selectedModel
        let language = selectedLanguage
        let diarization = enableDiarization

        updateMeeting(id: meetingID) { m in
            m.status = .processing
            m.errorMessage = nil
            m.modelIdentifier = model.repoID
            m.languageCode = language.rawValue
        }

        activeTask = Task {
            do {
                let result = try await pipeline.transcribeAndDiarize(
                    audioURL: audioURL,
                    modelVariant: model,
                    language: language,
                    enableDiarization: diarization
                ) { stage in
                    Task { @MainActor [weak self] in
                        self?.processingStage = stage
                    }
                }

                guard !Task.isCancelled else { return }

                modelsReady = true
                updateMeeting(id: meetingID) { m in
                    var finalSegments = result.segments
                    // Auto-bookmark segments closest to live recording markers (⌘M)
                    for marker in m.recordingMarkers {
                        if let targetIdx = Self.closestSegmentIndex(in: finalSegments, to: marker) {
                            finalSegments[targetIdx].isBookmarked = true
                        }
                    }
                    m.speakers = result.speakers
                    m.segments = finalSegments
                    if result.detectedDuration > 0 {
                        m.duration = result.detectedDuration
                    }
                    m.status = .completed
                    m.errorMessage = nil
                }
                processingStage = .completed
                processingMeetingID = nil
                refreshModelCacheStatus()
            } catch {
                guard !Task.isCancelled else { return }
                updateMeeting(id: meetingID) { m in
                    m.status = .failed
                    m.errorMessage = error.localizedDescription
                }
                processingStage = .failed(error.localizedDescription)
                processingMeetingID = nil
                bannerError = error.localizedDescription
            }
        }
    }

    func cancelProcessing() {
        activeTask?.cancel()
        activeTask = nil
        if let id = processingMeetingID {
            updateMeeting(id: id) { m in
                if m.status == .processing {
                    m.status = m.segments.isEmpty ? .recorded : .completed
                }
            }
        }
        processingMeetingID = nil
        processingStage = .idle
    }

    // MARK: - Editing, Diarization Correction & Management
    func updateMeetingTitle(_ id: UUID, title: String) {
        updateMeeting(id: id) { $0.title = title }
    }

    func updateMeetingNotes(_ id: UUID, notes: String) {
        updateMeeting(id: id) { $0.notes = notes }
    }

    func appendTimestampToNotes(meetingID: UUID, timestamp: TimeInterval) {
        let prefix = "[\(TimeFormatter.mmss(timestamp))] "
        updateMeeting(id: meetingID) { m in
            if m.notes.isEmpty {
                m.notes = prefix
            } else if m.notes.hasSuffix("\n") {
                m.notes += prefix
            } else {
                m.notes += "\n\(prefix)"
            }
        }
    }

    func togglePinMeeting(_ id: UUID) {
        updateMeeting(id: id) { $0.isPinned.toggle() }
    }

    func renameSpeaker(meetingID: UUID, speakerID: String, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.speakers.firstIndex(where: { $0.id == speakerID }) {
                meeting.speakers[idx].displayName = trimmed
            }
        }
    }

    func recolorSpeaker(meetingID: UUID, speakerID: String, colorIndex: Int) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.speakers.firstIndex(where: { $0.id == speakerID }) {
                meeting.speakers[idx].colorIndex = colorIndex
            }
        }
    }

    func reassignSegmentSpeaker(meetingID: UUID, segmentID: UUID, toSpeakerID: String) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].speakerID = toSpeakerID
            }
        }
    }

    func createSpeakerAndAssign(meetingID: UUID, segmentID: UUID, name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        updateMeeting(id: meetingID) { meeting in
            let nextColor = meeting.speakers.count % SoraTheme.speakerPalette.count
            let newID = "SPK_CUSTOM_\(UUID().uuidString.prefix(6))"
            meeting.speakers.append(SpeakerProfile(id: newID, displayName: trimmed, colorIndex: nextColor))
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].speakerID = newID
            }
        }
    }

    func toggleSegmentBookmark(meetingID: UUID, segmentID: UUID) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].isBookmarked.toggle()
            }
        }
    }

    func mergeSegmentWithPrevious(meetingID: UUID, segmentID: UUID) {
        updateMeeting(id: meetingID) { meeting in
            guard let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }), idx > 0 else { return }
            let current = meeting.segments[idx]
            meeting.segments[idx - 1].text += " " + current.text
            meeting.segments[idx - 1].endTime = max(meeting.segments[idx - 1].endTime, current.endTime)
            meeting.segments[idx - 1].isBookmarked = meeting.segments[idx - 1].isBookmarked || current.isBookmarked
            meeting.segments.remove(at: idx)
        }
        showToast("이전 발화와 병합되었습니다")
    }

    func updateSegmentText(meetingID: UUID, segmentID: UUID, newText: String) {
        updateMeeting(id: meetingID) { meeting in
            if let idx = meeting.segments.firstIndex(where: { $0.id == segmentID }) {
                meeting.segments[idx].text = newText
            }
        }
    }

    func copySegmentToClipboard(meeting: Meeting, segment: TranscriptSegment) {
        let speakerName = meeting.speaker(for: segment.speakerID).displayName
        let text = "[\(TimeFormatter.mmss(segment.startTime))] \(speakerName): \(segment.text)"
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        showToast("발화 내용이 복사되었습니다")
    }

    func deleteMeeting(_ id: UUID) {
        guard let idx = meetings.firstIndex(where: { $0.id == id }) else { return }
        let removed = meetings.remove(at: idx)
        repository.deleteAudio(for: removed)
        if selectedMeetingID == id {
            selectedMeetingID = meetings.first?.id
            if let next = selectedMeeting {
                player.load(url: repository.audioURL(for: next.audioFileName))
            } else {
                player.stop()
            }
        }
        persist()
    }

    func exportMeeting(_ meeting: Meeting, format: TranscriptExportFormat) {
        let content = TranscriptExporter.export(meeting, format: format)
        let panel = NSSavePanel()
        panel.title = "회의록 내보내기"
        let safeTitle = meeting.title.replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(safeTitle).\(format.rawValue)"

        if panel.runModal() == .OK, let url = panel.url {
            do {
                try content.write(to: url, atomically: true, encoding: .utf8)
                showToast("\(format.label) 내보내기 완료")
            } catch {
                bannerError = "파일 저장에 실패했습니다: \(error.localizedDescription)"
            }
        }
    }

    func copyTranscriptToClipboard(_ meeting: Meeting) {
        let content = TranscriptExporter.export(meeting, format: .markdown)
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(content, forType: .string)
        showToast("Markdown 회의록이 클립보드에 복사되었습니다")
    }

    func showToast(_ message: String) {
        toastDismissWorkItem?.cancel()
        toastMessage = message
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                self?.toastMessage = nil
            }
        }
        toastDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2, execute: work)
    }

    // MARK: - Helpers
    private func updateMeeting(id: UUID, mutate: (inout Meeting) -> Void) {
        guard let idx = meetings.firstIndex(where: { $0.id == id }) else { return }
        mutate(&meetings[idx])
        persist()
    }

    private func persist() {
        try? repository.saveMeetings(meetings)
    }

    private func defaultMeetingTitle(for date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ko_KR")
        formatter.dateFormat = "M월 d일 HH:mm 회의"
        return formatter.string(from: date)
    }

    nonisolated static func closestSegmentIndex(in segments: [TranscriptSegment], to timestamp: TimeInterval) -> Int? {
        guard !segments.isEmpty else { return nil }
        if let containing = segments.firstIndex(where: { timestamp >= $0.startTime && timestamp <= $0.endTime }) {
            return containing
        }
        return segments.enumerated().min { a, b in
            let distA = min(abs(a.element.startTime - timestamp), abs(a.element.endTime - timestamp))
            let distB = min(abs(b.element.startTime - timestamp), abs(b.element.endTime - timestamp))
            return distA < distB
        }?.offset
    }
}
