import SwiftUI

/// Tap-to-order protocol sequence builder eliminating mobile syntax typing
/// while enforcing strict `requiresExactOrder` grading through `PracticeAttemptEvaluator`.
public struct PacketCapsuleAssemblerView: View {
    private let scenarios: [PacketCapsuleScenario]
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var capsuleNamespace
    @ScaledMetric(relativeTo: .footnote) private var slotIndexWidth: CGFloat = 34
    @ScaledMetric(relativeTo: .footnote) private var slotIndexHeight: CGFloat = 26

    @State private var selectedScenarioID: String
    @State private var assembledIDs: [String] = []
    @State private var showsProtocolHint: Bool = false
    @State private var hasSubmittedCurrent: Bool = false
    @State private var evaluationResult: AttemptEvaluationResult?

    public init(
        scenarios: [PacketCapsuleScenario] = InteractiveLabFixtures.capsuleScenarios,
        onDrillPassed: (@MainActor () -> Void)? = nil
    ) {
        self.scenarios = scenarios
        self.onDrillPassed = onDrillPassed
        self._selectedScenarioID = State(initialValue: scenarios.first?.id ?? "")
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: scenario.pillar.rawValue)
        let assembledItems = resolvedAssembledItems(for: scenario)
        let remainingItems = scenario.capsules.filter { !assembledIDs.contains($0.id) }

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            exerciseStepperHeader(scenario: scenario, accent: palette.accent)
            assemblyTraySection(scenario: scenario, assembledItems: assembledItems, accent: palette.accent)
            candidateStepsSection(remainingItems: remainingItems, accent: palette.accent)
            primarySubmitButton(expectedCount: scenario.correctCapsuleIDs.count)
            hintDisclosure(scenario: scenario, accent: palette.accent)
        }
        .appSensoryFeedback(.selection, trigger: selectedScenarioID)
        .appSensoryFeedback(.selection, trigger: assembledIDs)
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: scenario.pillar,
                protocolReferenceTitle: scenario.protocolLabel,
                primaryActionTitle: "下一题",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceScenario() },
                onInspectProtocol: { revealProtocolHint() }
            )
        }
    }

    private var activeScenarioIndex: Int {
        scenarios.firstIndex(where: { $0.id == selectedScenarioID }) ?? 0
    }

    private var activeScenario: PacketCapsuleScenario {
        scenarios.first(where: { $0.id == selectedScenarioID })
            ?? scenarios.first
            ?? InteractiveLabFixtures.capsuleScenarios[0]
    }

    private func resolvedAssembledItems(for scenario: PacketCapsuleScenario) -> [ChallengeItem] {
        let lookup = Dictionary(scenario.capsules.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        return assembledIDs.compactMap { lookup[$0] }
    }

    private func exerciseStepperHeader(scenario: PacketCapsuleScenario, accent: Color) -> some View {
        let count = max(1, scenarios.count)
        let currentNumber = min(activeScenarioIndex + 1, count)

        let leadingMeta = HStack(spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: "题目 \(currentNumber)/\(count)",
                tone: .accent(accent),
                systemImage: "puzzlepiece.extension.fill"
            )
            Text(scenario.protocolLabel)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)
        }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    leadingMeta
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    stepperControls(count: count)
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    leadingMeta
                    stepperControls(count: count)
                }
            }

            Text(scenario.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(scenario.instruction)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stepperControls(count: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Button(action: previousScenario) {
                Image(systemName: "chevron.left")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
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
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(count <= 1)
            .accessibilityLabel("下一题")
        }
    }

    private func assemblyTraySection(
        scenario: PacketCapsuleScenario,
        assembledItems: [ChallengeItem],
        accent: Color
    ) -> some View {
        let expectedCount = scenario.correctCapsuleIDs.count

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("已排列顺序（\(assembledIDs.count)/\(expectedCount)）")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .monospacedDigit()
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    if !assembledIDs.isEmpty {
                        Button(action: resetAssembly) {
                            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                                Image(systemName: "arrow.counterclockwise")
                                    .foregroundStyle(SharedDesignTokens.accentTerracotta)
                                    .accessibilityHidden(true)
                                Text("重置")
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                            }
                            .font(SharedTypography.footnote.weight(.semibold))
                            .padding(.horizontal, SharedDesignTokens.Space.xs8)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .contentShape(.rect)
                        }
                        .buttonStyle(TactilePressButtonStyle())
                    }
                }

                if assembledItems.isEmpty {
                    Text("从下方依次点选步骤，按正确的协议顺序排列。")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(Array(assembledItems.enumerated()), id: \.element.id) { index, item in
                            placedStepRow(index: index, item: item, accent: accent)
                        }
                    }
                }
            }
        }
    }

    private func placedStepRow(index: Int, item: ChallengeItem, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let slotText = index + 1 < 10 ? "0\(index + 1)" : "\(index + 1)"

        return Button { removeCapsule(item.id) } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Text(slotText)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: slotIndexWidth, minHeight: slotIndexHeight)
                    .background {
                        ZStack { pillShape.fill(SharedDesignTokens.surfaceCard); pillShape.fill(accent.opacity(0.10)) }
                    }
                    .overlay { pillShape.strokeBorder(accent, lineWidth: 1.5) }
                    .accessibilityHidden(true)

                stepTextColumn(item: item)

                Image(systemName: "xmark.circle.fill")
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay {
                shape.strokeBorder(
                    accent.opacity(differentiateWithoutColor ? 0.95 : 0.45),
                    lineWidth: differentiateWithoutColor ? 2 : 1.5
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .matchedGeometryEffect(id: reduceMotion ? "placed-\(item.id)" : item.id, in: capsuleNamespace)
        .accessibilityLabel("第 \(index + 1) 步已选：\(item.label)")
        .accessibilityHint("轻点取消选择并移回下方列表")
    }

    private func candidateStepsSection(remainingItems: [ChallengeItem], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("可选步骤")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            if remainingItems.isEmpty {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(SharedDesignTokens.statusVerified)
                        .accessibilityHidden(true)
                    Text("全部候选步骤已排列完成，点击下方按钮立即检查顺序。")
                        .font(SharedTypography.footnote.weight(.medium))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(remainingItems) { item in
                        candidateStepRow(item: item, accent: accent)
                    }
                }
            }
        }
    }

    private func candidateStepRow(item: ChallengeItem, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let detailSuffix = item.detail.map { "，\($0)" } ?? ""
        let accessibilityText = "候选步骤：\(item.label)\(detailSuffix)"
        return Button { appendCapsule(item.id) } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "plus.circle.fill")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                stepTextColumn(item: item)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay {
                shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: differentiateWithoutColor ? 1.5 : 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .matchedGeometryEffect(id: reduceMotion ? "bank-\(item.id)" : item.id, in: capsuleNamespace)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("轻点按顺序加入上方排序列表")
    }

    private func stepTextColumn(item: ChallengeItem) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(item.label)
                .font(SharedTypography.protocolCode)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = item.detail {
                Text(detail)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func hintDisclosure(scenario: PacketCapsuleScenario, accent: Color) -> some View {
        DisclosureGroup(isExpanded: $showsProtocolHint) {
            Text(hasSubmittedCurrent ? scenario.expectedSequenceNote : guidingHint(for: scenario))
                .font(hasSubmittedCurrent ? SharedTypography.protocolCode : SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(hasSubmittedCurrent ? "查看完整协议顺序" : "查看思路提示")
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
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

    private func guidingHint(for scenario: PacketCapsuleScenario) -> String {
        switch scenario.id {
        case "lab-capsule-mcp-handshake":
            return "先思考客户端与服务端如何交换能力声明、确认握手就绪，最后才进入正式业务调用；提交后可查看完整协议顺序。"
        case "lab-capsule-skill-yaml":
            return "回想 Agent Skills 的 Frontmatter 命名与字段排布约定：先声明合法标识，再写触发摘要与许可信息；提交后可查看完整规范。"
        case "lab-capsule-piagent-loop":
            return "沿着「先读取定位 → 最小改动 → 客观验证 → 收尾提交」的轻量闭环排序，并留意是否有多余步骤；提交后可查看完整顺序。"
        case "lab-capsule-livecoding-loop":
            return "按生产循环的生命周期思考：入口先控预算，执行阶段设边界，产出先验收再落盘，留意会失控的候选步骤；提交后可查看完整顺序。"
        default:
            return "先区分前置初始化/校验、核心执行与收尾确认三个阶段，并排查与主流程无关的候选步骤；提交后可查看完整协议顺序。"
        }
    }

    private func primarySubmitButton(expectedCount: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isReady = !assembledIDs.isEmpty
        let title = isReady
            ? "检查顺序（已选 \(assembledIDs.count)/\(expectedCount)）"
            : "请先点选上方步骤（0/\(expectedCount)）"

        return Button(action: submitAssembly) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isReady ? "checkmark.seal.fill" : "hand.tap.fill")
                    .font(SharedTypography.subheadline.weight(.bold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.cardTitle)
                    .monospacedDigit()
            }
            .foregroundStyle(isReady ? onTerracottaForeground : SharedDesignTokens.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 8)
            .background {
                shape.fill(isReady ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceInset)
            }
            .overlay {
                if !isReady {
                    shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(!isReady)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func selectScenario(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedScenarioID = id; assembledIDs = []; showsProtocolHint = false; hasSubmittedCurrent = false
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

    private func appendCapsule(_ id: String) {
        guard !assembledIDs.contains(id) else { return }
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { assembledIDs.append(id) }
    }

    private func removeCapsule(_ id: String) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { assembledIDs.removeAll { $0 == id } }
    }

    private func resetAssembly() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            assembledIDs = []; showsProtocolHint = false; hasSubmittedCurrent = false
        }
    }

    private func submitAssembly() {
        hasSubmittedCurrent = true
        let result = PracticeAttemptEvaluator.evaluate(
            challenge: activeScenario.asLessonChallenge,
            selectedItemIDs: assembledIDs
        )
        evaluationResult = result
        if result.isPassed {
            onDrillPassed?()
        }
    }

    private func handleRetry() { evaluationResult = nil }

    private func revealProtocolHint() {
        evaluationResult = nil
        hasSubmittedCurrent = true
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { showsProtocolHint = true }
    }

    private func advanceScenario() {
        evaluationResult = nil
        guard scenarios.count > 1 else { resetAssembly(); return }
        nextScenario()
    }
}
