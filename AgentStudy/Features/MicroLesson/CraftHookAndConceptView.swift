import SwiftUI

/// Renders the focused concept + dark code example (Step 1) and the lightweight
/// single-question pacing check (Step 2) of the Duolingo-style micro-lesson flow.
public struct CraftHookAndConceptView: View {
    public enum DisplayMode: Hashable, Sendable {
        case all
        case conceptOnly
        case quickCheckOnly
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var optionBadgeSize: CGFloat = 28

    private let lesson: MicroLesson
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let selectedQuickCheckIndex: Int?
    private let displayMode: DisplayMode
    private let isQuickCheckLocked: Bool
    private let onSelectQuickCheck: @MainActor (Int) -> Void
    private let onResetQuickCheck: @MainActor () -> Void
    private let onRunCodePreview: (@MainActor () -> Void)?

    public init(
        lesson: MicroLesson,
        palette: SharedDesignTokens.WorldSpacePalette,
        selectedQuickCheckIndex: Int?,
        displayMode: DisplayMode = .all,
        isQuickCheckLocked: Bool = false,
        onSelectQuickCheck: @escaping @MainActor (Int) -> Void,
        onResetQuickCheck: @escaping @MainActor () -> Void = {},
        onRunCodePreview: (@MainActor () -> Void)? = nil
    ) {
        self.lesson = lesson
        self.palette = palette
        self.selectedQuickCheckIndex = selectedQuickCheckIndex
        self.displayMode = displayMode
        self.isQuickCheckLocked = isQuickCheckLocked
        self.onSelectQuickCheck = onSelectQuickCheck
        self.onResetQuickCheck = onResetQuickCheck
        self.onRunCodePreview = onRunCodePreview
    }

    private var unitReadableAccent: Color {
        PathUnitVisualPalette.palette(for: lesson.pillar).readableForeground(for: colorScheme)
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            if displayMode == .all || displayMode == .conceptOnly {
                LessonEditorialHookView(lesson: lesson, accentColor: unitReadableAccent)
                FocusedConceptCardView(lesson: lesson, accentColor: unitReadableAccent, scope: .principlesOnly)
                LessonMiniDiagramCardView(lesson: lesson, accentColor: unitReadableAccent)
                FocusedConceptCardView(lesson: lesson, accentColor: unitReadableAccent, scope: .takeawaysOnly)
                InteractiveDarkCodeCardView(
                    example: lesson.resolvedCodeExample,
                    accentColor: palette.accent,
                    onRunPreview: onRunCodePreview
                )
            }
            if displayMode == .all || displayMode == .quickCheckOnly {
                quickCheckSection
            }
        }
    }

    private var quickCheckDisplayOrder: [Int] {
        LessonExerciseRandomizer.quickCheckDisplayOrder(for: lesson)
    }

