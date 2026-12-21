# Contributing to Sora

Thank you for your interest in contributing to **Sora**!

## Requirements

- **Apple Silicon Mac** (M1 or newer)
- **macOS 15.0+**
- **Xcode 16.0+** (required for `xcodebuild` and compiling MLX Metal shaders when packaging `.app`)
- **Swift 6.0+**

## Local Development

```bash
# Run unit tests (uses mocked capture/transcription/diarization engines; no model download required)
swift test

# Render headless SwiftUI snapshot PNGs for visual inspection
SORA_SNAPSHOTS=/tmp/sora-snapshots swift test --filter testWorkspaceSnapshots

# Build and launch the Release .app bundle (includes MLX Metal shaders & AppIcon.icns)
./scripts/build_app.sh
open dist/Sora.app
```

## Architecture Overview

- `Sources/SoraCore/` — Platform-agnostic SwiftPM library target containing domain models, protocol abstractions (`AudioCaptureServiceProtocol`, `SpeechTranscriptionEngineProtocol`, `SpeakerDiarizationEngineProtocol`, `MeetingPipelineProtocol`, `MeetingRepositoryProtocol`), on-device engines, alignment/export utilities, and JSON/WAV local storage.
- `Sources/Sora/` — Native SwiftUI macOS application organized by role:
  - `App/` — `@main` entry point and macOS menu commands
  - `Design/` — Adaptive light/dark design tokens (`SoraTheme`)
  - `Models/` — UI-specific presentation models
  - `Services/` — `AudioRecorder` and `AudioPlayer`
  - `ViewModels/` — `SoraViewModel` split by concern (`Recording`, `Import`, `Transcription`, `Editing`)
  - `Views/` — Grouped into `Main/`, `Sidebar/`, `Detail/`, `Sheets/`, `MenuBar/`, and `Components/`
- `Tests/SoraTests/` — Unit tests for `SoraCore` (`SoraCoreTests.swift`) and `Sora` app behaviors + headless snapshots (`SoraAppTests.swift`).

## Pull Request Guidelines

1. Keep `SoraCore` decoupled from SwiftUI/AppKit UI concerns.
2. Add or update unit tests in `Tests/SoraTests/` for behavioral changes.
3. Run `swift test` before opening a PR (and `./scripts/build_app.sh` if modifying resources, shaders, or app packaging).
4. Keep UI changes verified in both Light and Dark appearances.
