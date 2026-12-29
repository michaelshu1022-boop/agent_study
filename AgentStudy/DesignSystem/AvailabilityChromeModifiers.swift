import SwiftUI

/// Progressive availability chrome modifiers bridging iPad Pro 10.5" (`iPadOS 17.7`)
/// and iPhone 17 (`iOS 26.2`) from a single `iOS 17.0+` Swift 6 codebase.
public enum AvailabilityChromeModifiers: Sendable {
    fileprivate struct NavigationBarHiddenModifier: ViewModifier {
        @ViewBuilder
        func body(content: Content) -> some View {
            if #available(iOS 18.0, *) {
                content.toolbarVisibility(.hidden, for: .navigationBar)
            } else {
                content.toolbar(.hidden, for: .navigationBar)
            }
        }
    }

    fileprivate struct BottomActionBarModifier<BarContent: View>: ViewModifier {
        private let isPresented: Bool
        private let barContent: BarContent

        init(isPresented: Bool = true, @ViewBuilder barContent: () -> BarContent) {
            self.isPresented = isPresented
            self.barContent = barContent()
        }

        @ViewBuilder
        func body(content: Content) -> some View {
            if !isPresented {
                content
            } else {
                #if compiler(>=6.2)
                if #available(iOS 26.0, *) {
                    content.safeAreaBar(edge: .bottom) {
                        barContent
                            .padding(.horizontal, SharedDesignTokens.Space.sm16)
                            .padding(.vertical, SharedDesignTokens.Space.compact12)
                    }
                } else {
                    legacyBottomBar(content: content)
                }
                #else
                legacyBottomBar(content: content)
                #endif
            }
        }

        private func legacyBottomBar(content: Content) -> some View {
            content.safeAreaInset(edge: .bottom, spacing: 0) {
                barContent
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .padding(.vertical, SharedDesignTokens.Space.compact12)
                    .frame(maxWidth: .infinity)
                    .background(SharedDesignTokens.surfaceCard, ignoresSafeAreaEdges: .bottom)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(SharedDesignTokens.borderHairline)
                            .frame(height: 1)
                    }
            }
        }
    }

    fileprivate struct FloatingChromeModifier: ViewModifier {
        @Environment(\.colorScheme) private var colorScheme
        private let cornerRadius: CGFloat

        init(cornerRadius: CGFloat) {
            self.cornerRadius = cornerRadius
        }

        @ViewBuilder
        func body(content: Content) -> some View {
            #if compiler(>=6.2)
            if #available(iOS 26.0, *) {
                content.glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                )
            } else {
                legacyFloatingChrome(content: content)
            }
            #else
            legacyFloatingChrome(content: content)
            #endif
        }

        private func legacyFloatingChrome(content: Content) -> some View {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            return content
                .background {
                    shape.fill(SharedDesignTokens.surfaceCard)
                }
                .clipShape(shape)
                .overlay {
                    shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                }
                .shadow(
                    color: SharedDesignTokens.elevationShadow(
                        for: colorScheme,
                        lightOpacity: 0.08,
                        darkOpacity: 0.26
                    ),
                    radius: 12,
                    x: 0,
                    y: 4
                )
        }
    }
}

public extension View {
    /// Hides the navigation bar using `.toolbarVisibility` on iOS 18+ and `.toolbar` on iOS 17.
    func adaptiveNavigationBarHidden() -> some View {
        modifier(AvailabilityChromeModifiers.NavigationBarHiddenModifier())
    }

    /// Pins a bottom thumb-zone action bar using `.safeAreaBar` on iOS 26+ and Craft paper
    /// `.safeAreaInset` on iOS 17–25 without hardcoding any bottom home-indicator inset.
    func adaptiveBottomActionBar<BarContent: View>(
        isPresented: Bool = true,
        @ViewBuilder content: () -> BarContent
    ) -> some View {
        modifier(AvailabilityChromeModifiers.BottomActionBarModifier(isPresented: isPresented, barContent: content))
    }

    /// Applies Liquid Glass floating chrome on iOS 26+ and calibrated Craft card chrome
    /// (`SurfaceCard` + `1pt BorderHairline` + subtle shadow) on iOS 17–25.
    func adaptiveFloatingChrome(
        cornerRadius: CGFloat = SharedDesignTokens.Radius.card
    ) -> some View {
        modifier(AvailabilityChromeModifiers.FloatingChromeModifier(cornerRadius: cornerRadius))
    }
}
