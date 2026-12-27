import SwiftUI

/// Application entry point for AgentStudy.
/// Hoists `AppStateStore` above `horizontalSizeClass` and exposes iPadOS `⌘1`–`⌘4` keyboard shortcuts.
@main
public struct AgentStudyApp: App {
    @State private var appState = AppStateStore(
        dataService: CurriculumRepository(),
        progressService: ProgressPersistenceService(),
        snapshotBridge: AppGroupSnapshotBridge()
    )

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootAdaptiveShellView(appState: appState)
                .environment(appState)
                .task {
                    await appState.loadInitialDataIfNeeded()
                }
        }
        .commands {
            CommandMenu("快捷导航") {
                Button("打开全局搜索") {
                    appState.openCommandPalette()
                }
                .keyboardShortcut("k", modifiers: .command)
                .disabled(isShortcutNavigationDisabled)

                Button("打开小组件设置") {
                    appState.push(.customizationStudio, on: appState.selectedTab)
                }
                .keyboardShortcut(",", modifiers: .command)
                .disabled(isShortcutNavigationDisabled)

                Divider()

                ForEach(PrimaryTab.allCases) { tab in
                    Button("切换到\(AppDestinationRouterView.displayTitle(for: tab))") {
                        appState.selectTab(tab)
                    }
                    .keyboardShortcut(KeyEquivalent(tab.shortcutDigit), modifiers: .command)
                    .disabled(isShortcutNavigationDisabled)
                }
            }
        }
    }

    private var isShortcutNavigationDisabled: Bool {
        !appState.hasLoadedInitialProgress || appState.shouldPresentFirstLaunchOnboarding
    }
}
