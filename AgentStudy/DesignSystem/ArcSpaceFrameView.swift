import SwiftUI

/// Signature Arc fluid space frame: wraps the primary crisp study canvas in a calibrated
/// world-colored bezel that smoothly cross-fades as the learner switches between Worlds 01–09.
public struct ArcSpaceFrameView<Content: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let activePillar: PillarID
    private let content: Content

    public init(activePillar: PillarID, @ViewBuilder content: () -> Content) {
        self.activePillar = activePillar
        self.content = content()
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: activePillar.rawValue)
        let innerShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.frame, style: .continuous)

        ZStack {
            palette.bezelGradient
                .ignoresSafeArea()
                .animation(
                    SharedDesignTokens.standardSpring(reduceMotion: reduceMotion),
                    value: activePillar
                )

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(innerShape.fill(SharedDesignTokens.canvasPrimary))
                .clipShape(innerShape)
                .overlay(
                    innerShape.strokeBorder(Color.white.opacity(0.45), lineWidth: 1)
                )
                .shadow(color: SharedDesignTokens.inkPrimary.opacity(0.08), radius: 14, x: 0, y: 6)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
        }
    }
}
