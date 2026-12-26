import SwiftUI

/// Calibrated Craft-style elevated block card with a crisp 1pt hairline stroke
/// and zero heavy left-accent borders.
public struct CraftSurfaceCardView<Content: View>: View {
    private let isInset: Bool
    private let content: Content

    public init(isInset: Bool = false, @ViewBuilder content: () -> Content) {
        self.isInset = isInset
        self.content = content()
    }

    public var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: isInset ? SharedDesignTokens.Radius.inset : SharedDesignTokens.Radius.card,
            style: .continuous
        )
        content
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                shape.fill(isInset ? SharedDesignTokens.surfaceInset : SharedDesignTokens.surfaceCard)
            )
            .overlay(
                shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
            )
    }
}
