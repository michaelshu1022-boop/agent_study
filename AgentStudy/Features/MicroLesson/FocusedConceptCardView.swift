import SwiftUI

/// Full-width Duolingo × Craft editorial concept card displaying breathing Markdown
/// paragraphs, scannable numbered key points, and a warm companion engineering tip.
public struct FocusedConceptCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var badgeTileSize: CGFloat = 30

    private let lesson: MicroLesson
    private let accentColor: Color

    public init(lesson: MicroLesson, accentColor: Color) {
        self.lesson = lesson
        self.accentColor = accentColor
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let strokeWidth: CGFloat = differentiateWithoutColor ? 1.5 : 1

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            cardHeaderRow

            if let framingLine = distinctPrerequisiteFraming {
                prerequisiteFramingCallout(text: framingLine)
            }

            editorialParagraphsStack

            if let example = concreteExampleContent {
                concreteExampleCallout(label: example.label, paragraphs: example.paragraphs)
            }

            if !resolvedKeyPoints.isEmpty {
                Divider()
                    .overlay(SharedDesignTokens.borderHairline)

                keyPointsSection
            }

            if let tipText = resolvedTipText {
                companionTipFooter(text: tipText)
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

    private var cardHeaderRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                headerTitleGroup
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                durationBadge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                headerTitleGroup
                durationBadge
            }
        }
    }

    private var headerTitleGroup: some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            tinySymbolBadge

            Text(resolvedSectionTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var tinySymbolBadge: some View {
        let tileShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let symbolName = lesson.hookBlock.sfSymbol.isEmpty ? "cpu" : lesson.hookBlock.sfSymbol

        return Image(systemName: symbolName)
            .font(SharedTypography.footnote.weight(.semibold))
            .foregroundStyle(accentColor)
            .frame(width: badgeTileSize, height: badgeTileSize)
            .background {
                ZStack {
                    tileShape.fill(SharedDesignTokens.surfaceInset)
                    tileShape.fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.12))
                }
            }
            .overlay {
                tileShape.strokeBorder(accentColor.opacity(0.28), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }

    private var durationBadge: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "clock")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)
            Text("约 \(lesson.estimatedMinutes) 分钟")
                .font(SharedTypography.footnote.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
        .lineLimit(1)
        .fixedSize(horizontal: true, vertical: false)
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
    }

    private func prerequisiteFramingCallout(text: String) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accentColor)
                .frame(width: 3)
                .accessibilityHidden(true)

            editorialMarkdownText(text)
                .font(SharedTypography.subheadline.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var editorialParagraphsStack: some View {
        VStack(alignment: .leading, spacing: 15) {
            ForEach(Array(resolvedParagraphs.enumerated()), id: \.offset) { _, paragraph in
                editorialMarkdownText(paragraph)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(7)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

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
        .overlay {
            shape.strokeBorder(accentColor.opacity(differentiateWithoutColor ? 0.5 : 0.22), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
    }

    private var keyPointsSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "list.bullet.rectangle.portrait.fill")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)
                Text("核心要点")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(resolvedKeyPoints.enumerated()), id: \.offset) { index, point in
                    keyPointRow(number: index + 1, text: point)
                }
            }
        }
    }

    private func keyPointRow(number: Int, text: String) -> some View {
        let numberBadge = String(format: "%02d", number)
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Text(numberBadge)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(accentColor)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.vertical, 3)
                .background { badgeShape.fill(accentColor.opacity(colorScheme == .dark ? 0.18 : 0.11)) }
                .overlay { badgeShape.strokeBorder(accentColor.opacity(0.26), lineWidth: 1) }
                .accessibilityHidden(true)

            editorialMarkdownText(text)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("要点 \(number)：\(String(Self.parseEditorialInlineSpans(text).characters))")
    }

    private func companionTipFooter(text: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let tint = SharedDesignTokens.accentTerracotta
        let title = hasAuthoredPandaTip ? "实践小贴士" : "工程避坑"

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                PandaMascotView(pose: .avatar, size: 28, animated: false)
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(tint)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            editorialMarkdownText(text)
                .font(SharedTypography.subheadline.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                shape.fill(tint.opacity(colorScheme == .dark ? 0.14 : 0.07))
            }
        }
        .overlay {
            shape.strokeBorder(tint.opacity(differentiateWithoutColor ? 0.5 : 0.22), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title)：\(String(Self.parseEditorialInlineSpans(text).characters))")
    }

    private func editorialMarkdownText(_ content: String) -> Text {
        Text(Self.parseEditorialInlineSpans(content))
    }

    internal static func parseEditorialInlineSpans(_ content: String) -> AttributedString {
        guard content.contains("**") || content.contains("`") else {
            return AttributedString(content)
        }
        var result = AttributedString()
        var cursor = content.startIndex
        let end = content.endIndex

        while cursor < end {
            if content[cursor...].hasPrefix("**"),
               let contentStart = content.index(cursor, offsetBy: 2, limitedBy: end),
               let closeRange = content.range(of: "**", range: contentStart..<end) {
                let inner = content[contentStart..<closeRange.lowerBound]
                if !inner.isEmpty {
                    result.append(parseBoldSegment(String(inner)))
                    cursor = closeRange.upperBound
                    continue
                }
            }
            if content[cursor] == "`",
               let contentStart = content.index(cursor, offsetBy: 1, limitedBy: end),
               let closeIdx = content[contentStart..<end].firstIndex(of: "`") {
                let inner = content[contentStart..<closeIdx]
                if !inner.isEmpty {
                    var codeRun = AttributedString(String(inner))
                    codeRun.inlinePresentationIntent = .code
                    result.append(codeRun)
                    cursor = content.index(after: closeIdx)
                    continue
                }
            }
            let nextStop = nextSpanDelimiter(in: content, after: content.index(after: cursor))
            result.append(AttributedString(String(content[cursor..<nextStop])))
            cursor = nextStop
        }
        return result
    }

    private static func parseBoldSegment(_ inner: String) -> AttributedString {
        guard inner.contains("`") else {
            var boldRun = AttributedString(inner)
            boldRun.inlinePresentationIntent = .stronglyEmphasized
            return boldRun
        }
        var result = AttributedString()
        var cursor = inner.startIndex
        let end = inner.endIndex

        while cursor < end {
            if inner[cursor] == "`",
               let codeStart = inner.index(cursor, offsetBy: 1, limitedBy: end),
               let closeIdx = inner[codeStart..<end].firstIndex(of: "`") {
                let codeSlice = inner[codeStart..<closeIdx]
                if !codeSlice.isEmpty {
                    var codeRun = AttributedString(String(codeSlice))
                    codeRun.inlinePresentationIntent = [.stronglyEmphasized, .code]
                    result.append(codeRun)
                    cursor = inner.index(after: closeIdx)
                    continue
                }
            }
            let nextTick = inner[inner.index(after: cursor)..<end].firstIndex(of: "`") ?? end
            var textRun = AttributedString(String(inner[cursor..<nextTick]))
            textRun.inlinePresentationIntent = .stronglyEmphasized
            result.append(textRun)
            cursor = nextTick
        }
        return result
    }

    private static func nextSpanDelimiter(in text: String, after start: String.Index) -> String.Index {
        let end = text.endIndex
        var idx = start
        while idx < end {
            if text[idx] == "`" || text[idx...].hasPrefix("**") {
                return idx
            }
            idx = text.index(after: idx)
        }
        return end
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
        if plainLength > authoredLength + 40 {
            return plainChunks
        }
        if !authored.isEmpty {
            return authored
        }
        return lesson.conceptBlock.editorialParagraphs
    }

    private var concreteExampleContent: (label: String, paragraphs: [String])? {
        let hasVisualDiagramOrComparison = !(lesson.conceptBlock.diagramSteps?.isEmpty ?? true)
            || lesson.conceptBlock.comparisonPair != nil
        guard hasVisualDiagramOrComparison else { return nil }
        let summary = lesson.conceptBlock.humanViewSummary.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !summary.isEmpty else { return nil }
        let rawLabel = lesson.conceptBlock.humanViewLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let label = rawLabel.isEmpty ? "具体场景" : "具体场景 · \(rawLabel)"
        let paragraphs = summary
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !paragraphs.isEmpty else { return nil }
        return (label: label, paragraphs: paragraphs)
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
        if let tip = lesson.conceptBlock.pandaTip?.trimmingCharacters(in: .whitespacesAndNewlines),
           !tip.isEmpty {
            return true
        }
        return false
    }

    private var resolvedTipText: String? {
        if let tip = lesson.conceptBlock.pandaTip?.trimmingCharacters(in: .whitespacesAndNewlines),
           !tip.isEmpty {
            return tip
        }
        let mantra = lesson.vaultCard.oneLineMantra.trimmingCharacters(in: .whitespacesAndNewlines)
        return mantra.isEmpty ? nil : mantra
    }
}
