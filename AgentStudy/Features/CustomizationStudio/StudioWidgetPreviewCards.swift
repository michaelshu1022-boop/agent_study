import SwiftUI

/// Live animated WYSIWYG previews for the 10-Mood Panda Streak Home Screen widgets
/// (`Small` / `Medium`) and `QuickFocusLockScreenWidget` (`Lock Screen`), sharing
/// `PandaStreakVisualPalette` gradients, spring-animated Panda busts, and subtle Lottie aura accents.
public struct StudioWidgetPreviewCards: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFloating: Bool = false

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

    private var counterText: String {
        mood.formattedCounterText(
            streakDays: streakDays,
            missedDays: missedDays,
            previousStreak: previousStreak
        )
    }

    private var headlineText: String {
        mood.resolvedHeadline(
            streakDays: streakDays,
            missedDays: missedDays,
            previousStreak: previousStreak
        )
    }

    private var subtitleText: String? {
        mood.resolvedSubtitle(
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
            startAmbientFloatIfAllowed()
        }
        .onChange(of: reduceMotion) { _, reduced in
            if reduced {
                isFloating = false
            } else {
                startAmbientFloatIfAllowed()
            }
        }
    }

    private var smallWidgetCard: some View {
        Button(action: onCycleMood) {
            ZStack(alignment: .bottom) {
                moodBackdrop(cornerRadius: 24)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        moodBadgeIcon(size: .headline)
                        Text(counterText)
                            .font(.system(.title, design: .rounded, weight: .black))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(theme.primaryTextColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        Spacer(minLength: 4)
                        studioLottieAura(size: 22)
                    }

                    if mood == .eveningHurry {
                        let now = Date.now
                        HStack(spacing: 4) {
                            Text("今晚冲刺")
                                .font(.caption2.weight(.bold))
                            Text(timerInterval: now...max(now, midnightDeadline), countsDown: true)
                                .font(.caption2.monospacedDigit().weight(.bold))
                        }
                        .foregroundStyle(theme.secondaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    } else {
                        Text(headlineText)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(theme.secondaryTextColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                    }

                    Spacer(minLength: 0)
                }
                .padding(.top, 14)
                .padding(.horizontal, 14)

                animatedPandaBust(maxHeight: 102)
            }
            .frame(width: 176, height: 176)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: theme.bottomColor.opacity(0.28), radius: 14, y: 8)
            .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("小号连胜熊猫组件预览：\(mood.displayName)，\(headlineText)。轻点切换下一个表情")
    }

    private var mediumWidgetCard: some View {
        ZStack {
            moodBackdrop(cornerRadius: 24)

            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .center, spacing: 6) {
                        moodBadgeIcon(size: .title3)
                        Text(counterText)
                            .font(.system(size: 32, weight: .black, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(theme.primaryTextColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.62)
                    }

                    Text(headlineText)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .foregroundStyle(theme.primaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)

                    if mood == .eveningHurry {
                        let now = Date.now
                        HStack(spacing: 4) {
                            Text("距离断连还剩")
                                .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                            Text(timerInterval: now...max(now, midnightDeadline), countsDown: true)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(theme.secondaryTextColor)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    } else if let subtitleText {
                        Text(subtitleText)
                            .font(.system(size: 11.5, weight: .medium, design: .rounded))
                            .foregroundStyle(theme.secondaryTextColor)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }

                    Spacer(minLength: 4)

                    HStack(spacing: 6) {
                        Text(mood.ctaTitle)
                            .font(.system(size: 12, weight: .bold, design: .rounded))
                            .foregroundStyle(theme.ctaForegroundColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.75)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(theme.ctaBackgroundColor))

                        Button(action: onCycleMood) {
                            Image(systemName: "arrow.triangle.2.circlepath")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(theme.primaryTextColor)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(Color.white.opacity(0.18)))
                                .frame(width: 34, height: 34)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .accessibilityLabel("切换下一个熊猫连胜表情")
                    }
                }
                .padding(.vertical, 13)
                .padding(.leading, 16)
                .padding(.trailing, 4)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)

                ZStack(alignment: .topTrailing) {
                    animatedPandaBust(maxHeight: 146)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    studioLottieAura(size: 28)
                        .padding(.top, 12)
                        .padding(.trailing, 12)
                }
                .frame(width: 148, height: 174)
            }
        }
        .frame(maxWidth: 356)
        .frame(height: 174)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: theme.bottomColor.opacity(0.28), radius: 14, y: 8)
        .dynamicTypeSize(...DynamicTypeSize.large)
    }

    private var lockScreenAccessoryPreview: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: mood.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(theme.badgeTint)
                    .accessibilityHidden(true)
                Text("锁屏组件 · \(isAutoFollow ? "自动跟随" : mood.shortBadgeLabel)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(snapshot.nextChapterCode)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            HStack(spacing: SharedDesignTokens.Space.sm16) {
                VStack(spacing: 3) {
                    Image(systemName: mood.symbolName)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text(counterText)
                        .font(.system(.footnote, design: .rounded, weight: .black))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(width: 72, height: 72)
                .background(Circle().fill(SharedDesignTokens.surfaceInset))
                .overlay(Circle().strokeBorder(palette.accent.opacity(0.55), lineWidth: 2))

                VStack(alignment: .leading, spacing: 4) {
                    Text(headlineText)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text("第 \(snapshot.nextChapterCode) 课 · \(snapshot.nextChapterTitle)")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 356, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
                .fill(SharedDesignTokens.surfaceCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
                .strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        )
    }

    private func moodBackdrop(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return ZStack {
            shape.fill(
                LinearGradient(
                    colors: theme.gradientColors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            RadialGradient(
                colors: [theme.glowColor.opacity(0.45), Color.clear],
                center: .bottomTrailing,
                startRadius: 8,
                endRadius: 150
            )
            sparkOverlay
        }
    }

    private var sparkOverlay: some View {
        ZStack {
            Image(systemName: "sparkle")
                .font(.caption2.weight(.bold))
                .foregroundStyle(theme.sparkColor.opacity(0.75))
                .offset(x: -54, y: isFloating ? -18 : -12)
            Image(systemName: "star.fill")
                .font(.caption2)
                .foregroundStyle(theme.sparkColor.opacity(0.55))
                .offset(x: 62, y: isFloating ? -36 : -28)
            Circle()
                .fill(theme.sparkColor.opacity(0.42))
                .frame(width: 6, height: 6)
                .offset(x: 34, y: isFloating ? 16 : 22)
        }
        .accessibilityHidden(true)
    }

    private func animatedPandaBust(maxHeight: CGFloat) -> some View {
        Image(mood.assetName)
            .resizable()
            .scaledToFit()
            .frame(maxHeight: maxHeight)
            .offset(y: reduceMotion ? 2 : (isFloating ? -3 : 3))
            .rotationEffect(.degrees(reduceMotion ? 0 : (isFloating ? 1.2 : -1.2)))
            .id(mood)
            .transition(reduceMotion ? .opacity : .scale(scale: 0.90).combined(with: .opacity))
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func moodBadgeIcon(size: Font.TextStyle) -> some View {
        let baseIcon = Image(systemName: mood.symbolName)
            .font(.system(size, design: .rounded, weight: .bold))
            .foregroundStyle(theme.badgeTint)
            .accessibilityHidden(true)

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

    private func studioLottieAura(size: CGFloat) -> some View {
        LottieMotionView(
            asset: motionAsset,
            themeKey: snapshot.effectiveThemeKey,
            playbackTrigger: motionReplayTick,
            size: size,
            accessibilityLabel: "连胜氛围动效"
        )
        .opacity(0.92)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func startAmbientFloatIfAllowed() {
        guard !reduceMotion else {
            isFloating = false
            return
        }
        withAnimation(.easeInOut(duration: 2.1).repeatForever(autoreverses: true)) {
            isFloating = true
        }
    }
}
