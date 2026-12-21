const translations = {
  en: {
    page_title: "Sora | On-device macOS meeting recorder for Apple Silicon",
    nav_workspace: "Workspace",
    nav_architecture: "Architecture",
    nav_capabilities: "Capabilities",
    nav_install: "Quick start",
    hero_title: "Private meeting transcripts for Apple Silicon.",
    hero_sub:
      "Record, transcribe, and separate speakers completely offline with Metal GPU and Apple Neural Engine.",
    hero_cta: "Get Sora on GitHub",
    tab_studio: "Transcript & waveform",
    tab_calendar: "Monthly calendar",
    tab_archive: "Date archive",
    tab_light: "Light studio",
    arch_title: "Two Apple Silicon engines working in parallel",
    arch_body:
      "Sora splits heavy speech recognition and speaker separation across separate hardware blocks so long meetings finish quickly without leaving your Mac.",
    fact_stt_dt: "Speech recognition",
    fact_stt_dd: "Cohere Transcribe 2 running on Metal GPU through MLX",
    fact_diar_dt: "Speaker diarization",
    fact_diar_dd: "FluidAudio Pyannote CoreML running on Apple Neural Engine",
    fact_store_dt: "Local storage",
    fact_store_dd: "Plain JSON transcripts and 16 kHz WAV audio in Application Support",
    pipe_input_label: "Audio capture & drop queue",
    pipe_mlx_meta: "Cohere Transcribe 2 (2B 8-bit / Nano 450M)",
    pipe_ane_meta: "FluidAudio speaker segmentation & embeddings",
    pipe_output_label: "Aligned transcript & local archive",
    cap_title: "Designed for how you actually review meetings",
    cap_sub:
      "Every control stays close to the audio timeline, from live capture to organizing weeks of recordings.",
    cap1_title: "Calendar and date-categorized archive",
    cap1_body:
      "Browse recordings grouped by each calendar day or switch to the full monthly calendar to see every session directly on its date. Change any meeting date and time inline whenever you import older audio.",
    cap2_title: "Drop multiple audio files anywhere",
    cap2_body:
      "Drag WAV, M4A, MP3, AIFF, CAF, AAC, or FLAC files onto the Sora window or open them from Finder. Files queue and transcribe sequentially without interrupting playback.",
    cap3_title: "Clean reading with optional speaker labels",
    cap3_body:
      "Inspect utterances alongside acoustic waveform peaks, lock timestamped notes on your first keystroke, rename meetings inline, or toggle speakerless reading mode with a single shortcut.",
    cap4_title: "Open source and built on clean Swift protocols",
    cap4_body:
      "SoraCore decouples capture, transcription, diarization, and storage behind Swift 6 protocols. Swap engines, run mock-backed unit tests without downloading models, and export clean Markdown or SRT files.",
    install_title: "Build locally in under a minute",
    install_body:
      "Requires an Apple Silicon Mac running macOS 15 or later with Xcode 16+. The packaging script compiles MLX Metal shaders and creates a standalone app bundle.",
    install_cta: "View source on GitHub",
    copy_btn: "Copy",
    copied_btn: "Copied",
    footer_note: "MIT License · 100% on-device macOS app",
    footer_notices: "Third-party notices",
    footer_contributing: "Contributing",
    window_titles: {
      studio: "Sora · On-Device Meeting Studio",
      calendar: "Sora · Monthly Meeting Calendar",
      archive: "Sora · Date-Categorized Archive",
      light: "Sora · Light Studio Appearance",
    },
  },
  ko: {
    page_title: "Sora | Apple Silicon 온디바이스 macOS 회의 녹음·전사 앱",
    nav_workspace: "워크스페이스",
    nav_architecture: "아키텍처",
    nav_capabilities: "주요 기능",
    nav_install: "빠른 시작",
    hero_title: "Apple Silicon을 위한 100% 온디바이스 회의록.",
    hero_sub:
      "외부 서버 전송 없이 Metal GPU와 Apple Neural Engine으로 녹음부터 전사, 화자 분리까지 Mac 안에서 끝냅니다.",
    hero_cta: "GitHub에서 Sora 받기",
    tab_studio: "전사문과 파형",
    tab_calendar: "월간 캘린더",
    tab_archive: "날짜별 보관함",
    tab_light: "라이트 스튜디오",
    arch_title: "두 개의 Apple Silicon 엔진이 나란히 일합니다",
    arch_body:
      "Sora는 무거운 음성 인식과 화자 분리를 서로 다른 하드웨어 블록에 분산해 긴 회의도 외부 전송 없이 Mac 안에서 빠르게 처리합니다.",
    fact_stt_dt: "음성 인식 (STT)",
    fact_stt_dd: "Metal GPU(MLX)에서 구동되는 Cohere Transcribe 2",
    fact_diar_dt: "화자 분리",
    fact_diar_dd: "Apple Neural Engine(CoreML) 기반 FluidAudio Pyannote",
    fact_store_dt: "로컬 저장소",
    fact_store_dd: "Application Support 폴더에 JSON 회의록과 16 kHz WAV 보관",
    pipe_input_label: "오디오 녹음 및 드래그 앤 드롭 큐",
    pipe_mlx_meta: "Cohere Transcribe 2 (2B 8-bit / Nano 450M)",
    pipe_ane_meta: "FluidAudio 화자 구간 분리 및 임베딩",
    pipe_output_label: "정렬된 전사문과 로컬 회의 보관함",
    cap_title: "회의록을 실제로 다시 읽는 흐름에 맞췄습니다",
    cap_sub:
      "실시간 녹음부터 날짜별 기록 정리까지, 모든 도구가 오디오 타임라인 가까이에 놓여 있습니다.",
    cap1_title: "월간 캘린더와 날짜별 회의 보관함",
    cap1_body:
      "모든 회의가 기록된 날짜별로 자동 분류되며, 전체 월간 캘린더에서 날짜 칸마다 개별 녹음을 바로 확인할 수 있습니다. 예전 녹음 파일을 가져온 뒤 날짜와 시간도 즉시 수정할 수 있습니다.",
    cap2_title: "여러 오디오 파일을 한 번에 드래그 앤 드롭",
    cap2_body:
      "WAV, M4A, MP3, AIFF, CAF, AAC, FLAC 파일을 창 어디에나 끌어다 놓거나 Finder에서 바로 열면 재생을 방해하지 않고 순서대로 전사합니다.",
    cap3_title: "화자 없이 보기와 타임스탬프 메모",
    cap3_body:
      "음향 파형 타임라인과 함께 발화를 확인하고, 첫 키 입력 시점에 메모 시각이 자동 고정됩니다. 단축키 하나로 화자 구분을 숨겨 깔끔하게 읽을 수도 있습니다.",
    cap4_title: "프로토콜 기반 Swift 오픈소스 아키텍처",
    cap4_body:
      "SoraCore는 녹음, STT, 화자 분리, 저장소를 Swift 6 프로토콜로 분리합니다. 모델 다운로드 없이 Mock 테스트를 실행하고 Markdown, SRT, TXT로 즉시 내보낼 수 있습니다.",
    install_title: "1분 안에 로컬에서 바로 빌드하세요",
    install_body:
      "macOS 15 이상과 Xcode 16+가 설치된 Apple Silicon Mac이 필요합니다. 빌드 스크립트가 MLX Metal 셰이더를 포함해 독립 실행형 앱 번들을 생성합니다.",
    install_cta: "GitHub 소스 코드 보기",
    copy_btn: "복사",
    copied_btn: "복사됨",
    footer_note: "MIT 라이선스 · 100% 온디바이스 macOS 앱",
    footer_notices: "서드파티 라이선스",
    footer_contributing: "기여 가이드",
    window_titles: {
      studio: "Sora · 온디바이스 회의 스튜디오",
      calendar: "Sora · 월간 회의 캘린더",
      archive: "Sora · 날짜별 회의 기록 보관함",
      light: "Sora · 라이트 스튜디오 화면",
    },
  },
};

