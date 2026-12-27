import SwiftUI

/// Bidirectional knowledge links strip surfacing related chapters (strictly respecting
/// Fog-of-War unit locks), related knowledge cards, and related personal notes.
public struct KnowledgeLinksStripView: View {
    private let bundle: KnowledgeLinkBundle
    private let appState: AppStateStore
    private let onSelectCard: @MainActor (VaultCardCatalogEntry) -> Void
    private let onSelectNote: @MainActor (PersonalNote) -> Void
    private let onSelectChapter: (@MainActor (ChapterIndexEntry) -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    public init(
        bundle: KnowledgeLinkBundle,
        appState: AppStateStore,
        onSelectCard: @escaping @MainActor (VaultCardCatalogEntry) -> Void,
        onSelectNote: @escaping @MainActor (PersonalNote) -> Void,
        onSelectChapter: (@MainActor (ChapterIndexEntry) -> Void)? = nil
    ) {
        self.bundle = bundle
        self.appState = appState
        self.onSelectCard = onSelectCard
        self.onSelectNote = onSelectNote
        self.onSelectChapter = onSelectChapter
    }

    public var body: some View {
        if !bundle.isEmpty {
            CraftSurfaceCardView(isInset: false) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    headerRow
                    if !bundle.relatedChapters.isEmpty {
                        chaptersGroup
                    }
                    if !bundle.relatedCards.isEmpty {
                        cardsGroup
                    }
                    if !bundle.relatedNotes.isEmpty {
                        notesGroup
                    }
                }
            }
        }
    }

    private var headerRow: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text("双向知识关联")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            SemanticStatusBadgeView(
                label: "\(bundle.totalCount) 项",
                tone: .neutral,
                systemImage: "link"
            )
        }
    }

    private var chaptersGroup: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            sectionCaption("关联课程")
            ScrollView(.horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(bundle.relatedChapters) { chapter in
                        chapterLinkChip(chapter)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var cardsGroup: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            sectionCaption("关联知识卡")
            ScrollView(.horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(bundle.relatedCards) { card in
                        cardLinkChip(card)
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var notesGroup: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            sectionCaption("关联个人笔记")
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(bundle.relatedNotes) { note in
                    noteLinkRow(note)
                }
            }
        }
    }

    private func sectionCaption(_ title: String) -> some View {
        Text(title)
            .font(SharedTypography.footnote.weight(.medium))
            .foregroundStyle(SharedDesignTokens.inkSecondary)
    }

    private func chapterLinkChip(_ chapter: ChapterIndexEntry) -> some View {
        let isUnlocked = appState.isPillarUnlocked(chapter.pillar)
        let palette = SharedDesignTokens.spacePalette(for: chapter.pillar.rawValue)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let symbolName = isUnlocked ? "book.closed.fill" : "lock.fill"
        let iconColor = isUnlocked ? palette.accent : SharedDesignTokens.inkSecondary
        let borderColor = isUnlocked ? palette.accent.opacity(differentiateWithoutColor ? 0.85 : 0.45) : SharedDesignTokens.borderHairline

        return Button {
            if let onSelectChapter {
                onSelectChapter(chapter)
            } else {
                appState.openChapterRespectingLock(chapter)
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(iconColor)
                    .accessibilityHidden(true)

                Text("第 \(chapter.code) 课 · \(chapter.title)")
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)

                if !isUnlocked {
                    Text("待解锁")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { shape.strokeBorder(borderColor, lineWidth: differentiateWithoutColor ? 1.5 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isUnlocked ? "打开第 \(chapter.code) 课 \(chapter.title)" : "第 \(chapter.code) 课 \(chapter.title)，尚未解锁")
        .accessibilityHint(isUnlocked ? "轻点前往该课程" : "轻点前往课程路线查看解锁条件")
    }

    private func cardLinkChip(_ entry: VaultCardCatalogEntry) -> some View {
        let badgeColor = PathUnitVisualPalette.palette(for: entry.pillar)
            .readableForeground(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button {
            onSelectCard(entry)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(entry.card.formattedNumber)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(badgeColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)

                Text(entry.card.title)
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)

                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("查看关联知识卡 \(entry.card.formattedNumber) \(entry.card.title)")
    }

    private func noteLinkRow(_ note: PersonalNote) -> some View {
        let accent = note.linkedPillar.map { SharedDesignTokens.spacePalette(for: $0.rawValue).accent }
            ?? SharedDesignTokens.accentTerracotta
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button {
            onSelectNote(note)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "note.text")
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(note.displayTitle)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)

                    if !note.plainTextSummary.isEmpty {
                        Text(note.plainTextSummary)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("打开关联笔记 \(note.displayTitle)")
    }
}
