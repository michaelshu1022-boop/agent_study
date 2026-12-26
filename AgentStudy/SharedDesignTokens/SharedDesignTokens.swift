import SwiftUI

/// Extension-safe design token namespace shared by the main app, LottieMotionKit,
/// and the zero-Lottie WidgetKit / ActivityKit extension (`APPLICATION_EXTENSION_API_ONLY = YES`).
public enum SharedDesignTokens: Sendable {
    // MARK: - Calibrated Three-Tier Surfaces & Ink (Asset Catalog Display P3)
    public static let canvasPrimary = Color("CanvasPrimary")
    public static let surfaceCard = Color("SurfaceCard")
    public static let surfaceInset = Color("SurfaceInset")
    public static let inkPrimary = Color("InkPrimary")
    public static let inkSecondary = Color("InkSecondary")
    public static let borderHairline = Color("BorderHairline")

    // MARK: - Single Primary Brand Accent & Semantic Status
    public static let accentTerracotta = Color("AccentTerracotta")
    public static let statusVerified = Color("StatusVerified")
    public static let statusWarning = Color("StatusWarning")
    public static let statusFault = Color("StatusFault")

    // MARK: - 8pt Spatial Rhythm Grid (with 4pt / 12pt micro-steps)
    public enum Space: Sendable {
        public static let xxs4: CGFloat = 4
        public static let xs8: CGFloat = 8
        public static let compact12: CGFloat = 12
        public static let sm16: CGFloat = 16
        public static let md24: CGFloat = 24
        public static let lg32: CGFloat = 32
        public static let xl48: CGFloat = 48
        public static let xxl64: CGFloat = 64
    }

    // MARK: - Concentric Corner Radii
    public enum Radius: Sendable {
        public static let pill: CGFloat = 8
        public static let inset: CGFloat = 12
        public static let card: CGFloat = 20
        public static let frame: CGFloat = 26
    }

    // MARK: - Ergonomics
    public static let minimumTapTarget: CGFloat = 44

    // MARK: - Apple Design Award Kinetic Motion Curves
    public static func standardSpring(reduceMotion: Bool) -> Animation {
        reduceMotion
            ? .easeInOut(duration: 0.18)
            : .spring(response: 0.38, dampingFraction: 0.78)
    }

    public static func snappySpring(reduceMotion: Bool) -> Animation {
        reduceMotion
            ? .easeInOut(duration: 0.14)
            : .spring(response: 0.28, dampingFraction: 0.82)
    }

    // MARK: - Arc Fluid Space Palette (9 Worlds)
    public struct WorldSpacePalette: Sendable, Equatable {
        public let bezelStart: Color
        public let bezelEnd: Color
        public let accent: Color

        public init(bezelStart: Color, bezelEnd: Color, accent: Color) {
            self.bezelStart = bezelStart
            self.bezelEnd = bezelEnd
            self.accent = accent
        }

        public var bezelGradient: LinearGradient {
            LinearGradient(
                colors: [bezelStart, bezelEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    /// Resolves the Arc fluid space bezel palette for any pillar identifier.
    public static func spacePalette(for themeKey: String) -> WorldSpacePalette {
        switch themeKey {
        case "mcp":
            WorldSpacePalette(
                bezelStart: Color("Space01MCPStart"),
                bezelEnd: Color("Space01MCPEnd"),
                accent: Color("Space01MCPAccent")
            )
        case "skills":
            WorldSpacePalette(
                bezelStart: Color("Space02SkillsStart"),
                bezelEnd: Color("Space02SkillsEnd"),
                accent: Color("Space02SkillsAccent")
            )
        case "a2a":
            WorldSpacePalette(
                bezelStart: Color("Space03A2AStart"),
                bezelEnd: Color("Space03A2AEnd"),
                accent: Color("Space03A2AAccent")
            )
        case "agent-harness":
            WorldSpacePalette(
                bezelStart: Color("Space04HarnessStart"),
                bezelEnd: Color("Space04HarnessEnd"),
                accent: Color("Space04HarnessAccent")
            )
        case "multi-agent":
            WorldSpacePalette(
                bezelStart: Color("Space05MultiAgentStart"),
                bezelEnd: Color("Space05MultiAgentEnd"),
                accent: Color("Space05MultiAgentAccent")
            )
        case "frontier-topics":
            WorldSpacePalette(
                bezelStart: Color("Space06FrontierStart"),
                bezelEnd: Color("Space06FrontierEnd"),
                accent: Color("Space06FrontierAccent")
            )
        case "react-loop-langgraph":
            WorldSpacePalette(
                bezelStart: Color("Space07LangGraphStart"),
                bezelEnd: Color("Space07LangGraphEnd"),
                accent: Color("Space07LangGraphAccent")
            )
        case "pi-deepseek-harness":
            WorldSpacePalette(
                bezelStart: Color("Space08PiDeepSeekStart"),
                bezelEnd: Color("Space08PiDeepSeekEnd"),
                accent: Color("Space08PiDeepSeekAccent")
            )
        case "career-interview-arena":
            WorldSpacePalette(
                bezelStart: Color("Space09CareerStart"),
                bezelEnd: Color("Space09CareerEnd"),
                accent: Color("Space09CareerAccent")
            )
        default:
            WorldSpacePalette(
                bezelStart: Color("Space01MCPStart"),
                bezelEnd: Color("Space01MCPEnd"),
                accent: accentTerracotta
            )
        }
    }
}
