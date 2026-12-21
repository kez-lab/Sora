import Foundation
import SoraCore

extension SoraViewModel {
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
        pendingTranscriptionIDs.removeAll { $0 == meetingID }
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
                processNextPendingTranscription()
            } catch {
                guard !Task.isCancelled else { return }
                updateMeeting(id: meetingID) { m in
                    m.status = .failed
                    m.errorMessage = error.localizedDescription
                }
                processingStage = .failed(error.localizedDescription)
                processingMeetingID = nil
                bannerError = error.localizedDescription
                processNextPendingTranscription()
            }
        }
    }

    func processNextPendingTranscription() {
        while !pendingTranscriptionIDs.isEmpty {
            let nextID = pendingTranscriptionIDs.removeFirst()
            if let meeting = meetings.first(where: { $0.id == nextID }), meeting.status == .processing {
                runTranscription(for: nextID)
                return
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
        processNextPendingTranscription()
    }

}
