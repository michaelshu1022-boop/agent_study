import SwiftUI

/// Renders the focused concept + dark code example (Step 1) and the lightweight
/// single-question pacing check (Step 2) of the Duolingo-style micro-lesson flow.
public struct CraftHookAndConceptView: View {
    public enum DisplayMode: Hashable, Sendable {
        case all
        case conceptOnly
        case quickCheckOnly
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var optionBadgeSize: CGFloat = 28

    private let lesson: MicroLesson
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let selectedQuickCheckIndex: Int?
    private let displayMode: DisplayMode
    private let onSelectQuickCheck: @MainActor (Int) -> Void
    private let onResetQuickCheck: @MainActor () -> Void
    private let onRunCodePreview: (@MainActor () -> Void)?

    public init(
        lesson: MicroLesson,
        palette: SharedDesignTokens.WorldSpacePalette,
        selectedQuickCheckIndex: Int?,
        displayMode: DisplayMode = .all,
        onSelectQuickCheck: @escaping @MainActor (Int) -> Void,
        onResetQuickCheck: @escaping @MainActor () -> Void = {},
        onRunCodePreview: (@MainActor () -> Void)? = nil
    ) {
        self.lesson = lesson
        self.palette = palette
        self.selectedQuickCheckIndex = selectedQuickCheckIndex
        self.displayMode = displayMode
        self.onSelectQuickCheck = onSelectQuickCheck
        self.onResetQuickCheck = onResetQuickCheck
        self.onRunCodePreview = onRunCodePreview
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            if displayMode == .all || displayMode == .conceptOnly {
                LessonEditorialHookView(lesson: lesson, accentColor: palette.accent)
                FocusedConceptCardView(lesson: lesson, accentColor: palette.accent)
                LessonMiniDiagramCardView(lesson: lesson, accentColor: palette.accent)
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

    private var quickCheckSection: some View {
        let quickCheck = lesson.quickCheck
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            quickCheckHeader

            Text(cleanedQuickCheckPrompt)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(quickCheck.options.enumerated()), id: \.offset) { index, optionText in
                    quickCheckOptionButton(index: index, text: optionText)
                }
            }

            if selectedQuickCheckIndex != nil {
                quickCheckExplanationWell
                    .transition(.opacity)
            }
        }
        .sensoryFeedback(trigger: selectedQuickCheckIndex) { _, newValue in
            guard let newValue else { return nil }
            return newValue == quickCheck.correctIndex ? .success : .warning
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

    private func quickCheckOptionButton(index: Int, text: String) -> some View {
        let isSelected = selectedQuickCheckIndex == index
        let isAnswered = selectedQuickCheckIndex != nil
        let isCorrectOption = index == lesson.quickCheck.correctIndex
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeColor = optionBorderColor(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
        let fillColor = optionFillColor(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
        let strokeWidth: CGFloat = (isSelected || (isAnswered && isCorrectOption))
            ? (differentiateWithoutColor ? 2.5 : 2)
            : 1.5

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onSelectQuickCheck(index)
            }
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                optionLetterBadge(
                    letter: optionLetter(for: index),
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
        .accessibilityLabel("选项 \(optionLetter(for: index))：\(text)")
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
        let correctLetter = optionLetter(for: lesson.quickCheck.correctIndex)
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
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onResetQuickCheck() }
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.xxs4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(palette.accent).accessibilityHidden(true)
                            Text("重选").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.xs8)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
            }
            Text(FocusedConceptCardView.parseEditorialInlineSpans(lesson.quickCheck.explanation))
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
