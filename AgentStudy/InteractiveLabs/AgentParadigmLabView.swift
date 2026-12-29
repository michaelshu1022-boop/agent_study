import SwiftUI

/// Single-focus Agent Paradigm Lab letting learners compare Swarm, Copilot,
/// Autopilot, Orchestrator-Worker, and Router-Workflow across control ownership,
/// context handoff, and failure guardrails.
public struct AgentParadigmLabView: View {
    private let scenarios: [AgentParadigmScenario]
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var axisSymbolWidth: CGFloat = 18

    @State private var selectedScenarioID: String
    @State private var selectedParadigm: AgentParadigmKind = .copilot
    @State private var showsRationaleHint: Bool = false
    @State private var hasSubmittedCurrent: Bool = false
    @State private var showsBehaviorProbe: Bool = false
    @State private var swarmInjectBounce: Bool = true
    @State private var swarmPreserveSummary: Bool = true
    @State private var copilotHumanEdited: Bool = true
    @State private var evaluationResult: PracticeEvaluationResult?

    public init(
        scenarios: [AgentParadigmScenario] = AgentParadigmEngine.scenarios,
        onDrillPassed: (@MainActor () -> Void)? = nil
    ) {
        self.scenarios = scenarios
        self.onDrillPassed = onDrillPassed
        self._selectedScenarioID = State(initialValue: scenarios.first?.id ?? "")
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: PillarID.planningMultiAgent.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            exerciseStepperHeader(scenario: scenario, accent: palette.accent)
            paradigmChipGrid(accent: palette.accent)
            threeAxisComparisonCard(for: selectedParadigm, accent: palette.accent)
            primarySubmitButton
            behaviorProbeDisclosure(for: selectedParadigm, accent: palette.accent)
            rationaleHintDisclosure(scenario: scenario, accent: palette.accent)
        }
        .appSensoryFeedback(.selection, trigger: selectedScenarioID)
        .appSensoryFeedback(.selection, trigger: selectedParadigm)
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: .planningMultiAgent,
                protocolReferenceTitle: "\(scenario.recommendedParadigm.chineseTitle) · \(scenario.recommendedParadigm.shortTag)",
                primaryActionTitle: "下一题",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceScenario() },
                onInspectProtocol: { revealRationaleHint() }
            )
        }
    }

    private var activeScenarioIndex: Int {
        scenarios.firstIndex(where: { $0.id == selectedScenarioID }) ?? 0
    }

    private var activeScenario: AgentParadigmScenario {
        scenarios.first(where: { $0.id == selectedScenarioID })
            ?? scenarios.first
            ?? AgentParadigmEngine.scenarios[0]
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func exerciseStepperHeader(scenario: AgentParadigmScenario, accent: Color) -> some View {
        let count = max(1, scenarios.count)
        let currentNumber = min(activeScenarioIndex + 1, count)
        let latencyBadge = SemanticStatusBadgeView(
            label: scenario.latencyConstraint,
            tone: .accent(accent),
            systemImage: "gauge.with.dots.needle.67percent"
        )
        let steerBadge = SemanticStatusBadgeView(
            label: scenario.humanSteerRequirement,
            tone: .neutral,
            systemImage: "person.badge.shield.checkmark"
        )

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "题目 \(currentNumber)/\(count)",
                    tone: .accent(accent),
                    systemImage: "arrow.triangle.swap"
                )
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                stepperControls(count: count)
            }

            Text(scenario.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(scenario.missionBrief)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) { latencyBadge; steerBadge }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { latencyBadge; steerBadge }
            }
        }
    }

    private func stepperControls(count: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Button(action: previousScenario) {
                Image(systemName: "chevron.left")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(count <= 1)
            .accessibilityLabel("上一题")

            Button(action: nextScenario) {
                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(count <= 1)
            .accessibilityLabel("下一题")
        }
    }

    private func paradigmChipGrid(accent: Color) -> some View {
        let columns = [GridItem(.adaptive(minimum: 148), spacing: SharedDesignTokens.Space.xs8)]
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("选择最匹配的架构范式")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            LazyVGrid(columns: columns, alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(AgentParadigmKind.allCases) { kind in
                    paradigmChip(kind: kind, accent: accent)
                }
            }
        }
    }

    private func paradigmChip(kind: AgentParadigmKind, accent: Color) -> some View {
        let isSelected = selectedParadigm == kind
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button { selectParadigm(kind) } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: kind.sfSymbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(kind.chineseTitle)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                    Text(kind.shortTag)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    if isSelected { shape.fill(accent.opacity(0.08)) }
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? accent : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("\(kind.chineseTitle)，\(kind.shortTag)，\(kind.controlOwnerLabel)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func threeAxisComparisonCard(for kind: AgentParadigmKind, accent: Color) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "核心边界对比 · \(kind.shortTag)",
                    tone: .accent(accent),
                    systemImage: kind.sfSymbol
                )
                axisRow(label: "控制权归属", value: kind.controlOwnerLabel, symbol: "person.badge.shield.checkmark")
                axisRow(label: "上下文传递", value: kind.contextTransferMode, symbol: "arrow.left.arrow.right")
                axisRow(label: "安全防线", value: kind.guardrails.first ?? kind.primaryFailureMode, symbol: "shield.lefthalf.filled")
            }
        }
    }

    private func axisRow(label: String, value: String, symbol: String) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbol)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(minWidth: axisSymbolWidth)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Text(value)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
    }

    private func behaviorProbeDisclosure(for kind: AgentParadigmKind, accent: Color) -> some View {
        DisclosureGroup(isExpanded: $showsBehaviorProbe) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                if kind == .swarm {
                    swarmHandoffProbeContent(accent: accent)
                } else if kind == .copilot || kind == .autopilot {
                    copilotStateProbeContent(isAutopilot: kind == .autopilot)
                } else {
                    Text("常见风险：\(kind.primaryFailureMode)")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "waveform.path.ecg").foregroundStyle(accent).accessibilityHidden(true)
                Text("查看日志与交互验证").foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .font(SharedTypography.subheadline.weight(.semibold))
        }
        .tint(accent)
        .padding(SharedDesignTokens.Space.compact12)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
    }

    @ViewBuilder
    private func swarmHandoffProbeContent(accent: Color) -> some View {
        let route = swarmInjectBounce ? ["triage", "billing", "triage", "billing"] : ["triage", "billing", "refund"]
        let audit = AgentParadigmEngine.simulateSwarmHandoff(
            route: route,
            maxHops: 4,
            preserveSummaryPayload: swarmPreserveSummary
        )
        let badgeTone: SemanticStatusTone = audit.loopDetected ? .fault : (audit.contextPreserved ? .verified : .warning)

        SemanticStatusBadgeView(
            label: "Swarm 交接记录 · \(audit.executedHops) 跳",
            tone: badgeTone,
            systemImage: audit.loopDetected ? "exclamationmark.octagon.fill" : "arrow.triangle.2.circlepath.circle.fill"
        )
        Toggle("模拟循环转交（billing -> triage）", isOn: $swarmInjectBounce)
            .font(SharedTypography.footnote)
            .tint(accent)
        Toggle("交接时附带结构化摘要", isOn: $swarmPreserveSummary)
            .font(SharedTypography.footnote)
            .tint(accent)
        Text(audit.terminatedReason)
            .font(SharedTypography.footnote)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder
    private func copilotStateProbeContent(isAutopilot: Bool) -> some View {
        let audit = AgentParadigmEngine.simulateCopilotTurn(
            humanEditedSharedState: copilotHumanEdited,
            initialStateVersion: 3,
            isAutopilotMode: isAutopilot
        )
        let badgeLabel = isAutopilot
            ? "Autopilot 队列 · v\(audit.sharedStateVersion)"
            : "Copilot 共享态 · v\(audit.sharedStateVersion)"

        SemanticStatusBadgeView(
            label: badgeLabel,
            tone: audit.humanRetainedControl ? .verified : .warning,
            systemImage: audit.humanRetainedControl ? "person.2.fill" : "bolt.horizontal.circle.fill"
        )
        Toggle("模拟人类刚刚编辑过共享文件", isOn: $copilotHumanEdited)
            .font(SharedTypography.footnote)
            .tint(SharedDesignTokens.accentTerracotta)
        Text(audit.summary)
            .font(SharedTypography.footnote)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func rationaleHintDisclosure(scenario: AgentParadigmScenario, accent: Color) -> some View {
        DisclosureGroup(isExpanded: $showsRationaleHint) {
            Text(hasSubmittedCurrent ? scenario.rationale : scenario.guidingHint)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "lightbulb.fill").foregroundStyle(accent).accessibilityHidden(true)
                Text(hasSubmittedCurrent ? "查看选型解析" : "查看思考提示").foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .font(SharedTypography.subheadline.weight(.semibold))
        }
        .tint(accent)
        .padding(SharedDesignTokens.Space.compact12)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
    }

    private var primarySubmitButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: submitSelection) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "play.fill")
                    .font(SharedTypography.subheadline.weight(.bold))
                    .accessibilityHidden(true)
                Text("运行推演 · 验证 \(selectedParadigm.shortTag)")
                    .font(SharedTypography.cardTitle)
            }
            .foregroundStyle(onTerracottaForeground)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 8)
            .background { shape.fill(SharedDesignTokens.accentTerracotta) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func selectScenario(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedScenarioID = id; showsRationaleHint = false; hasSubmittedCurrent = false
        }
    }

    private func previousScenario() {
        guard scenarios.count > 1 else { return }
        let prev = (activeScenarioIndex - 1 + scenarios.count) % scenarios.count
        selectScenario(scenarios[prev].id)
    }

    private func nextScenario() {
        guard scenarios.count > 1 else { return }
        let next = (activeScenarioIndex + 1) % scenarios.count
        selectScenario(scenarios[next].id)
    }

    private func selectParadigm(_ kind: AgentParadigmKind) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedParadigm = kind }
    }

    private func submitSelection() {
        hasSubmittedCurrent = true
        let result = AgentParadigmEngine.evaluateSelection(scenario: activeScenario, chosen: selectedParadigm)
        evaluationResult = result
        if result.isPassed {
            onDrillPassed?()
        }
    }

    private func handleRetry() { evaluationResult = nil }

    private func revealRationaleHint() {
        evaluationResult = nil
        hasSubmittedCurrent = true
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { showsRationaleHint = true }
    }

    private func advanceScenario() {
        evaluationResult = nil
        guard scenarios.count > 1 else {
            showsRationaleHint = false; hasSubmittedCurrent = false
            return
        }
        nextScenario()
    }
}
