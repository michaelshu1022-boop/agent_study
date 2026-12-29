import SwiftUI

/// Live animated WYSIWYG previews for the 10-Mood Panda Streak Home Screen widgets
/// (`Small` / `Medium`) and `QuickFocusLockScreenWidget` (`Lock Screen`), matching
/// `PandaStreakWidgetViews` pixel-for-pixel with smooth spring & breathing Panda motion.
public struct StudioWidgetPreviewCards: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isBreathing: Bool = false

    private let stageMode: StudioPreviewStageMode
    private let snapshot: WidgetStudySnapshot
    private let mood: PandaStreakMood
    private let streakDays: Int
    private let missedDays: Int
    private let previousStreak: Int
    private let isAutoFollow: Bool
    private let motionAsset: LottieMotionAsset
    private let motionReplayTick: Int
    private let moodPulseTick: Int
    private let onCycleMood: @MainActor () -> Void

    public init(
        stageMode: StudioPreviewStageMode,
        snapshot: WidgetStudySnapshot,
        mood: PandaStreakMood,
        streakDays: Int,
        missedDays: Int,
        previousStreak: Int,
        isAutoFollow: Bool,
        motionAsset: LottieMotionAsset,
        motionReplayTick: Int,
        moodPulseTick: Int,
        onCycleMood: @escaping @MainActor () -> Void
    ) {
        self.stageMode = stageMode
        self.snapshot = snapshot
        self.mood = mood
        self.streakDays = streakDays
        self.missedDays = missedDays
        self.previousStreak = previousStreak
        self.isAutoFollow = isAutoFollow
        self.motionAsset = motionAsset
        self.motionReplayTick = motionReplayTick
        self.moodPulseTick = moodPulseTick
        self.onCycleMood = onCycleMood
    }

    private var theme: PandaStreakTheme {
        PandaStreakVisualPalette.theme(for: mood)
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: snapshot.effectiveThemeKey)
    }

    private var smallCounter: String {
        mood.smallCounterText(streakDays: streakDays, missedDays: missedDays)
    }

    private var mediumHeadline: String {
        mood.mediumHeroHeadline(streakDays: streakDays, missedDays: missedDays)
    }

    private var focusCaptionOverride: String? {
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

    private var mediumSubtitle: String {
        focusCaptionOverride ?? mood.mediumWarmSubtitle(
            streakDays: streakDays,
            missedDays: missedDays,
            previousStreak: previousStreak
        )
    }

    private var midnightDeadline: Date {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: .now)
        return calendar.date(byAdding: .day, value: 1, to: startOfToday) ?? Date.now.addingTimeInterval(3600)
    }

    public var body: some View {
        Group {
            switch stageMode {
            case .widgetSmall:
                smallWidgetCard
            case .widgetMedium, .widgetLarge:
                mediumWidgetCard
            case .lockScreen, .dynamicIsland, .padFloatingCapsule:
                lockScreenAccessoryPreview
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: stageMode)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: mood)
        .onAppear {
            startBreathingIfAllowed()
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                isBreathing = false
            } else {
                startBreathingIfAllowed()
            }
        }
    }

    private var smallWidgetCard: some View {
        Button(action: onCycleMood) {
            ZStack {
                moodBackdrop(cornerRadius: 26, isMedium: false)

                animatedPandaHero(maxWidth: 146, maxHeight: 132)
                    .offset(x: 4, y: 6)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    LinearGradient(
                        colors: [.clear, theme.bottomColor.opacity(0.45), theme.bottomColor.opacity(0.78)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 174 * 0.36)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 0) {
                    HStack(alignment: .center, spacing: 5) {
                        moodBadgeIcon(size: 20)
                        Text(smallCounter)
                            .font(.system(size: 26, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                            .shadow(color: Color.black.opacity(0.22), radius: 2, y: 1)
                        Spacer(minLength: 4)
                    }
                    .padding(.top, 12)
                    .padding(.horizontal, 13)

                    Spacer(minLength: 0)

                    smallBottomCaptionView
                        .padding(.horizontal, 12)
                        .padding(.bottom, 11)
                }
            }
            .frame(width: 174, height: 174)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: theme.bottomColor.opacity(0.28), radius: 14, y: 8)
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("小号连胜熊猫组件预览：\(mood.displayName)，\(smallCounter)，\(focusCaptionOverride ?? mood.smallBottomCaption)。轻点切换下一个表情")
    }

    @ViewBuilder
    private var smallBottomCaptionView: some View {
        if let focusCaptionOverride {
            Text(focusCaptionOverride)
                .font(.system(size: 12.5, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .shadow(color: Color.black.opacity(0.32), radius: 3, y: 1)
        } else if mood == .eveningHurry {
            let now = Date.now
            HStack(spacing: 4) {
                Text("今晚冲刺")
                Text(timerInterval: now...max(now, midnightDeadline), countsDown: true)
                    .monospacedDigit()
            }
            .font(.system(size: 12.5, weight: .heavy, design: .rounded))
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .shadow(color: Color.black.opacity(0.32), radius: 3, y: 1)
        } else {
            Text(mood.smallBottomCaption)
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.76)
                .shadow(color: Color.black.opacity(0.32), radius: 3, y: 1)
        }
    }

    private var mediumWidgetCard: some View {
        Button(action: onCycleMood) {
            ZStack {
                moodBackdrop(cornerRadius: 26, isMedium: true)

                GeometryReader { proxy in
                    let leftWidth = proxy.size.width * 0.56
                    let rightWidth = proxy.size.width - leftWidth

                    HStack(spacing: 0) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack(alignment: .center, spacing: 7) {
                                Text(mediumHeadline)
                                    .font(.system(size: 38, weight: .black, design: .rounded))
                                    .monospacedDigit()
                                    .contentTransition(.numericText())
                                    .foregroundStyle(Color.white)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.62)
                                    .shadow(color: Color.black.opacity(0.20), radius: 3, y: 1)

                                if mood.showsMediumHeroBadge {
                                    moodBadgeIcon(size: 28)
                                }
                            }

                            mediumSubtitleView
                        }
                        .padding(.leading, 18)
                        .padding(.trailing, 4)
                        .frame(width: leftWidth, height: proxy.size.height, alignment: .leading)

                        ZStack(alignment: .bottom) {
                            animatedPandaHero(maxWidth: rightWidth * 0.96, maxHeight: 156)
                                .padding(.trailing, 6)
                                .padding(.bottom, mood == .missed7PlusGhost ? 4 : 0)
                        }
                        .frame(width: rightWidth, height: proxy.size.height, alignment: .bottom)
                    }
                    .frame(width: proxy.size.width, height: proxy.size.height)
                }
            }
            .frame(maxWidth: 356)
            .frame(height: 170)
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: theme.bottomColor.opacity(0.28), radius: 14, y: 8)
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("中号连胜熊猫组件预览：\(mediumHeadline)，\(mediumSubtitle)。轻点切换下一个表情")
    }

    @ViewBuilder
    private var mediumSubtitleView: some View {
        if focusCaptionOverride == nil && mood == .eveningHurry {
            let now = Date.now
            HStack(spacing: 4) {
                Text("距断签还剩")
                Text(timerInterval: now...max(now, midnightDeadline), countsDown: true)
                    .monospacedDigit()
            }
            .font(.system(size: 13.5, weight: .semibold, design: .rounded))
            .foregroundStyle(Color.white.opacity(0.92))
            .lineLimit(1)
            .minimumScaleFactor(0.78)
        } else {
            Text(mediumSubtitle)
                .font(.system(size: 13.5, weight: .semibold, design: .rounded))
                .foregroundStyle(Color.white.opacity(0.92))
                .lineLimit(2)
                .minimumScaleFactor(0.82)
                .multilineTextAlignment(.leading)
        }
    }

    private var lockScreenAccessoryPreview: some View {
        let finish = snapshot.studioPreference.surfaceFinish
        let focus = snapshot.studioPreference.focusMode
        let lockIcon = focus == .streakCompanion ? mood.symbolName : focus.symbolName
        let lockBorderColor: Color = finish == .worldTinted
            ? palette.accent.opacity(0.55)
            : (finish == .liquidGlass ? Color.white.opacity(0.28) : SharedDesignTokens.borderHairline)
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: lockIcon)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(colorScheme == .dark ? theme.glowColor : theme.topColor)
                    .accessibilityHidden(true)
                Text("锁屏组件 · \(isAutoFollow ? "自动跟随" : mood.shortBadgeLabel)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(focus == .quickReview30s ? "待复习 \(snapshot.dueReviewCount)" : snapshot.nextChapterCode)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            HStack(spacing: SharedDesignTokens.Space.sm16) {
                VStack(spacing: 3) {
                    Image(systemName: lockIcon)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text(smallCounter)
                        .font(.system(.footnote, design: .rounded, weight: .black))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(width: 72, height: 72)
                .background(Circle().fill(SharedDesignTokens.surfaceInset))
                .overlay(Circle().strokeBorder(palette.accent.opacity(finish == .worldTinted ? 0.85 : 0.55), lineWidth: 2))

                VStack(alignment: .leading, spacing: 4) {
                    Text(mediumSubtitle)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(focus == .streakCompanion
                         ? "第 \(snapshot.nextChapterCode) 课 · \(snapshot.nextChapterTitle)"
                         : mood.mediumWarmSubtitle(streakDays: streakDays, missedDays: missedDays, previousStreak: previousStreak))
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 356, alignment: .leading)
        .background {
            ZStack {
                cardShape.fill(SharedDesignTokens.surfaceCard)
                if finish == .worldTinted {
                    cardShape.fill(palette.accent.opacity(0.08))
                } else if finish == .liquidGlass {
                    cardShape.fill(
                        LinearGradient(
                            colors: [Color.white.opacity(colorScheme == .dark ? 0.14 : 0.35), .clear],
                            startPoint: .top,
                            endPoint: .center
                        )
                    )
                }
            }
        }
        .overlay(cardShape.strokeBorder(lockBorderColor, lineWidth: finish == .atelierPaper ? 1 : 1.5))
    }

    private func moodBackdrop(cornerRadius: CGFloat, isMedium: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let finish = snapshot.studioPreference.surfaceFinish
        return GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                shape.fill(LinearGradient(colors: theme.gradientColors, startPoint: .topLeading, endPoint: .bottomTrailing))
                RadialGradient(
                    colors: [theme.glowColor.opacity(mood.isInactive ? 0.32 : 0.50), theme.glowColor.opacity(0.10), .clear],
                    center: UnitPoint(x: isMedium ? 0.78 : 0.52, y: isMedium ? 0.54 : 0.60),
                    startRadius: 6,
                    endRadius: max(w, h) * 0.66
                )
                if finish == .worldTinted {
                    RadialGradient(
                        colors: [palette.accent.opacity(0.30), palette.accent.opacity(0.08), .clear],
                        center: .topLeading,
                        startRadius: 4,
                        endRadius: max(w, h) * 0.72
                    )
                }
                ambientParticles(w: w, h: h, isMedium: isMedium)
                if finish == .liquidGlass {
                    LinearGradient(
                        colors: [Color.white.opacity(0.20), Color.white.opacity(0.04), .clear],
                        startPoint: .top,
                        endPoint: .center
                    )
                    shape.strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                }
            }
        }
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func ambientParticles(w: CGFloat, h: CGFloat, isMedium: Bool) -> some View {
        let dy: CGFloat = reduceMotion ? 0 : (isBreathing ? -2.5 : 2.5)
        switch mood {
        case .freezeShielded:
            ZStack {
                Image(systemName: "snowflake").font(.system(size: 13, weight: .semibold)).foregroundStyle(Color.white.opacity(0.42))
                    .position(x: w * (isMedium ? 0.64 : 0.84), y: h * 0.20 + dy)
                Image(systemName: "snowflake").font(.system(size: 10, weight: .semibold)).foregroundStyle(Color.white.opacity(0.32))
                    .position(x: w * (isMedium ? 0.92 : 0.18), y: h * 0.54 - dy)
                Circle().fill(Color.white.opacity(0.45)).frame(width: 4.5, height: 4.5)
                    .position(x: w * (isMedium ? 0.78 : 0.72), y: h * 0.14 - dy)
            }
        case .streakBroken, .missed5Days:
            let drops: [(CGFloat, CGFloat, CGFloat)] = isMedium
                ? [(0.62, 0.22, 18), (0.76, 0.16, 22), (0.90, 0.24, 16), (0.68, 0.56, 15), (0.93, 0.60, 18)]
                : [(0.22, 0.34, 18), (0.48, 0.16, 16), (0.82, 0.22, 22), (0.88, 0.58, 16)]
            ZStack {
                ForEach(Array(drops.enumerated()), id: \.offset) { _, drop in
                    Capsule().fill(Color.white.opacity(0.18)).frame(width: 1.5, height: drop.2)
                        .rotationEffect(.degrees(18)).position(x: w * drop.0, y: h * drop.1 + dy)
                }
            }
        case .missed7PlusGhost:
            ZStack {
                Circle().fill(theme.sparkColor.opacity(0.22)).frame(width: 12, height: 12).blur(radius: 2)
                    .position(x: w * (isMedium ? 0.64 : 0.84), y: h * 0.24 + dy)
                Circle().fill(theme.sparkColor.opacity(0.18)).frame(width: 9, height: 9).blur(radius: 1.5)
                    .position(x: w * (isMedium ? 0.93 : 0.18), y: h * 0.64 - dy)
            }
        default:
            ZStack {
                Image(systemName: "sparkle").font(.system(size: 10, weight: .bold))
                    .foregroundStyle(theme.sparkColor.opacity(mood.isInactive ? 0.42 : 0.72))
                    .position(x: w * (isMedium ? 0.62 : 0.86), y: h * 0.20 + dy)
                Image(systemName: "sparkle").font(.system(size: 8, weight: .bold))
                    .foregroundStyle(theme.sparkColor.opacity(mood.isInactive ? 0.32 : 0.56))
                    .position(x: w * (isMedium ? 0.93 : 0.16), y: h * (isMedium ? 0.24 : 0.68) - dy)
                Circle().fill(theme.sparkColor.opacity(0.45)).frame(width: 4, height: 4)
                    .position(x: w * (isMedium ? 0.90 : 0.88), y: h * 0.64 + dy)
            }
        }
    }

    private func animatedPandaHero(maxWidth: CGFloat, maxHeight: CGFloat) -> some View {
        let floatOffset: CGFloat = reduceMotion ? 0 : (
            mood == .missed7PlusGhost ? (isBreathing ? -5.5 : 2.5) : (isBreathing ? -3.0 : 1.5)
        )
        let breatheScale: CGFloat = reduceMotion ? 1.0 : (isBreathing ? 1.022 : 0.992)

        return Image(mood.assetName)
            .resizable()
            .scaledToFit()
            .frame(maxWidth: maxWidth, maxHeight: maxHeight, alignment: .bottom)
            .scaleEffect(breatheScale, anchor: .bottom)
            .offset(y: floatOffset)
            .rotationEffect(.degrees(reduceMotion ? 0 : (isBreathing ? 1.0 : -1.0)), anchor: .bottom)
            .id(mood)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.88).combined(with: .opacity))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func moodBadgeIcon(size: CGFloat) -> some View {
        let isWorldTinted = snapshot.studioPreference.surfaceFinish == .worldTinted
        let baseIcon = Image(systemName: mood.symbolName)
            .font(.system(size: size, weight: .bold, design: .rounded))
            .foregroundStyle(theme.badgeTint)
            .shadow(color: theme.badgeTint.opacity(0.45), radius: 4, y: 1)
            .accessibilityHidden(true)

        Group {
            if reduceMotion {
                baseIcon
            } else if mood.isUrgent {
                if #available(iOS 18.0, *) {
                    baseIcon.symbolEffect(.wiggle, value: moodPulseTick)
                } else {
                    baseIcon.symbolEffect(.bounce, value: moodPulseTick)
                }
            } else {
                baseIcon.symbolEffect(.bounce, value: moodPulseTick)
            }
        }
        .padding(isWorldTinted ? 4 : 0)
        .background {
            if isWorldTinted { Circle().fill(Color.black.opacity(0.18)) }
        }
        .overlay {
            if isWorldTinted { Circle().strokeBorder(palette.accent.opacity(0.85), lineWidth: 1.5) }
        }
    }

    private func startBreathingIfAllowed() {
        guard !reduceMotion else {
            isBreathing = false
            return
        }
        withAnimation(.easeInOut(duration: 2.2).repeatForever(autoreverses: true)) {
            isBreathing = true
        }
    }
}
