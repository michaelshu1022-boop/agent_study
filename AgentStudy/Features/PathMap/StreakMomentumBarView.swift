import SwiftUI

/// Low-anxiety study rhythm HUD displaying live streak days and auto freeze-shields,
/// paired with an accessible plain-language rules popover.
internal struct StreakMomentumBarView: View {
    private let streakDays: Int
    private let freezeShields: Int
    private let maxFreezeShields: Int
    private let completedChapters: Int
    private let isStudiedToday: Bool
    private let accentColor: Color

    @State private var isShieldPopoverPresented = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .subheadline) private var ruleIconWidth: CGFloat = 20

    internal init(
        streakDays: Int,
        freezeShields: Int,
        maxFreezeShields: Int = StudyProgressSnapshot.maxFreezeShields,
        completedChapters: Int,
        isStudiedToday: Bool,
        accentColor: Color
    ) {
        let safeMax = max(1, maxFreezeShields)
        self.streakDays = max(0, streakDays)
        self.maxFreezeShields = safeMax
        self.freezeShields = max(0, min(safeMax, freezeShields))
        self.completedChapters = max(0, completedChapters)
        self.isStudiedToday = isStudiedToday
        self.accentColor = accentColor
    }

    internal var body: some View {
        Button(action: openShieldPopover) {
            triggerSurface
        }
        .buttonStyle(TactilePressButtonStyle())
        .contentShape(Capsule())
        .accessibilityLabel(combinedAccessibilityLabel)
        .accessibilityHint("轻点查看连胜火花与自动免死护盾规则")
        .sensoryFeedback(
            .impact(flexibility: .soft),
            trigger: isShieldPopoverPresented,
            condition: { _, isPresented in isPresented }
        )
        .popover(isPresented: $isShieldPopoverPresented, arrowEdge: .top) {
            shieldRulePopoverContent
                .presentationCompactAdaptation(
                    dynamicTypeSize.isAccessibilitySize ? .sheet : .popover
                )
        }
    }

    private var triggerSurface: some View {
        let shape = Capsule()

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                streakMetricCluster
                Rectangle()
                    .fill(SharedDesignTokens.borderHairline)
                    .frame(width: 1, height: 18)
                    .accessibilityHidden(true)
                shieldMetricCluster
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                streakMetricCluster
                shieldMetricCluster
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(
            minWidth: SharedDesignTokens.minimumTapTarget,
            minHeight: SharedDesignTokens.minimumTapTarget
        )
        .background {
            shape.fill(SharedDesignTokens.surfaceCard)
        }
        .overlay {
            shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        }
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: streakDays
        )
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: freezeShields
        )
    }

    private var streakMetricCluster: some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "flame.fill")
                .font(SharedTypography.footnote)
                .foregroundStyle(
                    streakDays > 0
                        ? SharedDesignTokens.accentTerracotta
                        : SharedDesignTokens.inkSecondary
                )
                .accessibilityHidden(true)

            Text("\(streakDays) 天")
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
    }

    private var shieldMetricCluster: some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "shield.lefthalf.filled")
                .font(SharedTypography.footnote)
                .foregroundStyle(
                    freezeShields > 0
                        ? accentColor
                        : SharedDesignTokens.inkSecondary
                )
                .accessibilityHidden(true)

            Text("\(freezeShields)/\(maxFreezeShields) 盾")
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
    }

    @ViewBuilder
    private var shieldRulePopoverContent: some View {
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
                .frame(minWidth: 300, idealWidth: 336, maxWidth: 376)
                .background(SharedDesignTokens.canvasPrimary)
        }
    }

    private var popoverBodyStack: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            SemanticStatusBadgeView(
                label: "零焦虑学习节奏",
                tone: .accent(accentColor),
                systemImage: "shield.lefthalf.filled"
            )

            Text("研习火花与自动免死护盾")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            liveStatsSummaryCard
            rulesExplanationList
            dismissPopoverButton
        }
        .padding(SharedDesignTokens.Space.sm16)
    }

    private var liveStatsSummaryCard: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                statRow(
                    label: "连续研习",
                    value: "\(streakDays) 天",
                    symbolName: "flame.fill",
                    iconTint: streakDays > 0
                        ? SharedDesignTokens.accentTerracotta
                        : SharedDesignTokens.inkSecondary
                )
                statRow(
                    label: "今日状态",
                    value: isStudiedToday ? "今日已打卡点亮" : "完课任意 1 节即点亮",
                    symbolName: isStudiedToday ? "checkmark.seal.fill" : "clock.fill",
                    iconTint: isStudiedToday
                        ? SharedDesignTokens.statusVerified
                        : SharedDesignTokens.inkSecondary
                )
                statRow(
                    label: "当前护盾",
                    value: "\(freezeShields) / \(maxFreezeShields) 枚",
                    symbolName: "shield.lefthalf.filled",
                    iconTint: accentColor
                )
                statRow(
                    label: "护盾补发",
                    value: nextShieldRefillText,
                    symbolName: "sparkles",
                    iconTint: SharedDesignTokens.inkSecondary
                )
            }
        }
    }

    private func statRow(label: String, value: String, symbolName: String, iconTint: Color) -> some View {
        let valueCluster = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(iconTint)
                .accessibilityHidden(true)
            Text(value)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                Text(label)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                valueCluster
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                valueCluster
            }
        }
    }

    private var rulesExplanationList: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            ruleRow(
                symbolName: "shield.checkered",
                tint: accentColor,
                text: "开局自带 1 枚防断签护盾，每首次通关 3 节新微课自动补发 1 枚（上限 \(maxFreezeShields) 枚；复盘已通关章节不重复补发）。"
            )
            ruleRow(
                symbolName: "flame.fill",
                tint: SharedDesignTokens.accentTerracotta,
                text: "漏学 1 天时，下次完课自动消耗 1 枚护盾保住并续接连续天数；漏学满 2 天或无可用护盾时温和从第 1 天重燃，零红心扣血、绝不锁课。"
            )
        }
    }

    private func ruleRow(symbolName: String, tint: Color, text: String) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbolName)
                .font(SharedTypography.subheadline)
                .foregroundStyle(tint)
                .frame(minWidth: ruleIconWidth, alignment: .center)
                .accessibilityHidden(true)

            Text(text)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var dismissPopoverButton: some View {
        let shape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )

        return Button(action: dismissShieldPopover) {
            Text("收起护盾说明")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background {
                    shape.fill(SharedDesignTokens.surfaceCard)
                }
                .overlay {
                    shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                }
        }
        .buttonStyle(TactilePressButtonStyle())
        .contentShape(.rect)
    }

    private var chaptersUntilNextShield: Int {
        3 - (completedChapters % 3)
    }

    private var nextShieldRefillText: String {
        if freezeShields >= maxFreezeShields {
            return "护盾已满（\(maxFreezeShields)/\(maxFreezeShields)）"
        }
        return "再首次通关 \(chaptersUntilNextShield) 节新微课补 1 枚"
    }

    private var combinedAccessibilityLabel: String {
        let todayText = isStudiedToday ? "今日已打卡" : "今日未打卡"
        return "连续研习 \(streakDays) 天，\(todayText)，可用自动免死护盾 \(freezeShields) 枚，上限 \(maxFreezeShields) 枚"
    }

    private func openShieldPopover() {
        isShieldPopoverPresented = true
    }

    private func dismissShieldPopover() {
        isShieldPopoverPresented = false
    }
}
