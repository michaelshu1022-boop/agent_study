import SwiftUI

/// Full-bleed edge-to-edge study canvas container shared across primary and pushed screens.
/// Preserves the `init(activePillar:content:)` signature while presenting an unboxed surface.
public struct ArcSpaceFrameView<Content: View>: View {
    private let activePillar: PillarID
    private let content: Content

    public init(activePillar: PillarID, @ViewBuilder content: () -> Content) {
        self.activePillar = activePillar
        self.content = content()
    }

    public var body: some View {
        ZStack {
            SharedDesignTokens.canvasPrimary
                .ignoresSafeArea()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
