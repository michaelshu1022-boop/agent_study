import SwiftUI

/// Slim 44pt borderless Duolingo-style top status strip:
/// Stage badge (opens unit directory), streak flame, lesson progress bolt, and streak shield.
internal struct StreakMomentumBarView: View {
    private let activePillar: PillarID
    private let streakDays: Int
    private let freezeShields: Int
    private let maxFreezeShields: Int
    private let completedChapters: Int
    private let totalChapters: Int
    private let isStudiedToday: Bool
    private let onOpenUnitSwitcher: @MainActor () -> Void

    @State private var isRulesPopoverPresented = false
    @State private var flameBounceCount = 0
    @ScaledMetric(relativeTo: .largeTitle) private var heroFlameSize: CGFloat = 42
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        activePillar: PillarID,
        streakDays: Int,
        freezeShields: Int,
        maxFreezeShields: Int = StudyProgressSnapshot.maxFreezeShields,
        completedChapters: Int,
        totalChapters: Int,
        isStudiedToday: Bool,
        onOpenUnitSwitcher: @escaping @MainActor () -> Void
    ) {
        let safeMax = max(1, maxFreezeShields)
        self.activePillar = activePillar
        self.streakDays = max(0, streakDays)
        self.maxFreezeShields = safeMax
        self.freezeShields = max(0, min(safeMax, freezeShields))
        self.completedChapters = max(0, completedChapters)
        self.totalChapters = max(1, totalChapters)
        self.isStudiedToday = isStudiedToday
        self.onOpenUnitSwitcher = onOpenUnitSwitcher
    }

    internal var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                stageBadgeButton
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                streakMetricButton
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                progressMetricButton
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                shieldMetricButton
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                HStack(spacing: SharedDesignTokens.Space.sm16) {
                    stageBadgeButton
                    streakMetricButton
                }
                HStack(spacing: SharedDesignTokens.Space.sm16) {
                    progressMetricButton
                    shieldMetricButton
                }
            }
        }
        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
        .appSensoryFeedback(
            .impact(flexibility: .soft),
            trigger: isRulesPopoverPresented,
            condition: { _, isPresented in isPresented }
        )
        .popover(isPresented: $isRulesPopoverPresented, arrowEdge: .top) {
            rulesPopoverContent
                .presentationCompactAdaptation(
                    dynamicTypeSize.isAccessibilitySize ? .sheet : .popover
                )
        }
    }

    private var stageBadgeButton: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: activePillar)
        let badgeShape = RoundedRectangle(cornerRadius: 8, style: .continuous)
        let stage = PathUnitVisualPalette.stageNumber(for: activePillar)

        return Button(action: onOpenUnitSwitcher) {
            ZStack {
                badgeShape.fill(unitPalette.lip).offset(y: 2)
                badgeShape.fill(unitPalette.face)
                Image(systemName: activePillar.symbolName)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.white)
            }
            .frame(width: 34, height: 26)
            .padding(.bottom, 2)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("当前第 \(stage) 阶段，\(activePillar.learningUnitLabel)，\(activePillar.shortTitle)")
        .accessibilityHint("轻点打开课程目录切换单元")
    }

    private var streakMetricButton: some View {
        let tint = streakDays > 0
            ? PathUnitVisualPalette.streakForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary
        return metricButton(
            symbolName: "flame.fill",
            lottieAsset: streakDays > 0 ? .streakFlame : nil,
            lottieSize: 22,
            valueText: "\(streakDays)",
            tint: tint,
            animatedCount: streakDays,
            accessibilityLabel: "连续学习 \(streakDays) 天",
            accessibilityHint: "轻点查看连胜状态"
        )
    }

    private var progressMetricButton: some View {
        let tint = completedChapters > 0
            ? PathUnitVisualPalette.progressBoltForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary
        return metricButton(
            symbolName: "bolt.fill",
            lottieAsset: nil,
            lottieSize: 20,
            valueText: "\(completedChapters)/\(totalChapters)",
            tint: tint,
            animatedCount: completedChapters,
            accessibilityLabel: "已完成 \(completedChapters) 课，共 \(totalChapters) 课",
            accessibilityHint: "轻点查看学习进度"
        )
    }

    private var shieldMetricButton: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: activePillar)
        let tint = freezeShields > 0
            ? unitPalette.readableForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary
        return metricButton(
            symbolName: "shield.fill",
            lottieAsset: freezeShields > 0 ? .shieldCrystallize : nil,
            lottieSize: 20,
            valueText: "\(freezeShields)",
            tint: tint,
            animatedCount: freezeShields,
            accessibilityLabel: "可用连胜护盾 \(freezeShields) 次，上限 \(maxFreezeShields) 次",
            accessibilityHint: "轻点查看护盾状态"
        )
    }

    private func metricButton(
        symbolName: String,
        lottieAsset: LottieMotionAsset?,
        lottieSize: CGFloat,
        valueText: String,
        tint: Color,
        animatedCount: Int,
        accessibilityLabel: String,
        accessibilityHint: String
    ) -> some View {
        Button(action: openRulesPopover) {
            HStack(spacing: 5) {
                if let lottieAsset {
                    LottieMotionView(
                        asset: lottieAsset,
                        themeKey: activePillar.rawValue,
                        playbackTrigger: animatedCount,
                        size: lottieSize,
                        accessibilityLabel: lottieAsset.displayTitle
                    )
                    .accessibilityHidden(true)
                } else {
                    Image(systemName: symbolName)
                        .font(.system(.callout, design: .rounded).weight(.semibold))
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                }
                Text(valueText)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(tint)
            }
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: animatedCount)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(accessibilityHint)
    }

    @ViewBuilder
    private var rulesPopoverContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView {
                VStack(spacing: SharedDesignTokens.Space.sm16) {
                    popoverBodyStack
                    accessibilityCloseButton
                        .padding(.horizontal, SharedDesignTokens.Space.sm16)
                        .padding(.bottom, SharedDesignTokens.Space.sm16)
                }
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        } else {
            popoverBodyStack
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 248, idealWidth: 272, maxWidth: 300)
                .background(SharedDesignTokens.canvasPrimary)
        }
    }

    private var popoverBodyStack: some View {
        VStack(spacing: SharedDesignTokens.Space.compact12) {
            heroStreakHeader
            statusCopyText
            compactFooterCapsule
        }
        .multilineTextAlignment(.center)
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.vertical, SharedDesignTokens.Space.md24)
    }

    private var heroStreakHeader: some View {
        let countColor = streakDays > 0
            ? PathUnitVisualPalette.streakForeground(for: colorScheme)
            : SharedDesignTokens.inkPrimary

        return VStack(spacing: SharedDesignTokens.Space.xs8) {
            heroFlameIcon

            HStack(alignment: .firstTextBaseline, spacing: 5) {
                Text("\(streakDays)")
                    .font(.system(.largeTitle, design: .rounded).weight(.heavy))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(countColor)

                Text("天连胜")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("当前 \(streakDays) 天连胜")
    }

    @ViewBuilder
    private var heroFlameIcon: some View {
        if streakDays > 0 {
            LottieMotionView(
                asset: .streakFlame,
                themeKey: activePillar.rawValue,
                playbackTrigger: flameBounceCount,
                size: heroFlameSize,
                accessibilityLabel: "连胜火焰"
            )
            .accessibilityHidden(true)
            .onAppear {
                flameBounceCount += 1
            }
        } else {
            Image(systemName: "flame.fill")
                .font(.system(size: heroFlameSize, weight: .bold, design: .rounded))
                .foregroundStyle(SharedDesignTokens.accentTerracotta.opacity(colorScheme == .dark ? 0.48 : 0.38))
                .accessibilityHidden(true)
        }
    }

    private var statusCopyText: some View {
        Text(streakStatusCopy)
            .font(.system(.subheadline, design: .rounded).weight(.medium))
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var streakStatusCopy: String {
        if isStudiedToday {
            return "今天已打卡，状态火热"
        }
        if streakDays == 0 {
            return "完成 1 课，点亮第 1 天"
        }
        return "今天学 1 课，稳住连胜"
    }

    private var compactFooterCapsule: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: activePillar)
        let shieldTint = freezeShields > 0
            ? unitPalette.readableForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary
        let boltTint = PathUnitVisualPalette.progressBoltForeground(for: colorScheme)
        let containerShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                footerShieldItem(tint: shieldTint, allowWrap: false)
                Spacer(minLength: 4)
                footerProgressItem(tint: boltTint, allowWrap: false)
            }

            VStack(alignment: .leading, spacing: 6) {
                footerShieldItem(tint: shieldTint, allowWrap: true)
                footerProgressItem(tint: boltTint, allowWrap: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .background { containerShape.fill(SharedDesignTokens.surfaceInset) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("连胜护盾 \(freezeShields) 次，上限 \(maxFreezeShields) 次，断签自动保底；总进度 \(completedChapters) 课，共 \(totalChapters) 课")
    }

    private func footerShieldItem(tint: Color, allowWrap: Bool) -> some View {
        HStack(alignment: .center, spacing: 4) {
            if freezeShields > 0 {
                LottieMotionView(
                    asset: .shieldCrystallize,
                    themeKey: activePillar.rawValue,
                    playbackTrigger: flameBounceCount + freezeShields,
                    size: 18,
                    accessibilityLabel: "连胜保护"
                )
                .accessibilityHidden(true)
            } else {
                Image(systemName: "shield.fill")
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
            Text("护盾 \(freezeShields)/\(maxFreezeShields) · 断签自动保底")
                .font(.system(.caption, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(allowWrap ? nil : 1)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: !allowWrap, vertical: true)
        }
    }

    private func footerProgressItem(tint: Color, allowWrap: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Image(systemName: "bolt.fill")
                .font(.system(.caption2, design: .rounded).weight(.bold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text("\(completedChapters)/\(totalChapters) 课")
                .font(.system(.caption, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(allowWrap ? nil : 1)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: !allowWrap, vertical: true)
        }
    }

    private var accessibilityCloseButton: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return Button(action: closeRulesPopover) {
            Text("关闭")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .contentShape(.rect)
    }

    private func openRulesPopover() {
        isRulesPopoverPresented = true
    }

    private func closeRulesPopover() {
        isRulesPopoverPresented = false
    }
}
