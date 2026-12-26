import SwiftUI

/// Focused SCORE / STAR interview debrief drill showing one active scenario at a time,
/// a `[弱信号]` <-> `[强录信号]` segmented comparison, and a single Primary CTA opening
/// the interactive rubric self-audit sheet.
public struct InterviewDebriefDrillView: View {
    private let scenario: ScoreStarScenario
    private let scenarioIndex: Int
    private let totalScenarios: Int
    private let isShowingStrongSignal: Bool
    private let selectedRubricIDs: Set<String>
    private let auditResult: ScoreStarAuditResult
    private let onStepScenario: @MainActor (Int) -> Void
    private let onSelectSignalMode: @MainActor (Bool) -> Void
    private let onToggleRubricCheck: @MainActor (String) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var signalNamespace
    @State private var isRubricSheetPresented = false
    @State private var feedbackPulse = 0

    public init(
        scenario: ScoreStarScenario,
        scenarioIndex: Int,
        totalScenarios: Int,
        isShowingStrongSignal: Bool,
        selectedRubricIDs: Set<String>,
        auditResult: ScoreStarAuditResult,
        onStepScenario: @escaping @MainActor (Int) -> Void,
        onSelectSignalMode: @escaping @MainActor (Bool) -> Void,
        onToggleRubricCheck: @escaping @MainActor (String) -> Void
    ) {
        self.scenario = scenario
        self.scenarioIndex = scenarioIndex
        self.totalScenarios = totalScenarios
        self.isShowingStrongSignal = isShowingStrongSignal
        self.selectedRubricIDs = selectedRubricIDs
        self.auditResult = auditResult
        self.onStepScenario = onStepScenario
        self.onSelectSignalMode = onSelectSignalMode
        self.onToggleRubricCheck = onToggleRubricCheck
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            scenarioNavigatorBar
            questionCard
            signalComparisonCard
            primaryRubricCTA
        }
        .sheet(isPresented: $isRubricSheetPresented) {
            rubricSheetContent
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .sensoryFeedback(.selection, trigger: feedbackPulse)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var scenarioNavigatorBar: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: "面试复盘 \(scenarioIndex + 1) / \(max(1, totalScenarios))",
                tone: auditResult.isStrongHireSignal ? .verified : .neutral,
                systemImage: "person.badge.shield.checkmark.fill"
            )
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Button {
                feedbackPulse += 1
                onStepScenario(-1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("切换上一道模拟面试题")

            Button {
                feedbackPulse += 1
                onStepScenario(1)
            } label: {
                Image(systemName: "chevron.right")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("切换下一道模拟面试题")
        }
    }

    private var questionCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text(scenario.paradigmFocus)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                Text(scenario.title)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("面试官追问：\(scenario.interviewQuestion)")
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var signalComparisonCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                signalSegmentPicker

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        SemanticStatusBadgeView(
                            label: isShowingStrongSignal ? "强录信号（Strong Hire）" : "弱信号（易被淘汰）",
                            tone: isShowingStrongSignal ? .verified : .fault,
                            systemImage: isShowingStrongSignal ? "checkmark.seal.fill" : "xmark.octagon.fill"
                        )
                        Text(isShowingStrongSignal ? scenario.strongAnswer : scenario.weakAnswer)
                            .font(SharedTypography.body)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: isShowingStrongSignal)
            }
        }
    }

    private var signalSegmentPicker: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            signalSegmentButton(title: "弱信号", symbol: "exclamationmark.triangle.fill", isStrongOption: false)
            signalSegmentButton(title: "强录信号", symbol: "checkmark.seal.fill", isStrongOption: true)
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
    }

    private func signalSegmentButton(title: String, symbol: String, isStrongOption: Bool) -> some View {
        let isSelected = (isShowingStrongSignal == isStrongOption)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button {
            feedbackPulse += 1
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onSelectSignalMode(isStrongOption)
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(
                        isStrongOption ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
                    )
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .background {
                if isSelected {
                    shape
                        .fill(SharedDesignTokens.surfaceCard)
                        .overlay(shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1))
                        .matchedGeometryEffect(id: "signal_tab_pill", in: signalNamespace)
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var primaryRubricCTA: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        return Button {
            feedbackPulse += 1
            isRubricSheetPresented = true
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "checklist.checked")
                    .font(SharedTypography.cardTitle)
                    .accessibilityHidden(true)
                Text("展开 SCORE / STAR 自评清单")
                    .font(SharedTypography.cardTitle)
            }
            .foregroundStyle(onTerracottaForeground)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(shape.fill(SharedDesignTokens.accentTerracotta))
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var rubricSheetContent: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    CraftSurfaceCardView(isInset: true) {
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            SemanticStatusBadgeView(
                                label: auditResult.isStrongHireSignal
                                    ? "Strong Hire · \(Int((auditResult.completionRatio * 100.0).rounded()))%"
                                    : "待补强 · \(Int((auditResult.completionRatio * 100.0).rounded()))%",
                                tone: auditResult.isStrongHireSignal ? .verified : .warning
                            )
                            Text(auditResult.summary)
                                .font(SharedTypography.footnote)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    ForEach(scenario.rubricChecks) { item in
                        let isChecked = selectedRubricIDs.contains(item.id)
                        Button {
                            feedbackPulse += 1
                            onToggleRubricCheck(item.id)
                        } label: {
                            CraftSurfaceCardView(isInset: isChecked) {
                                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                                        .font(SharedTypography.cardTitle)
                                        .foregroundStyle(
                                            isChecked ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary
                                        )
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                                        Text(item.dimensionTag)
                                            .font(SharedTypography.protocolBadge)
                                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                                        Text(item.prompt)
                                            .font(SharedTypography.subheadline)
                                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .accessibilityLabel("\(item.dimensionTag)，\(item.prompt)，\(isChecked ? "已达标" : "未勾选")")
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("SCORE / STAR 自评清单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { isRubricSheetPresented = false }
                }
            }
        }
    }
}
