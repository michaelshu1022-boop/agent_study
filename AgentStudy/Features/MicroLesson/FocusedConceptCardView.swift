import SwiftUI

/// Full-width editorial concept card built around "Let the Layout Explain":
/// parses prose into scannable sub-headers, airy bullet/callout strips, inline
/// highlighted technical tokens, and numbered visual takeaway cards.
public struct FocusedConceptCardView: View {
    public enum SectionScope: Hashable, Sendable {
        case full
        case principlesOnly
        case takeawaysOnly
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var badgeTileSize: CGFloat = 30

    private let lesson: MicroLesson
    private let accentColor: Color
    private let scope: SectionScope

    public init(lesson: MicroLesson, accentColor: Color, scope: SectionScope = .full) {
        self.lesson = lesson
        self.accentColor = accentColor
        self.scope = scope
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let strokeWidth: CGFloat = differentiateWithoutColor ? 1.5 : 1

        if hasVisibleContent {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                if scope == .full || scope == .principlesOnly {
                    cardHeaderRow

                    if let framingLine = distinctPrerequisiteFraming {
                        prerequisiteFramingCallout(text: framingLine)
                    }

                    editorialBlocksStack
                }

                if scope == .full || scope == .takeawaysOnly {
                    if scope == .full, !resolvedKeyPoints.isEmpty {
                        Divider().overlay(SharedDesignTokens.borderHairline)
                    }

                    if let example = concreteExampleContent {
                        concreteExampleCallout(label: example.label, paragraphs: example.paragraphs)
                    }

                    if !resolvedKeyPoints.isEmpty {
                        keyPointsSection
                    }

                    if let tipText = resolvedTipText {
                        companionTipFooter(text: tipText)
                    }
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                shape
                    .fill(SharedDesignTokens.surfaceCard)
                    .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.18 : 0.05), radius: 10, x: 0, y: 4)
            }
            .overlay {
                shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: strokeWidth)
            }
        }
    }

    private var hasVisibleContent: Bool {
        switch scope {
        case .full, .principlesOnly:
            true
        case .takeawaysOnly:
            concreteExampleContent != nil || !resolvedKeyPoints.isEmpty || resolvedTipText != nil
        }
    }

    // MARK: - Header & Framing

    private var cardHeaderRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                headerTitleGroup; Spacer(minLength: SharedDesignTokens.Space.xs8); durationBadge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { headerTitleGroup; durationBadge }
        }
    }

    private var headerTitleGroup: some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            tinySymbolBadge
            Text(resolvedSectionTitle)
                .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tinySymbolBadge: some View {
        let tileShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let symbolName = lesson.hookBlock.sfSymbol.isEmpty ? "cpu" : lesson.hookBlock.sfSymbol
        return Image(systemName: symbolName)
            .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(accentColor)
            .frame(width: badgeTileSize, height: badgeTileSize)
            .background { ZStack { tileShape.fill(SharedDesignTokens.surfaceInset); tileShape.fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12)) } }
            .overlay { tileShape.strokeBorder(accentColor.opacity(0.28), lineWidth: 1) }
            .accessibilityHidden(true)
    }

    private var durationBadge: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "clock").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
            Text("约 \(lesson.estimatedMinutes) 分钟").font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkSecondary)
        }
        .lineLimit(1).fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
    }

    private func prerequisiteFramingCallout(text: String) -> some View {
        let stripShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(accentColor).frame(width: 3).accessibilityHidden(true)
            editorialMarkdownText(text)
                .font(SharedTypography.subheadline.weight(.medium)).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 10)
        .background { stripShape.fill(accentColor.opacity(colorScheme == .dark ? 0.12 : 0.05)) }
        .accessibilityElement(children: .combine)
    }

    // MARK: - Editorial Parsed Concept Blocks

    private var editorialBlocksStack: some View {
        let blocks = parsedEditorialBlocks
        return VStack(alignment: .leading, spacing: 20) {
            ForEach(Array(blocks.enumerated()), id: \.element.id) { idx, block in
                editorialBlockView(block)
                if idx < blocks.count - 1 {
                    Rectangle().fill(SharedDesignTokens.borderHairline.opacity(0.6)).frame(height: 1)
                }
            }
        }
    }

    private func editorialBlockView(_ block: EditorialParagraphBlock) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            if let heading = block.heading {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    RoundedRectangle(cornerRadius: 2, style: .continuous).fill(accentColor).frame(width: 3.5, height: 15).accessibilityHidden(true)
                    editorialMarkdownText(heading)
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            if let lead = block.leadText {
                editorialMarkdownText(lead)
                    .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(6.5).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !block.bullets.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(block.bullets) { item in editorialBulletRow(item) }
                }
            }
        }
    }

    @ViewBuilder
    private func editorialBulletRow(_ item: EditorialBulletItem) -> some View {
        if item.isCallout {
            let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "text.quote")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .padding(.top, 2)
                    .accessibilityHidden(true)

                editorialMarkdownText(item.body)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(5.5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, 10)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceInset)
                    shape.fill(accentColor.opacity(colorScheme == .dark ? 0.10 : 0.04))
                }
            }
            .overlay { shape.strokeBorder(accentColor.opacity(0.18), lineWidth: 1) }
        } else {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                bulletMarkerView(badge: item.badge)

                VStack(alignment: .leading, spacing: 3) {
                    if let lead = item.lead {
                        editorialMarkdownText(lead)
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    editorialMarkdownText(item.body)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(item.lead == nil ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        .lineSpacing(5.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.leading, 2)
        }
    }

    @ViewBuilder
    private func bulletMarkerView(badge: String?) -> some View {
        if let badge {
            let pillShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
            Text(badge)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(accentColor)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background { pillShape.fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.10)) }
                .accessibilityHidden(true)
        } else {
            Circle()
                .fill(accentColor.opacity(0.75))
                .frame(width: 6, height: 6)
                .padding(.top, 8)
                .accessibilityHidden(true)
        }
    }

    // MARK: - Concrete Example, Takeaway Cards & Engineering Tip

    private func concreteExampleCallout(label: String, paragraphs: [String]) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "text.book.closed.fill")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)
                Text(label)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(paragraphs.enumerated()), id: \.offset) { _, paragraph in
                    editorialMarkdownText(paragraph)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(5.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                shape.fill(accentColor.opacity(colorScheme == .dark ? 0.12 : 0.05))
            }
        }
        .overlay { shape.strokeBorder(accentColor.opacity(differentiateWithoutColor ? 0.5 : 0.22), lineWidth: 1) }
        .accessibilityElement(children: .combine)
    }

    private var keyPointsSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "list.bullet.rectangle.portrait.fill")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)
                Text("核心要点拆解")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(resolvedKeyPoints.enumerated()), id: \.offset) { index, point in
                    keyPointCard(number: index + 1, text: point)
                }
            }
        }
    }

    private func keyPointCard(number: Int, text: String) -> some View {
        let numberBadge = String(format: "%02d", number)
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let badgeShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let parsed = EditorialTextEngine.splitKeyPoint(text)

        return HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accentColor)
                .frame(width: 3)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    Text(numberBadge)
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(accentColor)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background { badgeShape.fill(accentColor.opacity(colorScheme == .dark ? 0.20 : 0.12)) }
                        .accessibilityHidden(true)

                    if let lead = parsed.lead {
                        editorialMarkdownText(lead)
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                editorialMarkdownText(parsed.body)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(parsed.lead == nil ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { cardShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("要点 \(number)：\(String(Self.parseEditorialInlineSpans(text).characters))")
    }

    private func companionTipFooter(text: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let tint = SharedDesignTokens.readableTerracotta(for: colorScheme)
        let title = hasAuthoredPandaTip ? "实践小贴士" : "工程避坑"

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Image(systemName: "lightbulb.fill")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background { Circle().fill(tint.opacity(colorScheme == .dark ? 0.22 : 0.14)) }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(tint)

                editorialMarkdownText(text)
                    .font(SharedTypography.subheadline.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                shape.fill(tint.opacity(colorScheme == .dark ? 0.14 : 0.07))
            }
        }
        .overlay { shape.strokeBorder(tint.opacity(differentiateWithoutColor ? 0.5 : 0.22), lineWidth: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)：\(String(Self.parseEditorialInlineSpans(text).characters))")
    }

    // MARK: - Inline Span Bridge & Resolved Data

    private func editorialMarkdownText(_ content: String) -> Text {
        Text(Self.parseEditorialInlineSpans(content, accentColor: accentColor))
    }

    internal static func parseEditorialInlineSpans(
        _ content: String,
        accentColor: Color = SharedDesignTokens.accentTerracotta
    ) -> AttributedString {
        EditorialTextEngine.parseInlineSpans(content, accentColor: accentColor)
    }

    private var parsedEditorialBlocks: [EditorialParagraphBlock] {
        resolvedParagraphs.enumerated().map { idx, paragraph in
            EditorialTextEngine.parseParagraph(paragraph, index: idx)
        }
    }

    private var resolvedSectionTitle: String {
        let trimmed = lesson.conceptBlock.sectionTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "核心原理" : trimmed
    }

    private var distinctPrerequisiteFraming: String? {
        guard let hookLine = lesson.conceptBlock.hookLine?.trimmingCharacters(in: .whitespacesAndNewlines),
              !hookLine.isEmpty else { return nil }
        let hookHeadline = lesson.hookBlock.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        guard hookLine != hookHeadline else { return nil }
        return hookLine
    }

    private var resolvedParagraphs: [String] {
        let authored = (lesson.conceptBlock.paragraphs ?? [])
            .flatMap { $0.components(separatedBy: "\n\n") }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let plainChunks = lesson.conceptBlock.plainExplanation
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        let authoredLength = authored.reduce(0) { $0 + $1.count }
        let plainLength = plainChunks.reduce(0) { $0 + $1.count }
        if plainLength > authoredLength + 40 { return plainChunks }
        if !authored.isEmpty { return authored }
        return lesson.conceptBlock.editorialParagraphs
    }

    private var concreteExampleContent: (label: String, paragraphs: [String])? {
        let hasVisual = !(lesson.conceptBlock.diagramSteps?.isEmpty ?? true) || lesson.conceptBlock.comparisonPair != nil
        guard hasVisual else { return nil }
        let summary = lesson.conceptBlock.humanViewSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !summary.isEmpty else { return nil }
        let rawLabel = lesson.conceptBlock.humanViewLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = rawLabel.isEmpty ? "具体场景" : "具体场景 · \(rawLabel)"
        let sentences = EditorialTextEngine.splitSentences(summary)
        return sentences.isEmpty ? nil : (label: label, paragraphs: sentences)
    }

    private var resolvedKeyPoints: [String] {
        let direct = lesson.conceptBlock.keyPoints
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if !direct.isEmpty { return direct }
        return lesson.vaultCard.productionChecklist
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(3)
            .map { $0 }
    }

    private var hasAuthoredPandaTip: Bool {
        if let tip = lesson.conceptBlock.pandaTip?.trimmingCharacters(in: .whitespacesAndNewlines), !tip.isEmpty {
            return true
        }
        return false
    }

    private var resolvedTipText: String? {
        if let tip = lesson.conceptBlock.pandaTip?.trimmingCharacters(in: .whitespacesAndNewlines), !tip.isEmpty {
            return tip
        }
        let mantra = lesson.vaultCard.oneLineMantra.trimmingCharacters(in: .whitespacesAndNewlines)
        return mantra.isEmpty ? nil : mantra
    }
}
