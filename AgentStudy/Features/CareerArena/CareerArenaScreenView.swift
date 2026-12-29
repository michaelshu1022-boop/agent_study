import SwiftUI

/// Interview Prep (`面试备考`) single-visual-focus screen featuring a crisp 3-segment mode
/// switcher (`能力评估 | 架构选型 | 面试练习`) that renders only one active module at a time.
public struct CareerArenaScreenView: View {
    private let appState: AppStateStore
    private let onJumpToPillar: (@MainActor (PillarID) -> Void)?
    private let onOpenParadigmLab: (@MainActor () -> Void)?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var modeNamespace
    @State private var arenaStore: CareerArenaStore
    @State private var modeFeedbackCount = 0

    public init(
        appState: AppStateStore,
        onJumpToPillar: (@MainActor (PillarID) -> Void)? = nil,
        onOpenParadigmLab: (@MainActor () -> Void)? = nil
    ) {
        self.appState = appState
        self.onJumpToPillar = onJumpToPillar
        self.onOpenParadigmLab = onOpenParadigmLab
        let initialStore = CareerArenaStore()
        initialStore.sync(with: appState)
        _arenaStore = State(initialValue: initialStore)
    }

    public var body: some View {
        ArcSpaceFrameView(activePillar: .productionEngineering) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    headerSection
                    modeSwitcherBar
                    activeModuleContent
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
                .frame(maxWidth: horizontalSizeClass == .regular ? 820 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("面试备考")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await appState.loadInitialDataIfNeeded()
            arenaStore.sync(with: appState)
        }
        .onChange(of: appState.completedChapterIDs) { arenaStore.sync(with: appState) }
        .onChange(of: appState.masteredCardNumbers) { arenaStore.sync(with: appState) }
        .onChange(of: appState.vaultCards.count) { arenaStore.sync(with: appState) }
        .onChange(of: appState.careerSelfAuditIDs) { arenaStore.sync(with: appState) }
        .appSensoryFeedback(.selection, trigger: modeFeedbackCount)
    }

    private var headerSection: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.productionEngineering.rawValue)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: PillarID.productionEngineering.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text("\(PillarID.productionEngineering.learningUnitLabel) · \(PillarID.productionEngineering.shortTitle)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            Text("面试备考")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            Text("能力评估 · 架构选型 · 面试练习")
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var modeSwitcherBar: some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(CareerArenaStore.Mode.allCases) { mode in
                modeSegmentButton(for: mode)
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        )
    }

    private func modeSegmentButton(for mode: CareerArenaStore.Mode) -> some View {
        let isSelected = arenaStore.selectedMode == mode
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button {
            modeFeedbackCount += 1
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                arenaStore.selectMode(mode)
            }
        } label: {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: mode.symbolName)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(
                            isSelected ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary
                        )
                        .accessibilityHidden(true)
                    Text(mode.title)
                        .font(SharedTypography.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                Text(mode.title)
                    .font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .background {
                if isSelected {
                    let pill = shape
                        .fill(SharedDesignTokens.surfaceCard)
                        .overlay(shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1))
                    if reduceMotion {
                        pill
                    } else {
                        pill.matchedGeometryEffect(id: "career_arena_mode_pill", in: modeNamespace)
                    }
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(mode.title)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    @ViewBuilder
    private var activeModuleContent: some View {
        switch arenaStore.selectedMode {
        case .radar:
            CompetencyRadarCanvasView(
                report: arenaStore.report,
                completedSelfAuditIDs: arenaStore.completedSelfAuditIDs,
                onToggleSelfAudit: { itemID in
                    arenaStore.toggleSelfAudit(id: itemID)
                    Task { await appState.toggleCareerSelfAudit(itemID) }
                },
                onJumpToWeakestPillar: { pillar in
                    if let onJumpToPillar {
                        onJumpToPillar(pillar)
                    } else {
                        appState.selectPillar(pillar)
                        appState.selectTab(.pathMap)
                    }
                }
            )
        case .decisionTree:
            FrameworkDecisionTreeView(
                stepIndex: arenaStore.decisionStepIndex,
                isComplete: arenaStore.isDecisionComplete,
                recommendation: arenaStore.recommendation,
                onAnswerBinary: { arenaStore.answerBinaryDecisionStep($0) },
                onAnswerFinalPreference: { arenaStore.answerFinalDecisionPreference($0) },
                onStepBack: { arenaStore.stepBackDecisionTree() },
                onReset: { arenaStore.resetDecisionTree() },
                onOpenParadigmLab: {
                    if let onOpenParadigmLab {
                        onOpenParadigmLab()
                    } else {
                        appState.selectTab(.practiceLab)
                    }
                }
            )
        case .interviewDebrief:
            InterviewDebriefDrillView(
                scenario: arenaStore.activeScenario,
                scenarioIndex: arenaStore.activeScenarioIndex,
                totalScenarios: arenaStore.scenarios.count,
                isShowingStrongSignal: arenaStore.isShowingStrongSignal,
                selectedRubricIDs: arenaStore.activeScenarioSelectedRubricIDs,
                auditResult: arenaStore.activeAuditResult,
                onStepScenario: { arenaStore.stepScenario(delta: $0) },
                onSelectSignalMode: { arenaStore.setSignalComparison(strong: $0) },
                onToggleRubricCheck: { arenaStore.toggleRubricCheck(id: $0) }
            )
        }
    }
}
