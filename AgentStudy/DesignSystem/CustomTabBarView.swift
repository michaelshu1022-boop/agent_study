import SwiftUI

/// Bespoke floating/docked 4-tab bottom navigation bar (`课程`, `练习`, `笔记`, `我的`)
/// crafted with pure SwiftUI controls and bespoke vector icons, supporting iPadOS 17.7
/// warm paper chrome and progressive iOS 26.2 Liquid Glass enhancement.
public struct CustomTabBarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var tabNamespace

    private let selectedTab: PrimaryTab
    private let activeAccent: Color
    private let onSelectTab: @MainActor (PrimaryTab) -> Void

    public init(
        selectedTab: PrimaryTab,
        activeAccent: Color,
        onSelectTab: @escaping @MainActor (PrimaryTab) -> Void
    ) {
        self.selectedTab = selectedTab
        self.activeAccent = activeAccent
        self.onSelectTab = onSelectTab
    }

    public var body: some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(PrimaryTab.allCases) { tab in
                tabButton(for: tab)
            }
        }
        .padding(6)
        .frame(maxWidth: .infinity)
        .modifier(CustomTabBarChromeModifier(colorScheme: colorScheme))
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.top, SharedDesignTokens.Space.xs8)
        .padding(.bottom, SharedDesignTokens.Space.xxs4)
        .animation(tabTransitionAnimation, value: selectedTab)
        .appSensoryFeedback(.selection, trigger: selectedTab)
    }

    private var tabTransitionAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.16)
            : .spring(response: 0.32, dampingFraction: 0.74)
    }

    private func tabButton(for tab: PrimaryTab) -> some View {
        let isSelected = selectedTab == tab
        let labelColor = isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary

        return Button {
            onSelectTab(tab)
        } label: {
            VStack(spacing: 3) {
                CustomTabGlyphView(
                    tab: tab,
                    isSelected: isSelected,
                    accent: activeAccent,
                    size: 24
                )
                .scaleEffect(isSelected && !reduceMotion ? 1.06 : 1.0)
                .animation(tabTransitionAnimation, value: isSelected)

                Text(tab.title)
                    .font(Font.system(.caption2, design: .rounded, weight: .semibold))
                    .foregroundStyle(labelColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, SharedDesignTokens.Space.xxs4)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background {
                activeCapsuleBackground(isSelected: isSelected)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.95))
        .accessibilityElement(children: .combine)
        .accessibilityLabel(tab.accessibilityLabel)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    @ViewBuilder
    private func activeCapsuleBackground(isSelected: Bool) -> some View {
        if isSelected {
            let capsuleShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
            let fillOpacity = colorScheme == .dark ? 0.24 : 0.14
            let pill = capsuleShape
                .fill(activeAccent.opacity(fillOpacity))
                .overlay {
                    if differentiateWithoutColor {
                        capsuleShape.strokeBorder(activeAccent, lineWidth: 1.5)
                    }
                }
            if reduceMotion {
                pill.transition(.opacity)
            } else {
                pill.matchedGeometryEffect(id: "activeTabCapsule", in: tabNamespace)
            }
        }
    }
}

private struct CustomTabBarChromeModifier: ViewModifier {
    let colorScheme: ColorScheme

    private let barCornerRadius: CGFloat = 24

    @ViewBuilder
    func body(content: Content) -> some View {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            content
                .glassEffect(
                    .regular,
                    in: RoundedRectangle(cornerRadius: barCornerRadius, style: .continuous)
                )
                .shadow(
                    color: SharedDesignTokens.elevationShadow(for: colorScheme, lightOpacity: 0.06, darkOpacity: 0.36),
                    radius: 12,
                    x: 0,
                    y: -2
                )
        } else {
            warmPaperChrome(content: content)
        }
        #else
        warmPaperChrome(content: content)
        #endif
    }

    private func warmPaperChrome(content: Content) -> some View {
        let barShape = RoundedRectangle(cornerRadius: barCornerRadius, style: .continuous)
        return content
            .background {
                barShape.fill(SharedDesignTokens.surfaceCard)
            }
            .clipShape(barShape)
            .overlay {
                barShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
            }
            .overlay(alignment: .top) {
                Capsule()
                    .fill(Color.white.opacity(colorScheme == .dark ? 0.10 : 0.68))
                    .frame(height: 1)
                    .padding(.horizontal, SharedDesignTokens.Space.md24)
            }
            .shadow(
                color: SharedDesignTokens.elevationShadow(for: colorScheme, lightOpacity: 0.09, darkOpacity: 0.42),
                radius: 14,
                x: 0,
                y: -3
            )
            .shadow(
                color: SharedDesignTokens.elevationShadow(for: colorScheme, lightOpacity: 0.04, darkOpacity: 0.24),
                radius: 4,
                x: 0,
                y: 2
            )
    }
}
