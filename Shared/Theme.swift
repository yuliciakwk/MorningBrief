import SwiftUI

// Shared by the app and the widget, so both look the same. Tokens follow SPEC.md.

extension Color {
    /// Builds a colour from a hex number like 0xF5F5F7, the same format as in the design spec.
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

enum Theme {
    // Text (all at least 4.5:1 against the morning and night backgrounds)
    static let textPrimary = Color(hex: 0xF5F5F7)
    static let textBody = Color(hex: 0xAEAEB2)
    static let textSecondary = Color(hex: 0x8E8E93)
    static let headerLabel = Color(hex: 0x98989D)
    /// Kept as an alias so older call sites read clearly; same as secondary for contrast.
    static let textTertiary = textSecondary
    static let link = Color(hex: 0x7DB4FF)
    /// Status colours in Settings ("Saved", errors).
    static let success = Color(hex: 0x86EFAC)
    static let error = Color(hex: 0xFCA5A5)

    /// Solid dark background for previews and inputs (the popover itself uses `Edition.backgroundTint`).
    static let background = Color(hex: 0x1C1C1E)

    // Surfaces (popover)
    static let card = Color.white.opacity(0.05)
    static let cardBorder = Color.white.opacity(0.08)
    static let divider = Color.white.opacity(0.08)
    static let hover = Color.white.opacity(0.07)
    static let hairline = Color.white.opacity(0.08)
    static let dashUnread = Color.white.opacity(0.18)

    // Topic tabs (popover)
    static let tabDivider = Color(hex: 0x2C2C2E)
    static let tabHover = Color(hex: 0xC7C7CC)

    // Buttons
    static let primaryButton = Color(hex: 0xF5F5F7)
    static let primaryButtonText = Color(hex: 0x1C1C1E)
    static let secondaryBorder = Color.white.opacity(0.18)

    // Layout
    static let panelSize = CGSize(width: 420, height: 760)
    static let pagePadding: CGFloat = 24
    static let cardRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 12
    static let buttonHeight: CGFloat = 46
    static let minTapSize: CGFloat = 44

    /// SF Pro semibold (not rounded), used for headlines. Semibold is reserved for the one
    /// focal headline on each screen; body text stays SF Pro regular.
    static func headline(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight)
    }

    /// Headlines are tightened slightly so they read as one solid line.
    static let headlineTracking: CGFloat = -0.2
}

extension View {
    /// The headline style in one call: SF Pro semibold plus the slight tightening.
    func headlineFont(_ size: CGFloat, weight: Font.Weight = .semibold) -> some View {
        font(Theme.headline(size, weight: weight))
            .tracking(Theme.headlineTracking)
    }
}

extension SkimTopic {
    /// The topic's own colour: Tech yellow, Finance green, Stocks teal, Politics orange.
    var accent: Color { Color(hex: accentHex) }
}

extension Edition {
    /// Lavender, the night accent for every topic.
    static let nightAccent = Color(hex: 0xB197FC)

    /// The topic's colour by day, lavender at night. Used only for the icon, the highlighter,
    /// the word label, the progress dashes and the streak squares.
    func accent(for topic: SkimTopic) -> Color { self == .night ? Self.nightAccent : topic.accent }

    /// Background tint laid over a dark material.
    var backgroundTint: Color {
        self == .morning
            ? Color(red: 28 / 255, green: 28 / 255, blue: 30 / 255, opacity: 0.84)
            : Color(red: 24 / 255, green: 22 / 255, blue: 36 / 255, opacity: 0.88)
    }

    /// How strong the highlighter marker is.
    var highlightOpacity: Double { self == .morning ? 0.38 : 0.42 }
}

extension EnvironmentValues {
    /// The current edition (morning or night).
    @Entry var edition: Edition = .morning
    /// The topic being shown.
    @Entry var skimTopic: SkimTopic = .tech
    /// The accent for this topic and time of day. Views read `@Environment(\.accent)`.
    var accent: Color { edition.accent(for: skimTopic) }
}
