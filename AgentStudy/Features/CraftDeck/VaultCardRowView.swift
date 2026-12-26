import SwiftUI

/// Scannable Knowledge Note list row designed for 120Hz `LazyVGrid` rendering.
/// Separates the primary card-open button and the `44×44pt` bookmark quick-toggle button as
/// non-nested siblings so touch hit-testing and VoiceOver navigation stay unambiguous.
public struct VaultCardRowView: View {
    private let entry: VaultCardCatalogEntry
    private let masteryLevel: CardMasteryLevel
    private let isFavorited: Bool
    private let onOpenDetail: @MainActor () -> Void
    private let onToggleFavorite: @MainActor () -> Void

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(
        entry: VaultCardCatalogEntry,
        masteryLevel: CardMasteryLevel,
        isFavorited: Bool,
        onOpenDetail: @escaping @MainActor () -> Void,
        onToggleFavorite: @escaping @MainActor () -> Void
    ) {
        self.entry = entry
        self.masteryLevel = masteryLevel
        self.isFavorited = isFavorited
        self.onOpenDetail = onOpenDetail
        self.onToggleFavorite = onToggleFavorite
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: entry.pillar.rawValue)
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let isEmphasizedMastered = masteryLevel == .mastered && differentiateWithoutColor

        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            openDetailButton(palette: palette)
            favoriteToggleButton
        }
        .padding(.leading, SharedDesignTokens.Space.sm16)
        .padding(.trailing, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay {
            cardShape.strokeBorder(
                isEmphasizedMastered ? SharedDesignTokens.statusVerified : SharedDesignTokens.borderHairline,
                lineWidth: isEmphasizedMastered ? 1.5 : 1
            )
        }
    }

    private func openDetailButton(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        Button(action: onOpenDetail) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                unitAccentIndicator(palette: palette)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    metaRow(palette: palette)
                    titleAndSummaryBlock
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(openCardAccessibilityLabel)
        .accessibilityHint("轻点查看知识卡详情、协议模板与核对清单")
    }

    private func unitAccentIndicator(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(palette.accent)
            .frame(width: 4, height: 38)
            .padding(.top, 2)
            .accessibilityHidden(true)
    }

    private func metaRow(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(entry.card.formattedNumber)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)

            Text(entry.pillar.shortTitle)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)

            Spacer(minLength: SharedDesignTokens.Space.xxs4)

            masteryIndicator(palette: palette)
        }
    }

    private var titleAndSummaryBlock: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(entry.card.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(entry.card.oneLineMantra)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private func masteryIndicator(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        switch masteryLevel {
        case .mastered:
            Image(systemName: "checkmark.circle.fill")
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.statusVerified)
                .accessibilityHidden(true)
        case .learning:
            Image(systemName: "circle.inset.filled")
                .font(SharedTypography.subheadline)
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
        case .unseen:
            Image(systemName: "circle")
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.borderHairline)
                .accessibilityHidden(true)
        }
    }

    private var favoriteToggleButton: some View {
        Button(action: onToggleFavorite) {
            Label(
                isFavorited
                    ? "取消收藏 \(entry.card.formattedNumber) \(entry.card.title)"
                    : "收藏 \(entry.card.formattedNumber) \(entry.card.title)",
                systemImage: isFavorited ? "bookmark.fill" : "bookmark"
            )
            .labelStyle(.iconOnly)
            .font(SharedTypography.cardTitle)
            .foregroundStyle(isFavorited ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .sensoryFeedback(.selection, trigger: isFavorited)
    }

    private var openCardAccessibilityLabel: String {
        var components: [String] = [
            entry.card.formattedNumber,
            entry.card.title,
            entry.pillar.shortTitle,
            "第 \(entry.chapterCode) 课",
            masteryLevel.displayTitle
        ]
        if isFavorited { components.append("已收藏") }
        components.append(entry.card.oneLineMantra)
        return components.joined(separator: "，")
    }
}
