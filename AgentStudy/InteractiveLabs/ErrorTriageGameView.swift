import SwiftUI

/// Interactive Trace Triage & Sprint ROI game ("误差归因排期官") teaching Andrew Ng's
/// Module 4 discipline: inspect failing Traces first, quantify error breakdown, and sprint on the top bottleneck.
public struct ErrorTriageGameView: View {
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var scenarioIndex: Int = 0
    @State private var activeTraceIndex: Int = 0
    @State private var triagedTags: [String: String] = [:]
    @State private var wrongTagHint: String?
    @State private var selectedSprintComponentID: String?
    @State private var submittedSprintComponentID: String?
    @State private var needsSprintNudge: Bool = false
    @State private var passedScenarios: Set<Int> = []
    @State private var reportedScenarios: Set<Int> = []
    @State private var selectionHapticCount: Int = 0
    @State private var successHapticCount: Int = 0
    @State private var warningHapticCount: Int = 0

    public init(onDrillPassed: (@MainActor () -> Void)? = nil) {
        self.onDrillPassed = onDrillPassed
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: PillarID.evalsErrorAnalysis.rawValue)
        let isPhase2 = triagedTags.count >= scenario.traces.count
        let isSprintSolved = submittedSprintComponentID == scenario.optimalComponentID

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            scenarioHeaderCard(scenario: scenario, isPhase2: isPhase2, accent: palette.accent)
            liveBreakdownChartCard(scenario: scenario, isPhase2: isPhase2, accent: palette.accent)

            if !isPhase2 {
                traceInspectionCard(scenario: scenario, accent: palette.accent)
            } else {
                sprintDecisionCard(scenario: scenario, accent: palette.accent)
            }

            if let submittedID = submittedSprintComponentID,
               let chosen = scenario.components.first(where: { $0.id == submittedID }) {
                sprintVerdictCard(scenario: scenario, chosen: chosen, accent: palette.accent)
            } else if isPhase2 && needsSprintNudge {
                sprintNudgeCard(accent: palette.accent)
            }

