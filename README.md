# Sora

Apple Silicon(macOS 15+) 전용 **100% 온디바이스 회의실 녹음 · 전사 · 화자 분리** 네이티브 앱.

## 아키텍처 (`SoraCore` + `Sora`)

음성 녹음·STT·화자 분리·파이프라인·저장소를 SwiftPM 라이브러리 타깃 **`SoraCore`** 로 분리하고, 모든 엔진을 프로토콜 인터페이스로 추상화해 교체·단위 테스트가 가능하도록 구성했습니다.

- **`SoraCore` (`Sources/SoraCore/`)**
  - **Protocols**:
    - `AudioCaptureServiceProtocol` (`Protocols/AudioRecordingProtocol.swift`) — 입력 장치 조회·권한·실시간 녹음·레벨 스트림
    - `SpeechTranscriptionEngineProtocol` (`Protocols/SpeechTranscriptionProtocol.swift`) — 온디바이스 STT 모델 로드·전사·언로드
    - `SpeakerDiarizationEngineProtocol` & `AudioResamplerProtocol` (`Protocols/SpeakerDiarizationProtocol.swift`) — 화자 분리·리샘플링
    - `MeetingPipelineProtocol` & `MeetingRepositoryProtocol` (`Protocols/MeetingPipelineProtocol.swift`) — E2E 처리 파이프라인·로컬 영속 저장소
  - **Default On-Device Engines**:
    - `AVAudioCaptureService` (CoreAudio + `AVAudioEngine` 16 kHz mono WAV)
    - `CohereMLXTranscriptionEngine` (`Cohere Transcribe 2` — MLX / Metal GPU, `2B 8-bit` / `Nano 450M`)
    - `FluidAudioDiarizationEngine` & `FluidAudioResampler` (CoreML / Apple Neural Engine)
    - `OnDeviceMeetingPipeline` (주입된 프로토콜 기반 조합 파이프라인)
  - **Domain / Processing / Storage**:
    - `MeetingModels`, `TranscriptAligner`, `TranscriptExporter`, `LocalMeetingRepository`, `ModelCacheService`
- **`Sora` (`Sources/Sora/`)**
  - 네이티브 SwiftUI macOS 앱 (소라고동 브랜드 마크 & 앱 아이콘, 플로팅 녹음 HUD, 화자 타임라인 스크러버, `⌘F` 문서 검색·하이라이트, 화자별 발화 비율·색상/이름 편집·병합, 분할/통합/전사집중 레이아웃, 온디바이스 모델 캐시 관리자)

## 주요 특징
- **100% 온디바이스 처리**: 외부 서버로 오디오·회의록을 전송하지 않습니다.
- **하드웨어 분산 가속**: STT(Metal GPU / MLX) + 화자 분리(Apple Neural Engine / CoreML).
- **회의 워크플로우**:
  - 메뉴바(`MenuBarExtra`) & 드래그 가능한 플로팅 녹음 HUD (`⌥⌘F`) + 녹음 중 북마크 마커(`⌘M`)
  - 화자 색상 타임라인 스크러버 및 타임스탬프 싱크 재생 (`1.0x ~ 2.0x`)
  - 세그먼트 인라인 편집 · 화자 재할당 · 이전 세그먼트 병합 · `★` 하이라이트
  - `Markdown(.md)` · `SRT(.srt)` · `TXT(.txt)` 내보내기 및 오디오 파일 드래그 앤 드롭 가져오기
- **상용화 가능**: 핵심 모델·SDK 모두 Apache 2.0 / MIT 기반.

## 빌드 및 `.app` 패키징

> MLX Metal 셰이더(`default.metallib`)와 소라고동 앱 아이콘(`AppIcon.icns`)을 포함해 macOS `.app` 번들을 생성하려면 `build_app.sh`를 실행하세요.

```bash
./scripts/build_app.sh
open dist/Sora.app
```

## 테스트

```bash
swift test
```
