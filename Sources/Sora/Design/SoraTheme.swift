import SwiftUI
import AppKit
import SoraCore

/// Sora Type A Design System — Modern, waveform-free studio editorial macOS aesthetic.
/// Calibrated ink & vermilion accents on crisp white paper (Light) and deep graphite (Dark).
enum SoraTheme {
    // MARK: - Surface Palette (Adaptive Light / Dark)

    /// Primary document canvas (`--paper`: #FFFFFF light / #1D1F23 dark).
    static let canvas = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.114, green: 0.122, blue: 0.137, alpha: 1.0) // #1D1F23
            : NSColor(srgbRed: 1.000, green: 1.000, blue: 1.000, alpha: 1.0) // #FFFFFF
    })

    /// Sidebar library surface (`--panel`: #F4F5F7 light / #17191C dark).
    static let sidebarSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.090, green: 0.098, blue: 0.110, alpha: 1.0) // #17191C
            : NSColor(srgbRed: 0.957, green: 0.961, blue: 0.969, alpha: 1.0) // #F4F5F7
    })

    /// Elevated selected sidebar card (`--paper` in Light, lifted graphite in Dark).
    static let sidebarSelectedCard = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.133, green: 0.145, blue: 0.165, alpha: 1.0) // #22252A
            : NSColor(srgbRed: 1.000, green: 1.000, blue: 1.000, alpha: 1.0) // #FFFFFF
    })

    /// Subtle ghost fill (`--ghost`).
    static let sidebarSelection = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.784, green: 0.835, blue: 0.906, alpha: 0.086)
            : NSColor(srgbRed: 0.235, green: 0.286, blue: 0.357, alpha: 0.066)
    })

    /// Faint recessed surface (`--faint`: #F8F9FA light / #212429 dark).
    static let elevatedSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.129, green: 0.141, blue: 0.161, alpha: 1.0) // #212429
            : NSColor(srgbRed: 0.973, green: 0.976, blue: 0.980, alpha: 1.0) // #F8F9FA
    })

    static let subtleSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.784, green: 0.835, blue: 0.906, alpha: 0.086)
            : NSColor(srgbRed: 0.235, green: 0.286, blue: 0.357, alpha: 0.066)
    })

    static let hoverSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.129, green: 0.141, blue: 0.161, alpha: 1.0) // #212429
            : NSColor(srgbRed: 0.973, green: 0.976, blue: 0.980, alpha: 1.0) // #F8F9FA
    })

    /// Primary divider (`--border`: #E4E6E9 light / #373A40 dark).
    static let hairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.216, green: 0.227, blue: 0.251, alpha: 1.0) // #373A40
            : NSColor(srgbRed: 0.894, green: 0.902, blue: 0.914, alpha: 1.0) // #E4E6E9
    })

    /// Whisper divider & progress rail (`--lowline`: #ECEEF0 light / #2C3035 dark).
    static let lowline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.173, green: 0.188, blue: 0.208, alpha: 1.0) // #2C3035
            : NSColor(srgbRed: 0.925, green: 0.933, blue: 0.941, alpha: 1.0) // #ECEEF0
    })

    static let strongHairline = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor.white.withAlphaComponent(0.14)
            : NSColor.black.withAlphaComponent(0.12)
    })

    /// Sculpted dark obsidian floating pill (used for non-activating recording HUD & hover tooltips).
    static let darkPillSurface = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.145, green: 0.153, blue: 0.173, alpha: 0.97)
            : NSColor(srgbRed: 0.114, green: 0.125, blue: 0.145, alpha: 0.96) // #1D2025
    })

    static let darkPillBorder = Color.white.opacity(0.12)

    /// High-contrast primary CTA (`--ink` fill / `--onink` text: deep obsidian in Light, crisp white in Dark).
    static let primaryButtonFill = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.953, green: 0.957, blue: 0.961, alpha: 1.0) // #F3F4F5
            : NSColor(srgbRed: 0.114, green: 0.125, blue: 0.145, alpha: 1.0) // #1D2025
    })

    static let primaryButtonInk = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.071, green: 0.078, blue: 0.090, alpha: 1.0) // #121417
            : NSColor.white
    })

    // MARK: - Ink Palette (Adaptive Light / Dark)

    /// Primary ink (`--ink`: #1D2025 light / #F3F4F5 dark).
    static let inkPrimary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.953, green: 0.957, blue: 0.961, alpha: 1.0) // #F3F4F5
            : NSColor(srgbRed: 0.114, green: 0.125, blue: 0.145, alpha: 1.0) // #1D2025
    })

    /// Body reading text (`--text`: #30353A light / #E1E4E8 dark).
    static let inkBody = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.882, green: 0.894, blue: 0.910, alpha: 1.0) // #E1E4E8
            : NSColor(srgbRed: 0.188, green: 0.208, blue: 0.227, alpha: 1.0) // #30353A
    })

    /// Secondary / muted ink (`--muted`: #686E77 light / #AEB5BF dark).
    static let inkSecondary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.682, green: 0.710, blue: 0.749, alpha: 1.0) // #AEB5BF
            : NSColor(srgbRed: 0.408, green: 0.431, blue: 0.467, alpha: 1.0) // #686E77
    })

    /// Tertiary / low ink (`--low`: #858C96 light / #99A1AD dark).
    static let inkTertiary = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.600, green: 0.631, blue: 0.678, alpha: 1.0) // #99A1AD
            : NSColor(srgbRed: 0.522, green: 0.549, blue: 0.588, alpha: 1.0) // #858C96
    })

    // MARK: - Brand & Semantic Accents (Type A Vermilion Discipline)

    /// Signature Vermilion accent (`--accent`: #DF3D28 light / #FF785F dark).
    static let accent = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.000, green: 0.471, blue: 0.373, alpha: 1.0) // #FF785F
            : NSColor(srgbRed: 0.875, green: 0.239, blue: 0.157, alpha: 1.0) // #DF3D28
    })

    /// High-contrast text-safe vermilion (`--strong`: #BF331F light / #FF886D dark).
    static let accentStrong = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.000, green: 0.533, blue: 0.427, alpha: 1.0) // #FF886D
            : NSColor(srgbRed: 0.749, green: 0.200, blue: 0.122, alpha: 1.0) // #BF331F
    })

    /// Soft active-row vermilion tint (`--soft`: #FFF3EE light / #372923 dark).
    static let accentSoft = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.216, green: 0.161, blue: 0.137, alpha: 1.0) // #372923
            : NSColor(srgbRed: 1.000, green: 0.953, blue: 0.933, alpha: 1.0) // #FFF3EE
    })

    /// Recording indicator coral-vermilion (`--coral`: #E8452D light / #FF6B51 dark).
    static let recordCrimson = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 1.000, green: 0.420, blue: 0.318, alpha: 1.0) // #FF6B51
            : NSColor(srgbRed: 0.910, green: 0.271, blue: 0.176, alpha: 1.0) // #E8452D
    })

    /// Solid finish-recording red (`#CA3524`).
    static let finishRed = Color(red: 0.792, green: 0.208, blue: 0.141)

    static let successEmerald = Color(red: 0.157, green: 0.600, blue: 0.427)  // #28996D Ready
    static let warningAmber = Color(red: 0.847, green: 0.549, blue: 0.133)    // #D88C22 Warning
    static let bookmarkGold = accentStrong                                    // Unified vermilion markers

    // MARK: - Harmonious Speaker Colors (Subtle, editorial differentiation)
    static let speakerPalette: [Color] = [
        Color(red: 0.820, green: 0.255, blue: 0.180), // Vermilion
        Color(red: 0.165, green: 0.420, blue: 0.860), // Cobalt
        Color(red: 0.118, green: 0.569, blue: 0.471), // Jade
        Color(red: 0.525, green: 0.341, blue: 0.835), // Iris
        Color(red: 0.788, green: 0.460, blue: 0.140), // Ochre
        Color(red: 0.290, green: 0.502, blue: 0.663)  // Steel
    ]

    static func speakerColor(index: Int) -> Color {
        speakerPalette[abs(index) % speakerPalette.count]
    }

    // MARK: - Typography Scale (Type A Editorial Precision)
    enum Typography {
        static let documentTitle = Font.system(size: 20, weight: .bold, design: .default)
        static let sectionTitle = Font.system(size: 13.5, weight: .semibold, design: .default)
        static let body = Font.system(size: 15.5, weight: .regular, design: .default)
        static let bodyMedium = Font.system(size: 14, weight: .medium, design: .default)
        static let caption = Font.system(size: 13, weight: .regular, design: .default)
        static let micro = Font.system(size: 11.5, weight: .medium, design: .default)
        static let elapsedLarge = Font.system(size: 22, weight: .medium, design: .default)
        static let monoTimer = Font.system(size: 13, weight: .medium, design: .monospaced)
        static let monoTimestamp = Font.system(size: 12.5, weight: .regular, design: .monospaced)

        static func scaledBody(_ scale: Double) -> Font {
            let clamped = max(0.85, min(1.4, scale))
            return Font.system(size: 15.5 * clamped, weight: .regular, design: .default)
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

    // MARK: - Calibrated Motion (140ms–180ms ease-out)
    static let briskTransition = Animation.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.14)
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
