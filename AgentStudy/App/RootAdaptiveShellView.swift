import SwiftUI

/// Adaptive root shell reading `horizontalSizeClass` below hoisted `AppStateStore`
/// so iPad Pro 10.5" Split View transitions and iPhone 17 rotations preserve state seamlessly.
public struct RootAdaptiveShellView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let appState: AppStateStore
    @State private var studioStore: CustomizationStudioStore

    @MainActor
    public init(appState: AppStateStore) {
        self.appState = appState
        self._studioStore = State(initialValue: CustomizationStudioStore(appState: appState))
    }

    public var body: some View {
        @Bindable var bindableState = appState

        Group {
            if horizontalSizeClass == .regular {
                RegularSplitShellView(appState: appState, studioStore: studioStore)
            } else {
                CompactTabShellView(appState: appState, studioStore: studioStore)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            floatingCapsuleOverlay
        }
        .animation(
            SharedDesignTokens.standardSpring(reduceMotion: reduceMotion),
            value: studioStore.activeCapsuleSession?.sessionID
        )
        .task {
            await appState.loadInitialDataIfNeeded()
        }
        .onOpenURL { url in
            _ = appState.handleDeepLink(url)
        }
        .tint(SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent)
        .sheet(isPresented: $bindableState.isCommandPalettePresented) {
            CommandPaletteSheetView(appState: appState)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private var floatingCapsuleOverlay: some View {
        if horizontalSizeClass == .regular,
           studioStore.draftPreference.showFloatingCapsuleOnPad,
           let session = studioStore.activeCapsuleSession {
            FloatingStudyCapsuleView(
                session: session,
                onAdvanceStep: { studioStore.advanceCapsuleStep() },
                onTogglePause: { studioStore.toggleCapsulePause() },
                onOpenDestination: { openCapsuleDestination(for: session) },
                onDismiss: { studioStore.dismissCapsuleSession() }
            )
            .frame(maxWidth: 420)
            .padding(.trailing, SharedDesignTokens.Space.md24)
            .padding(.bottom, SharedDesignTokens.Space.md24)
            .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
        }
    }

    private func openCapsuleDestination(for session: FloatingStudyCapsuleSession) {
        switch session.workflow {
        case .emergencyClinic30s:
            appState.selectTab(.reviewClinic)
        case .traceDebugRunner:
            appState.selectTab(.practiceLab)
        case .microLessonPomodoro, .dailyStreakRescue:
            let deepLink: AppDeepLink = session.chapterCode.contains("/")
                ? .resumeNextLesson
                : .microLesson(chapterID: session.chapterCode)
            if let lessonURL = deepLink.url {
                _ = appState.handleDeepLink(lessonURL)
            } else {
                appState.push(.customizationStudio, on: appState.selectedTab)
            }
        }
    }
}
