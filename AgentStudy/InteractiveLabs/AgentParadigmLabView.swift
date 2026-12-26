import SwiftUI

/// Single-visual-focus Agent Paradigm Lab letting learners compare Swarm, Copilot,
/// Autopilot, Orchestrator-Worker, and Router-Workflow across control ownership,
/// context handoff, and failure guardrails with zero heart penalty.
public struct AgentParadigmLabView: View {
    private let scenarios: [AgentParadigmScenario]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var axisSymbolWidth: CGFloat = 18

    @State private var selectedScenarioID: String
    @State private var selectedParadigm: AgentParadigmKind = .copilot
    @State private var showsRationaleHint: Bool = false
    @State private var swarmInjectBounce: Bool = true
    @State private var swarmPreserveSummary: Bool = true
    @State private var copilotHumanEdited: Bool = true
    @State private var evaluationResult: PracticeEvaluationResult?

    public init(scenarios: [AgentParadigmScenario] = AgentParadigmEngine.scenarios) {
        self.scenarios = scenarios
        self._selectedScenarioID = State(initialValue: scenarios.first?.id ?? "")
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: PillarID.multiAgent.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            scenarioStrip(activeScenario: scenario, accent: palette.accent)

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    scenarioBriefSection(scenario: scenario, accent: palette.accent)
                    paradigmChipGrid(accent: palette.accent)
                    threeAxisComparisonCard(for: selectedParadigm, accent: palette.accent)
                    contextualProbeSection(for: selectedParadigm, accent: palette.accent)

                    if showsRationaleHint {
                        rationaleHintCard(scenario: scenario, accent: palette.accent)
                    }

                    primarySubmitButton
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedScenarioID)
        .sensoryFeedback(.selection, trigger: selectedParadigm)
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: .multiAgent,
                protocolReferenceTitle: "\(scenario.recommendedParadigm.chineseTitle) · \(scenario.recommendedParadigm.shortTag)",
                primaryActionTitle: "演练下一场范式选型",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceScenario() },
                onInspectProtocol: { revealRationaleHint() }
            )
        }
    }

    private var activeScenario: AgentParadigmScenario {
        scenarios.first(where: { $0.id == selectedScenarioID })
            ?? scenarios.first
            ?? AgentParadigmEngine.scenarios[0]
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func scenarioStrip(activeScenario: AgentParadigmScenario, accent: Color) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(scenarios) { scenario in
                    let isSelected = scenario.id == activeScenario.id
                    let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    Button { selectScenario(scenario.id) } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: isSelected ? "arrow.triangle.swap" : "doc.text")
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                                .accessibilityHidden(true)
                            Text(scenario.title)
                                .font(SharedTypography.subheadline.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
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
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .accessibilityLabel("切换范式演练场景：\(scenario.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func scenarioBriefSection(scenario: AgentParadigmScenario, accent: Color) -> some View {
        let latencyBadge = SemanticStatusBadgeView(
            label: scenario.latencyConstraint,
            tone: .accent(accent),
            systemImage: "gauge.with.dots.needle.67percent"
        )
        let steerBadge = SemanticStatusBadgeView(
            label: scenario.humanSteerRequirement,
            tone: .neutral,
            systemImage: "steeringwheel"
        )

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) { latencyBadge; steerBadge }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { latencyBadge; steerBadge }
            }
            Text(scenario.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(scenario.missionBrief)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func paradigmChipGrid(accent: Color) -> some View {
        let columns = [GridItem(.adaptive(minimum: 148), spacing: SharedDesignTokens.Space.xs8)]
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("选择最匹配的 Agent 范式（点击实时对照三轴边界）")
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
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "三轴边界速览 · \(kind.shortTag)",
                    tone: .accent(accent),
                    systemImage: kind.sfSymbol
                )
                axisRow(label: "谁握方向盘", value: kind.controlOwnerLabel, symbol: "steeringwheel")
                axisRow(label: "上下文交接", value: kind.contextTransferMode, symbol: "arrow.left.arrow.right")
                axisRow(label: "失控防线", value: kind.guardrails.first ?? kind.primaryFailureMode, symbol: "shield.lefthalf.filled")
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

    @ViewBuilder
    private func contextualProbeSection(for kind: AgentParadigmKind, accent: Color) -> some View {
        if kind == .swarm {
            swarmHandoffProbeCard(accent: accent)
        } else if kind == .copilot || kind == .autopilot {
            copilotStateProbeCard(isAutopilot: kind == .autopilot)
        } else {
            CraftSurfaceCardView(isInset: true) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("典型失控雷区")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                    Text(kind.primaryFailureMode)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func swarmHandoffProbeCard(accent: Color) -> some View {
        let route = swarmInjectBounce ? ["triage", "billing", "triage", "billing"] : ["triage", "billing", "refund"]
        let audit = AgentParadigmEngine.simulateSwarmHandoff(
            route: route,
            maxHops: 4,
            preserveSummaryPayload: swarmPreserveSummary
        )
        let badgeTone: SemanticStatusTone = audit.loopDetected ? .fault : (audit.contextPreserved ? .verified : .warning)

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "Swarm 交接探针 · \(audit.executedHops) 跳",
                    tone: badgeTone,
                    systemImage: audit.loopDetected ? "exclamationmark.octagon.fill" : "arrow.triangle.2.circlepath.circle.fill"
                )
                Toggle("注入专员乒乓回环（billing -> triage）", isOn: $swarmInjectBounce)
                    .font(SharedTypography.footnote)
                    .tint(accent)
                Toggle("交接携带结构化摘要载荷", isOn: $swarmPreserveSummary)
                    .font(SharedTypography.footnote)
                    .tint(accent)
                Text(audit.terminatedReason)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func copilotStateProbeCard(isAutopilot: Bool) -> some View {
        let audit = AgentParadigmEngine.simulateCopilotTurn(
            humanEditedSharedState: copilotHumanEdited,
            initialStateVersion: 3,
            isAutopilotMode: isAutopilot
        )
        let badgeLabel = isAutopilot
            ? "Autopilot 队列 · v\(audit.sharedStateVersion)"
            : "Copilot 共享态 · v\(audit.sharedStateVersion)"

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: badgeLabel,
                    tone: audit.humanRetainedControl ? .verified : .warning,
                    systemImage: audit.humanRetainedControl ? "steeringwheel" : "bolt.horizontal.circle.fill"
                )
                Toggle("模拟人类刚改过共享文件", isOn: $copilotHumanEdited)
                    .font(SharedTypography.footnote)
                    .tint(SharedDesignTokens.accentTerracotta)
                Text(audit.summary)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func rationaleHintCard(scenario: AgentParadigmScenario, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "推荐范式拆解 · \(scenario.recommendedParadigm.chineseTitle)",
                    tone: .accent(accent),
                    systemImage: "lightbulb.fill"
                )
                Text(scenario.rationale)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var primarySubmitButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: submitSelection) {
            Label("拍板验证范式", systemImage: "checkmark.seal.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(onTerracottaForeground)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func selectScenario(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedScenarioID = id; showsRationaleHint = false
        }
    }

    private func selectParadigm(_ kind: AgentParadigmKind) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedParadigm = kind }
    }

    private func submitSelection() {
        evaluationResult = AgentParadigmEngine.evaluateSelection(scenario: activeScenario, chosen: selectedParadigm)
    }

    private func handleRetry() { evaluationResult = nil }

    private func revealRationaleHint() {
        evaluationResult = nil
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { showsRationaleHint = true }
    }

    private func advanceScenario() {
        evaluationResult = nil
        guard scenarios.count > 1, let index = scenarios.firstIndex(where: { $0.id == selectedScenarioID }) else { return }
        selectScenario(scenarios[(index + 1) % scenarios.count].id)
    }
}
