# Sora

<p align="left">
  <a href="README.md">English</a> · <strong>한국어</strong> · <a href="https://kez-lab.github.io/Sora/">소개 페이지</a>
</p>

> Apple Silicon(macOS 15+) 전용 **100% 온디바이스 회의 녹음 · 전사 · 화자 분리** 네이티브 SwiftUI 앱.  
> 클라우드 전송 없이 Metal GPU(MLX)와 Apple Neural Engine(CoreML)로 모든 처리를 Mac 안에서 끝냅니다.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/sora-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/sora-light.png" />
    <img alt="Sora macOS 워크스페이스" src="docs/images/sora-light.png" width="100%" />
  </picture>
</p>

## 주요 기능

- **100% 온디바이스 처리**: 오디오·전사문·메모를 외부 서버로 전송하지 않으며 모든 데이터는 로컬(`~/Library/Application Support/Sora`)에만 저장됩니다.
- **하드웨어 분산 가속**:
  - **STT (Metal GPU / MLX)**: `Cohere Transcribe 2` (`2B 8-bit` / `Nano 450M`)
  - **화자 분리 (Apple Neural Engine / CoreML)**: `FluidAudio` (Pyannote CoreML)
- **녹음 & 가져오기**:
  - 실시간 파형 녹음, 메뉴바(`MenuBarExtra`) 제어, 플로팅 녹음 HUD(`⌥⌘F`), 녹음 중 북마크 마커(`⌘M`) 및 타임스탬프 메모
  - **오디오 파일 드래그 앤 드롭** (`wav`, `m4a`, `mp3`, `aiff`, `caf`, `aac`, `flac`) 및 다중 파일 순차 전사 큐, Finder "다음으로 열기" 지원
- **날짜별 보관함 · 월간 캘린더 · 날짜 변경**:
  - 사이드바 자동 날짜별 카테고리(`오늘`, `어제`, `12월 20일 (일)`…), 전체 / 고정 / 표시됨 필터 및 통합 검색
  - **전체 회의 기록 모아보기(`⇧⌘A`)** 와 **월간 캘린더 보기(`⇧⌘C`)** 로 모든 회의를 날짜별로 한눈에 탐색
  - **회의 날짜 및 시간 변경(`⌥⌘D`)**: 헤더 날짜 클릭, 정보 팝오버, 보관함 카드, 사이드바 및 캘린더 우클릭 메뉴에서 즉시 수정
- **전사문 검토 & 편집**:
  - 파형 타임라인 스크러버 + 타임스탬프 싱크 재생(`1.0x` ~ `2.0x`), 자동 따라가기, 표시와 메모 인스펙터
  - **회의 제목 인라인 변경(`⇧⌘R`)**, **화자 구분 없이 보기(`⇧⌘S`)**, 문서 내 검색(`⌘F`), 화자 이름·색상 편집 및 병합, 세그먼트 북마크
  - `Markdown (.md)` · `SRT (.srt)` · `TXT (.txt)` 내보내기
- **설정(`⌘,`) & 모델 캐시 관리**:
  - 전사 모델·언어·화자 자동 분리·마이크 입력 장치·글자 크기·로컬 저장소 탐색기 연동

<details>
<summary>미리보기: 전체 월간 캘린더 & 화자 없이 보기</summary>
<p align="center">
  <img alt="Sora 전체 월간 캘린더 보기" src="docs/images/sora-calendar-dark.png" width="100%" />
</p>
<p align="center">
  <img alt="Sora 사이드바 캘린더와 화자 없이 보기" src="docs/images/sora-calendar-speakerless.png" width="100%" />
</p>
</details>

## 요구 사양

- **Apple Silicon Mac** (M1 이상)
- **macOS 15.0 (Sequoia)** 이상
- **Xcode 16.0+** (`.app` 번들 패키징 및 MLX Metal 셰이더 `mlx.metallib` 컴파일 시 필요)
- 최초 전사 실행 시 Hugging Face에서 온디바이스 모델을 1회 다운로드합니다 (`Nano 450M` 약 620 MB / `2B 8-bit` 약 2.4 GB).

## 빠른 시작 (빌드 및 실행)

MLX Metal 셰이더(`default.metallib`)와 앱 아이콘(`AppIcon.icns`)을 포함한 Release `.app` 번들을 생성합니다.

