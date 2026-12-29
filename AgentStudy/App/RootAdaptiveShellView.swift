import SwiftUI

/// Adaptive root shell reading `horizontalSizeClass` below hoisted `AppStateStore`
/// so iPad Pro 10.5" Split View transitions and iPhone 17 rotations preserve state seamlessly.
public struct RootAdaptiveShellView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    private let appState: AppStateStore
    @State private var studioStore: CustomizationStudioStore

    @MainActor
    public init(appState: AppStateStore) {
        self.appState = appState
        self._studioStore = State(initialValue: CustomizationStudioStore(appState: appState))
    }

    public var body: some View {
        @Bindable var bindableState = appState

        ZStack {
            if !appState.hasLoadedInitialProgress {
                SharedDesignTokens.canvasPrimary.ignoresSafeArea()
            } else if appState.shouldPresentFirstLaunchOnboarding {
                PandaPlacementOnboardingView(appState: appState, isFirstLaunchFlow: true)
                    .transition(.opacity)
                    .zIndex(1)
            } else {
                adaptiveWorkspaceShell
                    .transition(.opacity)
                    .zIndex(0)
            }
        }
        .environment(appState)
        .safeAreaInset(edge: .top, spacing: 0) {
            persistenceErrorInset
        }
        .overlay(alignment: .bottomTrailing) {
            floatingCapsuleOverlay
        }
        .animation(
            SharedDesignTokens.standardSpring(reduceMotion: reduceMotion),
            value: appState.shouldPresentFirstLaunchOnboarding
        )
        .animation(
            SharedDesignTokens.standardSpring(reduceMotion: reduceMotion),
            value: studioStore.activeCapsuleSession?.sessionID
        )
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: appState.persistenceSaveError
        )
        .task {
            await appState.loadInitialDataIfNeeded()
            if let pendingURL = SharedWidgetSnapshotStore.consumePendingDeepLink() {
                _ = appState.handleDeepLink(pendingURL)
            }
        }
        .onOpenURL { url in
            _ = appState.handleDeepLink(url)
        }
        .onReceive(NotificationCenter.default.publisher(for: .agentStudyPendingDeepLink)) { _ in
            if let pendingURL = SharedWidgetSnapshotStore.consumePendingDeepLink() {
                _ = appState.handleDeepLink(pendingURL)
            }
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task { await appState.handleSceneDidBecomeActive() }
            }
        }
        .tint(SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent)
        .sheet(isPresented: $bindableState.isCommandPalettePresented) {
            CommandPaletteSheetView(appState: appState)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder
    private var adaptiveWorkspaceShell: some View {
        if horizontalSizeClass == .regular {
            RegularSplitShellView(appState: appState, studioStore: studioStore)
        } else {
            CompactTabShellView(appState: appState, studioStore: studioStore)
        }
    }

    @ViewBuilder
    private var persistenceErrorInset: some View {
        if let errorMessage = appState.persistenceSaveError {
            PersistenceErrorBannerView(
                message: errorMessage,
                isRetrying: appState.isRetryingPersistence,
                onRetry: {
                    Task { await appState.retryPendingPersistence() }
                },
                onDismiss: {
                    appState.dismissPersistenceErrorBanner()
                }
            )
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
        }
    }

    @ViewBuilder
    private var floatingCapsuleOverlay: some View {
        if appState.hasLoadedInitialProgress && !appState.shouldPresentFirstLaunchOnboarding,
           horizontalSizeClass == .regular,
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
            appState.openFlashcardReview()
        case .traceDebugRunner:
            appState.selectedPracticeSegment = .interactiveLabs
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