let currentLang = "en";
let activeStageKey = "studio";

const header = document.getElementById("site-header");
const windowTitleEl = document.getElementById("stage-window-title");
const tabButtons = Array.from(document.querySelectorAll("[data-stage-tab]"));
const tabPanels = Array.from(document.querySelectorAll("[data-stage-panel]"));
const langButtons = Array.from(document.querySelectorAll("[data-lang-btn]"));
const copyBtn = document.getElementById("copy-cmd-btn");
const installCmd = document.getElementById("install-cmd");

function updateHeaderScroll() {
  if (!header) return;
  header.classList.toggle("is-scrolled", window.scrollY > 12);
}

function selectStage(key, moveFocus = false) {
  activeStageKey = key;
  for (const btn of tabButtons) {
    const isSelected = btn.dataset.stageTab === key;
    btn.setAttribute("aria-selected", String(isSelected));
    btn.tabIndex = isSelected ? 0 : -1;
    if (isSelected && moveFocus) {
      btn.focus();
    }
  }
  for (const panel of tabPanels) {
    panel.hidden = panel.dataset.stagePanel !== key;
  }
  if (windowTitleEl) {
    windowTitleEl.textContent = translations[currentLang].window_titles[key] ?? "";
  }
}

function applyLanguage(lang) {
  currentLang = lang === "ko" ? "ko" : "en";
  document.documentElement.lang = currentLang;
  const dict = translations[currentLang];
  document.title = dict.page_title;

  for (const el of document.querySelectorAll("[data-i18n]")) {
    const key = el.getAttribute("data-i18n");
    if (key && dict[key]) {
      el.textContent = dict[key];
    }
  }
  for (const btn of langButtons) {
    btn.setAttribute("aria-pressed", String(btn.dataset.langBtn === currentLang));
  }
  if (windowTitleEl) {
    windowTitleEl.textContent = dict.window_titles[activeStageKey] ?? "";
  }
  try {
    localStorage.setItem("sora-site-lang", currentLang);
  } catch {
    // Ignore storage errors in restricted contexts
  }
}