```bash
git clone https://github.com/kez-lab/Sora.git
cd Sora
./scripts/build_app.sh
open dist/Sora.app
```

> 로컬 빌드는 Ad-hoc 서명(`codesign --sign -`)으로 패키징되므로 첫 실행 시 마이크 접근 권한 허용이 필요합니다.

## 테스트

단위 테스트는 Mock 엔진을 사용하므로 모델 다운로드 없이 즉시 실행할 수 있습니다.

```bash
swift test
```

라이트/다크 UI 스냅샷 PNG를 헤드리스로 렌더링해 확인하려면:

```bash
SORA_SNAPSHOTS=/tmp/sora-snapshots swift test --filter testWorkspaceSnapshots
```

## 프로젝트 구조

`SoraCore`(프로토콜 기반 온디바이스 코어 라이브러리)와 `Sora`(macOS SwiftUI 앱) 두 개의 SwiftPM 타깃으로 분리되어 있습니다.

```text
Sora/
├── Sources/
│   ├── SoraCore/                 # 플랫폼 비의존 코어 라이브러리
│   │   ├── Domain/               # Meeting, SpeakerProfile, TranscriptSegment, 모델/언어 열거형
│   │   ├── Protocols/            # 녹음 · STT · 화자 분리 · 파이프라인 · 저장소 프로토콜
│   │   ├── Engines/              # AVAudioEngine, Cohere MLX STT, FluidAudio CoreML Diarizer
│   │   ├── Processing/           # TranscriptAligner, Markdown/SRT/TXT Exporter
│   │   └── Storage/              # LocalMeetingRepository, ModelCacheService
│   └── Sora/                     # 네이티브 macOS SwiftUI 앱
│       ├── App/                  # @main 진입점 및 macOS 메뉴 단축키
│       ├── Design/               # 라이트/다크 적응형 디자인 시스템 (SoraTheme)
│       ├── Models/               # UI 전용 파생 모델
│       ├── Services/             # AudioRecorder, AudioPlayer (파형 피크 추출)
│       ├── ViewModels/           # SoraViewModel (+Recording, +Import, +Transcription, +Editing)
│       └── Views/
│           ├── Main/             # NavigationSplitView 셸 & 드래그 앤 드롭 오버레이
│           ├── Sidebar/          # 보관함 사이드바 & 월간 캘린더
│           ├── Detail/           # 회의 상세 (+Transcript, +Inspector, +PlaybackDeck, +LiveAndStates) & 전체 캘린더
│           ├── Sheets/           # 설정, 날짜 변경, 모델 관리자, 단축키 안내
│           ├── MenuBar/          # 메뉴바 컨트롤 & 플로팅 녹음 HUD
│           └── Components/       # 파형 스크러버 & 실시간 파형 뷰
├── Tests/SoraTests/              # SoraCoreTests, SoraAppTests (+ 헤드리스 스냅샷)
├── scripts/                      # build_app.sh, generate_icon.swift
└── docs/                         # GitHub Pages 소개 웹사이트 & 스크린샷
```

## 주요 단축키

| 단축키 | 동작 |
| :--- | :--- |
| `⌘R` | 녹음 시작 / 종료 및 전사 |
| `⌘I` | 오디오 파일 불러오기 |
| `⌘M` | 현재 시점 북마크 마커 |
| `⌘J` | 현재 재생 시각에 메모 남기기 |
| `⌘F` | 전사문 내 검색 |
| `⇧⌘R` | 회의 제목 변경 |
| `⌥⌘D` | 회의 날짜 및 시간 변경 |
| `⇧⌘S` | 화자 구분 없이 보기 전환 |
| `⌥⌘C` | 사이드바 캘린더 열기 / 닫기 |
| `⇧⌘A` | 전체 회의 기록 모아보기 열기 / 닫기 |
| `⇧⌘C` | 전체 월간 캘린더 보기 열기 / 닫기 |
| `⌥⌘I` | 표시와 메모 인스펙터 열기 / 닫기 |
| `⌘,` | 설정 열기 |

## 기여하기 & 라이선스

- 기여 방법은 [CONTRIBUTING.md](CONTRIBUTING.md)를 참고해 주세요.
- 본 프로젝트는 [MIT License](LICENSE)로 배포됩니다.
- 사용된 오픈소스 패키지 및 온디바이스 모델의 라이선스·출처 표기는 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md)를 확인해 주세요.
