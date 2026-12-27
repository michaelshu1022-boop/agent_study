import AppIntents
import SwiftUI
import WidgetKit

/// Root widget entry renderer selecting Small or Medium full-bleed Duolingo-grade Panda layouts.
struct PandaStreakWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    private let entry: PandaStreakEntry

    init(entry: PandaStreakEntry) {
        self.entry = entry
    }

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                PandaStreakSmallView(entry: entry)
            case .systemMedium:
                PandaStreakMediumView(entry: entry)
            default:
                PandaStreakSmallView(entry: entry)
            }
        }
        .containerBackground(for: .widget) {
            PandaStreakBackdropView(mood: entry.mood, phase: entry.animationPhase)
        }
    }
}

/// Full-bleed bold 3-stop atmospheric gradient with radial rim glow and flat 2D graphic sparks
/// shifting subtly across timeline phases while cleanly respecting iOS 18 Tinted rendering mode.
struct PandaStreakBackdropView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let mood: PandaStreakMood
    private let phase: Int

    init(mood: PandaStreakMood, phase: Int) {
        self.mood = mood
        self.phase = ((phase % 4) + 4) % 4
    }

    var body: some View {
        let theme = PandaStreakVisualPalette.theme(for: mood)
        if renderingMode == .fullColor {
            GeometryReader { proxy in
                ZStack {
                    LinearGradient(colors: theme.gradientColors, startPoint: .top, endPoint: .bottom)
                    RadialGradient(
                        colors: [theme.glowColor.opacity(glowOpacity), theme.glowColor.opacity(0.08), .clear],
                        center: UnitPoint(x: glowCenterX, y: 0.80),
                        startRadius: 8,
                        endRadius: max(proxy.size.width, proxy.size.height) * 0.72
                    )
                    PandaStreakFloatingSparksLayer(
                        sparkColor: theme.sparkColor,
                        phase: phase,
                        isSubtle: mood.isInactive
                    )
                }
            }
        } else {
            Color.clear
        }
    }

    private var glowCenterX: CGFloat { reduceMotion ? 0.50 : (phase == 1 ? 0.56 : (phase == 3 ? 0.44 : 0.50)) }
    private var glowOpacity: Double { (mood.isInactive ? 0.24 : 0.40) + ((reduceMotion || phase.isMultiple(of: 2)) ? 0 : 0.08) }
}

/// Compact Small layout: top bold counter + animated badge + crisp 1-line nudge,
/// large velvety-matte Panda bust anchored flush to the bottom 62%.
struct PandaStreakSmallView: View {
    private static let resumeURL = URL(string: "agentstudy://resume")
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let entry: PandaStreakEntry

    init(entry: PandaStreakEntry) {
        self.entry = entry
    }

