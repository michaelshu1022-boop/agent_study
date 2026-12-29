import SwiftUI
import WidgetKit

/// Root widget entry renderer selecting full-bleed Small or Medium velvety-matte Panda layouts.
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
            PandaStreakBackdropView(
                mood: entry.mood,
                phase: entry.animationPhase,
                isMediumLayout: family == .systemMedium,
                surfaceFinish: entry.snapshot.studioPreference.surfaceFinish,
                themeKey: entry.snapshot.effectiveThemeKey
            )
        }
    }
}

/// Full-bleed bold 3-stop atmospheric gradient with luminous rim glow and lightweight
/// pure-SwiftUI ambient particles (sparkles / snowflakes / rain / ghost wisps).
struct PandaStreakBackdropView: View {
    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let mood: PandaStreakMood
    private let phase: Int
    private let isMediumLayout: Bool
    private let surfaceFinish: WidgetStudySnapshot.SurfaceFinish
    private let themeKey: String?

    init(
        mood: PandaStreakMood,
        phase: Int,
        isMediumLayout: Bool = false,
        surfaceFinish: WidgetStudySnapshot.SurfaceFinish = .atelierPaper,
        themeKey: String? = nil
    ) {
        self.mood = mood
        self.phase = ((phase % 4) + 4) % 4
        self.isMediumLayout = isMediumLayout
        self.surfaceFinish = surfaceFinish
        self.themeKey = themeKey
    }

