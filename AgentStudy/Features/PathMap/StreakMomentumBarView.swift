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
        .sensoryFeedback(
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
                badgeShape
                    .fill(unitPalette.lip)
                    .offset(y: 2)
                badgeShape
                    .fill(unitPalette.face)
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
        let flameTint = streakDays > 0
            ? PathUnitVisualPalette.streakForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary
        let valueTint = streakDays > 0
            ? PathUnitVisualPalette.streakForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary

        return Button(action: openRulesPopover) {
            HStack(spacing: 5) {
                Image(systemName: "flame.fill")
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .foregroundStyle(flameTint)
                    .accessibilityHidden(true)

                Text("\(streakDays)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(valueTint)
            }
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: streakDays)
        .accessibilityLabel("连续学习 \(streakDays) 天")
        .accessibilityHint("轻点查看连胜记录与保护说明")
    }

    private var progressMetricButton: some View {
        let boltTint = completedChapters > 0
            ? PathUnitVisualPalette.progressBoltForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary

        return Button(action: openRulesPopover) {
            HStack(spacing: 5) {
                Image(systemName: "bolt.fill")
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .foregroundStyle(boltTint)
                    .accessibilityHidden(true)

                Text("\(completedChapters)/\(totalChapters)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(boltTint)
            }
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: completedChapters)
        .accessibilityLabel("已完成 \(completedChapters) 课，共 \(totalChapters) 课")
        .accessibilityHint("轻点查看学习进度说明")
    }

    private var shieldMetricButton: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: activePillar)
        let shieldTint = freezeShields > 0
            ? unitPalette.readableForeground(for: colorScheme)
            : SharedDesignTokens.inkSecondary

        return Button(action: openRulesPopover) {
            HStack(spacing: 5) {
                Image(systemName: "shield.fill")
                    .font(.system(.callout, design: .rounded).weight(.semibold))
                    .foregroundStyle(shieldTint)
                    .accessibilityHidden(true)

                Text("\(freezeShields)")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(shieldTint)
            }
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: freezeShields)
        .accessibilityLabel("可用连胜保护 \(freezeShields) 次，上限 \(maxFreezeShields) 次")
        .accessibilityHint("轻点查看连胜保护说明")
    }

    @ViewBuilder
    private var rulesPopoverContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView {
                popoverBodyStack
            }
            .scrollIndicators(.hidden)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        } else {
            popoverBodyStack
                .fixedSize(horizontal: false, vertical: true)
                .frame(minWidth: 296, idealWidth: 332, maxWidth: 368)
                .background(SharedDesignTokens.canvasPrimary)
        }
    }

    private var popoverBodyStack: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            Text("学习连胜与保护")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            statsSummaryCard
            rulesList
            dismissButton
        }
        .padding(SharedDesignTokens.Space.sm16)
    }

    private var statsSummaryCard: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: activePillar)
        let cardShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            statRow(
                label: "当前连胜",
                value: "\(streakDays) 天",
                symbolName: "flame.fill",
                tint: streakDays > 0 ? PathUnitVisualPalette.streakForeground(for: colorScheme) : SharedDesignTokens.inkSecondary
            )
            statRow(
                label: "今日状态",
                value: isStudiedToday ? "已完成今日学习" : "完成 1 课即可打卡",
                symbolName: isStudiedToday ? "checkmark.circle.fill" : "clock.fill",
                tint: isStudiedToday ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary
            )
            statRow(
                label: "总进度",
                value: "\(completedChapters) / \(totalChapters) 课",
                symbolName: "bolt.fill",
                tint: PathUnitVisualPalette.progressBoltForeground(for: colorScheme)
            )
            statRow(
                label: "连胜保护",
                value: "\(freezeShields) / \(maxFreezeShields) 次",
                symbolName: "shield.fill",
                tint: unitPalette.readableForeground(for: colorScheme)
            )
            statRow(
                label: "下次补充",
                value: nextShieldRefillText,
                symbolName: "sparkles",
                tint: SharedDesignTokens.inkSecondary
            )
        }
        .padding(SharedDesignTokens.Space.compact12)
        .background { cardShape.fill(SharedDesignTokens.surfaceInset) }
    }

    private func statRow(label: String, value: String, symbolName: String, tint: Color) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(label)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Image(systemName: symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(value)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var rulesList: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: activePillar)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ruleItem(
                symbolName: "shield.fill",
                tint: unitPalette.readableForeground(for: colorScheme),
                text: "默认赠送 1 次连胜保护，每首次完成 3 节新课自动获得 1 次（最多保留 \(maxFreezeShields) 次）。"
            )
            ruleItem(
                symbolName: "flame.fill",
                tint: PathUnitVisualPalette.streakForeground(for: colorScheme),
                text: "如果偶尔中断 1 天，下次完成课程时会自动使用连胜保护延续记录；全部课程随时可学，不会限制学习进度。"
            )
        }
    }

    private func ruleItem(symbolName: String, tint: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(tint)
                .frame(width: 18, alignment: .center)
                .accessibilityHidden(true)

            Text(text)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var dismissButton: some View {
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return Button(action: closeRulesPopover) {
            Text("知道了")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .contentShape(.rect)
    }

    private var nextShieldRefillText: String {
        if freezeShields >= maxFreezeShields {
            return "已满（\(maxFreezeShields)/\(maxFreezeShields)）"
        }
        let remaining = 3 - (completedChapters % 3)
        return "再完成 \(remaining) 节新课获得 1 次"
    }

    private func openRulesPopover() {
        isRulesPopoverPresented = true
    }

    private func closeRulesPopover() {
        isRulesPopoverPresented = false
    }
}
