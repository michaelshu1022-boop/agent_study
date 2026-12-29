import SwiftUI

/// Interactive Reflection Iteration Forge ("Reflection 迭代炼丹炉") teaching Andrew Ng's
/// Module 2 principle: external ground-truth feedback drives real V1 -> V2 quality leaps.
public struct ReflectionForgeGameView: View {
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var caseIndex: Int = 0
    @State private var selectedStrategyID: String?
    @State private var submittedStrategyID: String?
    @State private var previewingV2: Bool = false
    @State private var needsSelectionNudge: Bool = false
    @State private var passedCases: Set<Int> = []
    @State private var reportedCases: Set<Int> = []
    @State private var selectionHapticCount: Int = 0
    @State private var successHapticCount: Int = 0
    @State private var warningHapticCount: Int = 0

    public init(onDrillPassed: (@MainActor () -> Void)? = nil) {
        self.onDrillPassed = onDrillPassed
    }

    public var body: some View {
        let scenario = activeCase
        let palette = SharedDesignTokens.spacePalette(for: PillarID.reflectionPattern.rawValue)
        let submitted = scenario.strategies.first(where: { $0.id == submittedStrategyID })
        let isSolved = submitted?.isOptimal == true

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            caseHeaderCard(scenario: scenario, accent: palette.accent)
            artifactStageCard(scenario: scenario, submitted: submitted, accent: palette.accent)
            strategyPickerCard(scenario: scenario, accent: palette.accent)
            if let strategy = submitted {
                reflectionOutcomeCard(scenario: scenario, strategy: strategy, accent: palette.accent)
            } else if needsSelectionNudge {
                nudgeCard(accent: palette.accent)
            }
            bottomActionRow(isSolved: isSolved, accent: palette.accent)
        }
        .appSensoryFeedback(.selection, trigger: selectionHapticCount)
        .appSensoryFeedback(.success, trigger: successHapticCount)
        .appSensoryFeedback(.warning, trigger: warningHapticCount)
    }

    private var activeCase: ReflectionCase {
        let list = ReflectionCase.allCasesData
        return list[min(max(caseIndex, 0), list.count - 1)]
    }

    private func caseHeaderCard(scenario: ReflectionCase, accent: Color) -> some View {
        let total = ReflectionCase.allCasesData.count
        let cleared = passedCases.contains(caseIndex)
        let badge = SemanticStatusBadgeView(
            label: cleared ? "案例 \(caseIndex + 1)/\(total) · 已炼成 V2" : "案例 \(caseIndex + 1)/\(total)",
            tone: cleared ? .verified : .accent(accent),
            systemImage: cleared ? "checkmark.seal.fill" : "flame.fill"
        )
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { badge; Spacer(minLength: SharedDesignTokens.Space.xs8); caseStepperButtons(total: total) }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { badge; caseStepperButtons(total: total) }
                }
                Text(scenario.title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text(scenario.promptBrief).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func caseStepperButtons(total: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            stepperButton(symbol: "chevron.left", label: "上一案例", disabled: caseIndex == 0, shape: shape, action: previousCase)
            stepperButton(symbol: "chevron.right", label: "下一案例", disabled: caseIndex >= total - 1, shape: shape, action: nextCase)
        }
    }

    private func stepperButton(
        symbol: String,
        label: String,
        disabled: Bool,
        shape: RoundedRectangle,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(disabled)
        .accessibilityLabel(label)
    }

    private func artifactStageCard(scenario: ReflectionCase, submitted: FeedbackStrategyOption?, accent: Color) -> some View {
        let isEvolved = submitted?.isOptimal == true
        let showV2 = isEvolved && previewingV2
        let currentScore: Int = if showV2 {
            submitted?.resultingScore ?? scenario.v1Score
        } else if let chosen = submitted, !isEvolved {
            chosen.resultingScore
        } else {
            scenario.v1Score
        }
        let delta = currentScore - scenario.v1Score
        let barColor: Color = showV2 ? SharedDesignTokens.statusVerified : (submitted != nil ? SharedDesignTokens.statusWarning : SharedDesignTokens.statusFault)
        let barShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let stageBadge = SemanticStatusBadgeView(
            label: showV2 ? "V2 进化产物" : "V1 初始产物",
            tone: showV2 ? .verified : .warning,
            systemImage: showV2 ? "sparkles" : "exclamationmark.triangle.fill"
        )

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        stageBadge
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        if isEvolved { versionDiffToggle(accent: accent) }
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        stageBadge
                        if isEvolved { versionDiffToggle(accent: accent) }
                    }
                }

                switch scenario.visualKind {
                case .coffeeChart: coffeeChartVisual(showV2: showV2, accent: accent)
                case .sqlNegativeSales: sqlArtifactVisual(showV2: showV2, accent: accent)
                case .competitorCopy: copyComplianceVisual(showV2: showV2)
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(scenario.metricLabel).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        Text(delta > 0 ? "\(scenario.v1Score)% → \(currentScore)% (+\(delta)%)" : "\(currentScore)%")
                            .font(SharedTypography.protocolBadge).monospacedDigit()
                            .foregroundStyle(showV2 ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkPrimary)
                    }
                    ZStack(alignment: .leading) {
                        barShape.fill(SharedDesignTokens.surfaceInset).overlay { barShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                        barShape.fill(barColor).scaleEffect(x: max(0.06, Double(currentScore) / 100.0), y: 1, anchor: .leading)
                            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: currentScore)
                    }
                    .frame(height: 10)
                    .accessibilityHidden(true)
                }
            }
        }
    }

    private func versionDiffToggle(accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let unitFace = PathUnitVisualPalette.palette(for: .reflectionPattern).face
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            diffPillButton(label: "看 V1", isActive: !previewingV2, shape: shape, fillColor: unitFace, activeForeground: .white) { togglePreviewVersion(toV2: false) }
            diffPillButton(label: "看 V2", isActive: previewingV2, shape: shape, fillColor: SharedDesignTokens.statusVerified, activeForeground: SharedDesignTokens.onStatusForeground(for: colorScheme)) { togglePreviewVersion(toV2: true) }
        }
    }

    private func diffPillButton(label: String, isActive: Bool, shape: RoundedRectangle, fillColor: Color, activeForeground: Color, action: @escaping @MainActor () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(isActive ? activeForeground : SharedDesignTokens.inkPrimary)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(isActive ? fillColor : SharedDesignTokens.surfaceInset) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func coffeeChartVisual(showV2: Bool, accent: Color) -> some View {
        let months = [("1月", 46.0, 62.0), ("2月", 52.0, 74.0), ("3月", 60.0, 88.0)]
        let box = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(showV2 ? "Q1 咖啡销量：分组并排柱状图 + 清晰图例" : "Q1 咖啡销量：堆叠柱状图（标签遮挡）")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                Spacer(minLength: SharedDesignTokens.Space.xxs4)
                if showV2 {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        legendDot(color: accent, label: "2024")
                        legendDot(color: SharedDesignTokens.statusVerified, label: "2025")
                    }
                }
            }

            HStack(alignment: .bottom, spacing: SharedDesignTokens.Space.sm16) {
                ForEach(months, id: \.0) { item in
                    VStack(spacing: SharedDesignTokens.Space.xxs4) {
                        if showV2 {
                            HStack(alignment: .bottom, spacing: 6) {
                                chartBar(height: item.1 * 0.85, color: accent)
                                chartBar(height: item.2 * 0.85, color: SharedDesignTokens.statusVerified)
                            }
                            .frame(height: 82, alignment: .bottom)
                        } else {
                            ZStack {
                                VStack(spacing: 1) {
                                    chartBar(height: item.2 * 0.45, color: SharedDesignTokens.statusWarning)
                                    chartBar(height: item.1 * 0.45, color: accent.opacity(0.65))
                                }
                                Text("\(Int(item.1))/\(Int(item.2))")
                                    .font(SharedTypography.codeBlock).foregroundStyle(SharedDesignTokens.onStatusForeground(for: colorScheme))
                                    .padding(.horizontal, 2).background(SharedDesignTokens.statusFault)
                            }
                            .frame(height: 82, alignment: .bottom)
                        }
                        Text(item.0).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(SharedDesignTokens.Space.compact12)
            .background { box.fill(SharedDesignTokens.surfaceInset) }
            .overlay { box.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: showV2)
        }
    }

    private func chartBar(height: Double, color: Color) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous).fill(color).frame(width: 22, height: max(14, height))
    }

    private func legendDot(color: Color, label: String) -> some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(label).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    private func sqlArtifactVisual(showV2: Bool, accent: Color) -> some View {
        let box = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(showV2
                 ? "SELECT region, SUM(ABS(amount)) AS net_sales\nFROM q1_transactions GROUP BY region;"
                 : "SELECT region, SUM(amount) AS net_sales\nFROM q1_transactions GROUP BY region;")
                .font(SharedTypography.codeBlock).foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(SharedDesignTokens.Space.compact12)
                .background { box.fill(SharedDesignTokens.surfaceInset) }
                .overlay { box.strokeBorder(showV2 ? SharedDesignTokens.statusVerified : SharedDesignTokens.borderHairline, lineWidth: showV2 ? 1.5 : 1) }

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: showV2 ? "ABS() 修复符号" : "语法无报错", tone: showV2 ? .verified : .neutral)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(showV2 ? "DataFrame：+$190,571.46" : "DataFrame：-$190,571.46")
                    .font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(showV2 ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, SharedDesignTokens.Space.xxs4)
            .background { box.fill(accent.opacity(0.06)) }
        }
    }

    private func copyComplianceVisual(showV2: Bool) -> some View {
        let box = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let brandBadge = SemanticStatusBadgeView(label: showV2 ? "0 竞品词" : "命中竞品：RivalCo", tone: showV2 ? .verified : .fault)
        let wordBadge = SemanticStatusBadgeView(label: showV2 ? "7 / 10 词合规" : "12 词 > 10 词上限", tone: showV2 ? .verified : .fault)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(showV2
                 ? "“Fresh roast, crisp aroma—your smoother morning ritual.”"
                 : "“Try our new brew—faster and smoother than RivalCo every single morning!”")
                .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(SharedDesignTokens.Space.compact12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { box.fill(SharedDesignTokens.surfaceInset) }
                .overlay { box.strokeBorder(showV2 ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault.opacity(0.6), lineWidth: 1.5) }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) { brandBadge; wordBadge }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) { brandBadge; wordBadge }
            }
        }
    }

    private func strategyPickerCard(scenario: ReflectionCase, accent: Color) -> some View {
        let strategies = displayedStrategies(for: scenario)
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("选择外部反馈策略，注入反思环路触发 V2 演进")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)
                ForEach(strategies) { option in strategyChip(option: option, accent: accent) }
            }
        }
    }

    private func displayedStrategies(for scenario: ReflectionCase) -> [FeedbackStrategyOption] {
        let seed = LessonExerciseRandomizer.sessionSeed(lessonID: "lab-reflection-\(scenario.id)", attemptCount: 2)
        return LessonExerciseRandomizer.seededShuffle(scenario.strategies, seed: seed)
    }

    private func strategyChip(option: FeedbackStrategyOption, accent: Color) -> some View {
        let isSelected = selectedStrategyID == option.id
        let isSubmitted = submittedStrategyID == option.id
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderTint: Color = isSubmitted
            ? (option.isOptimal ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault)
            : (isSelected ? accent : SharedDesignTokens.borderHairline)

        return Button(action: { selectStrategy(option.id) }) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(SharedTypography.cardTitle).foregroundStyle(isSelected ? borderTint : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    Text(option.subtitle).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                if isSelected {
                    ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(borderTint.opacity(0.09)) }
                } else {
                    shape.fill(SharedDesignTokens.surfaceInset)
                }
            }
            .overlay { shape.strokeBorder(borderTint, lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func reflectionOutcomeCard(scenario: ReflectionCase, strategy: FeedbackStrategyOption, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: strategy.isOptimal ? "V2 反思大获成功" : "反思增益微弱 · 换种外部反馈", tone: strategy.isOptimal ? .verified : .warning)
                Text(strategy.outcomeHeadline).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text(strategy.explanation).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                Text("Andrew Ng 核心心法：\(scenario.andrewNgTakeaway)")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(strategy.isOptimal ? SharedDesignTokens.statusVerified : accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func nudgeCard(accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "hand.tap.fill").foregroundStyle(accent)
                Text("先在上方 4 个反馈策略中任选一项，再点「触发 V2 反思」观察演进效果！")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func bottomActionRow(isSolved: Bool, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isLast = caseIndex >= ReflectionCase.allCasesData.count - 1
        let buttonTitle = isSolved ? (isLast ? "3 大案例全通关 · 重温首关" : "进入下一案例") : "触发 V2 反思"
        let unitFace = PathUnitVisualPalette.palette(for: .reflectionPattern).face
        return Button(action: handlePrimaryAction) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isSolved ? "arrow.right.circle.fill" : "sparkles")
                Text(buttonTitle).font(SharedTypography.subheadline.weight(.bold))
            }
            .foregroundStyle(isSolved ? SharedDesignTokens.onStatusForeground(for: colorScheme) : Color.white)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .background { shape.fill(isSolved ? SharedDesignTokens.statusVerified : unitFace) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func selectStrategy(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedStrategyID = id
            needsSelectionNudge = false
            if submittedStrategyID != id { submittedStrategyID = nil; previewingV2 = false }
        }
        selectionHapticCount += 1
    }

    private func togglePreviewVersion(toV2: Bool) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { previewingV2 = toV2 }
        selectionHapticCount += 1
    }

    private func handlePrimaryAction() {
        let scenario = activeCase
        if let submittedID = submittedStrategyID,
           scenario.strategies.first(where: { $0.id == submittedID })?.isOptimal == true {
            if caseIndex < ReflectionCase.allCasesData.count - 1 { switchCase(to: caseIndex + 1) } else { passedCases.removeAll(); switchCase(to: 0) }
            return
        }
        guard let chosenID = selectedStrategyID, let chosen = scenario.strategies.first(where: { $0.id == chosenID }) else {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { needsSelectionNudge = true }
            warningHapticCount += 1
            SoundEffectEngine.shared.play(.answerGentleMiss)
            return
        }
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            submittedStrategyID = chosen.id
            previewingV2 = chosen.isOptimal
            needsSelectionNudge = false
        }
        if chosen.isOptimal {
            passedCases.insert(caseIndex)
            successHapticCount += 1
            let isFullVictory = passedCases.count >= ReflectionCase.allCasesData.count
            SoundEffectEngine.shared.play(isFullVictory ? .lessonComplete : .answerCorrect)
            if !reportedCases.contains(caseIndex) { reportedCases.insert(caseIndex); onDrillPassed?() }
        } else {
            warningHapticCount += 1
            SoundEffectEngine.shared.play(.answerGentleMiss)
        }
    }

    private func previousCase() { if caseIndex > 0 { switchCase(to: caseIndex - 1) } }
    private func nextCase() { if caseIndex < ReflectionCase.allCasesData.count - 1 { switchCase(to: caseIndex + 1) } }

    private func switchCase(to target: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            caseIndex = target; selectedStrategyID = nil; submittedStrategyID = nil; previewingV2 = false; needsSelectionNudge = false
        }
        selectionHapticCount += 1
    }
}

