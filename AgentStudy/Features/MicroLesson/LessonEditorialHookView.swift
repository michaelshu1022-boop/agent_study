import SwiftUI

/// Full-width editorial opening card framing the lesson's intuition at the top of Step 1:
/// crisp icon badge, one punchy bold headline, and an airy 2-line setup (splitting longer
/// copy into a clean sub-callout with a left accent bar).
public struct LessonEditorialHookView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let lesson: MicroLesson
    private let accentColor: Color

    public init(lesson: MicroLesson, accentColor: Color) {
        self.lesson = lesson
        self.accentColor = accentColor
    }

    public var body: some View {
        editorialHookCard
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilitySummary)
    }

    private var editorialHookCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let washOpacity = colorScheme == .dark ? 0.12 : 0.04
        let borderOpacity = differentiateWithoutColor ? 0.55 : (colorScheme == .dark ? 0.32 : 0.22)
        let setup = splitHookBody

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            hookEyebrowBadge

            Text(leadHookText)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let lead = setup.lead {
                Text(EditorialTextEngine.parseInlineSpans(lead, accentColor: accentColor))
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(6)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }

            if let callout = setup.callout {
                hookSubCallout(callout)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(accentColor.opacity(washOpacity))
            }
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.16 : 0.04), radius: 8, x: 0, y: 3)
        }
        .overlay {
            shape.strokeBorder(accentColor.opacity(borderOpacity), lineWidth: differentiateWithoutColor ? 1.5 : 1)
        }
    }

    private var hookEyebrowBadge: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let symbol = lesson.hookBlock.sfSymbol.trimmingCharacters(in: .whitespacesAndNewlines)

        return HStack(spacing: 6) {
            Image(systemName: symbol.isEmpty ? "sparkles" : symbol)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(accentColor)
                .accessibilityHidden(true)

            Text("先抓直觉")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(accentColor)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .background { pillShape.fill(SharedDesignTokens.canvasPrimary) }
        .overlay { pillShape.strokeBorder(accentColor.opacity(colorScheme == .dark ? 0.38 : 0.30), lineWidth: 1) }
    }

    private func hookSubCallout(_ text: String) -> some View {
        let stripShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accentColor)
                .frame(width: 3)
                .accessibilityHidden(true)

            Text(EditorialTextEngine.parseInlineSpans(text, accentColor: accentColor))
                .font(SharedTypography.subheadline.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            stripShape.fill(SharedDesignTokens.surfaceCard.opacity(colorScheme == .dark ? 0.72 : 0.94))
        }
        .overlay {
            stripShape.strokeBorder(accentColor.opacity(0.22), lineWidth: 1)
        }
    }

    private var leadHookText: String {
        let headline = lesson.hookBlock.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        if !headline.isEmpty { return headline }
        if let authored = lesson.conceptBlock.hookLine?.trimmingCharacters(in: .whitespacesAndNewlines), !authored.isEmpty {
            return authored
        }
        return lesson.title
    }

    private var splitHookBody: (lead: String?, callout: String?) {
        let trimmed = lesson.hookBlock.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != leadHookText else { return (nil, nil) }
        let sentences = EditorialTextEngine.splitSentences(trimmed)
        guard sentences.count >= 2 else { return (trimmed, nil) }
        let lead = sentences[0]
        let rest = sentences.dropFirst().joined(separator: "")
        return rest.isEmpty ? (lead, nil) : (lead, rest)
    }

    private var accessibilitySummary: String {
        let trimmed = lesson.hookBlock.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != leadHookText else { return "本课重点：\(leadHookText)" }
        let plain = String(EditorialTextEngine.parseInlineSpans(trimmed, accentColor: accentColor).characters)
        return "本课重点：\(leadHookText)。\(plain)"
    }
}

// MARK: - Deterministic Editorial Text & Span Engine

internal struct EditorialBulletItem: Identifiable, Hashable, Sendable {
    let id: Int
    let badge: String?
    let lead: String?
    let body: String
    let isCallout: Bool
}