    var body: some View {
        let theme = PandaStreakVisualPalette.theme(for: entry.mood)
        GeometryReader { proxy in
            VStack(spacing: 0) {
                smallHeader(theme: theme)
                    .padding(.top, 11)
                    .padding(.horizontal, 10)
                Spacer(minLength: 2)
                PandaStreakMascotView(mood: entry.mood, phase: entry.animationPhase)
                    .frame(width: proxy.size.width * 0.90, height: proxy.size.height * 0.62, alignment: .bottom)
                    .frame(maxWidth: .infinity, alignment: .bottom)
            }
            .frame(width: proxy.size.width, height: proxy.size.height, alignment: .bottom)
        }
        .widgetURL(Self.resumeURL)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.mood.displayName)，\(entry.counterText)，\(entry.headlineText)")
    }

    private func smallHeader(theme: PandaStreakTheme) -> some View {
        let isFullColor = renderingMode == .fullColor
        return VStack(spacing: 2) {
            HStack(alignment: .center, spacing: 5) {
                PandaStreakCounterRow(
                    mood: entry.mood,
                    counterText: entry.counterText,
                    theme: theme,
                    isFullColor: isFullColor,
                    iconSize: 20,
                    numberSize: 36,
                    phase: entry.animationPhase
                )
                if entry.isPreviewMode {
                    Text("预览")
                        .font(.system(size: 9, weight: .bold, design: .rounded))
                        .foregroundStyle(isFullColor ? theme.primaryTextColor : .primary)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(isFullColor ? Color.white.opacity(0.22) : Color.primary.opacity(0.14)))
                }
            }
            smallNudgeLine(color: isFullColor ? theme.secondaryTextColor : .secondary)
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private func smallNudgeLine(color: Color) -> some View {
        if entry.mood == .eveningHurry {
            HStack(spacing: 4) {
                Text("今晚冲刺")
                Text(timerInterval: entry.date...entry.midnightDeadline, countsDown: true)
                    .monospacedDigit()
            }
            .font(.system(size: 11.5, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        } else {
            Text(entry.headlineText)
                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .multilineTextAlignment(.center)
        }
    }
}

/// Wide Medium layout: Left 56% bold counter, nudge, and interactive action row;
/// Right 44% velvety-matte Panda bust anchored flush to bottom-right with ambient glow.
struct PandaStreakMediumView: View {
    private static let resumeURL = URL(string: "agentstudy://resume")
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let entry: PandaStreakEntry

    init(entry: PandaStreakEntry) {
        self.entry = entry
    }

    var body: some View {
        let theme = PandaStreakVisualPalette.theme(for: entry.mood)
        GeometryReader { proxy in
            let leftWidth = proxy.size.width * 0.56
            let rightWidth = proxy.size.width - leftWidth
            HStack(spacing: 0) {
                mediumLeftColumn(theme: theme)
                    .frame(width: leftWidth, height: proxy.size.height, alignment: .leading)
                mediumRightStage(theme: theme, width: rightWidth, height: proxy.size.height)
                    .frame(width: rightWidth, height: proxy.size.height, alignment: .bottomTrailing)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    private func mediumLeftColumn(theme: PandaStreakTheme) -> some View {
        let isFullColor = renderingMode == .fullColor
        return VStack(alignment: .leading, spacing: 5) {
            VStack(alignment: .leading, spacing: 4) {
                PandaStreakCounterRow(
                    mood: entry.mood,
                    counterText: entry.counterText,
                    theme: theme,
                    isFullColor: isFullColor,
                    iconSize: 22,
                    numberSize: 40,
                    phase: entry.animationPhase
                )
                Text(entry.headlineText)
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(isFullColor ? theme.primaryTextColor : .primary)
                    .lineLimit(2)
                    .minimumScaleFactor(0.82)
                mediumSubtitleView(color: isFullColor ? theme.secondaryTextColor : .secondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("\(entry.counterText)，\(entry.mood.displayName)，\(entry.headlineText)")

            Spacer(minLength: 4)
            mediumActionRow(theme: theme, isFullColor: isFullColor)
        }
        .padding(.top, 13)
        .padding(.bottom, 12)
        .padding(.leading, 14)
        .padding(.trailing, 2)
    }

    @ViewBuilder
    private func mediumSubtitleView(color: Color) -> some View {
        if entry.mood == .eveningHurry {
            HStack(spacing: 4) {
                Text("距断签")
                Text(timerInterval: entry.date...entry.midnightDeadline, countsDown: true)
                    .monospacedDigit()
            }
            .font(.system(size: 11.5, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        } else if let subtitle = entry.subtitleText, !subtitle.isEmpty {
            Text(subtitle)
                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.84)
        }
    }

    private func mediumActionRow(theme: PandaStreakTheme, isFullColor: Bool) -> some View {
        let pillFill = isFullColor ? Color.white.opacity(0.18) : Color.primary.opacity(0.12)
        let pillStroke = isFullColor ? Color.white.opacity(0.26) : Color.primary.opacity(0.24)
        return HStack(spacing: 5) {
            if let resumeURL = Self.resumeURL {
                Link(destination: resumeURL) {
                    Text(entry.mood.ctaTitle)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(isFullColor ? theme.ctaForegroundColor : .primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(isFullColor ? theme.ctaBackgroundColor : Color.primary.opacity(0.16)))
                }
                .accessibilityLabel("\(entry.mood.ctaTitle)，继续学习")
            }

            Button(intent: CycleStreakPreviewMoodIntent()) {
                HStack(spacing: 3) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 10, weight: .bold))
                        .accessibilityHidden(true)
                    if !entry.isPreviewMode {
                        Text("换表情")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }
                }
                .foregroundStyle(isFullColor ? theme.primaryTextColor : .primary)
                .padding(.horizontal, entry.isPreviewMode ? 8 : 7)
                .padding(.vertical, 6)
                .background(Capsule().fill(pillFill))
                .overlay(Capsule().strokeBorder(pillStroke, lineWidth: 0.8))
            }
            .buttonStyle(.plain)
            .invalidatableContent()
            .accessibilityLabel("切换预览熊猫连胜表情")

            if entry.isPreviewMode {
                Button(intent: ResetStreakAutoMoodIntent()) {
                    Text("自动")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .foregroundStyle(isFullColor ? theme.primaryTextColor : .primary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 6)
                        .background(Capsule().fill(isFullColor ? Color.black.opacity(0.24) : Color.primary.opacity(0.12)))
                        .overlay(Capsule().strokeBorder(pillStroke, lineWidth: 0.8))
                }
                .buttonStyle(.plain)
                .invalidatableContent()
                .accessibilityLabel("恢复自动连胜表情")
            }
        }
    }

    private func mediumRightStage(theme: PandaStreakTheme, width: CGFloat, height: CGFloat) -> some View {
        ZStack(alignment: .bottomTrailing) {
            if renderingMode == .fullColor {
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [theme.glowColor.opacity(0.42), .clear],
                            center: .center,
                            startRadius: 8,
                            endRadius: width * 0.65
                        )
                    )
                    .frame(width: width * 1.05, height: width * 1.05)
                    .offset(x: 10, y: 24)
            }
            PandaStreakMascotView(mood: entry.mood, phase: entry.animationPhase)
                .frame(width: width * 0.96, height: height * 0.90, alignment: .bottomTrailing)
                .padding(.trailing, 4)
        }
    }
}

private extension PandaStreakEntry {
    var counterText: String {
        mood.formattedCounterText(streakDays: effectiveStreakDays, missedDays: effectiveMissedDays, previousStreak: snapshot.previousStreakBeforeBreak)
    }
    var headlineText: String {
        mood.resolvedHeadline(streakDays: effectiveStreakDays, missedDays: effectiveMissedDays, previousStreak: snapshot.previousStreakBeforeBreak)
    }
    var subtitleText: String? {
        mood.resolvedSubtitle(streakDays: effectiveStreakDays, missedDays: effectiveMissedDays, previousStreak: snapshot.previousStreakBeforeBreak)
    }
}

private struct PandaStreakCounterRow: View {
    let mood: PandaStreakMood
    let counterText: String
    let theme: PandaStreakTheme
    let isFullColor: Bool
    let iconSize: CGFloat
    let numberSize: CGFloat
    let phase: Int

    var body: some View {
        let motionStyle: WidgetSymbolMotionStyle = mood.isUrgent ? .urgent : (mood.isInactive ? .ambient : .bounce)
        HStack(alignment: .center, spacing: 5) {
            Image(systemName: mood.symbolName)
                .font(.system(size: iconSize, weight: .bold, design: .rounded))
                .foregroundStyle(isFullColor ? theme.badgeTint : .primary)
                .widgetAccentable()
                .widgetGuardedSymbolEffect(style: motionStyle, trigger: phase)
                .accessibilityHidden(true)
            Text(counterText)
                .font(.system(size: numberSize, weight: .black, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.58)
                .foregroundStyle(isFullColor ? theme.primaryTextColor : .primary)
        }
    }
}

private struct PandaStreakMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let mood: PandaStreakMood
    let phase: Int

    var body: some View {
        let safePhase = ((phase % 4) + 4) % 4
        let tilt: Double = reduceMotion ? 0 : (safePhase == 1 ? -1.5 : (safePhase == 3 ? 1.5 : 0))
        let floatY: CGFloat = reduceMotion ? 0 : (
            mood == .missed7PlusGhost
                ? (safePhase == 1 ? -5 : (safePhase == 2 ? -2 : (safePhase == 3 ? -6 : -1)))
                : (safePhase.isMultiple(of: 2) ? 0 : -1.5)
        )
        renderedImage
            .rotationEffect(.degrees(tilt), anchor: .bottom)
            .offset(y: floatY)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var renderedImage: some View {
        if #available(iOS 18.0, *) {
            Image(mood.assetName).resizable().widgetAccentedRenderingMode(.fullColor).scaledToFit()
        } else {
            Image(mood.assetName).resizable().scaledToFit()
        }
    }
}

private struct PandaStreakFloatingSparksLayer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let sparkColor: Color
    let phase: Int
    let isSubtle: Bool

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width, h = proxy.size.height
            let dy: CGFloat = reduceMotion ? 0 : (phase.isMultiple(of: 2) ? -2.5 : 2.5)
            let dx: CGFloat = reduceMotion ? 0 : (phase == 1 ? 2.5 : (phase == 3 ? -2.5 : 0))
            let alpha: Double = isSubtle ? 0.36 : 0.72
            ZStack {
                PandaSparkDiamondShape().fill(sparkColor.opacity(alpha))
                    .frame(width: 10, height: 10).position(x: w * 0.14 + dx, y: h * 0.44 + dy)
                PandaSparkDiamondShape().fill(sparkColor.opacity(alpha * 0.85))
                    .frame(width: 8, height: 8).position(x: w * 0.88 - dx, y: h * 0.24 - dy)
                Circle().fill(sparkColor.opacity(alpha * 0.65))
                    .frame(width: 4.5, height: 4.5).position(x: w * 0.82 + dx, y: h * 0.56 + dy)
                Circle().fill(sparkColor.opacity(alpha * 0.50))
                    .frame(width: 3.5, height: 3.5).position(x: w * 0.22 - dx, y: h * 0.72 - dy)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct PandaSparkDiamondShape: Shape {
    func path(in rect: CGRect) -> Path {
        let mx = rect.midX, my = rect.midY, px = rect.width * 0.18, py = rect.height * 0.18
        var path = Path()
        path.move(to: CGPoint(x: mx, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: my), control: CGPoint(x: mx + px, y: my - py))
        path.addQuadCurve(to: CGPoint(x: mx, y: rect.maxY), control: CGPoint(x: mx + px, y: my + py))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: my), control: CGPoint(x: mx - px, y: my + py))
        path.addQuadCurve(to: CGPoint(x: mx, y: rect.minY), control: CGPoint(x: mx - px, y: my - py))
        path.closeSubpath()
        return path
    }
}
