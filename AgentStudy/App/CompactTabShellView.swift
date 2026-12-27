import SwiftUI

/// Compact-width bespoke 4-tab navigation shell for iPhone 17 (`iOS 26.2`) and iPad Slide Over (`iPadOS 17.7`).
/// Lazily mounts each `NavigationStack` on first visit and pairs it with `CustomTabBarView`
/// via `.safeAreaInset(edge: .bottom)` whenever the active tab is at its root screen.
public struct CompactTabShellView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let appState: AppStateStore
    private let studioStore: CustomizationStudioStore?
    @State private var visitedTabs: Set<PrimaryTab> = [.pathMap]

    public init(appState: AppStateStore, studioStore: CustomizationStudioStore? = nil) {
        self.appState = appState
        self.studioStore = studioStore
    }

    public var body: some View {
        let showsCustomTabBar = appState.path(for: appState.selectedTab).isEmpty
            && !appState.isImmersivePracticeActive
        let activeAccent = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent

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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if showsCustomTabBar {
                CustomTabBarView(
                    selectedTab: appState.selectedTab,
                    activeAccent: activeAccent,
                    onSelectTab: { tab in
                        handleTabSelection(tab)
                    }
                )
                .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: showsCustomTabBar
        )
        .onAppear {
            visitedTabs.insert(appState.selectedTab)
        }
        .onChange(of: appState.selectedTab) { _, newTab in
            visitedTabs.insert(newTab)
        }
    }

    private func handleTabSelection(_ tab: PrimaryTab) {
        visitedTabs.insert(tab)
        if appState.selectedTab == tab {
            if appState.isImmersivePracticeActive {
                appState.isImmersivePracticeActive = false
            }
            appState.setPath([], for: tab)
        } else {
            appState.selectTab(tab)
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
                        showsCompactWorldStrip: true,
                        studioStore: studioStore
                    )
                }
        }
    }

    @ViewBuilder
    private func tabRootView(for tab: PrimaryTab) -> some View {
        switch tab {
        case .pathMap:
            PathMapScreenView(appState: appState, showsCompactWorldStrip: true)
        case .practiceLab:
            PracticeHubScreenView(appState: appState)
        case .craftVault:
            CraftVaultBrowserView(appState: appState)
        case .profile:
            ProfileOverviewScreenView(appState: appState)
        }
    }
}