    var body: some View {
        let theme = PandaStreakVisualPalette.theme(for: mood)
        if renderingMode == .fullColor {
            GeometryReader { proxy in
                ZStack {
                    LinearGradient(colors: theme.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing)
                    RadialGradient(
                        colors: [theme.glowColor.opacity(glowOpacity), theme.glowColor.opacity(0.12), .clear],
                        center: UnitPoint(x: glowCenterX, y: isMediumLayout ? 0.54 : 0.62),
                        startRadius: 6,
                        endRadius: max(proxy.size.width, proxy.size.height) * 0.68
                    )
                    if surfaceFinish == .worldTinted, let themeKey {
                        let worldAccent = SharedDesignTokens.spacePalette(for: themeKey).accent
                        RadialGradient(
                            colors: [worldAccent.opacity(0.30), worldAccent.opacity(0.08), .clear],
                            center: .topLeading,
                            startRadius: 4,
                            endRadius: max(proxy.size.width, proxy.size.height) * 0.72
                        )
                    }
                    PandaStreakAmbientParticlesLayer(
                        mood: mood,
                        sparkColor: theme.sparkColor,
                        phase: phase,
                        isMediumLayout: isMediumLayout
                    )
                    if surfaceFinish == .liquidGlass {
                        LinearGradient(
                            colors: [Color.white.opacity(0.20), Color.white.opacity(0.04), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                        ContainerRelativeShape()
                            .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                    }
                }
            }
        } else {
            Color.clear
        }
    }

    private var glowCenterX: CGFloat {
        if isMediumLayout {
            return reduceMotion ? 0.78 : (phase == 1 ? 0.81 : (phase == 3 ? 0.75 : 0.78))
        }
        return reduceMotion ? 0.52 : (phase == 1 ? 0.56 : (phase == 3 ? 0.48 : 0.52))
    }

    private var glowOpacity: Double {
        let base: Double = mood.isInactive ? 0.30 : 0.48
        return base + ((reduceMotion || phase.isMultiple(of: 2)) ? 0 : 0.06)
    }
}

/// Clean Duolingo-grade Small Home Screen layout:
/// Top-left crisp badge + bold rounded white streak number, oversized centered velvety-matte
/// Panda hero, and crisp 1-line white bottom status caption.
struct PandaStreakSmallView: View {
    private static let resumeURL = URL(string: "agentstudy://resume")
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let entry: PandaStreakEntry

    init(entry: PandaStreakEntry) {
        self.entry = entry
    }

    var body: some View {
        let theme = PandaStreakVisualPalette.theme(for: entry.mood)
        let isFullColor = renderingMode == .fullColor
        let counterText = entry.mood.smallCounterText(
            streakDays: entry.effectiveStreakDays,
            missedDays: entry.effectiveMissedDays
        )
        let focusCaption = widgetFocusCaption(for: entry.snapshot)
        let badgeRingAccent: Color? = (isFullColor && entry.snapshot.studioPreference.surfaceFinish == .worldTinted)
            ? SharedDesignTokens.spacePalette(for: entry.snapshot.effectiveThemeKey).accent
            : nil

        GeometryReader { proxy in
            ZStack {
                PandaStreakMascotView(mood: entry.mood, phase: entry.animationPhase)
                    .frame(width: proxy.size.width * 0.86, height: proxy.size.height * 0.74, alignment: .bottom)
                    .position(x: proxy.size.width * 0.52, y: proxy.size.height * 0.54)

                if isFullColor {
                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        LinearGradient(
                            colors: [.clear, theme.bottomColor.opacity(0.45), theme.bottomColor.opacity(0.78)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(height: proxy.size.height * 0.36)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 5) {
                        PandaStreakBadgeIcon(
                            mood: entry.mood,
                            tint: isFullColor ? theme.badgeTint : .primary,
                            size: 20,
                            phase: entry.animationPhase,
                            ringAccent: badgeRingAccent
                        )
                        Text(counterText)
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .foregroundStyle(isFullColor ? Color.white : .primary)
                            .shadow(color: isFullColor ? Color.black.opacity(0.22) : .clear, radius: 2, y: 1)
                        Spacer(minLength: 4)
                    }
                    .padding(.top, 11)
                    .padding(.horizontal, 12)

                    Spacer(minLength: 0)

                    smallBottomCaption(isFullColor: isFullColor, focusCaption: focusCaption)
                        .padding(.horizontal, 11)
                        .padding(.bottom, 10)
                }
                .frame(width: proxy.size.width, height: proxy.size.height, alignment: .topLeading)
            }
        }
        .widgetURL(entry.snapshot.primaryDeepLinkURL ?? Self.resumeURL)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(entry.mood.displayName)，\(counterText)，\(focusCaption ?? entry.mood.smallBottomCaption)")
    }

    @ViewBuilder
    private func smallBottomCaption(isFullColor: Bool, focusCaption: String?) -> some View {
        if let focusCaption {
            Text(focusCaption)
                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                .foregroundStyle(isFullColor ? Color.white : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .shadow(color: isFullColor ? Color.black.opacity(0.32) : .clear, radius: 3, y: 1)
        } else if entry.mood == .eveningHurry {
            HStack(spacing: 4) {
                Text("今晚冲刺")
                Text(timerInterval: entry.date...entry.midnightDeadline, countsDown: true)
                    .monospacedDigit()
            }
            .font(.system(size: 12.5, weight: .heavy, design: .rounded))
            .foregroundStyle(isFullColor ? Color.white : .primary)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .shadow(color: isFullColor ? Color.black.opacity(0.32) : .clear, radius: 3, y: 1)
        } else {
            Text(entry.mood.smallBottomCaption)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(isFullColor ? Color.white : .primary)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .shadow(color: isFullColor ? Color.black.opacity(0.32) : .clear, radius: 3, y: 1)
        }
    }
}

/// Clean Duolingo-grade Medium Home Screen layout:
/// Left side large bold white headline (`1 天 🔥` / `7 天没见`) + 1 warm concise human subtitle;
/// Right side oversized full-height velvety-matte Panda hero — zero bottom buttons or clutter.
struct PandaStreakMediumView: View {
    private static let resumeURL = URL(string: "agentstudy://resume")
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let entry: PandaStreakEntry

    init(entry: PandaStreakEntry) {
        self.entry = entry
    }

    var body: some View {
        let theme = PandaStreakVisualPalette.theme(for: entry.mood)
        let isFullColor = renderingMode == .fullColor
        let headline = entry.mood.mediumHeroHeadline(
            streakDays: entry.effectiveStreakDays,
            missedDays: entry.effectiveMissedDays
        )
        let focusCaption = widgetFocusCaption(for: entry.snapshot)
        let subtitle = focusCaption ?? entry.mood.mediumWarmSubtitle(
            streakDays: entry.effectiveStreakDays,
            missedDays: entry.effectiveMissedDays,
            previousStreak: entry.snapshot.previousStreakBeforeBreak
        )
        let badgeRingAccent: Color? = (isFullColor && entry.snapshot.studioPreference.surfaceFinish == .worldTinted)
            ? SharedDesignTokens.spacePalette(for: entry.snapshot.effectiveThemeKey).accent
            : nil

        GeometryReader { proxy in
            let leftWidth = proxy.size.width * 0.56
            let rightWidth = proxy.size.width - leftWidth

            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .center, spacing: 7) {
                        Text(headline)
                            .font(.system(size: 38, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                            .foregroundStyle(isFullColor ? Color.white : .primary)
                            .shadow(color: isFullColor ? Color.black.opacity(0.20) : .clear, radius: 3, y: 1)

                        if entry.mood.showsMediumHeroBadge {
                            PandaStreakBadgeIcon(
                                mood: entry.mood,
                                tint: isFullColor ? theme.badgeTint : .primary,
                                size: 28,
                                phase: entry.animationPhase,
                                ringAccent: badgeRingAccent
                            )
                        }
                    }

                    mediumSubtitleView(
                        subtitle: subtitle,
                        showsEveningCountdown: focusCaption == nil && entry.mood == .eveningHurry,
                        color: isFullColor ? Color.white.opacity(0.92) : .secondary
                    )
                }
                .padding(.leading, 18)
                .padding(.trailing, 4)
                .frame(width: leftWidth, height: proxy.size.height, alignment: .leading)

                ZStack(alignment: .bottom) {
                    PandaStreakMascotView(mood: entry.mood, phase: entry.animationPhase)
                        .frame(width: rightWidth * 0.98, height: proxy.size.height * 0.92, alignment: .bottom)
                        .padding(.trailing, 6)
                        .padding(.bottom, entry.mood == .missed7PlusGhost ? 4 : 0)
                }
                .frame(width: rightWidth, height: proxy.size.height, alignment: .bottom)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .widgetURL(entry.snapshot.primaryDeepLinkURL ?? Self.resumeURL)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(headline)，\(subtitle)")
    }

    @ViewBuilder
    private func mediumSubtitleView(subtitle: String, showsEveningCountdown: Bool, color: Color) -> some View {
        if showsEveningCountdown {
            HStack(spacing: 4) {
                Text("距断签还剩")
                Text(timerInterval: entry.date...entry.midnightDeadline, countsDown: true)
                    .monospacedDigit()
            }
            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.78)
        } else {
            Text(subtitle)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(color)
                .lineLimit(2)
                .minimumScaleFactor(0.82)
        }
    }
}

private func widgetFocusCaption(for snapshot: WidgetStudySnapshot) -> String? {
    switch snapshot.studioPreference.focusMode {
    case .streakCompanion:
        return nil
    case .quickReview30s:
        return snapshot.dueReviewCount > 0
            ? "待复习 \(snapshot.dueReviewCount) 张 · 轻点速练"
            : "快速复习 · 轻点巩固"
    case .nextLesson:
        return "第 \(snapshot.nextChapterCode) 课 · \(snapshot.nextChapterTitle)"
    }
}

private struct PandaStreakBadgeIcon: View {
    let mood: PandaStreakMood
    let tint: Color
    let size: CGFloat
    let phase: Int
    var ringAccent: Color? = nil

    var body: some View {
        let motionStyle: WidgetSymbolMotionStyle = mood.isUrgent ? .urgent : (mood.isInactive ? .ambient : .bounce)
        let icon = Image(systemName: mood.symbolName)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .foregroundStyle(tint)
            .shadow(color: tint.opacity(0.45), radius: 4, y: 1)
            .widgetAccentable()
            .widgetGuardedSymbolEffect(style: motionStyle, trigger: phase)
            .accessibilityHidden(true)

        if let ringAccent {
            icon
                .padding(4)
                .background(Circle().fill(Color.black.opacity(0.18)))
                .overlay(Circle().strokeBorder(ringAccent.opacity(0.85), lineWidth: 1.5))
        } else {
            icon
        }
    }
}

private struct PandaStreakMascotView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let mood: PandaStreakMood
    let phase: Int

    var body: some View {
        let safePhase = ((phase % 4) + 4) % 4
        let tilt: Double = reduceMotion ? 0 : (safePhase == 1 ? -1.4 : (safePhase == 3 ? 1.4 : 0))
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
            Image(mood.assetName)
                .resizable()
                .widgetAccentedRenderingMode(.fullColor)
                .scaledToFit()
        } else {
            Image(mood.assetName)
                .resizable()
                .scaledToFit()
        }
    }
}

/// Mood-matched lightweight pure-SwiftUI ambient particles placed strictly around the
/// Panda perimeter so they never overlap headline or subtitle typography.
private struct PandaStreakAmbientParticlesLayer: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let mood: PandaStreakMood
    let sparkColor: Color
    let phase: Int
    let isMediumLayout: Bool

    var body: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            let dy: CGFloat = reduceMotion ? 0 : (phase.isMultiple(of: 2) ? -2 : 2)
            let dx: CGFloat = reduceMotion ? 0 : (phase == 1 ? 2 : (phase == 3 ? -2 : 0))

            ZStack {
                switch mood {
                case .freezeShielded:
                    snowLayer(w: w, h: h, dx: dx, dy: dy)
                case .streakBroken, .missed5Days:
                    rainLayer(w: w, h: h, dy: dy)
                case .missed7PlusGhost:
                    ghostWispsLayer(w: w, h: h, dx: dx, dy: dy)
                default:
                    sparkleLayer(w: w, h: h, dx: dx, dy: dy)
                }
            }
        }
        .allowsHitTesting(false)
    }

    private func sparkleLayer(w: CGFloat, h: CGFloat, dx: CGFloat, dy: CGFloat) -> some View {
        let alpha: Double = mood.isInactive ? 0.42 : 0.72
        return ZStack {
            PandaSparkDiamondShape().fill(sparkColor.opacity(alpha))
                .frame(width: 9, height: 9).position(x: w * (isMediumLayout ? 0.62 : 0.86) + dx, y: h * 0.20 + dy)
            PandaSparkDiamondShape().fill(sparkColor.opacity(alpha * 0.75))
                .frame(width: 7, height: 7).position(x: w * (isMediumLayout ? 0.93 : 0.16) - dx, y: h * (isMediumLayout ? 0.24 : 0.68) - dy)
            Circle().fill(sparkColor.opacity(alpha * 0.60))
                .frame(width: 4, height: 4).position(x: w * (isMediumLayout ? 0.90 : 0.88) + dx, y: h * 0.64 + dy)
        }
    }

    private func snowLayer(w: CGFloat, h: CGFloat, dx: CGFloat, dy: CGFloat) -> some View {
        ZStack {
            Image(systemName: "snowflake").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.white.opacity(0.42))
                .position(x: w * (isMediumLayout ? 0.64 : 0.84) + dx, y: h * 0.20 + dy)
            Image(systemName: "snowflake").font(.system(size: 10, weight: .semibold)).foregroundStyle(Color.white.opacity(0.32))
                .position(x: w * (isMediumLayout ? 0.92 : 0.18) - dx, y: h * 0.54 - dy)
            Circle().fill(Color.white.opacity(0.45)).frame(width: 4.5, height: 4.5)
                .position(x: w * (isMediumLayout ? 0.78 : 0.72) + dx, y: h * 0.14 - dy)
            Circle().fill(Color.white.opacity(0.32)).frame(width: 3.5, height: 3.5)
                .position(x: w * 0.92 - dx, y: h * 0.72 + dy)
        }
    }

    private func rainLayer(w: CGFloat, h: CGFloat, dy: CGFloat) -> some View {
        let offsets: [(CGFloat, CGFloat, CGFloat)] = isMediumLayout
            ? [(0.62, 0.22, 18), (0.76, 0.16, 22), (0.90, 0.24, 16), (0.68, 0.56, 15), (0.93, 0.60, 18)]
            : [(0.22, 0.34, 18), (0.48, 0.16, 16), (0.82, 0.22, 22), (0.88, 0.58, 16)]
        return ZStack {
            ForEach(Array(offsets.enumerated()), id: \.offset) { _, drop in
                Capsule().fill(Color.white.opacity(0.18)).frame(width: 1.5, height: drop.2)
                    .rotationEffect(.degrees(18)).position(x: w * drop.0, y: h * drop.1 + dy)
            }
        }
    }

    private func ghostWispsLayer(w: CGFloat, h: CGFloat, dx: CGFloat, dy: CGFloat) -> some View {
        ZStack {
            Circle().fill(sparkColor.opacity(0.22)).frame(width: 12, height: 12).blur(radius: 2)
                .position(x: w * (isMediumLayout ? 0.64 : 0.84) + dx, y: h * 0.24 + dy)
            Circle().fill(sparkColor.opacity(0.18)).frame(width: 9, height: 9).blur(radius: 1.5)
                .position(x: w * (isMediumLayout ? 0.93 : 0.18) - dx, y: h * 0.64 - dy)
        }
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
