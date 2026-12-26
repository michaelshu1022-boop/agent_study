import SwiftUI

/// Tap-to-assemble ordered protocol capsule builder eliminating mobile syntax typing
/// while enforcing strict `requiresExactOrder` grading through `PracticeAttemptEvaluator`.
public struct PacketCapsuleAssemblerView: View {
    private let scenarios: [PacketCapsuleScenario]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var capsuleNamespace
    @ScaledMetric(relativeTo: .footnote) private var slotIndexWidth: CGFloat = 38
    @ScaledMetric(relativeTo: .footnote) private var slotIndexHeight: CGFloat = 28

    @State private var selectedScenarioID: String
    @State private var assembledIDs: [String] = []
    @State private var showsProtocolHint: Bool = false
    @State private var evaluationResult: AttemptEvaluationResult?

    public init(scenarios: [PacketCapsuleScenario] = InteractiveLabFixtures.capsuleScenarios) {
        self.scenarios = scenarios
        self._selectedScenarioID = State(initialValue: scenarios.first?.id ?? "")
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: scenario.pillar.rawValue)
        let assembledItems = resolvedAssembledItems(for: scenario)
        let remainingItems = scenario.capsules.filter { !assembledIDs.contains($0.id) }

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            scenarioStrip(activeScenario: scenario, accent: palette.accent)

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    Text(scenario.instruction)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    assemblyTraySection(scenario: scenario, assembledItems: assembledItems, accent: palette.accent)
                    capsuleBankSection(remainingItems: remainingItems, accent: palette.accent)

                    if showsProtocolHint {
                        protocolHintCard(note: scenario.expectedSequenceNote, accent: palette.accent)
                    }
                    actionFooter
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedScenarioID)
        .sensoryFeedback(.selection, trigger: assembledIDs)
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: scenario.pillar,
                protocolReferenceTitle: scenario.protocolLabel,
                primaryActionTitle: "装填下一组协议胶囊",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceScenario() },
                onInspectProtocol: { revealProtocolHint() }
            )
        }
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

    private func scenarioStrip(activeScenario: PacketCapsuleScenario, accent: Color) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(scenarios) { scenario in
                    let isSelected = scenario.id == activeScenario.id
                    let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    Button { selectScenario(scenario.id) } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: isSelected ? "puzzlepiece.extension.fill" : "shippingbox")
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
                    .accessibilityLabel("切换拼装案例：\(scenario.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func assemblyTraySection(
        scenario: PacketCapsuleScenario,
        assembledItems: [ChallengeItem],
        accent: Color
    ) -> some View {
        let expectedCount = scenario.correctCapsuleIDs.count
        let protocolBadge = SemanticStatusBadgeView(label: scenario.protocolLabel, tone: .accent(accent), systemImage: "puzzlepiece.extension.fill")
        let progressBadge = SemanticStatusBadgeView(
            label: "已装填 \(assembledIDs.count)/\(expectedCount)",
            tone: assembledIDs.count == expectedCount ? .verified : .neutral,
            systemImage: "list.number"
        )
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { protocolBadge; progressBadge }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { protocolBadge; progressBadge }
                }

                if assembledItems.isEmpty {
                    Text("从下方协议积木库依次点选胶囊，按合法顺序装填入发送槽（免手机敲括号）。")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(Array(assembledItems.enumerated()), id: \.element.id) { index, item in
                            placedCapsuleRow(index: index, item: item, accent: accent)
                        }
                    }
                }
            }
        }
    }

    private func placedCapsuleRow(index: Int, item: ChallengeItem, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let slotText = index + 1 < 10 ? "0\(index + 1)" : "\(index + 1)"

        return Button { removeCapsule(item.id) } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                Text(slotText)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.vertical, SharedDesignTokens.Space.xxs4)
                    .padding(.horizontal, SharedDesignTokens.Space.xxs4)
                    .frame(minWidth: slotIndexWidth, minHeight: slotIndexHeight)
                    .background {
                        ZStack { pillShape.fill(SharedDesignTokens.surfaceCard); pillShape.fill(accent.opacity(0.10)) }
                    }
                    .overlay { pillShape.strokeBorder(accent, lineWidth: 1.5) }
                    .accessibilityHidden(true)

                capsuleTextColumn(item: item)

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
        .accessibilityLabel("第 \(index + 1) 步已装填胶囊：\(item.label)")
        .accessibilityHint("轻点移回协议积木库")
    }

    private func capsuleBankSection(remainingItems: [ChallengeItem], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("协议积木库 · 轻点按序装填")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            if remainingItems.isEmpty {
                Text("全部候选胶囊已装填入发送槽，可点击下方按钮拍板验证顺序。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            } else {
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(remainingItems) { item in
                        bankCapsuleRow(item: item, accent: accent)
                    }
                }
            }
        }
    }

    private func bankCapsuleRow(item: ChallengeItem, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let detailSuffix = item.detail.map { "，\($0)" } ?? ""
        let accessibilityText = "候选胶囊：\(item.label)\(detailSuffix)"
        return Button { appendCapsule(item.id) } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "plus.circle.fill")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                capsuleTextColumn(item: item)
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
        .accessibilityHint("轻点按序加入报文装填槽")
    }

    private func capsuleTextColumn(item: ChallengeItem) -> some View {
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

    private func protocolHintCard(note: String, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "协议顺序对照", tone: .accent(accent), systemImage: "doc.text.magnifyingglass")
                Text(note)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var actionFooter: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let resetBtn = Button(action: resetAssembly) {
            Label("重置槽位", systemImage: "arrow.counterclockwise")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(assembledIDs.isEmpty)
        .opacity(assembledIDs.isEmpty ? 0.55 : 1)

        let submitBtn = Button(action: submitAssembly) {
            Label("拍板验证顺序", systemImage: "checkmark.seal.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(onTerracottaForeground)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { resetBtn; submitBtn }
            VStack(spacing: SharedDesignTokens.Space.xs8) { submitBtn; resetBtn }
        }
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func selectScenario(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedScenarioID = id; assembledIDs = []; showsProtocolHint = false
        }
    }

    private func appendCapsule(_ id: String) {
        guard !assembledIDs.contains(id) else { return }
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { assembledIDs.append(id) }
    }

    private func removeCapsule(_ id: String) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { assembledIDs.removeAll { $0 == id } }
    }

    private func resetAssembly() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { assembledIDs = [] }
    }

    private func submitAssembly() {
        evaluationResult = PracticeAttemptEvaluator.evaluate(
            challenge: activeScenario.asLessonChallenge,
            selectedItemIDs: assembledIDs
        )
    }

    private func handleRetry() { evaluationResult = nil }

    private func revealProtocolHint() {
        evaluationResult = nil
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { showsProtocolHint = true }
    }

    private func advanceScenario() {
        evaluationResult = nil
        guard scenarios.count > 1, let currentIndex = scenarios.firstIndex(where: { $0.id == selectedScenarioID }) else {
            resetAssembly(); return
        }
        selectScenario(scenarios[(currentIndex + 1) % scenarios.count].id)
    }
}
