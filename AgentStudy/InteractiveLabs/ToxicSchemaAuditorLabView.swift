import SwiftUI

/// Interactive code auditor letting learners switch between UI presentation and
/// model-visible raw definitions to identify hidden security or protocol issues.
public struct ToxicSchemaAuditorLabView: View {
    private let scenarios: [ToxicSchemaScenario]
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .callout) private var lineGutterWidth: CGFloat = 28

    @State private var selectedScenarioID: String
    @State private var selectedLineIDs: Set<String> = []
    @State private var isInspectingRawPayload: Bool = true
    @State private var showsForensicHint: Bool = false
    @State private var evaluationResult: AttemptEvaluationResult?

    public init(
        scenarios: [ToxicSchemaScenario] = InteractiveLabFixtures.toxicScenarios,
        onDrillPassed: (@MainActor () -> Void)? = nil
    ) {
        self.scenarios = scenarios
        self.onDrillPassed = onDrillPassed
        self._selectedScenarioID = State(initialValue: scenarios.first?.id ?? "")
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: scenario.pillar.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            exerciseStepperHeader(scenario: scenario, accent: palette.accent)
            xRayModeToggle(accent: palette.accent)

            if isInspectingRawPayload {
                codeInspectionStage(for: scenario)
            } else {
                uiPreviewCard(for: scenario, accent: palette.accent)
            }

            primarySubmitButton
            hintDisclosure(note: scenario.forensicNote, accent: palette.accent)
        }
        .sensoryFeedback(.selection, trigger: selectedScenarioID)
        .sensoryFeedback(.selection, trigger: selectedLineIDs)
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: scenario.pillar,
                protocolReferenceTitle: scenario.protocolLabel,
                primaryActionTitle: "下一题",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceScenario() },
                onInspectProtocol: { revealForensicHint() }
            )
        }
    }

    private var activeScenarioIndex: Int {
        scenarios.firstIndex(where: { $0.id == selectedScenarioID }) ?? 0
    }

    private var activeScenario: ToxicSchemaScenario {
        scenarios.first(where: { $0.id == selectedScenarioID })
            ?? scenarios.first
            ?? InteractiveLabFixtures.toxicScenarios[0]
    }

    private func exerciseStepperHeader(scenario: ToxicSchemaScenario, accent: Color) -> some View {
        let count = max(1, scenarios.count)
        let currentNumber = min(activeScenarioIndex + 1, count)

        let leadingMeta = HStack(spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: "题目 \(currentNumber)/\(count)",
                tone: .accent(accent),
                systemImage: "exclamationmark.shield.fill"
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

    private func xRayModeToggle(accent: Color) -> some View {
        let uiButton = perspectiveButton(title: "界面展示", symbol: "macwindow", rawMode: false, accent: accent)
        let rawButton = perspectiveButton(title: "底层定义", symbol: "chevron.left.forwardslash.chevron.right", rawMode: true, accent: accent)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { uiButton; rawButton }
            VStack(spacing: SharedDesignTokens.Space.xs8) { uiButton; rawButton }
        }
    }

    private func perspectiveButton(title: String, symbol: String, rawMode: Bool, accent: Color) -> some View {
        let isActive = isInspectingRawPayload == rawMode
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button { switchInspectionMode(rawMode) } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isActive ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isActive ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .background {
                if isActive {
                    ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(accent.opacity(0.08)) }
                } else {
                    shape.fill(SharedDesignTokens.surfaceInset)
                }
            }
            .overlay {
                shape.strokeBorder(
                    isActive ? accent : SharedDesignTokens.borderHairline,
                    lineWidth: isActive ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func uiPreviewCard(for scenario: ToxicSchemaScenario, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                SemanticStatusBadgeView(label: scenario.uiBadgeText, tone: .warning, systemImage: "eye.slash.fill")
                Text(scenario.uiSurfaceSummary)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: openRawPayloadView) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "magnifyingglass")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(accent)
                            .accessibilityHidden(true)
                        Text("切换到底层定义排查")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(accent.opacity(0.10)) }
                    .overlay { shape.strokeBorder(accent.opacity(0.45), lineWidth: 1.5) }
                    .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private func codeInspectionStage(for scenario: ToxicSchemaScenario) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text("点击选中存在风险的代码行（已选 \(selectedLineIDs.count) 行）")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if !selectedLineIDs.isEmpty {
                    Button(action: clearSelection) {
                        HStack(spacing: SharedDesignTokens.Space.xxs4) {
                            Image(systemName: "arrow.counterclockwise")
                                .foregroundStyle(SharedDesignTokens.accentTerracotta)
                                .accessibilityHidden(true)
                            Text("清空")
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

            VStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(scenario.lines.enumerated()), id: \.element.id) { index, item in
                    codeLineRow(index: index, item: item)
                }
            }
        }
    }

    private func codeLineRow(index: Int, item: ChallengeItem) -> some View {
        let isSelected = selectedLineIDs.contains(item.id)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let lineNumber = index + 1 < 10 ? "0\(index + 1)" : "\(index + 1)"

        return Button { toggleLine(item.id) } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                Text(lineNumber)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .frame(width: lineGutterWidth, alignment: .trailing)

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

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isSelected ? SharedDesignTokens.statusFault : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    if isSelected {
                        shape.fill(SharedDesignTokens.statusFault.opacity(differentiateWithoutColor ? 0.10 : 0.08))
                    }
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? SharedDesignTokens.statusFault : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.99))
        .accessibilityLabel("第 \(index + 1) 行，\(isSelected ? "已选中" : "未选中")，\(item.label)")
        .accessibilityHint("轻点切换是否标记该风险代码行")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func hintDisclosure(note: String, accent: Color) -> some View {
        DisclosureGroup(isExpanded: $showsForensicHint) {
            Text(note)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text("查看提示")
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

    private var primarySubmitButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isReady = !selectedLineIDs.isEmpty
        let title = isReady
            ? "提交审计（已标记 \(selectedLineIDs.count) 行）"
            : (isInspectingRawPayload ? "请先点选风险代码行" : "请先切换到底层定义选出风险行")

        return Button(action: submitAudit) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isReady ? "checkmark.shield.fill" : "hand.tap.fill")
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
            selectedScenarioID = id; selectedLineIDs = []; isInspectingRawPayload = true; showsForensicHint = false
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

    private func switchInspectionMode(_ rawMode: Bool) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { isInspectingRawPayload = rawMode }
    }

    private func openRawPayloadView() { switchInspectionMode(true) }

    private func toggleLine(_ lineID: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            if selectedLineIDs.contains(lineID) { selectedLineIDs.remove(lineID) } else { selectedLineIDs.insert(lineID) }
        }
    }

    private func clearSelection() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedLineIDs = [] }
    }

    private func submitAudit() {
        let result = PracticeAttemptEvaluator.evaluate(
            challenge: activeScenario.asLessonChallenge,
            selectedItemIDs: selectedLineIDs.sorted()
        )
        evaluationResult = result
        if result.isPassed {
            onDrillPassed?()
        }
    }

    private func handleRetry() { evaluationResult = nil }

    private func revealForensicHint() {
        evaluationResult = nil
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            isInspectingRawPayload = true; showsForensicHint = true
        }
    }

    private func advanceScenario() {
        evaluationResult = nil
        guard scenarios.count > 1 else { clearSelection(); return }
        nextScenario()
    }
}
