import SwiftUI

/// Full-bleed Duolingo-style Home Learning Path screen.
/// Pinned top status bar + sticky vibrant Unit Banner sit above an immediate sinusoidal
/// stepping-stone learning path with Fog-of-War locked units and Skip/Mastery exams.
public struct PathMapScreenView: View {
    private struct ActiveUnitExamRequest: Identifiable {
        let pillar: PillarID
        let mode: UnitExamMode

        var id: String {
            switch mode {
            case .skipPlacement: "\(pillar.rawValue)-skip"
            case .unitMastery: "\(pillar.rawValue)-mastery"
            }
        }
    }

    private let appState: AppStateStore
    private let showsCompactWorldStrip: Bool
    private let hidesNavigationBar: Bool

    @State private var selectedChapterID: String?
    @State private var isUnitSwitcherPresented = false
    @State private var isGuidebookPresented = false
    @State private var pendingSkipExamPillar: PillarID?
    @State private var activeExamRequest: ActiveUnitExamRequest?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    public init(
        appState: AppStateStore,
        showsCompactWorldStrip: Bool = true,
        hidesNavigationBar: Bool = true
    ) {
        self.appState = appState
        self.showsCompactWorldStrip = showsCompactWorldStrip
        self.hidesNavigationBar = hidesNavigationBar
    }

    public var body: some View {
        applyNavigationChrome {
            ArcSpaceFrameView(activePillar: appState.activePillar) {
                mainHomeColumn
            }
        }
        .task { await appState.loadInitialDataIfNeeded() }
        .onChange(of: appState.activePillar) { _, _ in selectedChapterID = nil }
        .onChange(of: appState.completedChapterIDs) { _, _ in selectedChapterID = nil }
        .sheet(isPresented: $isUnitSwitcherPresented) {
            WorldActSwitcherBarView(
                activePillar: appState.activePillar,
                worlds: appState.manifest?.worlds ?? [],
                completedCountByPillar: completedCountMap,
                totalCountByPillar: totalCountMap,
                unlockedPillars: unlockedPillarSet,
                skippedPillars: appState.skippedUnitPillars,
                unitExamScores: appState.unitExamScores,
                onSelectPillar: handleSelectPillar
            )
        }
        .sheet(isPresented: $isGuidebookPresented, onDismiss: handleGuidebookDismiss) {
            if let world = appState.activeWorldSummary {
                UnitGuidebookSheetView(
                    world: world,
                    completedChapterIDs: appState.completedChapterIDs,
                    isUnitUnlocked: appState.isPillarUnlocked(world.id),
                    onLaunchChapter: handleOpenChapter,
                    onStartSkipExam: {
                        pendingSkipExamPillar = world.id
                        isGuidebookPresented = false
                    }
                )
            }
        }
        .sheet(item: $activeExamRequest) { request in
            UnitMasteryExamSheetView(
                appState: appState,
                pillar: request.pillar,
                mode: request.mode,
                onComplete: handleExamCompleted
            )
        }
    }

    private var mainHomeColumn: some View {
        ScrollViewReader { scrollProxy in
            VStack(spacing: 0) {
                stickyHeaderStack
                scrollablePathStage(scrollProxy: scrollProxy)
            }
            .overlay(alignment: horizontalSizeClass == .regular ? .bottomLeading : .bottomTrailing) {
                if shouldShowQuickJumpButton, let targetID = activeFocusChapterID {
                    quickJumpButton(targetID: targetID, scrollProxy: scrollProxy)
                        .padding(
                            horizontalSizeClass == .regular ? .leading : .trailing,
                            SharedDesignTokens.Space.sm16
                        )
                        .padding(.bottom, SharedDesignTokens.Space.sm16)
                }
            }
        }
    }

