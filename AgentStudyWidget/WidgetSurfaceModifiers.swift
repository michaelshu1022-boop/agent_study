import SwiftUI
import WidgetKit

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

