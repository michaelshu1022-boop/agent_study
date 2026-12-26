import SwiftUI

/// Tactile button style delivering crisp spring compression on press while respecting
/// `accessibilityReduceMotion` for both iPhone 17 (120Hz) and iPad Pro 10.5" (iPadOS 17.7).
public struct TactilePressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let pressedScale: CGFloat

    public init(pressedScale: CGFloat = 0.975) {
        self.pressedScale = pressedScale
    }

    public func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
            .opacity(configuration.isPressed ? 0.92 : 1.0)
            .animation(
                SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
                value: configuration.isPressed
            )
    }
}
