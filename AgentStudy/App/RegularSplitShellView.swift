import SwiftUI

/// Regular-width adaptive split shell tailored for iPad Pro 10.5" (`iPadOS 17.7`)
/// with a three-act sidebar for all 9 worlds, quick tab selector, and `ArcSpaceFrameView` detail canvas.
public struct RegularSplitShellView: View {
    private let appState: AppStateStore

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    public var body: some View {
        let activeTab = appState.selectedTab
        let pathBinding = Binding<[AppDestination]>(
            get: { appState.path(for: activeTab) },
            set: { appState.setPath($0, for: activeTab) }
        )

        NavigationSplitView {
            sidebarContent
                .navigationTitle("智能体研习社")
        } detail: {
            NavigationStack(path: pathBinding) {
                ArcSpaceFrameView(activePillar: appState.activePillar) {
                    P0StageCanvasView(
                        appState: appState,
                        activeTab: appState.selectedTab,
                        showsCompactWorldStrip: false
                    )
                }
                .toolbar(.hidden, for: .navigationBar)
                .navigationDestination(for: AppDestination.self) { destination in
                    switch destination {
                    case .worldOverview(let pillar):
                        P0StageCanvasView(
                            appState: appState,
                            activeTab: .pathMap,
                            showsCompactWorldStrip: false
                        )
                        .onAppear {
                            appState.selectPillar(pillar)
                        }
                    case .chapterPreview(let chapter):
                        ChapterPreviewDetailView(chapter: chapter)
                    case .customizationStudio:
                        CraftSurfaceCardView {
                            Text("组件与灵动岛工坊将在 P6 阶段完整解锁。")
                                .font(SharedTypography.body)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                        }
                        .padding(SharedDesignTokens.Space.sm16)
                    }
                }
            }
        }
    }

    private var sidebarContent: some View {
        List {
            Section("快捷工作台") {
                ForEach(PrimaryTab.allCases) { tab in
                    Button {
                        appState.selectTab(tab)
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.compact12) {
                            Image(systemName: tab.symbolName)
                                .foregroundStyle(
                                    appState.selectedTab == tab
                                        ? SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent
                                        : SharedDesignTokens.inkSecondary
                                )
                            Text(tab.title)
                                .font(SharedTypography.cardTitle)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            Spacer()
                            Text("⌘\(String(tab.shortcutDigit))")
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                        }
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(tab.accessibilityLabel)
                }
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

    private func actSection(title: String, pillars: [PillarID]) -> some View {
        Section(title) {
            ForEach(pillars) { pillar in
                let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
                let isSelected = appState.activePillar == pillar

                Button {
                    appState.selectPillar(pillar)
                } label: {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        RaycastSquircleIconView(symbolName: pillar.symbolName, palette: palette, size: 30)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(pillar.shortTitle)
                                .font(SharedTypography.cardTitle)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            Text(pillar.worldCode)
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(isSelected ? palette.accent : SharedDesignTokens.inkSecondary)
                        }
                        Spacer()
                        if isSelected {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(palette.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(pillar.worldCode)，\(pillar.shortTitle)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }
}