            bottomActionRow(isPhase2: isPhase2, isSolved: isSprintSolved, accent: palette.accent)
        }
        .appSensoryFeedback(.selection, trigger: selectionHapticCount)
        .appSensoryFeedback(.success, trigger: successHapticCount)
        .appSensoryFeedback(.warning, trigger: warningHapticCount)
    }

    private var activeScenario: TriageScenario {
        let list = TriageScenario.scenarios
        return list[min(max(scenarioIndex, 0), list.count - 1)]
    }

    private func scenarioHeaderCard(scenario: TriageScenario, isPhase2: Bool, accent: Color) -> some View {
        let total = TriageScenario.scenarios.count
        let cleared = passedScenarios.contains(scenarioIndex)
        let phaseText = isPhase2 ? "阶段 2/2 · Sprint ROI" : "阶段 1/2 · Trace 归因 (\(triagedTags.count)/\(scenario.traces.count))"
        let badge = SemanticStatusBadgeView(
            label: "场景 \(scenarioIndex + 1)/\(total) · \(phaseText)",
            tone: cleared ? .verified : .accent(accent),
            systemImage: cleared ? "checkmark.seal.fill" : "chart.bar.doc.horizontal.fill"
        )
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { badge; Spacer(minLength: SharedDesignTokens.Space.xs8); scenarioStepperButtons(total: total) }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { badge; scenarioStepperButtons(total: total) }
                }
                Text(scenario.title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text(scenario.brief).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func scenarioStepperButtons(total: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            stepperButton(symbol: "chevron.left", label: "上一场景", disabled: scenarioIndex == 0, shape: shape, action: previousScenario)
            stepperButton(symbol: "chevron.right", label: "下一场景", disabled: scenarioIndex >= total - 1, shape: shape, action: nextScenario)
        }
    }

    private func stepperButton(symbol: String, label: String, disabled: Bool, shape: RoundedRectangle, action: @escaping @MainActor () -> Void) -> some View {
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

    private func liveBreakdownChartCard(scenario: TriageScenario, isPhase2: Bool, accent: Color) -> some View {
        let barShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let totalTagged = max(1, triagedTags.count)
        let components = displayedComponents(for: scenario)
        let hasSubmittedSprint = submittedSprintComponentID != nil

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text(isPhase2 ? "完整误差归因表（100 条生产样本统计）" : "实时误差分布图（已标记 \(triagedTags.count)/\(scenario.traces.count) 条 Trace）")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)

                ForEach(components) { comp in
                    let sampleCount = triagedTags.values.filter { $0 == comp.id }.count
                    let displayRatio: Double = isPhase2
                        ? Double(comp.fullDatasetPercent) / 100.0
                        : (triagedTags.isEmpty ? 0.04 : max(0.04, Double(sampleCount) / Double(totalTagged)))
                    let valueText = isPhase2 ? "\(comp.fullDatasetPercent)%（样本 \(sampleCount)/\(scenario.traces.count)）" : "\(sampleCount) 条"
                    let revealOptimal = hasSubmittedSprint && comp.id == scenario.optimalComponentID
                    let barColor: Color = revealOptimal
                        ? SharedDesignTokens.statusFault
                        : ((sampleCount > 0 || isPhase2) ? accent : SharedDesignTokens.inkSecondary.opacity(0.35))

                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Text(comp.name).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                            Spacer(minLength: SharedDesignTokens.Space.xs8)
                            Text(valueText).font(SharedTypography.protocolBadge).monospacedDigit()
                                .foregroundStyle(revealOptimal ? SharedDesignTokens.statusFault : SharedDesignTokens.inkSecondary)
                        }
                        ZStack(alignment: .leading) {
                            barShape.fill(SharedDesignTokens.surfaceInset).overlay { barShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                            barShape.fill(barColor).scaleEffect(x: min(1.0, max(0.04, displayRatio)), y: 1, anchor: .leading)
                                .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: displayRatio)
                        }
                        .frame(height: 9)
                        .accessibilityHidden(true)
                    }
                }
            }
        }
    }

    private func traceInspectionCard(scenario: TriageScenario, accent: Color) -> some View {
        let idx = min(max(activeTraceIndex, 0), scenario.traces.count - 1)
        let trace = scenario.traces[idx]
        let box = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let columns = [GridItem(.flexible(), spacing: SharedDesignTokens.Space.xs8), GridItem(.flexible(), spacing: SharedDesignTokens.Space.xs8)]

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    SemanticStatusBadgeView(label: "Trace #\(idx + 1)/\(scenario.traces.count)", tone: .warning, systemImage: "waveform.path.ecg")
                    Text(trace.ticketLabel).font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    traceFieldRow(label: "输入 Input", text: trace.inputSummary, tint: SharedDesignTokens.inkSecondary)
                    traceFieldRow(label: "工具调用 Tool", text: trace.toolCall, tint: accent)
                    traceFieldRow(label: "异常输出 Diff", text: trace.outputDiff, tint: SharedDesignTokens.statusFault)
                }
                .padding(SharedDesignTokens.Space.compact12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { box.fill(SharedDesignTokens.surfaceInset) }
                .overlay { box.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }

                if let hint = wrongTagHint {
                    HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(SharedDesignTokens.statusWarning)
                        Text(hint).font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text("点击下方根因组件标签，为该条 Trace 归因：")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)

                LazyVGrid(columns: columns, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(scenario.components) { comp in triageTagButton(component: comp, trace: trace, accent: accent) }
                }
            }
        }
    }

    private func traceFieldRow(label: String, text: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(SharedTypography.protocolBadge).foregroundStyle(tint)
            Text(text).font(SharedTypography.codeBlock).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func triageTagButton(component: PipelineComponent, trace: TraceSample, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: { tagCurrentTrace(with: component, trace: trace) }) {
            VStack(alignment: .leading, spacing: 2) {
                Text(component.name).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text(component.roleCaption).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { shape.strokeBorder(accent.opacity(0.35), lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func sprintDecisionCard(scenario: TriageScenario, accent: Color) -> some View {
        let components = displayedComponents(for: scenario)
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "5 条 Trace 全部归因完毕 · 排期决策", tone: .verified, systemImage: "calendar.badge.checkmark")
                Text("下周团队只有 1 个工程 Sprint 名额，优先优化哪个模块 ROI 最高？")
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                ForEach(components) { comp in sprintOptionRow(component: comp, scenario: scenario, accent: accent) }
            }
        }
    }

    private func displayedComponents(for scenario: TriageScenario) -> [PipelineComponent] {
        let seed = LessonExerciseRandomizer.sessionSeed(lessonID: "lab-triage-\(scenario.id)", attemptCount: 3)
        return LessonExerciseRandomizer.seededShuffle(scenario.components, seed: seed)
    }

    private func sprintOptionRow(component: PipelineComponent, scenario: TriageScenario, accent: Color) -> some View {
        let isSelected = selectedSprintComponentID == component.id
        let isSubmitted = submittedSprintComponentID == component.id
        let isOptimal = component.id == scenario.optimalComponentID
        let sampleCount = triagedTags.values.filter { $0 == component.id }.count
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderColor: Color = isSubmitted
            ? (isOptimal ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault)
            : (isSelected ? accent : SharedDesignTokens.borderHairline)

        return Button(action: { selectSprintComponent(component.id) }) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .font(SharedTypography.cardTitle).foregroundStyle(isSelected ? borderColor : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(component.name).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("\(component.roleCaption) · 样本归因 \(sampleCount)/\(scenario.traces.count) 条")
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                if isSelected {
                    ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(borderColor.opacity(0.09)) }
                } else {
                    shape.fill(SharedDesignTokens.surfaceInset)
                }
            }
            .overlay { shape.strokeBorder(borderColor, lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func sprintVerdictCard(scenario: TriageScenario, chosen: PipelineComponent, accent: Color) -> some View {
        let isWin = chosen.id == scenario.optimalComponentID
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: isWin ? "排期 ROI 最优 · 决策通过" : "排期 ROI 偏低 · 重新权衡", tone: isWin ? .verified : .warning)
                Text(isWin ? scenario.winHeadline : "优先修「\(chosen.name)」仅覆盖 \(chosen.fullDatasetPercent)% 的失败案例")
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text(isWin ? scenario.winExplanation : chosen.wrongSprintReason)
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                Text("Andrew Ng 误差分析准则：\(scenario.andrewNgRule)")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isWin ? SharedDesignTokens.statusVerified : accent)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func sprintNudgeCard(accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "hand.tap.fill").foregroundStyle(accent)
                Text("对照上方误差归因表，先点选 1 个待优化模块，再锁定下周 Sprint 排期！")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func bottomActionRow(isPhase2: Bool, isSolved: Bool, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isLast = scenarioIndex >= TriageScenario.scenarios.count - 1
        let totalTraces = activeScenario.traces.count
        let primaryLabel = !isPhase2
            ? "请先完成 \(totalTraces) 条 Trace 归因（\(triagedTags.count)/\(totalTraces)）"
            : (isSolved ? (isLast ? "2 大场景全通关 · 重玩" : "进入下一场景") : "锁定下周 Sprint 排期")
        let buttonFace = PathUnitVisualPalette.palette(for: .evalsErrorAnalysis).face
        let primaryFill: Color = !isPhase2 ? SharedDesignTokens.surfaceInset : (isSolved ? SharedDesignTokens.statusVerified : buttonFace)
        let primaryForeground: Color = !isPhase2 ? SharedDesignTokens.inkSecondary : (isSolved ? SharedDesignTokens.onStatusForeground(for: colorScheme) : Color.white)

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button(action: resetCurrentScenario) {
                Text("重置").font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget).padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            }
            .buttonStyle(TactilePressButtonStyle())

            Button(action: handlePrimaryAction) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: !isPhase2 ? "waveform.path.ecg" : (isSolved ? "arrow.right.circle.fill" : "checkmark.seal.fill"))
                    Text(primaryLabel).font(SharedTypography.subheadline.weight(.bold))
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .foregroundStyle(primaryForeground)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .background { shape.fill(primaryFill) }
                .overlay {
                    if !isPhase2 { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                }
            }
            .disabled(!isPhase2)
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private func tagCurrentTrace(with component: PipelineComponent, trace: TraceSample) {
        if component.id == trace.rootCauseID {
            withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                triagedTags[trace.id] = component.id
                wrongTagHint = nil
                if activeTraceIndex < activeScenario.traces.count - 1 { activeTraceIndex += 1 }
            }
            successHapticCount += 1
            SoundEffectEngine.shared.play(.answerCorrect)
        } else {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                wrongTagHint = "还不是「\(component.name)」：\(trace.triageHint)"
            }
            warningHapticCount += 1
            SoundEffectEngine.shared.play(.answerGentleMiss)
        }
    }

    private func selectSprintComponent(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedSprintComponentID = id; needsSprintNudge = false
            if submittedSprintComponentID != id { submittedSprintComponentID = nil }
        }
        selectionHapticCount += 1
    }

    private func handlePrimaryAction() {
        let scenario = activeScenario
        guard triagedTags.count >= scenario.traces.count else { return }
        if submittedSprintComponentID == scenario.optimalComponentID {
            if scenarioIndex < TriageScenario.scenarios.count - 1 { switchScenario(to: scenarioIndex + 1) } else { passedScenarios.removeAll(); switchScenario(to: 0) }
            return
        }
        guard let chosenID = selectedSprintComponentID else {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { needsSprintNudge = true }
            warningHapticCount += 1
            SoundEffectEngine.shared.play(.answerGentleMiss)
            return
        }
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            submittedSprintComponentID = chosenID; needsSprintNudge = false
        }
        if chosenID == scenario.optimalComponentID {
            passedScenarios.insert(scenarioIndex)
            successHapticCount += 1
            let isFullVictory = passedScenarios.count >= TriageScenario.scenarios.count
            SoundEffectEngine.shared.play(isFullVictory ? .lessonComplete : .answerCorrect)
            if !reportedScenarios.contains(scenarioIndex) { reportedScenarios.insert(scenarioIndex); onDrillPassed?() }
        } else {
            warningHapticCount += 1
            SoundEffectEngine.shared.play(.answerGentleMiss)
        }
    }

    private func resetCurrentScenario() { switchScenario(to: scenarioIndex) }
    private func previousScenario() { if scenarioIndex > 0 { switchScenario(to: scenarioIndex - 1) } }
    private func nextScenario() { if scenarioIndex < TriageScenario.scenarios.count - 1 { switchScenario(to: scenarioIndex + 1) } }

    private func switchScenario(to target: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            scenarioIndex = target; activeTraceIndex = 0; triagedTags = [:]; wrongTagHint = nil
            selectedSprintComponentID = nil; submittedSprintComponentID = nil; needsSprintNudge = false
        }
        selectionHapticCount += 1
    }
}

