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

    // MARK: - Calibrated Dark Code Editor Surface & Chrome Palette
    public enum CodeEditor: Sendable {
        public static let canvas = Color(red: 0.078, green: 0.098, blue: 0.137)
        public static let headerSurface = Color(red: 0.106, green: 0.129, blue: 0.176)
        public static let terminalSurface = Color(red: 0.055, green: 0.071, blue: 0.102)
        public static let surfaceInset = Color(red: 0.129, green: 0.161, blue: 0.224)
        public static let borderHairline = Color(red: 0.165, green: 0.196, blue: 0.255)
        public static let mutedBorder = Color(red: 0.302, green: 0.365, blue: 0.459)
        public static let titleInk = Color(red: 0.918, green: 0.941, blue: 0.976)
        public static let mutedInk = Color(red: 0.580, green: 0.639, blue: 0.722)
        public static let badgeInk = Color(red: 0.675, green: 0.745, blue: 0.847)
        public static let outputInk = Color(red: 0.820, green: 0.961, blue: 0.875)
        public static let accentHighlight = Color(red: 0.945, green: 0.486, blue: 0.349)
        public static let statusVerified = Color(red: 0.290, green: 0.871, blue: 0.502)
        public static let statusWarning = Color(red: 0.961, green: 0.620, blue: 0.043)
        public static let statusFault = Color(red: 0.937, green: 0.267, blue: 0.267)
    }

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

    // MARK: - Contrast-Verified Foreground, Solid Faces & Shadows
    public static func onStatusForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? canvasPrimary : Color.white
    }

    public static func readableTerracotta(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.949, green: 0.533, blue: 0.408)
            : Color(red: 0.678, green: 0.235, blue: 0.106)
    }

    public static func elevationShadow(
        for colorScheme: ColorScheme,
        lightOpacity: Double = 0.08,
        darkOpacity: Double = 0.30
    ) -> Color {
        Color.black.opacity(colorScheme == .dark ? darkOpacity : lightOpacity)
    }

    /// Saturated unit button faces verified 5.44:1–6.53:1 against `.white` in both Light and Dark modes,
    /// matching `PathUnitVisualPalette.face` for all 7 Plan A unit keys plus a `#AD3C1B` default.
    public static func solidButtonFace(for themeKey: String) -> Color {
        switch themeKey {
        case "llm-foundations", "llmFoundations":
            Color(red: 0.145, green: 0.470, blue: 0.000)
        case "agentic-workflows", "agenticWorkflows", "agent-core":
            Color(red: 0.114, green: 0.337, blue: 0.784)
        case "reflection-pattern", "reflectionPattern", "agentic-workflow", "react-loop-langgraph":
            Color(red: 0.043, green: 0.459, blue: 0.337)
        case "tool-use-mcp", "toolUseMcp", "tools-environment", "mcp", "skills":
            Color(red: 0.043, green: 0.424, blue: 0.722)
        case "evals-error-analysis", "evalsErrorAnalysis", "eval-reliability", "agent-harness":
            Color(red: 0.039, green: 0.451, blue: 0.467)
        case "planning-multi-agent", "planningMultiAgent", "multi-agent-systems", "a2a", "multi-agent":
            Color(red: 0.310, green: 0.275, blue: 0.898)
        case "production-engineering", "productionEngineering", "memory-context", "frontier-topics", "pi-deepseek-harness", "career-interview-arena":
            Color(red: 0.741, green: 0.133, blue: 0.282)
        default:
            Color(red: 0.678, green: 0.235, blue: 0.106)
        }
    }

    // MARK: - Arc Fluid Space Palette (7 Plan A Units + Legacy Aliases)
    public struct WorldSpacePalette: Sendable, Equatable {
        public let bezelStart: Color
        public let bezelEnd: Color
        public let accent: Color
        public let solidButtonFace: Color

        public init(
            bezelStart: Color,
            bezelEnd: Color,
            accent: Color,
            solidButtonFace: Color = SharedDesignTokens.solidButtonFace(for: "")
        ) {
            self.bezelStart = bezelStart
            self.bezelEnd = bezelEnd
            self.accent = accent
            self.solidButtonFace = solidButtonFace
        }

        public var bezelGradient: LinearGradient {
            LinearGradient(
                colors: [bezelStart, bezelEnd],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    /// Resolves the space bezel palette for any canonical 7-unit key or legacy v2/v3/v4 rawValue alias.
    public static func spacePalette(for themeKey: String) -> WorldSpacePalette {
        let buttonFace = solidButtonFace(for: themeKey)
        switch themeKey {
        case "llm-foundations":
            return WorldSpacePalette(
                bezelStart: Color("Space01MCPStart"),
                bezelEnd: Color("Space01MCPEnd"),
                accent: Color("Space01MCPAccent"),
                solidButtonFace: buttonFace
            )
        case "agentic-workflows", "agent-core":
            return WorldSpacePalette(
                bezelStart: Color("Space07LangGraphStart"),
                bezelEnd: Color("Space07LangGraphEnd"),
                accent: Color("Space07LangGraphAccent"),
                solidButtonFace: buttonFace
            )
        case "reflection-pattern", "agentic-workflow", "react-loop-langgraph":
            return WorldSpacePalette(
                bezelStart: Color("Space04HarnessStart"),
                bezelEnd: Color("Space04HarnessEnd"),
                accent: Color("Space04HarnessAccent"),
                solidButtonFace: buttonFace
            )
        case "tool-use-mcp", "tools-environment", "mcp", "skills":
            return WorldSpacePalette(
                bezelStart: Color("Space02SkillsStart"),
                bezelEnd: Color("Space02SkillsEnd"),
                accent: Color("Space02SkillsAccent"),
                solidButtonFace: buttonFace
            )
        case "evals-error-analysis", "eval-reliability", "agent-harness":
            return WorldSpacePalette(
                bezelStart: Color("Space05MultiAgentStart"),
                bezelEnd: Color("Space05MultiAgentEnd"),
                accent: Color("Space05MultiAgentAccent"),
                solidButtonFace: buttonFace
            )
        case "planning-multi-agent", "multi-agent-systems", "a2a", "multi-agent":
            return WorldSpacePalette(
                bezelStart: Color("Space03A2AStart"),
                bezelEnd: Color("Space03A2AEnd"),
                accent: Color("Space03A2AAccent"),
                solidButtonFace: buttonFace
            )
        case "production-engineering", "memory-context", "frontier-topics", "pi-deepseek-harness", "career-interview-arena":
            return WorldSpacePalette(
                bezelStart: Color("Space06FrontierStart"),
                bezelEnd: Color("Space06FrontierEnd"),
                accent: Color("Space06FrontierAccent"),
                solidButtonFace: buttonFace
            )
        default:
            return WorldSpacePalette(
                bezelStart: Color("Space01MCPStart"),
                bezelEnd: Color("Space01MCPEnd"),
                accent: accentTerracotta,
                solidButtonFace: buttonFace
            )
        }
    }
}
