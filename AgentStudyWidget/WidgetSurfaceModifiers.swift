import AppIntents
import SwiftUI
import WidgetKit

/// Extension-safe SF Symbol wrapper that activates iOS 18 Tinted Home Screen accented rendering
/// while preserving crisp Display P3 tinting on iOS 17.
struct WidgetTintedAccentImage: View {
    private let systemName: String
    private let tint: Color
    private let font: Font

    init(
        systemName: String,
        tint: Color,
        font: Font = SharedTypography.footnote
    ) {
        self.systemName = systemName
        self.tint = tint
        self.font = font
    }

    var body: some View {
        tintedSymbol
            .font(font)
            .foregroundStyle(tint)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var tintedSymbol: some View {
        if #available(iOS 18.0, *) {
            Image(systemName: systemName)
                .widgetAccentedRenderingMode(.accented)
        } else {
            Image(systemName: systemName)
        }
    }
}

/// Adaptive widget card chrome bridging iOS 26 Liquid Glass (`.glassEffect`) and Display P3
/// Craft paper / world-tinted surfaces on iOS 17–25 in pure SwiftUI.
struct WidgetAdaptiveCardChrome<Content: View>: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let surfaceFinish: WidgetStudySnapshot.SurfaceFinish
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let cornerRadius: CGFloat
    private let content: Content

    init(
        surfaceFinish: WidgetStudySnapshot.SurfaceFinish,
        palette: SharedDesignTokens.WorldSpacePalette,
        cornerRadius: CGFloat = SharedDesignTokens.Radius.inset,
        @ViewBuilder content: () -> Content
    ) {
        self.surfaceFinish = surfaceFinish
        self.palette = palette
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if surfaceFinish == .liquidGlass {
            if #available(iOS 26.0, *) {
                content
                    .glassEffect(.regular, in: shape)
            } else {
                fallbackChrome(shape: shape)
            }
        } else {
            fallbackChrome(shape: shape)
        }
        #else
        fallbackChrome(shape: shape)
        #endif
    }

    private func fallbackChrome(shape: RoundedRectangle) -> some View {
        content
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    if renderingMode == .fullColor {
                        switch surfaceFinish {
                        case .atelierPaper:
                            Color.clear
                        case .worldTinted:
                            shape.fill(palette.accent.opacity(0.08))
                        case .liquidGlass:
                            shape.fill(palette.bezelGradient.opacity(0.10))
                        }
                    }
                }
            }
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(
                    surfaceFinish == .worldTinted
                        ? palette.accent.opacity(0.45)
                        : SharedDesignTokens.borderHairline,
                    lineWidth: 1
                )
            }
    }
}

/// First-principles interactive widget button (`>= 44pt` touch target, `.invalidatableContent()`,
/// and calibrated Display P3 Light/Dark WCAG contrast without static white on terracotta).
struct WidgetPrimaryActionButton<Intent: AppIntent>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let title: String
    private let systemImage: String
    private let intent: Intent
    private let accent: Color
    private let isProminent: Bool

    init(
        title: String,
        systemImage: String,
        intent: Intent,
        accent: Color = SharedDesignTokens.accentTerracotta,
        isProminent: Bool = true
    ) {
        self.title = title
        self.systemImage = systemImage
        self.intent = intent
        self.accent = accent
        self.isProminent = isProminent
    }

    var body: some View {
        Button(intent: intent) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                WidgetTintedAccentImage(
                    systemName: systemImage,
                    tint: iconForeground,
                    font: SharedTypography.footnote
                )
                Text(title)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(labelForeground)
                    .lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(Capsule())
            .background { buttonBackground }
            .overlay { buttonBorder }
        }
        .buttonStyle(.plain)
        .invalidatableContent()
    }

    private var prominentForeground: Color {
        colorScheme == .dark
            ? SharedDesignTokens.canvasPrimary
            : SharedDesignTokens.inkPrimary
    }

    private var labelForeground: Color {
        if isProminent && renderingMode == .fullColor {
            return prominentForeground
        }
        return SharedDesignTokens.inkPrimary
    }

    private var iconForeground: Color {
        if isProminent && renderingMode == .fullColor {
            return prominentForeground
        }
        return accent
    }

    @ViewBuilder
    private var buttonBackground: some View {
        if isProminent && renderingMode == .fullColor {
            Capsule().fill(SharedDesignTokens.accentTerracotta)
        } else {
            ZStack {
                Capsule().fill(SharedDesignTokens.surfaceCard)
                if renderingMode == .fullColor {
                    Capsule().fill(accent.opacity(0.08))
                }
            }
        }
    }

    @ViewBuilder
    private var buttonBorder: some View {
        if isProminent && renderingMode == .fullColor {
            Capsule().strokeBorder(SharedDesignTokens.accentTerracotta.opacity(0.35), lineWidth: 1)
        } else {
            Capsule().strokeBorder(
                isProminent ? accent : SharedDesignTokens.borderHairline,
                lineWidth: isProminent ? 1.5 : 1
            )
        }
    }
}

