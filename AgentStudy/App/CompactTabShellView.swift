import SwiftUI

/// Compact-width 4-tab navigation shell for iPhone 17 (`iOS 26.2`) and iPad Slide Over (`iPadOS 17.7`).
/// Progressively adopts iOS 18 `Tab` API and iOS 26 scroll-down tab bar minimization.
public struct CompactTabShellView: View {
    private let appState: AppStateStore

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    public var body: some View {
        if #available(iOS 26.0, *) {
            modernTabView
                .tabBarMinimizeBehavior(.onScrollDown)
        } else if #available(iOS 18.0, *) {
            modernTabView
        } else {
            legacyTabView
        }
    }

    @available(iOS 18.0, *)
    private var modernTabView: some View {
        @Bindable var bindableState = appState

        return TabView(selection: $bindableState.selectedTab) {
            ForEach(PrimaryTab.allCases) { tab in
                Tab(tab.title, systemImage: tab.symbolName, value: tab) {
                    tabNavigationCanvas(for: tab)
                }
            }
        }
    }

    private var legacyTabView: some View {
        @Bindable var bindableState = appState

        return TabView(selection: $bindableState.selectedTab) {
            ForEach(PrimaryTab.allCases) { tab in
                tabNavigationCanvas(for: tab)
                    .tabItem {
                        Label(tab.title, systemImage: tab.symbolName)
                    }
                    .tag(tab)
            }
        }
    }

    private func tabNavigationCanvas(for tab: PrimaryTab) -> some View {
        let pathBinding = Binding<[AppDestination]>(
            get: { appState.path(for: tab) },
            set: { appState.setPath($0, for: tab) }
        )

        return NavigationStack(path: pathBinding) {
            ArcSpaceFrameView(activePillar: appState.activePillar) {
                P0StageCanvasView(appState: appState, activeTab: tab, showsCompactWorldStrip: true)
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: AppDestination.self) { destination in
                destinationView(for: destination)
            }
        }
    }

    @ViewBuilder
    private func destinationView(for destination: AppDestination) -> some View {
        switch destination {
        case .worldOverview(let pillar):
            P0StageCanvasView(appState: appState, activeTab: .pathMap, showsCompactWorldStrip: true)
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
