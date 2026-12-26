import SwiftUI

/// Primary 9-World 3-Act Learning Star Map screen wrapped in `ArcSpaceFrameView`.
/// Supports both Compact (with embedded 3-Act switcher) and Regular iPad Split View shells.
public struct PathMapScreenView: View {
    private let appState: AppStateStore
    private let showsCompactWorldStrip: Bool
    private let hidesNavigationBar: Bool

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
        let store = appState

        applyNavigationChrome {
            ArcSpaceFrameView(activePillar: appState.activePillar) {
                ScrollView {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                        headerSection
                        RaycastCommandBarView(
                            activePillar: appState.activePillar,
                            resultCount: appState.manifest?.totalChapters ?? 63,
                            onActivate: { store.openCommandPalette() }
                        )

                        if showsCompactWorldStrip {
                            worldSwitcherSection
                        }

                        stageContentSection
                    }
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .padding(.top, SharedDesignTokens.Space.sm16)
                    .padding(.bottom, SharedDesignTokens.Space.lg32)
                    .frame(maxWidth: readableColumnMaxWidth, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
            }
        }
        .task {
            await appState.loadInitialDataIfNeeded()
        }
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
        horizontalSizeClass == .regular ? 740 : .infinity
    }

    private var headerSection: some View {
        let palette = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                titleCluster(palette: palette)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                momentumHUD(palette: palette)
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                titleCluster(palette: palette)
                momentumHUD(palette: palette)
            }
        }
    }

    private func titleCluster(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let totalChapters = appState.manifest?.totalChapters ?? 63
        let completedTotal = appState.completedChapterIDs.count

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: appState.activePillar.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(appState.activePillar.actLabel)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text("星图")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            Text("全域已通关 \(completedTotal) / \(totalChapters) 节")
                .font(SharedTypography.footnote)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(
                    SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
                    value: completedTotal
                )
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func momentumHUD(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        StreakMomentumBarView(
            streakDays: appState.streakDays,
            freezeShields: appState.freezeShields,
            completedChapters: appState.completedChapterIDs.count,
            isStudiedToday: isStudiedToday,
            accentColor: palette.accent
        )
    }

    private var worldSwitcherSection: some View {
        WorldActSwitcherBarView(
            activePillar: appState.activePillar,
            completedCountByPillar: completedCountMap,
            totalCountByPillar: totalCountMap,
            onSelectPillar: handleSelectPillar
        )
    }

    @ViewBuilder
    private var stageContentSection: some View {
        if let errorMessage = appState.curriculumLoadMessage {
            unavailableStageCard(message: errorMessage)
        } else if let world = appState.activeWorldSummary {
            loadedWorldStage(world)
        } else if appState.manifest != nil {
            unavailableStageCard(
                message: "未找到当前世界的学习星图目录，请尝试重新载入本地课程。"
            )
        } else {
            loadingStageCard
        }
    }

    private var loadingStageCard: some View {
        CraftSurfaceCardView(isInset: true) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                ProgressView()
                Text("正在载入九大世界 63 节学习星图…")
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
        }
    }

    private func unavailableStageCard(message: String) -> some View {
        let retryShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )

        let retryForeground: Color = colorScheme == .dark
            ? SharedDesignTokens.canvasPrimary
            : SharedDesignTokens.inkPrimary

        return CraftSurfaceCardView {
            ContentUnavailableView {
                Label("星图目录暂不可用", systemImage: "exclamationmark.triangle.fill")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            } description: {
                Text(message)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            } actions: {
                Button(action: retryCurriculumLoad) {
                    Label("重新载入本地课程", systemImage: "arrow.clockwise")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(retryForeground)
                        .padding(.horizontal, SharedDesignTokens.Space.sm16)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background {
                            retryShape.fill(SharedDesignTokens.accentTerracotta)
                        }
                }
                .buttonStyle(TactilePressButtonStyle())
                .contentShape(.rect)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
        }
    }

    private func loadedWorldStage(_ world: WorldSummary) -> some View {
        let completedInWorld = appState.completedCount(for: world.id)
        let isWorldCompleted = !world.chapters.isEmpty && completedInWorld >= world.chapters.count
        let focusChapter = resolveFocusChapter(in: world)
        let totalMinutes = totalEstimatedMinutes(in: world)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            WorldHeaderBannerCardView(
                world: world,
                completedCount: completedInWorld,
                totalMinutes: totalMinutes,
                focusChapter: focusChapter,
                isWorldCompleted: isWorldCompleted,
                onLaunchFocusChapter: handleOpenChapter
            )

            if world.id == .careerInterviewArena {
                careerArenaEntryCard
            }

            WindingSkillPathView(
                pillar: world.id,
                chapters: world.chapters,
                completedChapterIDs: appState.completedChapterIDs,
                unlockedCardNumbers: appState.unlockedCardNumbers,
                focusChapterID: isWorldCompleted ? nil : focusChapter?.id,
                onSelectChapter: handleOpenChapter
            )
        }
    }

    private var careerArenaEntryCard: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.careerInterviewArena.rawValue)

        return Button {
            appState.push(.careerArena, on: .pathMap)
        } label: {
            CraftSurfaceCardView {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: "briefcase.fill", palette: palette, size: 40)

                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("进入就业实战演武场 · L0–L3 能力雷达")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Text("九维短板体检、五维范式选型树与 SCORE/STAR 面试复盘")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    Image(systemName: "chevron.right")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("进入就业实战演武场，查看 L0 至 L3 能力雷达、五维选型树与面试复盘")
        .accessibilityHint("轻点打开就业实战演武场")
    }

    private var isStudiedToday: Bool {
        appState.lastStudyDayKey == AppStateStore.dayKey(for: .now)
    }

    private var completedCountMap: [PillarID: Int] {
        var counts: [PillarID: Int] = [:]
        for pillar in PillarID.allCases {
            counts[pillar] = appState.completedCount(for: pillar)
        }
        return counts
    }

    private var totalCountMap: [PillarID: Int] {
        var totals: [PillarID: Int] = [:]
        for pillar in PillarID.allCases {
            let world = appState.manifest?.worlds.first { $0.id == pillar }
            totals[pillar] = world?.chapters.count ?? 7
        }
        return totals
    }

    private func resolveFocusChapter(in world: WorldSummary) -> ChapterIndexEntry? {
        if let nextIncomplete = world.chapters.first(where: { !appState.isChapterCompleted($0.id) }) {
            return nextIncomplete
        }
        return world.chapters.first
    }

    private func totalEstimatedMinutes(in world: WorldSummary) -> Int {
        world.chapters.reduce(0) { $0 + $1.estimatedMinutes }
    }

    private func handleSelectPillar(_ pillar: PillarID) {
        appState.selectPillar(pillar)
    }

    private func handleOpenChapter(_ chapter: ChapterIndexEntry) {
        appState.push(.microLesson(chapter), on: .pathMap)
    }

    private func retryCurriculumLoad() {
        Task {
            await appState.loadInitialDataIfNeeded()
        }
    }
}
