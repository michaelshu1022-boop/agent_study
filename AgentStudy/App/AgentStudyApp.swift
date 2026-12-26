import SwiftUI

/// Application entry point for AgentStudy (`智能体研习社`).
/// Hoists `AppStateStore` above `horizontalSizeClass` and exposes iPadOS hardware keyboard shortcuts.
@main
public struct AgentStudyApp: App {
    @State private var appState = AppStateStore(dataService: CurriculumRepository())

    public init() {}

    public var body: some Scene {
        WindowGroup {
            RootAdaptiveShellView(appState: appState)
                .task {
                    await appState.loadInitialDataIfNeeded()
                }
        }
        .commands {
            CommandMenu("快捷导航") {
                Button("打开全局指令面板") {
                    appState.openCommandPalette()
                }
                .keyboardShortcut("k", modifiers: .command)

                Divider()

                ForEach(PrimaryTab.allCases) { tab in
                    Button("切换到\(tab.title)") {
                        appState.selectTab(tab)
                    }
                    .keyboardShortcut(KeyEquivalent(tab.shortcutDigit), modifiers: .command)
                }
            }
        }
    }
}