private struct PipelineComponent: Identifiable, Sendable {
    let id: String; let name: String; let roleCaption: String
    let fullDatasetPercent: Int; let projectedGainLabel: String; let wrongSprintReason: String
}

private struct TraceSample: Identifiable, Sendable {
    let id: String; let ticketLabel: String; let inputSummary: String
    let toolCall: String; let outputDiff: String; let rootCauseID: String; let triageHint: String
}

private struct TriageScenario: Sendable {
    let id: String; let title: String; let brief: String; let optimalComponentID: String
    let winHeadline: String; let winExplanation: String; let andrewNgRule: String
    let components: [PipelineComponent]; let traces: [TraceSample]

    static let scenarios: [TriageScenario] = [
        TriageScenario(
            id: "s1-invoice", title: "发票提取流水线（Invoice Pipeline）",
            brief: "财务发票 Agent 端到端通过率偏低。先快速审阅 5 条失败 Trace 完成根因打标，再依据误差占比决定下周唯一的工程 Sprint 投向！",
            optimalComponentID: "date-parser",
            winHeadline: "锁定「截止日期解析」：1 周 Sprint 预计拉升整体通过率 +34%！",
            winExplanation: "87% 的失败发票都卡在截止日期解析（漏抓 Net 30、误把开票日当截止日）。相比花 1 周重做仅占 15% 的 PDF 排版，集中修复截止日期解析器的 ROI 高出近 6 倍。",
            andrewNgRule: "先读 Trace、建电子表格量化各组件错误占比，永远优先攻克占比最大的瓶颈，拒绝凭直觉瞎忙。",
            components: [
                PipelineComponent(id: "date-parser", name: "截止日期解析", roleCaption: "LLM 日期抽取", fullDatasetPercent: 87, projectedGainLabel: "+34%", wrongSprintReason: ""),
                PipelineComponent(id: "pdf-layout", name: "PDF 排版提取", roleCaption: "OCR / 表格还原", fullDatasetPercent: 15, projectedGainLabel: "+5%", wrongSprintReason: "PDF 错行仅占 15% 失败样本，即使修到完美，87% 缺截止日期的发票依然全部失败。"),
                PipelineComponent(id: "currency-fmt", name: "币种格式规范", roleCaption: "金额符号清洗", fullDatasetPercent: 5, projectedGainLabel: "+2%", wrongSprintReason: "币种问题只占 5%，投入整周 Sprint 几乎看不到端到端通过率变化。"),
                PipelineComponent(id: "db-writer", name: "数据库写入", roleCaption: "入库事务落盘", fullDatasetPercent: 2, projectedGainLabel: "+1%", wrongSprintReason: "数据库写入模块已经 98% 健康，不应把宝贵 Sprint 浪费在非瓶颈环节。")
            ],
            traces: [
                TraceSample(id: "inv-1", ticketLabel: "INV-4021", inputSummary: "英文发票：开票 2026-03-01，条款 Net 30", toolCall: "extract_invoice_fields(text)", outputDiff: "due_date: null（期望 2026-03-31）", rootCauseID: "date-parser", triageHint: "金额和文本提取正常，唯独 due_date 为空！"),
                TraceSample(id: "inv-2", ticketLabel: "INV-4028", inputSummary: "双栏扫描表格发票 PDF", toolCall: "pdf_to_text(file_id=\"4028\")", outputDiff: "税号与应付金额错行拼接成乱码", rootCauseID: "pdf-layout", triageHint: "问题发生在 pdf_to_text 阶段的表格错行拼接。"),
                TraceSample(id: "inv-3", ticketLabel: "INV-4033", inputSummary: "应付截止日印在页脚灰色小字", toolCall: "extract_invoice_fields(text)", outputDiff: "due_date 误抓了开票日期 2026-03-01", rootCauseID: "date-parser", triageHint: "页脚文本已提取出来，但日期抽取误抓了开票日。"),
                TraceSample(id: "inv-4", ticketLabel: "INV-4040", inputSummary: "海外供应商账单写着 Due upon receipt", toolCall: "extract_invoice_fields(text)", outputDiff: "due_date: null（未识别见票即付条款）", rootCauseID: "date-parser", triageHint: "核心缺陷是未把 Due upon receipt 映射为截止日期。"),
                TraceSample(id: "inv-5", ticketLabel: "INV-4049", inputSummary: "含合同签署日与账单到期日的长发票", toolCall: "extract_invoice_fields(text)", outputDiff: "due_date 错填成去年的合同签署日", rootCauseID: "date-parser", triageHint: "多日期消歧失败，属于截止日期解析模块问题。")
            ]
        ),
        TriageScenario(
            id: "s2-support", title: "客服邮件助手（Support Email Agent）",
            brief: "客服自动回复助手上线后收到大量客诉。有人直觉想先调 Prompt 润色语气，请你用 5 条真实 Trace 验证真相并拍板 Sprint！",
            optimalComponentID: "order-lookup",
            winHeadline: "锁定「订单查询匹配」：直接消除 75% 的核心客诉！",
            winExplanation: "75% 的错误回复源于查错订单（同名匹配旧单、尾号模糊串单、limit=1 漏单）。先打磨 4% 的语气润色只是自我感动，修好订单查询工具才是最高杠杆！",
            andrewNgRule: "很多团队凭直觉先花一周调语气（仅占 4%），误差分析能立刻揭穿「假重点」，把精力锁死在 75% 的真根因上。",
            components: [
                PipelineComponent(id: "order-lookup", name: "订单查询匹配", roleCaption: "find_order 检索", fullDatasetPercent: 75, projectedGainLabel: "+38%", wrongSprintReason: ""),
                PipelineComponent(id: "inventory-check", name: "库存核验工具", roleCaption: "check_inventory", fullDatasetPercent: 30, projectedGainLabel: "+14%", wrongSprintReason: "漏查库存占 30%（适合排第二周），但本周优先给占 75% 的「订单查询匹配」收益翻倍以上！"),
                PipelineComponent(id: "tone-polish", name: "邮件语气润色", roleCaption: "礼貌措辞生成", fullDatasetPercent: 4, projectedGainLabel: "+2%", wrongSprintReason: "语气问题仅占 4%！如果订单都查错了，回复再礼貌客户依然会投诉。"),
                PipelineComponent(id: "email-sender", name: "邮件发送接口", roleCaption: "SMTP 投递服务", fullDatasetPercent: 1, projectedGainLabel: "+0.5%", wrongSprintReason: "邮件投递接口 99% 稳定，不是当前瓶颈。")
            ],
            traces: [
                TraceSample(id: "sup-1", ticketLabel: "MAIL-801", inputSummary: "客户问：「上周买的蓝牙耳机怎么还没发？」", toolCall: "find_order(customer=\"李明\")", outputDiff: "命中 2024 年旧订单 #1024（应查 #8891）", rootCauseID: "order-lookup", triageHint: "工具调用 find_order 返回了错误的历史订单！"),
                TraceSample(id: "sup-2", ticketLabel: "MAIL-805", inputSummary: "客户申请换货成 M 码黑色卫衣", toolCall: "draft_reply()（跳过 check_inventory）", outputDiff: "承诺次日补发，实际 M 码已售罄断货", rootCauseID: "inventory-check", triageHint: "Agent 没调用库存核验工具就盲目承诺补发。"),
                TraceSample(id: "sup-3", ticketLabel: "MAIL-812", inputSummary: "「帮我退一下尾号 3309 的订单」", toolCall: "find_order(query=\"3309\")", outputDiff: "模糊搜索命中另一用户的 #33091", rootCauseID: "order-lookup", triageHint: "find_order 未绑定当前用户 ID 且模糊匹配串单。"),
                TraceSample(id: "sup-4", ticketLabel: "MAIL-819", inputSummary: "客户催促国际包裹清关进度", toolCall: "find_order + draft_reply()", outputDiff: "订单和物流信息完全准确，但结尾措辞偏冷硬", rootCauseID: "tone-polish", triageHint: "事实与工具全对，只有邮件措辞偏生硬。"),
                TraceSample(id: "sup-5", ticketLabel: "MAIL-824", inputSummary: "「取消昨天误下单的两笔重复订单」", toolCall: "find_order(limit=1)", outputDiff: "只取消了 1 笔，漏掉第 2 笔重复订单", rootCauseID: "order-lookup", triageHint: "find_order 硬编码 limit=1 导致漏查第二笔订单。")
            ]
        )
    ]
}