internal struct EditorialParagraphBlock: Identifiable, Hashable, Sendable {
    let id: Int
    let heading: String?
    let leadText: String?
    let bullets: [EditorialBulletItem]
}

internal struct EditorialSummaryPoint: Identifiable, Hashable, Sendable {
    let id: Int
    let lead: String?
    let body: String
}

internal enum EditorialTextEngine: Sendable {
    static func parseParagraph(_ raw: String, index: Int) -> EditorialParagraphBlock {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let extracted = extractLeadingHeading(from: trimmed)
        let body = extracted.body

        if let enumerated = splitEnumeratedItems(in: body) {
            return EditorialParagraphBlock(id: index, heading: extracted.heading, leadText: enumerated.lead, bullets: enumerated.items)
        }

        if let semicolonSplit = splitSemicolonClauses(in: body) {
            return EditorialParagraphBlock(id: index, heading: extracted.heading, leadText: semicolonSplit.lead, bullets: semicolonSplit.items)
        }

        if body.count > 75 {
            let sentences = mergeTinyFragments(splitSentences(body))
            if sentences.count >= 2 {
                let lead = sentences[0]
                let items = sentences.dropFirst().enumerated().map { offset, sent in
                    let isExample = startsWithExampleCue(sent)
                    let parts = isExample ? (lead: nil as String?, body: sent) : splitLeadAndBody(sent, maxLeadLength: 20)
                    return EditorialBulletItem(
                        id: offset,
                        badge: nil,
                        lead: parts.lead,
                        body: parts.body,
                        isCallout: isExample
                    )
                }
                return EditorialParagraphBlock(id: index, heading: extracted.heading, leadText: lead, bullets: items)
            }
        }

        return EditorialParagraphBlock(
            id: index,
            heading: extracted.heading,
            leadText: body.isEmpty ? nil : body,
            bullets: []
        )
    }

