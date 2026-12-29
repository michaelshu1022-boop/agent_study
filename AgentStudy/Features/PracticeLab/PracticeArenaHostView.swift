import SwiftUI

/// Single-focus Interactive Practice ("练习") stage hosting all 9 Play-to-Learn labs
/// behind a compact top bar (title + gameplay tag + 1 topic switcher pill) with generous bottom clearance.
public struct PracticeArenaHostView: View {
    private let appState: AppStateStore
    private let initialLab: PracticeLabKind?
    private let isEmbeddedInPracticeHub: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var selectedLab: PracticeLabKind
    @State private var hasAppliedInitialRecommendation: Bool = false
    @State private var isLabPickerPresented: Bool = false

    public init(
        appState: AppStateStore,
        initialLab: PracticeLabKind? = nil,
        isEmbeddedInPracticeHub: Bool = false
    ) {
        self.appState = appState
        self.initialLab = initialLab
        self.isEmbeddedInPracticeHub = isEmbeddedInPracticeHub
        self._selectedLab = State(initialValue: initialLab ?? .contextBudgetGame)
    }

    public var body: some View {
        let pillar = appState.activePillar
        let labPalette = SharedDesignTokens.spacePalette(for: selectedLab.primaryPillar.rawValue)

        ArcSpaceFrameView(activePillar: pillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    compactTopBar(palette: labPalette)
                    activeLabStage
                        .id(selectedLab)
                }
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, isEmbeddedInPracticeHub ? SharedDesignTokens.Space.xs8 : SharedDesignTokens.Space.sm16)
                .padding(.bottom, 48)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .appSensoryFeedback(.selection, trigger: selectedLab)
        .onAppear {
            applyPendingLabRequestIfNeeded()
            applyInitialRecommendationIfNeeded()
        }
        .onChange(of: appState.pendingPracticeLabID) { _, _ in
            applyPendingLabRequestIfNeeded()
        }
        .sheet(isPresented: $isLabPickerPresented) {
            PracticeLabPickerSheetView(
                selectedLab: selectedLab,
                recommendedLab: PracticeLabKind.recommended(for: pillar),
                activePillar: pillar,
                completedLabIDs: appState.completedLabIDs,
                onSelect: { selectLab($0) }
            )
        }
    }

    private func compactTopBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let switcher = labSwitcherPill(accent: palette.accent)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                topBarTitleView(accent: palette.accent)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                switcher
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                topBarTitleView(accent: palette.accent)
                switcher
            }
        }
    }

    @ViewBuilder
    private func topBarTitleView(accent: Color) -> some View {
        if isEmbeddedInPracticeHub {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(selectedLab.fullTitle)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                SemanticStatusBadgeView(
                    label: selectedLab.gameTag,
                    tone: .accent(accent),
                    systemImage: selectedLab.symbolName
                )
            }
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("互动练习")
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                Text("\(selectedLab.fullTitle) · \(selectedLab.gameTag)")
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }
        }
    }

    private func labSwitcherPill(accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button(action: openLabPicker) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: selectedLab.symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text("切换实验 (9)")
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    shape.fill(accent.opacity(0.08))
                }
            }
            .overlay {
                shape.strokeBorder(
                    accent.opacity(differentiateWithoutColor ? 0.95 : 0.45),
                    lineWidth: differentiateWithoutColor ? 2 : 1.5
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("切换互动实验，当前：\(selectedLab.fullTitle)")
        .accessibilityHint("轻点查看并切换全部 9 个互动工程实验")
    }

    @ViewBuilder
    private var activeLabStage: some View {
        let store = appState
        let lab = selectedLab
        switch lab {
        case .contextBudgetGame:
            ContextBudgetGameView(
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .reflectionForgeGame:
            ReflectionForgeGameView(
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .errorTriageGame:
            ErrorTriageGameView(
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .toxicSchemaAuditor:
            ToxicSchemaAuditorLabView(
                scenarios: InteractiveLabFixtures.toxicScenarios
                    + ProductionFrameworkGuardEngine.frameworkToxicScenarios,
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .packetCapsuleAssembler:
            PacketCapsuleAssemblerView(
                scenarios: InteractiveLabFixtures.capsuleScenarios
                    + ProductionFrameworkGuardEngine.frameworkCapsuleScenarios,
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .a2aTaskLifecycle:
            A2ATaskLifecycleSimView(
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .harnessTraceScrubber:
            HarnessTraceScrubberLabView(
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .agentParadigmLab:
            AgentParadigmLabView(
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        case .incidentReplayDesk:
            IncidentReplayLabView(
                initialUntimedMode: store.untimedFaultDrillMode,
                onUntimedModeChanged: { store.setUntimedFaultDrillMode($0) },
                onDrillPassed: { Task { @MainActor in await store.recordInteractiveLabCompletion(labID: lab.rawValue, pillar: lab.primaryPillar) } }
            )
        }
    }

    private func openLabPicker() {
        isLabPickerPresented = true
    }

    private func applyPendingLabRequestIfNeeded() {
        if let requested = appState.consumePendingPracticeLabID(),
           let target = PracticeLabKind(rawValue: requested) {
            hasAppliedInitialRecommendation = true
            selectedLab = target
        }
    }

    private func applyInitialRecommendationIfNeeded() {
        guard !hasAppliedInitialRecommendation else { return }
        hasAppliedInitialRecommendation = true
        if initialLab == nil {
            selectedLab = PracticeLabKind.recommended(for: appState.activePillar)
        }
    }

    private func selectLab(_ lab: PracticeLabKind) {
        guard selectedLab != lab else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedLab = lab
        }
    }
}
