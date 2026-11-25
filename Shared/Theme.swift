import SwiftUI

// Shared by the app and the widget, so both look the same.

extension Color {
    /// Builds a colour from a hex number like 0x0F0F11, the same format as in the design spec.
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
    // Surfaces
    static let background = Color(hex: 0x0F0F11)
    static let card = Color(hex: 0x18181B)
    static let cardBorder = Color(hex: 0x232326)
    static let divider = Color(hex: 0x1F1F23)
    static let hover = Color(hex: 0x1F1F23)

    // Text
    static let textPrimary = Color(hex: 0xF4F4F5)
    static let textBody = Color(hex: 0xC9C9CF)
    static let textSecondary = Color(hex: 0xA1A1AA)
    static let textTertiary = Color(hex: 0x71717A)
    static let link = Color(hex: 0x7DB4FF)

    // Buttons
    static let primaryButton = Color(hex: 0xF4F4F5)
    static let primaryButtonText = Color(hex: 0x0F0F11)
    static let secondaryBorder = Color(hex: 0x3F3F46)

    // "Big story" pill
    static let bigStoryBackground = Color(hex: 0x3A2A0A)
    static let bigStoryText = Color(hex: 0xFCD34D)

    // Layout
    static let panelSize = CGSize(width: 420, height: 760)
    static let pagePadding: CGFloat = 24
    static let cardRadius: CGFloat = 16
    static let buttonRadius: CGFloat = 12
    static let buttonHeight: CGFloat = 46
    static let minTapSize: CGFloat = 44

    /// New York, Apple's serif typeface, used for headlines.
    static func serif(_ size: CGFloat) -> Font {
        .system(size: size, weight: .semibold, design: .serif)
    }
}

extension Topic {
    var pillBackground: Color {
        switch self {
        case .ai: Color(hex: 0x2A1F4D)
        case .robotics: Color(hex: 0x0B2A3D)
        case .apple: Color(hex: 0x27272A)
        case .security: Color(hex: 0x3B1414)
        case .bigTech: Color(hex: 0x0E2E1B)
        }
    }

    var tint: Color {
        switch self {
        case .ai: Color(hex: 0xC4B5FD)
        case .robotics: Color(hex: 0x7DD3FC)
        case .apple: Color(hex: 0xD4D4D8)
        case .security: Color(hex: 0xFCA5A5)
        case .bigTech: Color(hex: 0x86EFAC)
        }
    }
}