/// Calibrated Display P3 widget container backdrop honoring surface finish and tinted rendering mode.
struct WidgetContainerBackdrop: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let surfaceFinish: WidgetStudySnapshot.SurfaceFinish
    private let palette: SharedDesignTokens.WorldSpacePalette

    init(
        surfaceFinish: WidgetStudySnapshot.SurfaceFinish,
        palette: SharedDesignTokens.WorldSpacePalette
    ) {
        self.surfaceFinish = surfaceFinish
        self.palette = palette
    }

    var body: some View {
        ZStack {
            SharedDesignTokens.canvasPrimary
            if renderingMode == .fullColor {
                switch surfaceFinish {
                case .atelierPaper:
                    palette.bezelGradient.opacity(0.10)
                case .worldTinted:
                    palette.bezelGradient.opacity(0.24)
                case .liquidGlass:
                    palette.bezelGradient.opacity(0.16)
                }
            }
        }
    }
}

/// Extension-safe symbol animation style bridging iOS 17 `.pulse`/`.bounce`
/// and iOS 18 `.breathe`/`.wiggle` progressive enhancements.
enum WidgetSymbolMotionStyle: Sendable {
    case ambient
    case urgent
    case bounce
}

/// Applies guarded SF Symbol motion effects safely on iOS 17.0+ while unlocking
/// iOS 18 `.breathe` and `.wiggle` effects when available.
struct WidgetGuardedSymbolEffectModifier: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let style: WidgetSymbolMotionStyle
    private let trigger: Int
    private let isActive: Bool

    init(
        style: WidgetSymbolMotionStyle,
        trigger: Int = 0,
        isActive: Bool = true
    ) {
        self.style = style
        self.trigger = trigger
        self.isActive = isActive
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if reduceMotion {
            content
        } else {
            switch style {
            case .ambient:
                if #available(iOS 18.0, *) {
                    content.symbolEffect(.breathe, options: .repeating, isActive: isActive)
                } else {
                    content.symbolEffect(.pulse, options: .repeating, isActive: isActive)
                }
            case .urgent:
                if #available(iOS 18.0, *) {
                    content.symbolEffect(.wiggle, options: .repeating, isActive: isActive)
                } else {
                    content.symbolEffect(.pulse, options: .repeating, isActive: isActive)
                }
            case .bounce:
                content.symbolEffect(.bounce, value: trigger)
            }
        }
    }
}

extension View {
    func widgetGuardedSymbolEffect(
        style: WidgetSymbolMotionStyle,
        trigger: Int = 0,
        isActive: Bool = true
    ) -> some View {
        modifier(
            WidgetGuardedSymbolEffectModifier(
                style: style,
                trigger: trigger,
                isActive: isActive
            )
        )
    }
}

