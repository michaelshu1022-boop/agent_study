import SwiftUI

/// Deduplicated navigation destination router shared by `CompactTabShellView` and
/// `RegularSplitShellView`, plus centralized tab display metadata forwarding for `PrimaryTab`.
public struct AppDestinationRouterView: View {
    private let destination: AppDestination
    private let appState: AppStateStore
    private let showsCompactWorldStrip: Bool
    private let studioStore: CustomizationStudioStore?

    public init(
        destination: AppDestination,
        appState: AppStateStore,
        showsCompactWorldStrip: Bool = true,
        studioStore: CustomizationStudioStore? = nil
    ) {
        self.destination = destination
        self.appState = appState
        self.showsCompactWorldStrip = showsCompactWorldStrip
        self.studioStore = studioStore
    }

    public nonisolated static func displayTitle(for tab: PrimaryTab) -> String {
        tab.title
    }

    public nonisolated static func displayAccessibilityLabel(for tab: PrimaryTab) -> String {
        tab.accessibilityLabel
    }

    public nonisolated static func displaySymbolName(for tab: PrimaryTab) -> String {
        tab.symbolName
    }

    @ViewBuilder
    public var body: some View {
        switch destination {
        case .worldOverview(let pillar):
            PathMapScreenView(
                appState: appState,
                showsCompactWorldStrip: showsCompactWorldStrip,
                hidesNavigationBar: false
            )
            .navigationTitle("\(pillar.learningUnitLabel) · \(pillar.shortTitle)")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: pillar) {
                appState.selectPillar(pillar)
            }
        case .microLesson(let chapter):
            MicroLessonRunnerView(chapter: chapter, appState: appState)
        case .vaultCardDetail(let cardNumber):
            VaultCardDetailView(cardNumber: cardNumber, appState: appState)
        case .customizationStudio:
            CustomizationStudioScreenView(appState: appState, studioStore: studioStore)
        case .careerArena:
            CareerArenaScreenView(
                appState: appState,
                onJumpToPillar: { pillar in
                    appState.selectPillar(pillar)
                    appState.setPath([], for: .pathMap)
                    appState.selectTab(.pathMap)
                },
                onOpenParadigmLab: {
                    appState.requestPracticeLab("agentParadigmLab", pillar: .planningMultiAgent)
                }
            )
        case .buildProjectsHub:
            BuildProjectsHubView(appState: appState)
        case .buildProjectDetail(let pillar):
            BuildProjectDetailView(pillar: pillar, appState: appState)
        }
    }
}