for (const btn of tabButtons) {
  btn.addEventListener("click", () => {
    selectStage(btn.dataset.stageTab);
  });
  btn.addEventListener("keydown", (event) => {
    const idx = tabButtons.indexOf(btn);
    if (event.key === "ArrowRight") {
      event.preventDefault();
      selectStage(tabButtons[(idx + 1) % tabButtons.length].dataset.stageTab, true);
    } else if (event.key === "ArrowLeft") {
      event.preventDefault();
      selectStage(tabButtons[(idx - 1 + tabButtons.length) % tabButtons.length].dataset.stageTab, true);
    } else if (event.key === "Home") {
      event.preventDefault();
      selectStage(tabButtons[0].dataset.stageTab, true);
    } else if (event.key === "End") {
      event.preventDefault();
      selectStage(tabButtons[tabButtons.length - 1].dataset.stageTab, true);
    }
  });
}

for (const btn of langButtons) {
  btn.addEventListener("click", () => {
    applyLanguage(btn.dataset.langBtn);
  });
}

if (copyBtn && installCmd) {
  copyBtn.addEventListener("click", async () => {
    try {
      await navigator.clipboard.writeText(installCmd.textContent.trim());
      copyBtn.textContent = translations[currentLang].copied_btn;
      window.setTimeout(() => {
        copyBtn.textContent = translations[currentLang].copy_btn;
      }, 1800);
    } catch {
      copyBtn.textContent = translations[currentLang].copy_btn;
    }
  });
}

window.addEventListener("scroll", updateHeaderScroll, { passive: true });
updateHeaderScroll();

const urlLang = new URLSearchParams(window.location.search).get("lang");
let savedLang = null;
try {
  savedLang = localStorage.getItem("sora-site-lang");
} catch {
  savedLang = null;
}
applyLanguage(urlLang || savedLang || "en");
selectStage("studio");