    private var quickCheckSection: some View {
        let quickCheck = lesson.quickCheck
        let expectedCorrectIndex = quickCheck.correctIndex
        let displayOrder = quickCheckDisplayOrder
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            quickCheckHeader

            Text(cleanedQuickCheckPrompt)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(displayOrder.enumerated()), id: \.offset) { displayIndex, originalIndex in
                    quickCheckOptionButton(
                        displayIndex: displayIndex,
                        originalIndex: originalIndex,
                        text: quickCheck.options[originalIndex]
                    )
                }
            }

            if selectedQuickCheckIndex != nil {
                quickCheckExplanationWell
                    .transition(.opacity)
            }
        }
        .appSensoryFeedback(trigger: selectedQuickCheckIndex) { _, newValue in
            guard let newValue else { return nil }
            return newValue == expectedCorrectIndex ? .success : .warning
        }
    }

    private var quickCheckHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                quickCheckStatusBadge
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                quickCheckHelperCaption
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                quickCheckStatusBadge
                quickCheckHelperCaption
            }
        }
    }

    private var quickCheckStatusBadge: some View {
        let isAnswered = selectedQuickCheckIndex != nil
        let isCorrect = selectedQuickCheckIndex == lesson.quickCheck.correctIndex
        let label = !isAnswered ? "快速自测" : (isCorrect ? "回答正确" : "先记下这个直觉")
        let tone: SemanticStatusTone = !isAnswered ? .accent(palette.accent) : (isCorrect ? .verified : .warning)
        let symbol = !isAnswered ? "questionmark.circle.fill" : (isCorrect ? "checkmark.circle.fill" : "lightbulb.fill")
        return SemanticStatusBadgeView(label: label, tone: tone, systemImage: symbol)
    }

    private var quickCheckHelperCaption: some View {
        Text("答错不扣分，选出你认为最合理的一项")
            .font(SharedTypography.footnote)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
    }

    private func quickCheckOptionButton(displayIndex: Int, originalIndex: Int, text: String) -> some View {
        let isSelected = selectedQuickCheckIndex == originalIndex
        let isAnswered = selectedQuickCheckIndex != nil
        let isCorrectOption = originalIndex == lesson.quickCheck.correctIndex
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeColor = optionBorderColor(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
        let fillColor = optionFillColor(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
        let strokeWidth: CGFloat = (isSelected || (isAnswered && isCorrectOption))
            ? (differentiateWithoutColor ? 2.5 : 2)
            : 1.5

        return Button {
            guard !isQuickCheckLocked else { return }
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onSelectQuickCheck(originalIndex)
            }
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                optionLetterBadge(
                    letter: optionLetter(for: displayIndex),
                    isHighlighted: isSelected || (isAnswered && isCorrectOption),
                    tint: strokeColor
                )
                Text(text)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                optionTrailingIndicator(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
            .background { shape.fill(fillColor) }
            .overlay { shape.strokeBorder(strokeColor, lineWidth: strokeWidth) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isQuickCheckLocked)
        .accessibilityLabel("选项 \(optionLetter(for: displayIndex))：\(text)")
        .accessibilityValue(optionAccessibilityValue(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func optionLetterBadge(letter: String, isHighlighted: Bool, tint: Color) -> some View {
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Text(letter)
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(isHighlighted ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
            .padding(.horizontal, SharedDesignTokens.Space.xxs4)
            .frame(minWidth: optionBadgeSize, minHeight: optionBadgeSize)
            .background {
                ZStack {
                    badgeShape.fill(SharedDesignTokens.surfaceCard)
                    if isHighlighted { badgeShape.fill(tint.opacity(0.12)) }
                }
            }
            .overlay { badgeShape.strokeBorder(isHighlighted ? tint : SharedDesignTokens.borderHairline, lineWidth: isHighlighted ? 1.5 : 1) }
            .accessibilityHidden(true)
    }

    private func optionTrailingIndicator(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> some View {
        let showsCheck = isAnswered && isCorrectOption
        let showsWrong = isAnswered && isSelected && !isCorrectOption
        let symbolName = showsCheck ? "checkmark.circle.fill" : (showsWrong ? "xmark.circle.fill" : "circle")
        let tint = showsCheck ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
        return Image(systemName: symbolName)
            .font(SharedTypography.cardTitle)
            .foregroundStyle(tint)
            .opacity(showsCheck || showsWrong ? 1 : 0)
            .accessibilityHidden(true)
    }

    private var quickCheckExplanationWell: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isCorrect = selectedQuickCheckIndex == lesson.quickCheck.correctIndex
        let accent = isCorrect ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
        let displayedCorrectPos = LessonExerciseRandomizer.displayedQuickCheckCorrectIndex(for: lesson)
        let correctLetter = optionLetter(for: displayedCorrectPos)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "lightbulb.fill")
                        .font(SharedTypography.footnote).foregroundStyle(accent).accessibilityHidden(true)
                    Text(isCorrect ? "回答正确" : "先记下这个直觉 · 正确选项 \(correctLetter)")
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if !isCorrect {
                    Button {
                        guard !isQuickCheckLocked else { return }
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onResetQuickCheck() }
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.xxs4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(unitReadableAccent).accessibilityHidden(true)
                            Text("重选").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.xs8)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .disabled(isQuickCheckLocked)
                }
            }
            Text(FocusedConceptCardView.parseEditorialInlineSpans(lesson.quickCheck.explanation, accentColor: unitReadableAccent))
                .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5).fixedSize(horizontal: false, vertical: true)
            if !isCorrect {
                Text("答错没关系，已悄悄加入本课末尾的「错题回炉」。直接点下方「继续」即可往前走。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(accent.opacity(0.08)) } }
        .overlay { shape.strokeBorder(accent.opacity(0.45), lineWidth: 1.5) }
    }

    private var cleanedQuickCheckPrompt: String {
        let prompt = lesson.quickCheck.prompt
        for prefix in ["20 秒直觉快检：", "20秒直觉快检：", "20 秒直觉快检: ", "快速自测：", "快速自测: "] where prompt.hasPrefix(prefix) {
            return String(prompt.dropFirst(prefix.count))
        }
        return prompt
    }

    private func optionLetter(for index: Int) -> String {
        let letters = ["A", "B", "C", "D", "E", "F"]
        return letters.indices.contains(index) ? letters[index] : "\(index + 1)"
    }

    private func optionBorderColor(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> Color {
        if isAnswered && isCorrectOption { return SharedDesignTokens.statusVerified }
        if isAnswered && isSelected && !isCorrectOption { return SharedDesignTokens.statusFault }
        return isSelected ? palette.accent : SharedDesignTokens.borderHairline
    }

    private func optionFillColor(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> Color {
        if isAnswered && isCorrectOption { return SharedDesignTokens.statusVerified.opacity(0.10) }
        if isAnswered && isSelected && !isCorrectOption { return SharedDesignTokens.statusFault.opacity(0.10) }
        return SharedDesignTokens.surfaceCard
    }

    private func optionAccessibilityValue(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> String {
        if !isAnswered { return "未作答" }
        if isSelected && isCorrectOption { return "已选，回答正确" }
        if isSelected { return "已选，请查看下方解析" }
        return isCorrectOption ? "正确项" : "未选中"
    }
}

// MARK: - Inline Markdown & Technical Term Span Highlighter

internal enum EditorialSpanHighlighter: Sendable {
    private static let techLowercaseWords: Set<String> = [
        "token", "tokens", "usage", "prompt", "prompts", "schema", "tool", "tools",
        "json", "sql", "http", "mcp", "api", "llm", "rag", "bpe", "eval", "evals",
        "trace", "agent", "agents", "python", "tiktoken", "strict", "enum", "role",
        "system", "user", "assistant", "indent", "separators", "required", "rubric",
        "hitl", "sandbox", "context", "cache", "timeout", "retry", "async", "await"
    ]

    static func parseInlineSpans(_ content: String, accentColor: Color) -> AttributedString {
        var result = AttributedString()
        var cursor = content.startIndex
        let end = content.endIndex

        while cursor < end {
            if content[cursor...].hasPrefix("**"),
               let start = content.index(cursor, offsetBy: 2, limitedBy: end),
               let close = content.range(of: "**", range: start..<end) {
                let inner = content[start..<close.lowerBound]
                if !inner.isEmpty {
                    result.append(parseBoldSegment(String(inner), accentColor: accentColor))
                    cursor = close.upperBound
                    continue
                }
            }
            if content[cursor] == "`",
               let start = content.index(cursor, offsetBy: 1, limitedBy: end),
               let close = content[start..<end].firstIndex(of: "`") {
                let inner = content[start..<close]
                if !inner.isEmpty {
                    result.append(styledCodeSpan(String(inner), accentColor: accentColor, bold: false))
                    cursor = content.index(after: close)
                    continue
                }
            }
            let nextStop = nextSpanDelimiter(in: content, after: content.index(after: cursor))
            result.append(highlightTechnicalTerms(in: String(content[cursor..<nextStop]), accentColor: accentColor))
            cursor = nextStop
        }
        return result
    }

    private static func parseBoldSegment(_ inner: String, accentColor: Color) -> AttributedString {
        guard inner.contains("`") else {
            var run = AttributedString(inner)
            run.inlinePresentationIntent = .stronglyEmphasized
            return run
        }
        var result = AttributedString()
        var cursor = inner.startIndex
        let end = inner.endIndex
        while cursor < end {
            if inner[cursor] == "`",
               let start = inner.index(cursor, offsetBy: 1, limitedBy: end),
               let close = inner[start..<end].firstIndex(of: "`") {
                let slice = inner[start..<close]
                if !slice.isEmpty {
                    result.append(styledCodeSpan(String(slice), accentColor: accentColor, bold: true))
                    cursor = inner.index(after: close)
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

    private static func styledCodeSpan(_ text: String, accentColor: Color, bold: Bool) -> AttributedString {
        var run = AttributedString(" \(text) ")
        run.inlinePresentationIntent = bold ? [.stronglyEmphasized, .code] : .code
        run.foregroundColor = accentColor
        run.backgroundColor = SharedDesignTokens.canvasPrimary
        return run
    }

    private static func highlightTechnicalTerms(in plain: String, accentColor: Color) -> AttributedString {
        guard !plain.isEmpty else { return AttributedString() }
        let chars = Array(plain)
        var output = AttributedString()
        var buffer = ""
        var i = 0

        func flushBuffer() {
            if !buffer.isEmpty {
                output.append(AttributedString(buffer))
                buffer.removeAll(keepingCapacity: true)
            }
        }

        while i < chars.count {
            let ch = chars[i]
            if isMetricStart(chars, at: i) {
                let endIdx = scanMetricEnd(chars, from: i)
                let token = String(chars[i..<endIdx])
                if token.contains("%") || token.hasPrefix("$") || token.hasSuffix("K") || token.hasSuffix("M") || token.hasSuffix("x") {
                    flushBuffer()
                    var run = AttributedString(token)
                    run.inlinePresentationIntent = .stronglyEmphasized
                    run.foregroundColor = accentColor
                    output.append(run)
                    i = endIdx
                    continue
                }
            }
            if ch.isASCII && (ch.isLetter || ch == "_") {
                let endIdx = scanIdentifierEnd(chars, from: i)
                let token = String(chars[i..<endIdx])
                if isHighlightableTechTerm(token) {
                    flushBuffer()
                    var run = AttributedString(token)
                    run.inlinePresentationIntent = .code
                    run.foregroundColor = accentColor
                    output.append(run)
                    i = endIdx
                    continue
                }
                buffer.append(token)
                i = endIdx
                continue
            }
            buffer.append(ch)
            i += 1
        }
        flushBuffer()
        return output
    }

    private static func isMetricStart(_ chars: [Character], at idx: Int) -> Bool {
        let ch = chars[idx]
        if ch == "$" && idx + 1 < chars.count && chars[idx + 1].isNumber { return true }
        return ch.isASCII && ch.isNumber && (idx == 0 || !chars[idx - 1].isLetter)
    }

    private static func scanMetricEnd(_ chars: [Character], from start: Int) -> Int {
        var i = start
        if chars[i] == "$" { i += 1 }
        while i < chars.count {
            let c = chars[i]
            if c.isASCII && (c.isNumber || c == "." || c == "," || c == "%" || c == "K" || c == "M" || c == "B" || c == "x" || c == "×") {
                i += 1
            } else if (c == "–" || c == "-") && i + 1 < chars.count && chars[i + 1].isNumber {
                i += 1
            } else { break }
        }
        return i
    }

    private static func scanIdentifierEnd(_ chars: [Character], from start: Int) -> Int {
        var i = start
        while i < chars.count {
            let c = chars[i]
            if c.isASCII && (c.isLetter || c.isNumber || c == "_" || c == "^") {
                i += 1
            } else if (c == "-" || c == ".") && i + 1 < chars.count && chars[i + 1].isASCII && chars[i + 1].isLetter {
                i += 1
            } else if c == "(" && i + 1 < chars.count && chars[i + 1] == ")" {
                i += 2; break
            } else { break }
        }
        return i
    }

    private static func isHighlightableTechTerm(_ token: String) -> Bool {
        guard token.count >= 2 else { return false }
        if token.contains("_") || token.contains("()") || token.contains("-") || token.contains(".") || token.contains("^") {
            return true
        }
        if techLowercaseWords.contains(token.lowercased()) { return true }
        return token.filter { $0.isASCII && $0.isUppercase }.count >= 2
    }

    private static func nextSpanDelimiter(in text: String, after start: String.Index) -> String.Index {
        var idx = start
        while idx < text.endIndex {
            if text[idx] == "`" || text[idx...].hasPrefix("**") { return idx }
            idx = text.index(after: idx)
        }
        return text.endIndex
    }
}
