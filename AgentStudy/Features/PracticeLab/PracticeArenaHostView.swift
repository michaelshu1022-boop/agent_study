import SwiftUI

/// Single-focus Interactive Practice ("练习") tab hosting all 6 hands-on labs
/// behind a clean top bar (title + active lab subtitle + 1 topic switcher pill).
public struct PracticeArenaHostView: View {
    private let appState: AppStateStore
    private let initialLab: PracticeLabKind?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var selectedLab: PracticeLabKind
    @State private var hasAppliedInitialRecommendation: Bool = false
    @State private var isLabPickerPresented: Bool = false

    public init(appState: AppStateStore, initialLab: PracticeLabKind? = nil) {
        self.appState = appState
        self.initialLab = initialLab
        self._selectedLab = State(initialValue: initialLab ?? .toxicSchemaAuditor)
    }

    public var body: some View {
        let pillar = appState.activePillar
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)

        ArcSpaceFrameView(activePillar: pillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    compactTopBar(palette: palette)
                    activeLabStage
                }
                .frame(maxWidth: 820, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .sensoryFeedback(.selection, trigger: selectedLab)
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
                onSelect: { selectLab($0) }
            )
        }
    }

    private func compactTopBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let titleColumn = VStack(alignment: .leading, spacing: 2) {
            Text("互动练习")
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(selectedLab.fullTitle)
                .font(SharedTypography.footnote.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)
        }

        let switcher = labSwitcherPill(accent: palette.accent)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                titleColumn
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                switcher
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleColumn
                switcher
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
                Text("切换专题")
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
        .accessibilityLabel("切换练习专题，当前：\(selectedLab.fullTitle)")
        .accessibilityHint("轻点查看并切换全部 6 个互动练习专题")
    }

    @ViewBuilder
    private var activeLabStage: some View {
        switch selectedLab {
        case .toxicSchemaAuditor:
            ToxicSchemaAuditorLabView(
                scenarios: InteractiveLabFixtures.toxicScenarios
                    + ProductionFrameworkGuardEngine.frameworkToxicScenarios
            )
        case .packetCapsuleAssembler:
            PacketCapsuleAssemblerView(
                scenarios: InteractiveLabFixtures.capsuleScenarios
                    + ProductionFrameworkGuardEngine.frameworkCapsuleScenarios
            )
        case .a2aTaskLifecycle:
            A2ATaskLifecycleSimView()
        case .harnessTraceScrubber:
            HarnessTraceScrubberLabView()
        case .agentParadigmLab:
            AgentParadigmLabView()
        case .incidentReplayDesk:
            IncidentReplayLabView(
                initialUntimedMode: appState.untimedFaultDrillMode,
                onUntimedModeChanged: { appState.setUntimedFaultDrillMode($0) },
                onDrillPassed: { Task { await appState.recordFaultDrillCompletion() } }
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