private enum ReflectionVisualKind: Sendable { case coffeeChart, sqlNegativeSales, competitorCopy }

private struct FeedbackStrategyOption: Identifiable, Sendable {
    let id: String; let title: String; let subtitle: String; let isOptimal: Bool
    let resultingScore: Int; let outcomeHeadline: String; let explanation: String
}

private struct ReflectionCase: Sendable {
    let id: String; let title: String; let promptBrief: String; let metricLabel: String
    let v1Score: Int; let visualKind: ReflectionVisualKind; let andrewNgTakeaway: String
    let strategies: [FeedbackStrategyOption]

    static let allCasesData: [ReflectionCase] = [
        ReflectionCase(
            id: "c1", title: "咖啡销量图（Q1 2024 vs 2025）",
            promptBrief: "V1 代码画出了堆叠柱状图，年份数据叠在一起且数字标签严重遮挡。给 Reflection 环路喂什么外部信号才能真正修好图表？",
            metricLabel: "视觉可读性评分", v1Score: 48, visualKind: .coffeeChart,
            andrewNgTakeaway: "纯文本模型看不见渲染画面——把源码与渲染图一起喂给 VLM 审稿，才是图表反思的杀手锏。",
            strategies: [
                FeedbackStrategyOption(id: "c1a", title: "将当前源码回传给文本模型自查重写", subtitle: "要求模型复核配色与布局参数并重新生成", isOptimal: false, resultingScore: 52, outcomeHeadline: "可读性停在 52%：模型根本看不见标签遮挡", explanation: "没有视觉输入时模型只能盲猜排版，往往改了配色却保留错误的堆叠柱状图。"),
                FeedbackStrategyOption(id: "c1b", title: "将源码与渲染图一起交给 VLM 审稿", subtitle: "由多模态视觉模型检视成图并定位遮挡项", isOptimal: true, resultingScore: 96, outcomeHeadline: "视觉可读性飙升 48% → 96%！演进为分组并排柱状图", explanation: "VLM 直观发现堆叠对比困难与数字遮挡，指导代码改用分组并排柱状图并补齐清晰图例。"),
                FeedbackStrategyOption(id: "c1c", title: "请另一文本模型做 1–5 分代码审阅", subtitle: "汇总可读性评分与文本建议后再触发改写", isOptimal: false, resultingScore: 60, outcomeHeadline: "可读性仅 60%：1–5 分缺少具体视觉诊断", explanation: "笼统打分无法指出图例缺失还是图表类型选错，改写方向发散。"),
                FeedbackStrategyOption(id: "c1d", title: "提高采样温度生成多组候选再择优", subtitle: "将 Temperature 调至 0.9 生成多版图表对比", isOptimal: false, resultingScore: 50, outcomeHeadline: "可读性 50%：高温度只会加剧版式漂移", explanation: "随机采样无法替代外部视觉校验闭环。")
            ]
        ),
        ReflectionCase(
            id: "c2", title: "SQL 负数销售额（-190,571.46）",
            promptBrief: "V1 生成的 SQL 语法完全通过，但总销售额竟是 -$190,571.46。哪种外部反馈能把准确率从 87% 拉升到 95%？",
            metricLabel: "SQL 业务准确率", v1Score: 87, visualKind: .sqlNegativeSales,
            andrewNgTakeaway: "对代码与 SQL 任务，执行环境返回的真实数据（前 5 行 DataFrame）是最高杠杆的外部反馈。",
            strategies: [
                FeedbackStrategyOption(id: "c2a", title: "运行 SQL 静态语法与表字段校验器", subtitle: "逐项核对关键字拼写、表名与聚合语法规范", isOptimal: false, resultingScore: 87, outcomeHeadline: "准确率 87% 原地踏步：语法合法但业务出错", explanation: "SUM(amount) 语法零报错，静态检查完全察觉不到账务表负号约定。"),
                FeedbackStrategyOption(id: "c2b", title: "执行 SQL 并回传前 5 行 DataFrame", subtitle: "将真实查询返回的负数明细喂回模型修正", isOptimal: true, resultingScore: 95, outcomeHeadline: "准确率跃升 87% → 95%！高亮补上 ABS() 修复符号", explanation: "看到真实的 -$190,571.46 与前 5 行明细后，模型立刻发现符号约定并改写为 SUM(ABS(amount))。"),
                FeedbackStrategyOption(id: "c2c", title: "请模型复读 SQL 并给出 1–5 置信分", subtitle: "在不执行查询的前提下按逻辑自评准确度", isOptimal: false, resultingScore: 87, outcomeHeadline: "准确率仍是 87%：模型自信给自己打了 5 分", explanation: "没有执行数据时，LLM 对工整的 SQL 极易产生幻觉自信。"),
                FeedbackStrategyOption(id: "c2d", title: "在提示词末尾追加金额核对强调指令", subtitle: "提醒模型重点核验字段含义与聚合口径", isOptimal: false, resultingScore: 88, outcomeHeadline: "准确率 88%：口号式提示无法替代真实数据", explanation: "缺少实际查询结果，模型仍无从得知表内金额存的是负值。")
            ]
        ),
        ReflectionCase(
            id: "c3", title: "竞品提及与字数拦截",
            promptBrief: "V1 文案不小心提到竞品 RivalCo 且写到 12 词（硬性上限 10 词）。哪种外部校验组合能把合规率一键拉到 100%？",
            metricLabel: "规则合规率", v1Score: 40, visualKind: .competitorCopy,
            andrewNgTakeaway: "凡是能用确定性代码验证的规则（违禁词、字数、Schema），一律用代码外部反馈，别让 LLM 肉眼数词。",
            strategies: [
                FeedbackStrategyOption(id: "c3a", title: "在提示词顶部加粗禁词与 10 词上限", subtitle: "在系统约束段强化合规要求后重新生成稿件", isOptimal: false, resultingScore: 65, outcomeHeadline: "合规率 65%：Token 分词让 LLM 天生数不准词", explanation: "软约束下仍会频繁超词或漏提竞品，必须接入确定性代码检查。"),
                FeedbackStrategyOption(id: "c3b", title: "正则敏感词检查叠加 Python 精确数词", subtitle: "把命中的违规词与超标词数回传模型重写", isOptimal: true, resultingScore: 100, outcomeHeadline: "合规率直达 40% → 100%！零竞品词且精准 7 词", explanation: "正则抓出 RivalCo、Python 精确算出 12>10 词并回传，V2 一次修订即 100% 合规。"),
                FeedbackStrategyOption(id: "c3c", title: "请独立 LLM 裁判按 1–5 分核查文案", subtitle: "由第二模型逐句复查品牌规范并估算词数", isOptimal: false, resultingScore: 72, outcomeHeadline: "合规率 72%：LLM 裁判也会数错词且延迟更高", explanation: "确定性规则交给正则和 Python 既零延迟又 100% 精确。"),
                FeedbackStrategyOption(id: "c3d", title: "按词数上限直接截断输出确保长度达标", subtitle: "在发布前按固定长度切片再做文本拼接处理", isOptimal: false, resultingScore: 55, outcomeHeadline: "合规率 55%：句子被腰斩，完全不可发布", explanation: "硬截断破坏语义与品牌调性，应将检查报错喂回 Reflection 环路自然重写。")
            ]
        )
    ]
}
