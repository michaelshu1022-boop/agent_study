import SwiftUI

/// Regular-width adaptive split shell tailored for iPad Pro 10.5" (`iPadOS 17.7`)
/// with a three-stage sidebar, live completion counts, and `⌘K` / `⌘1–⌘4` access.
public struct RegularSplitShellView: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    private let appState: AppStateStore
    private let studioStore: CustomizationStudioStore?
    @State private var visitedTabs: Set<PrimaryTab> = [.pathMap]

    public init(appState: AppStateStore, studioStore: CustomizationStudioStore? = nil) {
        self.appState = appState
        self.studioStore = studioStore
    }

    public var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationTitle("AgentStudy")
        } detail: {
            ZStack {
                ForEach(PrimaryTab.allCases) { tab in
                    if visitedTabs.contains(tab) || appState.selectedTab == tab {
                        let isSelected = appState.selectedTab == tab
                        tabNavigationCanvas(for: tab)
                            .opacity(isSelected ? 1 : 0)
                            .allowsHitTesting(isSelected)
                            .accessibilityHidden(!isSelected)
                            .zIndex(isSelected ? 1 : 0)
                    }
                }
            }
            .onAppear {
                visitedTabs.insert(appState.selectedTab)
            }
            .onChange(of: appState.selectedTab) { _, newTab in
                visitedTabs.insert(newTab)
            }
        }
    }

    private func tabNavigationCanvas(for tab: PrimaryTab) -> some View {
        @Bindable var bindableState = appState

        return NavigationStack(path: $bindableState[dynamicMember: \AppStateStore.[pathFor: tab]]) {
            tabRootView(for: tab)
                .adaptiveNavigationBarHidden()
                .navigationDestination(for: AppDestination.self) { destination in
                    AppDestinationRouterView(
                        destination: destination,
                        appState: appState,
                        showsCompactWorldStrip: false,
                        studioStore: studioStore
                    )
                }
        }
    }

    @ViewBuilder
    private func tabRootView(for tab: PrimaryTab) -> some View {
        switch tab {
        case .pathMap:
            PathMapScreenView(appState: appState, showsCompactWorldStrip: false)
        case .practiceLab:
            PracticeHubScreenView(appState: appState)
        case .craftVault:
            CraftVaultBrowserView(appState: appState)
        case .profile:
            ProfileOverviewScreenView(appState: appState)
        }
    }

    private var sidebarContent: some View {
        List {
            Section("学习导航") {
                ForEach(PrimaryTab.allCases) { tab in
                    workspaceTabRow(for: tab)
                }

                careerArenaSidebarRow
                customizationStudioSidebarRow
                commandPaletteSidebarRow
            }

            ForEach(1...3, id: \.self) { stage in
                let stagePillars = PillarID.learningOrder.filter { $0.learningStageIndex == stage }
                if let stageTitle = stagePillars.first?.learningStageTitle {
                    stageSection(title: "第 \(stage) 阶段 · \(stageTitle)", pillars: stagePillars)
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func workspaceTabRow(for tab: PrimaryTab) -> some View {
        let isSelected = appState.selectedTab == tab
        let activeAccent = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button {
            appState.selectTab(tab)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                CustomTabGlyphView(
                    tab: tab,
                    isSelected: isSelected,
                    accent: activeAccent,
                    size: 22
                )

                Text(AppDestinationRouterView.displayTitle(for: tab))
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("⌘\(String(tab.shortcutDigit))")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(activeAccent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background {
                if isSelected {
                    ZStack {
                        shape.fill(SharedDesignTokens.surfaceCard)
                        shape.fill(activeAccent.opacity(0.08))
                    }
                }
            }
            .overlay {
                if isSelected && differentiateWithoutColor {
                    shape.strokeBorder(activeAccent, lineWidth: 2)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(AppDestinationRouterView.displayAccessibilityLabel(for: tab))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var careerArenaSidebarRow: some View {
        let careerAccent = SharedDesignTokens.spacePalette(for: PillarID.productionEngineering.rawValue).accent

        return Button {
            appState.push(.careerArena, on: appState.selectedTab)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "briefcase.fill")
                    .foregroundStyle(careerAccent)
                    .accessibilityHidden(true)

                Text("面试备考")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("L0–L3")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("打开面试备考，查看能力评估、架构选型与面试练习")
    }

    private var customizationStudioSidebarRow: some View {
        let activeAccent = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent

        return Button {
            appState.push(.customizationStudio, on: appState.selectedTab)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "sparkles.rectangle.stack.fill")
                    .foregroundStyle(activeAccent)
                    .accessibilityHidden(true)

                Text("小组件设置")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("⌘,")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("打开小组件设置，自定义桌面小组件、灵动岛与学习悬浮窗")
    }

    private var commandPaletteSidebarRow: some View {
        let activeAccent = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent

        return Button {
            appState.openCommandPalette()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "magnifyingglass")
                    .foregroundStyle(activeAccent)
                    .accessibilityHidden(true)

                Text("全局搜索")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("⌘K")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("打开全局搜索，快速检索全部课程、知识卡与复习闪卡")
    }

    private func stageSection(title: String, pillars: [PillarID]) -> some View {
        Section(title) {
            ForEach(pillars) { pillar in
                unitSidebarRow(for: pillar)
            }
        }
    }

    private func unitSidebarRow(for pillar: PillarID) -> some View {
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let isSelected = appState.activePillar == pillar
        let isUnlocked = appState.isPillarUnlocked(pillar)
        let isSkipped = appState.skippedUnitPillars.contains(pillar)
        let examScore = appState.unitExamScores[pillar]
        let examPassed = (examScore ?? 0) >= UnitExamMode.unitMastery.passingPercentage
        let completed = appState.completedCount(for: pillar)
        let total = totalChapterCount(for: pillar)
        let isUnitCompleted = total > 0 && completed >= total
        let statusLabel = isSkipped ? "已跳级" : (!isUnlocked ? "待解锁" : "\(completed)/\(total)")
        let statusAccessibility = isSkipped ? "已跳级" : (!isUnlocked ? "待解锁" : "已完成 \(completed) / \(total) 课")

        return Button {
            if appState.activePillar != pillar,
               !appState.path(for: .pathMap).isEmpty {
                appState.setPath([], for: .pathMap)
            }
            appState.selectPillar(pillar)
            if appState.selectedTab != .pathMap {
                appState.selectTab(.pathMap)
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(symbolName: isUnlocked ? pillar.symbolName : "lock.fill", palette: palette, size: 30)
                    .opacity(isUnlocked ? 1 : 0.65)

                VStack(alignment: .leading, spacing: 2) {
                    Text(pillar.shortTitle)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(isUnlocked ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)

                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(pillar.learningUnitLabel)
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)

                        Text(statusLabel)
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(
                                (isUnitCompleted || isSkipped || examPassed)
                                    ? SharedDesignTokens.statusVerified
                                    : SharedDesignTokens.inkSecondary
                            )
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                } else if !isUnlocked {
                    Image(systemName: "lock.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .accessibilityHidden(true)
                } else if isSkipped || examPassed {
                    Image(systemName: "checkmark.seal.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.statusVerified)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pillar.learningUnitLabel)，\(pillar.shortTitle)，\(statusAccessibility)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func totalChapterCount(for pillar: PillarID) -> Int {
        appState.manifest?.worlds.first(where: { $0.id == pillar })?.chapters.count ?? 8
    }
}