    private var stickyHeaderStack: some View {
        VStack(spacing: SharedDesignTokens.Space.xs8) {
            StreakMomentumBarView(
                activePillar: appState.activePillar,
                streakDays: appState.streakDays,
                freezeShields: appState.freezeShields,
                completedChapters: appState.completedChapterIDs.count,
                totalChapters: appState.manifest?.totalChapters ?? 56,
                isStudiedToday: isStudiedToday,
                onOpenUnitSwitcher: openUnitSwitcher
            )

            if let world = appState.activeWorldSummary {
                WorldHeaderBannerCardView(
                    world: world,
                    completedCount: appState.completedCount(for: world.id),
                    isUnlocked: appState.isPillarUnlocked(world.id),
                    isSkipped: appState.skippedUnitPillars.contains(world.id),
                    examScore: appState.unitExamScores[world.id],
                    onOpenUnitSwitcher: openUnitSwitcher,
                    onOpenGuidebook: openGuidebook
                )
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.top, SharedDesignTokens.Space.xs8)
        .padding(.bottom, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: readableColumnMaxWidth)
        .frame(maxWidth: .infinity)
        .background(SharedDesignTokens.canvasPrimary)
    }

    private func scrollablePathStage(scrollProxy: ScrollViewProxy) -> some View {
        ScrollView {
            pathContentContainer
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.xl48)
                .frame(maxWidth: readableColumnMaxWidth)
                .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .onAppear {
            Task { @MainActor in
                await Task.yield()
                scrollToActiveChapterIfUnlocked(using: scrollProxy)
            }
        }
        .onChange(of: appState.activePillar) { _, _ in
            scrollToActiveChapterIfUnlocked(using: scrollProxy)
        }
        .onChange(of: appState.completedChapterIDs.count) { _, _ in
            scrollToActiveChapterIfUnlocked(using: scrollProxy)
        }
    }

    private func scrollToActiveChapterIfUnlocked(using scrollProxy: ScrollViewProxy) {
        if appState.isPillarUnlocked(appState.activePillar), let targetID = activeFocusChapterID {
            scrollToChapter(targetID, using: scrollProxy)
        }
    }

    @ViewBuilder
    private var pathContentContainer: some View {
        if let errorMessage = appState.curriculumLoadMessage {
            unavailableStageCard(message: errorMessage)
        } else if let world = appState.activeWorldSummary {
            WindingSkillPathView(
                pillar: world.id,
                chapters: world.chapters,
                completedChapterIDs: appState.completedChapterIDs,
                activeChapterID: resolveActiveChapter(in: world)?.id,
                selectedChapterID: selectedChapterID,
                nextPillar: PathUnitVisualPalette.nextPillar(after: world.id),
                isUnitUnlocked: appState.isPillarUnlocked(world.id),
                isUnitSkipped: appState.skippedUnitPillars.contains(world.id),
                unitExamScore: appState.unitExamScores[world.id],
                prerequisitePillar: PathUnitVisualPalette.previousPillar(before: world.id),
                onTapNode: handleSelectNode,
                onStartChapter: handleOpenChapter,
                onSwitchToNextPillar: handleSelectPillar,
                onOpenCareerArena: openCareerArena,
                onOpenMasteryExam: openMasteryExam,
                onOpenSkipExam: openSkipExam,
                onOpenGuidebook: openGuidebook
            )
        } else if appState.manifest != nil {
            unavailableStageCard(message: "未找到当前单元的课程数据，请尝试重新载入。")
        } else {
            loadingStageView
        }
    }

    private var loadingStageView: some View {
        VStack(spacing: SharedDesignTokens.Space.compact12) {
            ProgressView()
            Text("正在载入课程内容…")
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, SharedDesignTokens.Space.xl48)
    }

    private func unavailableStageCard(message: String) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: appState.activePillar)
        let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let buttonShape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return VStack(spacing: SharedDesignTokens.Space.sm16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.title2)
                .foregroundStyle(SharedDesignTokens.statusWarning)
                .accessibilityHidden(true)

