import SwiftUI

/// Single-visual-focus Practice Arena ("沙盒") tab hosting all 6 interactive labs
/// behind a compact top bar (title + 1 lab switcher pill + icon-only `⌘K` button)
/// so learners engage immediately with one focused drill per screen.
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
                .frame(maxWidth: 860, alignment: .leading)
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
        let titleView = Text("沙盒演练")
            .font(SharedTypography.sectionTitle)
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .fixedSize(horizontal: false, vertical: true)

        let controlsRow = HStack(spacing: SharedDesignTokens.Space.xs8) {
            labSwitcherPill(accent: palette.accent)
            commandPaletteButton
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                titleView
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                controlsRow
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    titleView
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    commandPaletteButton
                }
                labSwitcherPill(accent: palette.accent)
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
                Text("当前：\(selectedLab.shortTitle)")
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
                    lineWidth: differentiateWithoutColor ? 2 : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("当前实验室：\(selectedLab.fullTitle)，轻点切换全部 6 座实验室")
        .accessibilityHint("打开实验室分组切换抽屉")
    }

    private var commandPaletteButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let store = appState

        return Button {
            store.openCommandPalette()
        } label: {
            Label("全局命令面板", systemImage: "magnifyingglass")
                .labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle)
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
        .accessibilityLabel("打开全局命令面板")
        .accessibilityHint("使用快捷键或搜索跳转课程、手账卡与实验室")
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
