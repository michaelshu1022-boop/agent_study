import SwiftUI

/// Regular-width adaptive split shell tailored for iPad Pro 10.5" (`iPadOS 17.7`)
/// with a three-act sidebar for all 9 worlds, live completion counts, and `⌘K` / `⌘1–⌘4` access.
public struct RegularSplitShellView: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    private let appState: AppStateStore
    private let studioStore: CustomizationStudioStore?

    public init(appState: AppStateStore, studioStore: CustomizationStudioStore? = nil) {
        self.appState = appState
        self.studioStore = studioStore
    }

    public var body: some View {
        @Bindable var bindableState = appState
        let activeTab = appState.selectedTab

        NavigationSplitView {
            sidebarContent
                .navigationTitle("智能体研习社")
        } detail: {
            NavigationStack(path: $bindableState[dynamicMember: \AppStateStore.[pathFor: activeTab]]) {
                tabRootView(for: activeTab)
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
            .id(activeTab)
        }
    }

    @ViewBuilder
    private func tabRootView(for tab: PrimaryTab) -> some View {
        switch tab {
        case .pathMap:
            PathMapScreenView(appState: appState, showsCompactWorldStrip: false)
        case .craftVault:
            CraftVaultBrowserView(appState: appState)
        case .practiceLab:
            PracticeArenaHostView(appState: appState)
        case .reviewClinic:
            ReviewDeskScreenView(
                appState: appState,
                onLaunchFaultDrill: {
                    appState.requestPracticeLab("incidentReplayDesk", pillar: .careerInterviewArena)
                },
                onOpenCareerArena: {
                    appState.push(.careerArena, on: .reviewClinic)
                }
            )
        }
    }

    private var sidebarContent: some View {
        List {
            Section("快捷工作台") {
                ForEach(PrimaryTab.allCases) { tab in
                    workspaceTabRow(for: tab)
                }

                careerArenaSidebarRow
                customizationStudioSidebarRow
                commandPaletteSidebarRow
            }

            actSection(title: "第一幕 · 协议地基", pillars: [.mcp, .skills, .a2a])
            actSection(title: "第二幕 · 系统与前沿", pillars: [.agentHarness, .multiAgent, .frontierTopics])
            actSection(
                title: "第三幕 · 生产框架与求职",
                pillars: [.reactLoopLangGraph, .piDeepSeekHarness, .careerInterviewArena]
            )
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
                Image(systemName: AppDestinationRouterView.displaySymbolName(for: tab))
                    .foregroundStyle(isSelected ? activeAccent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)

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
        let careerAccent = SharedDesignTokens.spacePalette(for: PillarID.careerInterviewArena.rawValue).accent

        return Button {
            appState.push(.careerArena, on: appState.selectedTab)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "briefcase.fill")
                    .foregroundStyle(careerAccent)
                    .accessibilityHidden(true)

                Text("就业实战演武场")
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
        .accessibilityLabel("打开就业实战演武场，查看 L0 至 L3 能力雷达、五维选型树与面试复盘")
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

                Text("组件与灵动岛工坊")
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
        .accessibilityLabel("打开组件与灵动岛工坊，实时定制桌面小组件、灵动岛与悬浮学习胶囊")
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

                Text("全局指令面板")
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
        .accessibilityLabel("打开全局指令面板，快速检索全部微课、手账与复盘闪卡")
    }

    private func actSection(title: String, pillars: [PillarID]) -> some View {
        Section(title) {
            ForEach(pillars) { pillar in
                worldSidebarRow(for: pillar)
            }
        }
    }

    private func worldSidebarRow(for pillar: PillarID) -> some View {
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let isSelected = appState.activePillar == pillar
        let completed = appState.completedCount(for: pillar)
        let total = totalChapterCount(for: pillar)
        let isWorldCompleted = total > 0 && completed >= total

        return Button {
            if appState.selectedTab == .pathMap,
               appState.activePillar != pillar,
               !appState.path(for: .pathMap).isEmpty {
                appState.setPath([], for: .pathMap)
            }
            appState.selectPillar(pillar)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(symbolName: pillar.symbolName, palette: palette, size: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(pillar.shortTitle)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)

                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(pillar.worldCode)
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)

                        Text("\(completed)/\(total)")
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(
                                isWorldCompleted
                                    ? SharedDesignTokens.statusVerified
                                    : SharedDesignTokens.inkSecondary
                            )
                    }
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                }
            }
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(pillar.worldCode)，\(pillar.shortTitle)，已完成 \(completed) / \(total) 节")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func totalChapterCount(for pillar: PillarID) -> Int {
        appState.manifest?.worlds.first(where: { $0.id == pillar })?.chapters.count ?? 7
    }
}