            Text("课程目录暂不可用")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)

            Text(message)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Button(action: retryCurriculumLoad) {
                Label("重新载入课程", systemImage: "arrow.clockwise")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, SharedDesignTokens.Space.md24)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { buttonShape.fill(unitPalette.face) }
            }
            .buttonStyle(TactilePressButtonStyle())
            .contentShape(.rect)
        }
        .padding(SharedDesignTokens.Space.md24)
        .frame(maxWidth: .infinity)
        .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
    }

    private func quickJumpButton(
        targetID: String,
        scrollProxy: ScrollViewProxy
    ) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: appState.activePillar)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return Button {
            selectedChapterID = targetID
            scrollToChapter(targetID, using: scrollProxy)
        } label: {
            Image(systemName: "location.fill")
                .font(.system(.callout, design: .rounded).weight(.bold))
                .foregroundStyle(unitPalette.readableForeground(for: colorScheme))
                .frame(width: 44, height: 44)
                .background {
                    ZStack {
                        shape.fill(SharedDesignTokens.borderHairline).offset(y: 2)
                        shape.fill(SharedDesignTokens.surfaceCard)
                    }
                }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
                .padding(.bottom, 2)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("回到当前推荐课程")
        .accessibilityHint("轻点定位并选中当前推荐学习的课程")
    }

    @ViewBuilder
    private func applyNavigationChrome<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        if hidesNavigationBar {
            content().adaptiveNavigationBarHidden()
        } else {
            content()
        }
    }

    private var readableColumnMaxWidth: CGFloat {
        horizontalSizeClass == .regular ? 520 : .infinity
    }

    private var isStudiedToday: Bool {
        appState.lastStudyDayKey == appState.currentCalendarDayKey
    }

    private var activeFocusChapterID: String? {
        guard let world = appState.activeWorldSummary else { return nil }
        return resolveActiveChapter(in: world)?.id
    }

    private var shouldShowQuickJumpButton: Bool {
        guard appState.isPillarUnlocked(appState.activePillar),
              let selected = selectedChapterID,
              let active = activeFocusChapterID else {
            return false
        }
        return selected != active
    }

    private var unlockedPillarSet: Set<PillarID> {
        Set(PillarID.learningOrder.filter { appState.isPillarUnlocked($0) })
    }

    private var completedCountMap: [PillarID: Int] {
        var counts: [PillarID: Int] = [:]
        for pillar in PillarID.learningOrder {
            counts[pillar] = appState.completedCount(for: pillar)
        }
        return counts
    }

    private var totalCountMap: [PillarID: Int] {
        var totals: [PillarID: Int] = [:]
        for pillar in PillarID.learningOrder {
            let world = appState.manifest?.worlds.first { $0.id == pillar }
            totals[pillar] = world?.chapters.count ?? 8
        }
        return totals
    }

    private func resolveActiveChapter(in world: WorldSummary) -> ChapterIndexEntry? {
        if let nextIncomplete = world.chapters.first(where: { !appState.isChapterCompleted($0.id) }) {
            return nextIncomplete
        }
        return world.chapters.first
    }

    private func handleSelectNode(_ chapter: ChapterIndexEntry) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedChapterID = chapter.id
        }
    }

    private func handleSelectPillar(_ pillar: PillarID) {
        appState.selectPillar(pillar)
    }

    private func handleOpenChapter(_ chapter: ChapterIndexEntry) {
        guard appState.isPillarUnlocked(chapter.pillar) else {
            openSkipExam(for: chapter.pillar)
            return
        }
        appState.push(.microLesson(chapter), on: .pathMap)
    }

    private func openUnitSwitcher() {
        isUnitSwitcherPresented = true
    }

    private func openGuidebook() {
        isGuidebookPresented = true
    }

    private func handleGuidebookDismiss() {
        guard let pillar = pendingSkipExamPillar else { return }
        pendingSkipExamPillar = nil
        openSkipExam(for: pillar)
    }

    private func openCareerArena() {
        appState.push(.careerArena, on: .pathMap)
    }

    private func openMasteryExam(for pillar: PillarID) {
        activeExamRequest = ActiveUnitExamRequest(pillar: pillar, mode: .unitMastery)
    }

    private func openSkipExam(for pillar: PillarID) {
        activeExamRequest = ActiveUnitExamRequest(pillar: pillar, mode: .skipPlacement)
    }

    private func handleExamCompleted(_ outcome: UnitExamOutcome) {
        guard outcome.passed else { return }
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            selectedChapterID = nil
        }
    }

    private func scrollToChapter(_ chapterID: String, using proxy: ScrollViewProxy) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            proxy.scrollTo(chapterID, anchor: .center)
        }
    }

    private func retryCurriculumLoad() {
        Task { await appState.loadInitialDataIfNeeded() }
    }
}
