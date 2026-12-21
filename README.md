# Sora

<p align="left">
  <strong>English</strong> · <a href="README.ko.md">한국어</a> · <a href="https://kez-lab.github.io/Sora/">Website</a>
</p>

> **100% on-device macOS meeting recorder, transcriber, and speaker diarization app for Apple Silicon.**  
> Zero cloud uploads. Hardware-split acceleration across Metal GPU (MLX) and Apple Neural Engine (CoreML).

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/sora-dark.png" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/sora-light.png" />
    <img alt="Sora macOS workspace" src="docs/images/sora-light.png" width="100%" />
  </picture>
</p>

## Highlights

- **100% On-Device Privacy**: Audio recordings, transcripts, and notes never leave your Mac. All files stay in `~/Library/Application Support/Sora`.
- **Hardware-Split Apple Silicon Pipeline**:
  - **Speech-to-Text (Metal GPU / MLX)**: `Cohere Transcribe 2` (`2B 8-bit` or `Nano 450M`)
  - **Speaker Diarization (Apple Neural Engine / CoreML)**: `FluidAudio` (Pyannote CoreML)
- **Capture & Import**:
  - Live waveform recording, macOS menu bar controller (`MenuBarExtra`), draggable floating HUD (`⌥⌘F`), live bookmark markers (`⌘M`), and timestamped notes
  - **Drag & Drop Audio Import** (`wav`, `m4a`, `mp3`, `aiff`, `caf`, `aac`, `flac`) with a sequential multi-file transcription queue and Finder "Open With" support
- **Library, Date Archive, Calendar & Date Editing**:
  - Sidebar grouped by each calendar date (`Today`, `Yesterday`, `Dec 20`, …), All / Pinned / Bookmarked filters, and unified full-text search
  - Dedicated **Meetings Archive (`⇧⌘A`)** and **Full Monthly Calendar (`⇧⌘C`)** showing every recording directly on its date cell
  - **Edit Meeting Date & Time (`⌥⌘D`)** inline from the meeting header, info popover, archive card, sidebar, or calendar context menu
- **Focused Transcript Review & Export**:
  - Acoustic waveform timeline scrubber with synced playback (`1.0x` to `2.0x`), auto-follow scroll, and a dedicated Bookmarks & Notes inspector
  - Inline title editing (`⇧⌘R`), **Speakerless Reading Mode (`⇧⌘S`)**, in-document search (`⌘F`), speaker renaming/recoloring/merging, and segment bookmarks
  - Export to `Markdown (.md)`, `SRT (.srt)`, or `TXT (.txt)`
- **Settings (`⌘,`) & Model Cache Manager**:
  - Switch models, language, automatic diarization, microphone input device, transcript font scale, and inspect/clear local model caches

<details>
<summary>Preview: Full Monthly Calendar & Speakerless Mode</summary>
<p align="center">
  <img alt="Sora full monthly calendar view" src="docs/images/sora-calendar-dark.png" width="100%" />
</p>
<p align="center">
  <img alt="Sora sidebar calendar and speakerless transcript view" src="docs/images/sora-calendar-speakerless.png" width="100%" />
</p>
</details>

## Requirements

- **Apple Silicon Mac** (M1 or later)
- **macOS 15.0 (Sequoia)** or later
- **Xcode 16.0+** (required for `xcodebuild` and compiling MLX Metal shaders `mlx.metallib`)
- On first transcription, Sora downloads the selected on-device model once from Hugging Face (`Nano 450M` ~620 MB / `2B 8-bit` ~2.4 GB).

## Quick Start

Build and launch the Release `.app` bundle (includes MLX Metal shaders and `AppIcon.icns`):

```bash
git clone https://github.com/kez-lab/Sora.git
cd Sora
./scripts/build_app.sh
open dist/Sora.app
```

> Local builds are ad-hoc signed (`codesign --sign -`). Grant microphone permission on first launch when prompted.

## Testing

Unit tests run against mock engines and require no model downloads:

```bash
swift test
```

To render headless Light & Dark SwiftUI UI snapshots for visual QA:

```bash
SORA_SNAPSHOTS=/tmp/sora-snapshots swift test --filter testWorkspaceSnapshots
```

## Project Structure

Sora is split into two SwiftPM targets: `SoraCore` (protocol-driven core library) and `Sora` (native SwiftUI macOS app).

```text
Sora/
├── Sources/
│   ├── SoraCore/                 # Platform-independent core library
│   │   ├── Domain/               # Meeting, SpeakerProfile, TranscriptSegment, model/language enums
│   │   ├── Protocols/            # Capture, STT, diarization, pipeline, repository protocols
│   │   ├── Engines/              # AVAudioEngine, Cohere MLX STT, FluidAudio CoreML diarizer
│   │   ├── Processing/           # TranscriptAligner, Markdown/SRT/TXT Exporter
│   │   └── Storage/              # LocalMeetingRepository, ModelCacheService
│   └── Sora/                     # Native macOS SwiftUI app
│       ├── App/                  # @main entry point and macOS menu commands
│       ├── Design/               # Adaptive Light/Dark design tokens (SoraTheme)
│       ├── Models/               # UI-specific presentation models
│       ├── Services/             # AudioRecorder, AudioPlayer (waveform peak extraction)
│       ├── ViewModels/           # SoraViewModel (+Recording, +Import, +Transcription, +Editing)
│       └── Views/
│           ├── Main/             # NavigationSplitView shell & drag-and-drop overlay
│           ├── Sidebar/          # Library sidebar & compact month calendar
│           ├── Detail/           # Meeting detail (+Transcript, +Inspector, +PlaybackDeck, +LiveAndStates) & full calendar
│           ├── Sheets/           # Settings, date editor, model manager, keyboard shortcuts
│           ├── MenuBar/          # MenuBarExtra controls & floating HUD
│           └── Components/       # Waveform timeline scrubber & live waveform view
├── Tests/SoraTests/              # SoraCoreTests, SoraAppTests (+ headless UI snapshots)
├── scripts/                      # build_app.sh, generate_icon.swift
└── docs/                         # GitHub Pages website & screenshots
```

## Keyboard Shortcuts

| Shortcut | Action |
| :--- | :--- |
| `⌘R` | Start / stop recording and transcribe |
| `⌘I` | Import audio files |
| `⌘M` | Add bookmark marker / toggle segment bookmark |
| `⌘J` | Add timestamped note at current playback time |
| `⌘F` | Search within current transcript |
| `⇧⌘R` | Rename current meeting |
| `⌥⌘D` | Change meeting date & time |
| `⇧⌘S` | Toggle speakerless transcript mode |
| `⌥⌘C` | Toggle sidebar calendar |
| `⇧⌘A` | Toggle date-categorized meetings archive |
| `⇧⌘C` | Toggle full monthly calendar view |
| `⌥⌘I` | Toggle bookmarks & notes inspector |
| `⌘,` | Open Settings |

## Contributing & License

- See [CONTRIBUTING.md](CONTRIBUTING.md) for development setup and PR guidelines.
- Licensed under the [MIT License](LICENSE).
- See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for third-party SDK and on-device model licenses and attributions.
