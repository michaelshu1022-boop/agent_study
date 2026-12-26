import SwiftUI

/// Raycast-inspired continuous squircle icon with world-calibrated gradient backing,
/// subtle inner specular rim, and hierarchical SF Symbol glyph.
public struct RaycastSquircleIconView: View {
    @Environment(\.colorScheme) private var colorScheme

    private let symbolName: String
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let size: CGFloat

    public init(
        symbolName: String,
        palette: SharedDesignTokens.WorldSpacePalette,
        size: CGFloat = 38
    ) {
        self.symbolName = symbolName
        self.palette = palette
        self.size = size
    }

    public var body: some View {
        let cornerRadius = size * 0.28
        ZStack {
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(
                    LinearGradient(
                        colors: [
                            palette.accent,
                            palette.accent.opacity(0.82)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.28), lineWidth: 1)

            Image(systemName: symbolName)
                .font(.system(size: size * 0.44, weight: .semibold, design: .rounded))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(
                    colorScheme == .dark
                        ? SharedDesignTokens.canvasPrimary
                        : Color.white
                )
        }
        .frame(width: size, height: size)
        .shadow(color: palette.accent.opacity(0.24), radius: 6, x: 0, y: 3)
        .accessibilityHidden(true)
    }
}
