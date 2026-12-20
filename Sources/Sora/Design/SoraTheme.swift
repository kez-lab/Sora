import SwiftUI
import AppKit
import SoraCore

/// Sora Option A ("보관함") Design System — Crisp studio macOS aesthetic.
/// Calibrated cobalt blue selection & playback accents on pure white canvas (Light)
/// and deep slate-graphite (Dark), reserving red exclusively for live recording state.
enum SoraTheme {
    // MARK: - Surface Palette (Adaptive Light / Dark)

    /// Primary document canvas (`--base`: #FFFFFF light / #1B1D21 dark).
    static let canvas = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.106, green: 0.114, blue: 0.129, alpha: 1.0) // #1B1D21
            : NSColor(srgbRed: 1.000, green: 1.000, blue: 1.000, alpha: 1.0) // #FFFFFF
    })

    /// Sidebar library rail (`--rail`: #F2F4F7 light / #17191C dark).
    static let sidebarSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.090, green: 0.098, blue: 0.110, alpha: 1.0) // #17191C
            : NSColor(srgbRed: 0.949, green: 0.957, blue: 0.969, alpha: 1.0) // #F2F4F7
    })

    /// Selected sidebar row fill (Light #D9E8FF / Dark #223C61).
    static let sidebarSelectedCard = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.133, green: 0.235, blue: 0.380, alpha: 1.0) // #223C61
            : NSColor(srgbRed: 0.851, green: 0.910, blue: 1.000, alpha: 1.0) // #D9E8FF
    })

    /// Selected sidebar row primary title ink (Light #173867 / Dark #F2F7FF).
    static let sidebarSelectedTitle = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.949, green: 0.969, blue: 1.000, alpha: 1.0) // #F2F7FF
            : NSColor(srgbRed: 0.090, green: 0.220, blue: 0.404, alpha: 1.0) // #173867
    })

    /// Selected sidebar row metadata & icon ink (Light #325D98 / Dark #B8D5FF).
    static let sidebarSelectedMeta = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.722, green: 0.835, blue: 1.000, alpha: 1.0) // #B8D5FF
            : NSColor(srgbRed: 0.196, green: 0.365, blue: 0.596, alpha: 1.0) // #325D98
    })

    /// Active segmented filter pill surface (`--over`: #FFFFFF light / #2F333B dark).
    static let overSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.184, green: 0.200, blue: 0.231, alpha: 1.0) // #2F333B
            : NSColor(srgbRed: 1.000, green: 1.000, blue: 1.000, alpha: 1.0) // #FFFFFF
    })

    /// Subtle interactive ghost fill (`--hover`).
    static let sidebarSelection = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.863, green: 0.894, blue: 1.000, alpha: 0.065)
            : NSColor(srgbRed: 0.090, green: 0.169, blue: 0.282, alpha: 0.052)
    })

    /// Soft inspector & recessed surface (`--soft`: #F8F9FB light / #21242A dark).
    static let elevatedSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.129, green: 0.141, blue: 0.165, alpha: 1.0) // #21242A
            : NSColor(srgbRed: 0.973, green: 0.976, blue: 0.984, alpha: 1.0) // #F8F9FB
    })

    static let subtleSurface = sidebarSelection

    static let hoverSurface = elevatedSurface

    /// Primary hairline divider (`--line`: #DFE4EA light / #353941 dark).
    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.208, green: 0.224, blue: 0.255, alpha: 1.0) // #353941
            : NSColor(srgbRed: 0.875, green: 0.894, blue: 0.918, alpha: 1.0) // #DFE4EA
    })

    /// Whisper sub-divider (`--subline`: #EDF0F4 light / #2D3037 dark).
    static let lowline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.176, green: 0.188, blue: 0.216, alpha: 1.0) // #2D3037
            : NSColor(srgbRed: 0.929, green: 0.941, blue: 0.957, alpha: 1.0) // #EDF0F4
    })

    static let strongHairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.14)
            : NSColor.black.withAlphaComponent(0.11)
    })

    /// Sculpted dark obsidian floating pill (recording HUD, toast, scrubber tooltip).
    static let darkPillSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.145, green: 0.153, blue: 0.173, alpha: 0.97)
            : NSColor(srgbRed: 0.118, green: 0.141, blue: 0.188, alpha: 0.96) // #1E2430
    })

    static let darkPillBorder = Color.white.opacity(0.12)

    /// High-contrast primary CTA (`--act`: #1D222A light / #EFF2F8 dark).
    static let primaryButtonFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.937, green: 0.949, blue: 0.973, alpha: 1.0) // #EFF2F8
            : NSColor(srgbRed: 0.114, green: 0.133, blue: 0.165, alpha: 1.0) // #1D222A
    })

    static let primaryButtonInk = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.086, green: 0.102, blue: 0.133, alpha: 1.0) // #161A22
            : NSColor.white
    })

    // MARK: - Ink Palette (Adaptive Light / Dark)

    /// Primary ink (`--ink`: #1E2430 light / #F5F6F8 dark).
    static let inkPrimary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.961, green: 0.965, blue: 0.973, alpha: 1.0) // #F5F6F8
            : NSColor(srgbRed: 0.118, green: 0.141, blue: 0.188, alpha: 1.0) // #1E2430
    })

    /// Body reading text (`--body`: #313641 light / #DCDFE5 dark).
    static let inkBody = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.863, green: 0.875, blue: 0.898, alpha: 1.0) // #DCDFE5
            : NSColor(srgbRed: 0.192, green: 0.212, blue: 0.255, alpha: 1.0) // #313641
    })

    /// Secondary / muted ink (`--dim`: #606B79 light / #B4BCC8 dark).
    static let inkSecondary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.706, green: 0.737, blue: 0.784, alpha: 1.0) // #B4BCC8
            : NSColor(srgbRed: 0.376, green: 0.420, blue: 0.475, alpha: 1.0) // #606B79
    })

    /// Tertiary / low ink.
    static let inkTertiary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.560, green: 0.596, blue: 0.651, alpha: 1.0)
            : NSColor(srgbRed: 0.478, green: 0.522, blue: 0.580, alpha: 1.0)
    })

    // MARK: - Option A Accents (Cobalt Blue Selection + Reserved Red Recording)

    /// Signature Cobalt accent (`--accent`: #185BC5 light / #89B5FF dark).
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.537, green: 0.710, blue: 1.000, alpha: 1.0) // #89B5FF
            : NSColor(srgbRed: 0.094, green: 0.357, blue: 0.773, alpha: 1.0) // #185BC5
    })

    /// High-contrast text-safe cobalt (`#154FB0` light / `#97BFFF` dark).
    static let accentStrong = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.592, green: 0.749, blue: 1.000, alpha: 1.0) // #97BFFF
            : NSColor(srgbRed: 0.082, green: 0.310, blue: 0.690, alpha: 1.0) // #154FB0
    })

    /// Soft active-row cobalt tint (`--a-soft`: #EDF4FF light / #1E304E dark).
    static let accentSoft = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.118, green: 0.188, blue: 0.306, alpha: 1.0) // #1E304E
            : NSColor(srgbRed: 0.929, green: 0.957, blue: 1.000, alpha: 1.0) // #EDF4FF
    })

    /// Unplayed waveform bar slate (`--wave`: #96A3B6 light / #697487 dark).
    static let waveformMuted = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.412, green: 0.455, blue: 0.529, alpha: 1.0) // #697487
            : NSColor(srgbRed: 0.588, green: 0.639, blue: 0.714, alpha: 1.0) // #96A3B6
    })

    /// Search keyword highlight fill (distinct from playback blue: warm amber `#FFE491`).
    static let searchMarkFill = Color(red: 1.000, green: 0.894, blue: 0.569)       // #FFE491
    static let searchMarkActiveFill = Color(red: 1.000, green: 0.804, blue: 0.325) // #FFCD53
    static let searchMarkInk = Color(red: 0.173, green: 0.157, blue: 0.110)        // #2C281C
    static let searchMarkUnderline = Color(red: 0.678, green: 0.392, blue: 0.000)  // #AD6400

    /// Recording indicator red (`--red`: #DC3B2E light / #FF6B61 dark). Reserved strictly for recording.
    static let recordCrimson = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.000, green: 0.420, blue: 0.380, alpha: 1.0) // #FF6B61
            : NSColor(srgbRed: 0.863, green: 0.231, blue: 0.180, alpha: 1.0) // #DC3B2E
    })

    /// Solid finish-recording red (`#BD392E`).
    static let finishRed = Color(red: 0.741, green: 0.224, blue: 0.180)

    static let successEmerald = Color(red: 0.075, green: 0.514, blue: 0.400)  // #138366 Ready
    static let warningAmber = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.000, green: 0.773, blue: 0.443, alpha: 1.0) // #FFC571
            : NSColor(srgbRed: 0.784, green: 0.431, blue: 0.067, alpha: 1.0) // #C86E11
    })
    static let bookmarkGold = accent                                          // Unified cobalt bookmarks

    // MARK: - Harmonious Adaptive Speaker Dots (Matches Option A: cobalt, jade, iris...)
    static let speakerPalette: [Color] = [
        // 0: Cobalt (.who-a)
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.502, green: 0.737, blue: 1.000, alpha: 1.0) // #80BCFF
                : NSColor(srgbRed: 0.169, green: 0.412, blue: 0.749, alpha: 1.0) // #2B69BF
        }),
        // 1: Jade (.who-b)
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.459, green: 0.827, blue: 0.698, alpha: 1.0) // #75D3B2
                : NSColor(srgbRed: 0.075, green: 0.514, blue: 0.400, alpha: 1.0) // #138366
        }),
        // 2: Iris (.who-c)
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.788, green: 0.631, blue: 1.000, alpha: 1.0) // #C9A1FF
                : NSColor(srgbRed: 0.588, green: 0.329, blue: 0.671, alpha: 1.0) // #9654AB
        }),
        // 3: Ochre
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.949, green: 0.706, blue: 0.427, alpha: 1.0)
                : NSColor(srgbRed: 0.710, green: 0.408, blue: 0.114, alpha: 1.0)
        }),
        // 4: Rose
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.961, green: 0.561, blue: 0.659, alpha: 1.0)
                : NSColor(srgbRed: 0.753, green: 0.282, blue: 0.420, alpha: 1.0)
        }),
        // 5: Steel
        Color(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.529, green: 0.733, blue: 0.902, alpha: 1.0)
                : NSColor(srgbRed: 0.239, green: 0.439, blue: 0.600, alpha: 1.0)
        })
    ]

    static func speakerColor(index: Int) -> Color {
        speakerPalette[abs(index) % speakerPalette.count]
    }

    // MARK: - Typography Scale (Option A Studio Precision)
    enum Typography {
        static let documentTitle = Font.system(size: 21, weight: .bold, design: .default)
        static let sectionTitle = Font.system(size: 15, weight: .semibold, design: .default)
        static let body = Font.system(size: 15, weight: .regular, design: .default)
        static let bodyMedium = Font.system(size: 14, weight: .medium, design: .default)
        static let caption = Font.system(size: 13, weight: .regular, design: .default)
        static let micro = Font.system(size: 12, weight: .medium, design: .default)
        static let elapsedLarge = Font.system(size: 22, weight: .medium, design: .default)
        static let monoTimer = Font.system(size: 13, weight: .medium, design: .monospaced)
        static let monoTimestamp = Font.system(size: 13, weight: .regular, design: .monospaced)

        static func scaledBody(_ scale: Double) -> Font {
            let clamped = max(0.85, min(1.4, scale))
            return Font.system(size: 15 * clamped, weight: .regular, design: .default)
        }
    }

    // MARK: - Layout Tokens
    enum Spacing {
        static let xs: CGFloat = 4
        static let sm: CGFloat = 8
        static let md: CGFloat = 12
        static let lg: CGFloat = 16
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
    }

    enum Radius {
        static let sm: CGFloat = 7
        static let md: CGFloat = 9
        static let lg: CGFloat = 14
        static let pill: CGFloat = 999
    }

    // MARK: - Calibrated Motion (125ms–180ms ease-out)
    static let briskTransition = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.13)
    static let smoothTransition = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.18)

    static func animation(_ base: Animation = briskTransition, reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : base
    }
}

/// Subtle macOS hover highlight modifier for borderless ghost buttons.
struct SoraInteractiveChipModifier: ViewModifier {
    var cornerRadius: CGFloat = SoraTheme.Radius.sm
    var onDarkSurface: Bool = false
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(isHovered ? (onDarkSurface ? Color.white.opacity(0.12) : SoraTheme.subtleSurface) : Color.clear)
            )
            .onHover { hovering in
                withAnimation(SoraTheme.animation(reduceMotion: reduceMotion)) {
                    isHovered = hovering
                }
            }
    }
}

extension View {
    func soraHoverBackground(cornerRadius: CGFloat = SoraTheme.Radius.sm, onDarkSurface: Bool = false) -> some View {
        modifier(SoraInteractiveChipModifier(cornerRadius: cornerRadius, onDarkSurface: onDarkSurface))
    }
}
