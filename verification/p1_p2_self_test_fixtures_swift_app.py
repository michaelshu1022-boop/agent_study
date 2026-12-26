from __future__ import annotations

from pathlib import Path


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.lstrip("\n"), encoding="utf-8")


def populate_swift_app_shells(root: Path) -> None:
    """Populate AgentStudy/App/ adaptive root shells & Cmd+K Command Palette fixtures."""
    _write(
        root / "AgentStudy/App/AgentStudyApp.swift",
        """
        import SwiftUI
        @main
        struct AgentStudyApp: App {
            @State private var store = AppStateStore(dataService: CurriculumRepository(), progressService: ProgressPersistenceService(storageURL: URL(fileURLWithPath: "/tmp/s.json")))
            var body: some Scene {
                WindowGroup { RootAdaptiveShellView(store: store) }
                    .commands {
                        CommandMenu("导航") {
                            Button("命令面板") {}.keyboardShortcut("k", modifiers: .command)
                            ForEach(PrimaryTab.allCases) { tab in
                                Button(tab.title) { store.selectTab(tab) }
                                    .keyboardShortcut(KeyEquivalent(tab.shortcutDigit), modifiers: .command)
                            }
                        }
                    }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/App/RootAdaptiveShellView.swift",
        """
        import SwiftUI
        struct RootAdaptiveShellView: View {
            let store: AppStateStore
            @Environment(\\.horizontalSizeClass) private var horizontalSizeClass
            init(store: AppStateStore) { self.store = store }
            var body: some View {
                Group {
                    if horizontalSizeClass == .regular {
                        RegularSplitShellView(store: store)
                    } else {
                        CompactTabShellView(store: store)
                    }
                }
                .environment(store)
                .task { await store.loadInitialDataIfNeeded() }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/App/AppDestinationRouterView.swift",
        """
        import SwiftUI
        struct AppDestinationRouterView: View {
            let destination: AppDestination
            var body: some View {
                switch destination {
                case .worldOverview: PathMapScreenView(hidesNavigationBar: false)
                case .microLesson: PathMapScreenView()
                case .vaultCardDetail: CraftVaultBrowserView()
                case .customizationStudio: PracticeArenaHostView()
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/App/CompactTabShellView.swift",
        """
        import SwiftUI
        struct CompactTabShellView: View {
            let store: AppStateStore
            var body: some View {
                @Bindable var bindableState = store
                NavigationStack(path: $bindableState[pathFor: .pathMap]) {
                    TabView {
                        PathMapScreenView()
                        CraftVaultBrowserView()
                        PracticeArenaHostView()
                    }
                    .adaptiveNavigationBarHidden()
                    .navigationDestination(for: AppDestination.self) { AppDestinationRouterView(destination: $0) }
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/App/RegularSplitShellView.swift",
        """
        import SwiftUI
        struct RegularSplitShellView: View {
            let store: AppStateStore
            var body: some View {
                @Bindable var bindableState = store
                let activeTab = store.selectedTab
                NavigationSplitView {
                    List(PillarID.allCases) { p in
                        Button("\\(p.shortTitle) \\(store.completedChapterIDs.count)/7") { store.selectPillar(p) }
                    }
                } detail: {
                    NavigationStack(path: $bindableState[pathFor: activeTab]) {
                        VStack {
                            PathMapScreenView()
                            CraftVaultBrowserView()
                            PracticeArenaHostView()
                        }
                        .adaptiveNavigationBarHidden()
                        .navigationDestination(for: AppDestination.self) { AppDestinationRouterView(destination: $0) }
                    }
                    .id(activeTab)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/App/CommandPaletteSheetView.swift",
        """
        import SwiftUI
        struct CommandPaletteSheetView: View {
            let store: AppStateStore
            let dataService: any CurriculumDataServing
            @State private var query: String = ""
            @State private var results: [CommandSearchResult] = []
            init(store: AppStateStore, dataService: any CurriculumDataServing) {
                self.store = store
                self.dataService = dataService
            }
            var body: some View {
                VStack {
                    HStack {
                        TextField("检索协议、章节或手账卡", text: $query)
                        Button("清除搜索", systemImage: "xmark.circle.fill") { query = "" }
                            .labelStyle(.iconOnly)
                            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    }
                    if results.isEmpty {
                        ContentUnavailableView.search(text: query)
                    }
                    Button("跳转微课") {
                        store.push(.microLesson(ChapterIndexEntry(id: "ch-01-01", pillar: .w1, code: "1.1", title: "课", vaultCardNumber: 1)), on: .pathMap)
                    }
                    Button("跳转手账") {
                        store.push(.vaultCardDetail(1), on: .craftVault)
                    }
                }
                .task(id: query) { results = await dataService.search(query: query) }
            }
        }
        """,
    )
