import SwiftUI

/// Constant-shape Craft Vault card tile designed for 120Hz `LazyVGrid` rendering.
/// Separates the primary card-open button and the `44×44pt` bookmark quick-toggle button as
/// non-nested siblings so touch hit-testing and VoiceOver rotor navigation stay unambiguous.
public struct VaultCardRowView: View {
    private let entry: VaultCardCatalogEntry
    private let masteryLevel: CardMasteryLevel
    private let isFavorited: Bool
    private let onOpenDetail: @MainActor () -> Void
    private let onToggleFavorite: @MainActor () -> Void

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .headline) private var squircleSize: CGFloat = 36
    @ScaledMetric(relativeTo: .headline) private var bookmarkReserve: CGFloat = 48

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

        ZStack(alignment: .topTrailing) {
            openDetailButton(palette: palette)
            favoriteToggleButton
        }
        .padding(SharedDesignTokens.Space.sm16)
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
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                identityHeader(palette: palette)
                titleAndMantraBlock
                statusAndMetadataFooter(palette: palette)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(openCardAccessibilityLabel)
        .accessibilityHint("轻点查看手账卡人话版、协议报文版与核对清单")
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

    private func identityHeader(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(
                symbolName: entry.pillar.symbolName,
                palette: palette,
                size: min(max(squircleSize, 32), 48)
            )

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        cardNumberBadge
                        worldAndChapterLabel
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        cardNumberBadge
                        worldAndChapterLabel
                    }
                }

                Text(entry.pillar.shortTitle)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(minHeight: SharedDesignTokens.minimumTapTarget, alignment: .center)
        .padding(.trailing, max(SharedDesignTokens.minimumTapTarget + SharedDesignTokens.Space.xxs4, bookmarkReserve))
    }

    private var cardNumberBadge: some View {
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Text(entry.card.formattedNumber)
            .font(SharedTypography.protocolBadge)
            .monospacedDigit()
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .background { badgeShape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { badgeShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var worldAndChapterLabel: some View {
        Text("\(entry.pillar.worldCode) · \(entry.chapterCode)")
            .font(SharedTypography.protocolBadge)
            .monospacedDigit()
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var titleAndMantraBlock: some View {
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
                .lineLimit(2)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func statusAndMetadataFooter(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    masteryBadge(palette: palette)
                    if entry.hasEvolutionTip { evolutionIndicatorPill }
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    masteryBadge(palette: palette)
                    if entry.hasEvolutionTip { evolutionIndicatorPill }
                }
            }

            if !entry.card.tags.isEmpty { tagPreviewRow }
        }
    }

    @ViewBuilder
    private func masteryBadge(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        switch masteryLevel {
        case .mastered:
            SemanticStatusBadgeView(
                label: masteryLevel.displayTitle,
                tone: .verified,
                systemImage: masteryLevel.symbolName
            )
        case .unseen:
            SemanticStatusBadgeView(
                label: masteryLevel.displayTitle,
                tone: .neutral,
                systemImage: masteryLevel.symbolName
            )
        case .learning:
            learningMasteryPill(palette: palette)
        }
    }

    private func learningMasteryPill(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: masteryLevel.symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)

            Text(masteryLevel.displayTitle)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background { pillShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay {
            pillShape.strokeBorder(
                palette.accent.opacity(differentiateWithoutColor ? 0.9 : 0.55),
                lineWidth: differentiateWithoutColor ? 1.5 : 1
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(masteryLevel.displayTitle)
    }

    private var evolutionIndicatorPill: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.statusWarning)
                .accessibilityHidden(true)

            Text("EVO")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay {
            pillShape.strokeBorder(
                SharedDesignTokens.statusWarning.opacity(differentiateWithoutColor ? 0.85 : 0.55),
                lineWidth: differentiateWithoutColor ? 1.5 : 1
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("包含跨版本演进贴士")
    }

    private var tagPreviewRow: some View {
        let previewTags = Array(entry.card.tags.prefix(2))

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(previewTags.enumerated()), id: \.offset) { _, tag in
                    tagChip(tag)
                }
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(previewTags.enumerated()), id: \.offset) { _, tag in
                    tagChip(tag)
                }
            }
        }
    }

    private func tagChip(_ tag: String) -> some View {
        let tagShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Text(tag)
            .font(SharedTypography.footnote)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .background { tagShape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { tagShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var openCardAccessibilityLabel: String {
        var components: [String] = [
            entry.card.formattedNumber, entry.card.title, entry.pillar.shortTitle,
            "第 \(entry.chapterCode) 节", masteryLevel.displayTitle
        ]
        if entry.hasEvolutionTip { components.append("含版本演进贴士") }
        if isFavorited { components.append("已收藏") }
        components.append(entry.card.oneLineMantra)
        return components.joined(separator: "，")
    }
}
