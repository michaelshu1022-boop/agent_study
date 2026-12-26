import SwiftUI

/// Dedicated Cross-Version Evolution Tip Card presenting legacy behavior, modern standard,
/// and concrete migration actions in stacked sandstone-to-paper Craft wells with AAA contrast.
public struct EvolutionTipCardView: View {
    private let tip: EvolutionTip

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    public init(tip: EvolutionTip) {
        self.tip = tip
    }

    public var body: some View {
        let outerShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )

        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                evolutionBadgePill
                headerTitle
                comparisonStack
            }
        }
        .overlay {
            outerShape.strokeBorder(
                SharedDesignTokens.statusWarning.opacity(differentiateWithoutColor ? 0.85 : 0.42),
                lineWidth: differentiateWithoutColor ? 1.5 : 1
            )
        }
    }

    private var evolutionBadgePill: some View {
        let pillShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.pill,
            style: .continuous
        )

        return HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.statusWarning)
                .accessibilityHidden(true)

            Text(tip.badgeMono)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .background {
            pillShape.fill(SharedDesignTokens.surfaceCard)
        }
        .overlay {
            pillShape.strokeBorder(
                SharedDesignTokens.statusWarning.opacity(differentiateWithoutColor ? 0.85 : 0.55),
                lineWidth: differentiateWithoutColor ? 1.5 : 1
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("版本演进标识，\(tip.badgeMono)")
    }

    private var headerTitle: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text("跨版本演进对照")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            Text(tip.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var comparisonStack: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            comparisonWell(
                sectionTitle: "旧版行为",
                symbolName: "clock.arrow.circlepath",
                accentTint: SharedDesignTokens.statusWarning,
                bodyText: tip.legacyBehavior
            )

            comparisonWell(
                sectionTitle: "现代标准",
                symbolName: "checkmark.seal.fill",
                accentTint: SharedDesignTokens.statusVerified,
                bodyText: tip.modernStandard
            )

            comparisonWell(
                sectionTitle: "工程迁移动作",
                symbolName: "arrow.right.circle.fill",
                accentTint: SharedDesignTokens.accentTerracotta,
                bodyText: tip.migrationAction
            )
        }
    }

    private func comparisonWell(
        sectionTitle: String,
        symbolName: String,
        accentTint: Color,
        bodyText: String
    ) -> some View {
        let wellShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            sectionChip(
                title: sectionTitle,
                symbolName: symbolName,
                accentTint: accentTint
            )

            Text(bodyText)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            wellShape.fill(SharedDesignTokens.surfaceCard)
        }
        .overlay {
            wellShape.strokeBorder(
                differentiateWithoutColor ? accentTint.opacity(0.65) : SharedDesignTokens.borderHairline,
                lineWidth: differentiateWithoutColor ? 1.5 : 1
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(sectionTitle)：\(bodyText)")
    }

    private func sectionChip(
        title: String,
        symbolName: String,
        accentTint: Color
    ) -> some View {
        let chipShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.pill,
            style: .continuous
        )

        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: symbolName)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accentTint)
                .accessibilityHidden(true)

            Text(title)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            chipShape.fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            chipShape.strokeBorder(
                accentTint.opacity(differentiateWithoutColor ? 0.8 : 0.38),
                lineWidth: 1
            )
        }
    }
}
