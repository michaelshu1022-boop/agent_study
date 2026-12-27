import SwiftUI

/// Calibrated full-bleed color theme for a single `PandaStreakMood`, shared across
/// `AgentStudy` (Customization Studio preview) and `AgentStudyWidgetExtension` (zero UIKit/Lottie).
public struct PandaStreakTheme: Sendable {
    public let topColor: Color
    public let middleColor: Color
    public let bottomColor: Color
    public let badgeTint: Color
    public let sparkColor: Color
    public let primaryTextColor: Color
    public let secondaryTextColor: Color
    public let ctaBackgroundColor: Color
    public let ctaForegroundColor: Color
    public let glowColor: Color

    public var gradientColors: [Color] {
        [topColor, middleColor, bottomColor]
    }

    public init(
        topColor: Color,
        middleColor: Color,
        bottomColor: Color,
        badgeTint: Color,
        sparkColor: Color,
        primaryTextColor: Color,
        secondaryTextColor: Color,
        ctaBackgroundColor: Color,
        ctaForegroundColor: Color,
        glowColor: Color
    ) {
        self.topColor = topColor
        self.middleColor = middleColor
        self.bottomColor = bottomColor
        self.badgeTint = badgeTint
        self.sparkColor = sparkColor
        self.primaryTextColor = primaryTextColor
        self.secondaryTextColor = secondaryTextColor
        self.ctaBackgroundColor = ctaBackgroundColor
        self.ctaForegroundColor = ctaForegroundColor
        self.glowColor = glowColor
    }
}

/// Extension-safe 10-mood full-bleed Duolingo-grade atmospheric gradient palette
/// with high-contrast WCAG-compliant typography and CTA pills.
public enum PandaStreakVisualPalette: Sendable {
    public static func theme(for mood: PandaStreakMood) -> PandaStreakTheme {
        switch mood {
        case .day1Spark:
            PandaStreakTheme(
                topColor: srgb(0xC64500),
                middleColor: srgb(0xAD3706),
                bottomColor: srgb(0x732209),
                badgeTint: srgb(0xFFE57F),
                sparkColor: srgb(0xFDE68A),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xFFF9F2),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x732209),
                glowColor: srgb(0xFB923C)
            )

        case .momentumFire:
            PandaStreakTheme(
                topColor: srgb(0xD42A1C),
                middleColor: srgb(0xB81457),
                bottomColor: srgb(0x6E0E33),
                badgeTint: srgb(0xFFE066),
                sparkColor: srgb(0xFDE047),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xFFF5F6),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x6E0E33),
                glowColor: srgb(0xFB7185)
            )

        case .weekBlaze:
            PandaStreakTheme(
                topColor: srgb(0xA16207),
                middleColor: srgb(0xB44306),
                bottomColor: srgb(0x662209),
                badgeTint: srgb(0xFEF08A),
                sparkColor: srgb(0xFDE047),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xFFFDF0),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x662209),
                glowColor: srgb(0xFCD34D)
            )

        case .legendaryCrown:
            PandaStreakTheme(
                topColor: srgb(0x4C1D95),
                middleColor: srgb(0x311068),
                bottomColor: srgb(0x1E0B3B),
                badgeTint: srgb(0xFDE047),
                sparkColor: srgb(0xFBBF24),
                primaryTextColor: srgb(0xFEF9C3),
                secondaryTextColor: srgb(0xEDE9FE),
                ctaBackgroundColor: srgb(0xFBBF24),
                ctaForegroundColor: srgb(0x1E0B3B),
                glowColor: srgb(0xFBBF24)
            )

        case .eveningHurry:
            PandaStreakTheme(
                topColor: srgb(0xBE123C),
                middleColor: srgb(0x9F1239),
                bottomColor: srgb(0x4C0519),
                badgeTint: srgb(0xFDE047),
                sparkColor: srgb(0xFDE047),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xFFE4E6),
                ctaBackgroundColor: srgb(0xFDE047),
                ctaForegroundColor: srgb(0x4C0519),
                glowColor: srgb(0xFB7185)
            )

        case .freezeShielded:
            PandaStreakTheme(
                topColor: srgb(0x0274B3),
                middleColor: srgb(0x036099),
                bottomColor: srgb(0x082F49),
                badgeTint: srgb(0xE0F2FE),
                sparkColor: srgb(0xBAE6FD),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xF0F9FF),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x082F49),
                glowColor: srgb(0x7DD3FC)
            )

        case .streakBroken:
            PandaStreakTheme(
                topColor: srgb(0x475569),
                middleColor: srgb(0x334155),
                bottomColor: srgb(0x1E293B),
                badgeTint: srgb(0xFCA5A5),
                sparkColor: srgb(0xCBD5E1),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xE2E8F0),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x1E293B),
                glowColor: srgb(0x94A3B8)
            )

        case .missed2Days:
            PandaStreakTheme(
                topColor: srgb(0x4F46E5),
                middleColor: srgb(0x3730A3),
                bottomColor: srgb(0x1E1B4B),
                badgeTint: srgb(0xC7D2FE),
                sparkColor: srgb(0xA5B4FC),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xE0E7FF),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x1E1B4B),
                glowColor: srgb(0x818CF8)
            )

        case .missed5Days:
            PandaStreakTheme(
                topColor: srgb(0x1E3A5F),
                middleColor: srgb(0x172554),
                bottomColor: srgb(0x0B1120),
                badgeTint: srgb(0x93C5FD),
                sparkColor: srgb(0x60A5FA),
                primaryTextColor: srgb(0xFFFFFF),
                secondaryTextColor: srgb(0xDBEAFE),
                ctaBackgroundColor: srgb(0xFFFFFF),
                ctaForegroundColor: srgb(0x0B1120),
                glowColor: srgb(0x60A5FA)
            )

        case .missed7PlusGhost:
            PandaStreakTheme(
                topColor: srgb(0x2E1065),
                middleColor: srgb(0x18181B),
                bottomColor: srgb(0x09090B),
                badgeTint: srgb(0xDDD6FE),
                sparkColor: srgb(0xC4B5FD),
                primaryTextColor: srgb(0xF5F3FF),
                secondaryTextColor: srgb(0xDDD6FE),
                ctaBackgroundColor: srgb(0xDDD6FE),
                ctaForegroundColor: srgb(0x18181B),
                glowColor: srgb(0xA78BFA)
            )
        }
    }

    private static func srgb(_ hex: UInt32, opacity: Double = 1.0) -> Color {
        Color(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}
