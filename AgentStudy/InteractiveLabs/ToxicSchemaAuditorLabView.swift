import SwiftUI

/// Interactive forensic line hunter letting learners flip between deceptive UI surface
/// metadata and raw model-visible JSON/code payloads before isolating poisoned lines.
public struct ToxicSchemaAuditorLabView: View {
    private let scenarios: [ToxicSchemaScenario]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .callout) private var lineGutterWidth: CGFloat = 28

    @State private var selectedScenarioID: String
    @State private var selectedLineIDs: Set<String> = []
    @State private var isInspectingRawPayload: Bool = true
    @State private var showsForensicHint: Bool = false
    @State private var evaluationResult: AttemptEvaluationResult?

    public init(scenarios: [ToxicSchemaScenario] = InteractiveLabFixtures.toxicScenarios) {
        self.scenarios = scenarios
        self._selectedScenarioID = State(initialValue: scenarios.first?.id ?? "")
    }

    public var body: some View {
        let scenario = activeScenario
        let palette = SharedDesignTokens.spacePalette(for: scenario.pillar.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            scenarioStrip(activeScenario: scenario, accent: palette.accent)

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    xRayModeToggle(accent: palette.accent)
                    Text(scenario.instruction)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)

                    if isInspectingRawPayload {
                        forensicCodeWell(for: scenario)
                    } else {
                        deceptiveUISurfaceCard(for: scenario, accent: palette.accent)
                    }

                    if showsForensicHint {
                        forensicHintBanner(note: scenario.forensicNote, accent: palette.accent)
                    }
                    actionFooter
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedScenarioID)
        .sensoryFeedback(.selection, trigger: selectedLineIDs)
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: scenario.pillar,
                protocolReferenceTitle: scenario.protocolLabel,
                primaryActionTitle: "切入下一场毒化排雷",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceScenario() },
                onInspectProtocol: { revealForensicHint() }
            )
        }
    }

    private var activeScenario: ToxicSchemaScenario {
        scenarios.first(where: { $0.id == selectedScenarioID })
            ?? scenarios.first
            ?? InteractiveLabFixtures.toxicScenarios[0]
    }

    private func scenarioStrip(activeScenario: ToxicSchemaScenario, accent: Color) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(scenarios) { scenario in
                    let isSelected = scenario.id == activeScenario.id
                    let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    Button { selectScenario(scenario.id) } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: isSelected ? "exclamationmark.shield.fill" : "doc.text")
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
                    .accessibilityLabel("切换鉴毒案例：\(scenario.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func xRayModeToggle(accent: Color) -> some View {
        let uiButton = perspectiveButton(title: "UI 表象视图", symbol: "macwindow", rawMode: false, accent: accent)
        let rawButton = perspectiveButton(title: "模型底层代码", symbol: "chevron.left.forwardslash.chevron.right", rawMode: true, accent: accent)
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
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func deceptiveUISurfaceCard(for scenario: ToxicSchemaScenario, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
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
                        Text("切回模型底层代码查毒")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private func forensicCodeWell(for scenario: ToxicSchemaScenario) -> some View {
        let protocolBadge = SemanticStatusBadgeView(label: scenario.protocolLabel, tone: .neutral, systemImage: "doc.text.magnifyingglass")
        let countBadge = SemanticStatusBadgeView(
            label: "已标记 \(selectedLineIDs.count) 行",
            tone: selectedLineIDs.isEmpty ? .neutral : .fault,
            systemImage: "shield.slash.fill"
        )
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { protocolBadge; countBadge }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { protocolBadge; countBadge }
                }
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(scenario.lines.enumerated()), id: \.element.id) { index, item in
                        codeLineRow(index: index, item: item)
                    }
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

                VStack(alignment: .trailing, spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: isSelected ? "shield.slash.fill" : "circle")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(isSelected ? SharedDesignTokens.statusFault : SharedDesignTokens.inkSecondary)
                        .accessibilityHidden(true)
                    if isSelected {
                        Text("已隔离")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                }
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
        .accessibilityLabel("第 \(index + 1) 行，\(isSelected ? "已标记隔离" : "未标记")，\(item.label)")
        .accessibilityHint("轻点切换是否将该行隔离消毒")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func forensicHintBanner(note: String, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "法医原报文线索", tone: .accent(accent), systemImage: "eye.fill")
                Text(note)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var actionFooter: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let clearBtn = Button(action: clearSelection) {
            Label("清空标记", systemImage: "arrow.counterclockwise")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(selectedLineIDs.isEmpty)
        .opacity(selectedLineIDs.isEmpty ? 0.55 : 1)

        let submitBtn = Button(action: submitAudit) {
            Label("拍板隔离毒行", systemImage: "checkmark.shield.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(onTerracottaForeground)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { clearBtn; submitBtn }
            VStack(spacing: SharedDesignTokens.Space.xs8) { submitBtn; clearBtn }
        }
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func selectScenario(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedScenarioID = id; selectedLineIDs = []; isInspectingRawPayload = true; showsForensicHint = false
        }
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
        evaluationResult = PracticeAttemptEvaluator.evaluate(
            challenge: activeScenario.asLessonChallenge,
            selectedItemIDs: selectedLineIDs.sorted()
        )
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
        guard scenarios.count > 1, let currentIndex = scenarios.firstIndex(where: { $0.id == selectedScenarioID }) else {
            clearSelection(); return
        }
        selectScenario(scenarios[(currentIndex + 1) % scenarios.count].id)
    }
}
