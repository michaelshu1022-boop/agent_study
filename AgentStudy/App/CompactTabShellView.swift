import SwiftUI

/// Compact-width 4-tab navigation shell for iPhone 17 (`iOS 26.2`) and iPad Slide Over (`iPadOS 17.7`).
/// Progressively adopts iOS 18 `Tab` API and keeps all 4 tabs persistently visible on iOS 26+.
public struct CompactTabShellView: View {
    private let appState: AppStateStore
    private let studioStore: CustomizationStudioStore?

    public init(appState: AppStateStore, studioStore: CustomizationStudioStore? = nil) {
        self.appState = appState
        self.studioStore = studioStore
    }

    public var body: some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            modernTabView
                .tabBarMinimizeBehavior(.never)
        } else if #available(iOS 18.0, *) {
            modernTabView
        } else {
            legacyTabView
        }
        #else
        if #available(iOS 18.0, *) {
            modernTabView
        } else {
            legacyTabView
        }
        #endif
    }

    @available(iOS 18.0, *)
    private var modernTabView: some View {
        @Bindable var bindableState = appState

        return TabView(selection: $bindableState.selectedTab) {
            ForEach(PrimaryTab.allCases) { tab in
                Tab(value: tab) {
                    tabNavigationCanvas(for: tab)
                } label: {
                    Label(
                        AppDestinationRouterView.displayTitle(for: tab),
                        systemImage: AppDestinationRouterView.displaySymbolName(for: tab)
                    )
                    .accessibilityLabel(AppDestinationRouterView.displayAccessibilityLabel(for: tab))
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
                        Label(
                            AppDestinationRouterView.displayTitle(for: tab),
                            systemImage: AppDestinationRouterView.displaySymbolName(for: tab)
                        )
                        .accessibilityLabel(AppDestinationRouterView.displayAccessibilityLabel(for: tab))
                    }
                    .tag(tab)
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
}