    static func splitSummaryBreakdown(_ raw: String) -> [EditorialSummaryPoint] {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty else { return [] }

        if cleaned.contains("【") && cleaned.contains("】") {
            let segments = cleaned
                .replacingOccurrences(of: "【", with: "\n【")
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if segments.count >= 2 {
                return segments.prefix(3).enumerated().map { idx, seg in
                    if seg.hasPrefix("【"), let close = seg.firstIndex(of: "】") {
                        let tag = String(seg[seg.index(after: seg.startIndex)..<close])
                        let rest = String(seg[seg.index(after: close)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                        return EditorialSummaryPoint(id: idx, lead: tag, body: rest.isEmpty ? seg : rest)
                    }
                    let split = splitLeadAndBody(seg, maxLeadLength: 22)
                    return EditorialSummaryPoint(id: idx, lead: split.lead, body: split.body)
                }
            }
        }

        let rawUnits = splitSentences(cleaned).flatMap { sentence -> [String] in
            let parts = splitTopLevel(sentence, delimiter: "；")
            return parts.count >= 2 ? parts : [sentence]
        }
        var chunks = mergeTinyFragments(rawUnits)
        while chunks.count > 3 {
            let last = chunks.removeLast()
            chunks[chunks.count - 1] = chunks[chunks.count - 1] + last
        }

        return chunks.enumerated().map { idx, chunk in
            let split = splitLeadAndBody(chunk, maxLeadLength: 20)
            return EditorialSummaryPoint(id: idx, lead: split.lead, body: split.body)
        }
    }

    static func splitKeyPoint(_ raw: String) -> (lead: String?, body: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let heading = extractLeadingHeading(from: trimmed)
        if let lead = heading.heading, !heading.body.isEmpty {
            return (lead, heading.body)
        }
        return splitLeadAndBody(trimmed, maxLeadLength: 26)
    }

    static func splitSentences(_ text: String) -> [String] {
        let terminators: Set<Character> = ["。", "！", "？"]
        let closers: Set<Character> = ["”", "」", "』", "）", ")"]
        let chars = Array(text)
        var results: [String] = []
        var buffer = ""
        var inBacktick = false

        for i in chars.indices {
            let ch = chars[i]
            if ch == "`" { inBacktick.toggle() }
            buffer.append(ch)
            guard !inBacktick else { continue }
            let hitPunct = terminators.contains(ch) && (i + 1 >= chars.count || !closers.contains(chars[i + 1]))
            let hitCloser = closers.contains(ch) && i > 0 && terminators.contains(chars[i - 1])
            if hitPunct || hitCloser {
                let candidate = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if !candidate.isEmpty { results.append(candidate) }
                buffer.removeAll(keepingCapacity: true)
            }
        }
        let remainder = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !remainder.isEmpty { results.append(remainder) }
        return results.isEmpty ? [text] : results
    }

    static func parseInlineSpans(_ content: String, accentColor: Color) -> AttributedString {
        EditorialSpanHighlighter.parseInlineSpans(content, accentColor: accentColor)
    }

    // MARK: - Private Structural Helpers

    private static func extractLeadingHeading(from text: String) -> (heading: String?, body: String) {
        if text.hasPrefix("**"),
           let innerStart = text.index(text.startIndex, offsetBy: 2, limitedBy: text.endIndex),
           let closeRange = text.range(of: "**", range: innerStart..<text.endIndex) {
            let inner = String(text[innerStart..<closeRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !inner.isEmpty && inner.count <= 42 {
                var rest = String(text[closeRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                let hadLeadingSep = rest.hasPrefix("：") || rest.hasPrefix(":") || rest.hasPrefix("。")
                if hadLeadingSep {
                    rest = String(rest.dropFirst()).trimmingCharacters(in: .whitespacesAndNewlines)
                }
                let endsAsTitle = inner.hasSuffix("？") || inner.hasSuffix("！") || inner.hasSuffix("：") || inner.hasSuffix(":")
                if (hadLeadingSep || endsAsTitle), !rest.isEmpty {
                    let cleanHeading = stripMarkdown(inner).trimmingCharacters(in: CharacterSet(charactersIn: "：:"))
                    return (cleanHeading, rest)
                }
            }
        }
        if let split = splitAtColon(text, maxPrefixLength: 28) {
            return (stripMarkdown(split.lead), split.body)
        }
        return (nil, text)
    }

    private static func splitEnumeratedItems(in text: String) -> (lead: String?, items: [EditorialBulletItem])? {
        let markerSets: [[String]] = [
            ["①", "②", "③", "④", "⑤"],
            ["第一，", "第二，", "第三，", "第四，", "第五，"],
            ["第一、", "第二、", "第三、", "第四、"],
            ["第 1 步", "第 2 步", "第 3 步", "第 4 步", "第 5 步"],
            ["第 1 次", "第 2 次", "第 3 次", "第 4 次"],
            ["1. ", "2. ", "3. ", "4. "]
        ]
        for markers in markerSets {
            guard markers.count >= 2, text.contains(markers[0]), text.contains(markers[1]) else { continue }
            var positions: [(range: Range<String.Index>, badge: String)] = []
            var searchStart = text.startIndex
            for (idx, marker) in markers.enumerated() {
                if let range = text.range(of: marker, range: searchStart..<text.endIndex) {
                    positions.append((range, String(format: "%02d", idx + 1)))
                    searchStart = range.upperBound
                }
            }
            guard positions.count >= 2 else { continue }
            let prefix = String(text[..<positions[0].range.lowerBound])
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "：:—-"))
            let items: [EditorialBulletItem] = positions.enumerated().map { idx, entry in
                let sliceEnd = idx + 1 < positions.count ? positions[idx + 1].range.lowerBound : text.endIndex
                let rawBody = String(text[entry.range.upperBound..<sliceEnd])
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .trimmingCharacters(in: CharacterSet(charactersIn: "，,：:；;"))
                let split = splitLeadAndBody(rawBody, maxLeadLength: 22)
                return EditorialBulletItem(id: idx, badge: entry.badge, lead: split.lead, body: split.body, isCallout: false)
            }
            return (prefix.isEmpty ? nil : prefix, items)
        }
        return nil
    }

    private static func splitSemicolonClauses(in text: String) -> (lead: String?, items: [EditorialBulletItem])? {
        let clauses = splitTopLevel(text, delimiter: "；")
        guard clauses.count >= 2 else { return nil }
        var lead: String?
        var remaining = clauses
        if let first = remaining.first, let dotIdx = first.lastIndex(of: "。") {
            let before = String(first[...dotIdx]).trimmingCharacters(in: .whitespacesAndNewlines)
            let after = String(first[first.index(after: dotIdx)...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !before.isEmpty && after.count >= 8 {
                lead = before
                remaining[0] = after
            }
        }
        let items = remaining.enumerated().map { idx, clause -> EditorialBulletItem in
            let isExample = startsWithExampleCue(clause)
            let parts = isExample ? (lead: nil as String?, body: clause) : splitLeadAndBody(clause, maxLeadLength: 20)
            return EditorialBulletItem(id: idx, badge: nil, lead: parts.lead, body: parts.body, isCallout: isExample)
        }
        return (lead, items)
    }

    private static func splitLeadAndBody(_ text: String, maxLeadLength: Int) -> (lead: String?, body: String) {
        if let colonSplit = splitAtColon(text, maxPrefixLength: maxLeadLength) {
            return (stripMarkdown(colonSplit.lead), colonSplit.body)
        }
        return (nil, text)
    }

    private static func splitAtColon(_ text: String, maxPrefixLength: Int) -> (lead: String, body: String)? {
        let chars = Array(text)
        var inBacktick = false
        var parenDepth = 0
        for (i, ch) in chars.enumerated() {
            if ch == "`" { inBacktick.toggle() }
            else if ch == "(" || ch == "（" { parenDepth += 1 }
            else if ch == ")" || ch == "）" { parenDepth = max(0, parenDepth - 1) }
            else if !inBacktick && parenDepth == 0 && (ch == "：" || ch == ":") {
                let prefix = String(chars[..<i]).trimmingCharacters(in: .whitespacesAndNewlines)
                let rest = String(chars[(i + 1)...]).trimmingCharacters(in: .whitespacesAndNewlines)
                let strippedLen = stripMarkdown(prefix).count
                if strippedLen >= 2 && strippedLen <= maxPrefixLength && !rest.isEmpty {
                    if ch == ":" && rest.hasPrefix("//") { continue }
                    return (prefix, rest)
                }
                return nil
            }
        }
        return nil
    }

    private static func splitTopLevel(_ text: String, delimiter: Character) -> [String] {
        let chars = Array(text)
        var parts: [String] = []
        var buffer = ""
        var inBacktick = false
        var parenDepth = 0
        for ch in chars {
            if ch == "`" { inBacktick.toggle() }
            else if ch == "(" || ch == "（" { parenDepth += 1 }
            else if ch == ")" || ch == "）" { parenDepth = max(0, parenDepth - 1) }
            if ch == delimiter && !inBacktick && parenDepth == 0 {
                let trimmed = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { parts.append(trimmed) }
                buffer.removeAll(keepingCapacity: true)
            } else {
                buffer.append(ch)
            }
        }
        let rem = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rem.isEmpty { parts.append(rem) }
        return parts
    }

    private static func mergeTinyFragments(_ items: [String]) -> [String] {
        var merged: [String] = []
        for item in items {
            if item.count < 18, !merged.isEmpty { merged[merged.count - 1] += item }
            else { merged.append(item) }
        }
        return merged
    }

    private static func startsWithExampleCue(_ text: String) -> Bool {
        ["例如", "比如", "举例", "举个例子", "比如：", "例如："].contains { text.hasPrefix($0) }
    }

    private static func stripMarkdown(_ text: String) -> String {
        text.replacingOccurrences(of: "**", with: "")
            .replacingOccurrences(of: "`", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
