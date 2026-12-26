import SwiftUI

/// Adaptive root shell reading `horizontalSizeClass` below hoisted `AppStateStore`
/// so iPad Pro 10.5" Split View transitions and iPhone 17 rotations preserve state seamlessly.
public struct RootAdaptiveShellView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    private let appState: AppStateStore

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    public var body: some View {
        @Bindable var bindableState = appState

        Group {
            if horizontalSizeClass == .regular {
                RegularSplitShellView(appState: appState)
            } else {
                CompactTabShellView(appState: appState)
            }
        }
        .task {
            await appState.loadInitialDataIfNeeded()
        }
        .tint(SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue).accent)
        .sheet(isPresented: $bindableState.isCommandPalettePresented) {
            CommandPaletteSheetView(appState: appState)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }
}
