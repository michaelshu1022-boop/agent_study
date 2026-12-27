import SwiftUI

/// Renders the focused intro + concept slot (Step 1) and the single-question quick check (Step 2)
/// of the Duolingo-style micro-lesson flow while keeping full backward compatibility via `DisplayMode`.
public struct CraftHookAndConceptView<ConceptSlot: View>: View {
    public enum DisplayMode: Hashable, Sendable {
        case all
        case conceptOnly
        case quickCheckOnly
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var optionBadgeSize: CGFloat = 28

    private let hookBlock: HookBlock
    private let estimatedMinutes: Int
    private let tags: [String]
    private let quickCheck: QuickCheckItem
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let selectedQuickCheckIndex: Int?
    private let displayMode: DisplayMode
    private let onSelectQuickCheck: @MainActor (Int) -> Void
    private let onResetQuickCheck: @MainActor () -> Void
    private let conceptSlot: ConceptSlot

    public init(
        hookBlock: HookBlock,
        estimatedMinutes: Int,
        tags: [String],
        quickCheck: QuickCheckItem,
        palette: SharedDesignTokens.WorldSpacePalette,
        selectedQuickCheckIndex: Int?,
        displayMode: DisplayMode = .all,
        onSelectQuickCheck: @escaping @MainActor (Int) -> Void,
        onResetQuickCheck: @escaping @MainActor () -> Void = {},
        @ViewBuilder conceptSlot: () -> ConceptSlot
    ) {
        self.hookBlock = hookBlock
        self.estimatedMinutes = estimatedMinutes
        self.tags = tags
        self.quickCheck = quickCheck
        self.palette = palette
        self.selectedQuickCheckIndex = selectedQuickCheckIndex
        self.displayMode = displayMode
        self.onSelectQuickCheck = onSelectQuickCheck
        self.onResetQuickCheck = onResetQuickCheck
        self.conceptSlot = conceptSlot()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
            if displayMode == .all || displayMode == .conceptOnly {
                introSection
                conceptSlot
            }
            if displayMode == .all || displayMode == .quickCheckOnly {
                quickCheckSection
            }
        }
    }

    private var introSection: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "clock")
                .font(SharedTypography.footnote)
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text("约 \(estimatedMinutes) 分钟 · 三层渐进讲解")
                .font(SharedTypography.footnote.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    private var quickCheckSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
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
        let isCorrect = selectedQuickCheckIndex == quickCheck.correctIndex
        let label = !isAnswered ? "快速自测" : (isCorrect ? "回答正确" : "再看看解析")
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
        let isCorrectOption = index == quickCheck.correctIndex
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

    private func optionLetterBadge(
        letter: String,
        isHighlighted: Bool,
        tint: Color
    ) -> some View {
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Text(letter)
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(isHighlighted ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
            .padding(.horizontal, SharedDesignTokens.Space.xxs4)
            .frame(minWidth: optionBadgeSize, minHeight: optionBadgeSize)
            .background {
                ZStack {
                    badgeShape.fill(SharedDesignTokens.surfaceCard)
                    if isHighlighted {
                        badgeShape.fill(tint.opacity(0.12))
                    }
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
        let isCorrect = selectedQuickCheckIndex == quickCheck.correctIndex
        let accent = isCorrect ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: isCorrect ? "checkmark.circle.fill" : "lightbulb.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(accent)
                        .accessibilityHidden(true)
                    Text(isCorrect ? "回答正确" : "答案解析")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                Spacer()
                if !isCorrect {
                    Button {
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                            onResetQuickCheck()
                        }
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.xxs4) {
                            Image(systemName: "arrow.counterclockwise")
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(palette.accent)
                                .accessibilityHidden(true)
                            Text("重选")
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.xs8)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
            }

            Text(quickCheck.explanation)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(accent.opacity(0.08))
            }
        }
        .overlay { shape.strokeBorder(accent.opacity(0.45), lineWidth: 1.5) }
    }

    private var cleanedQuickCheckPrompt: String {
        let prefixes = ["20 秒直觉快检：", "20秒直觉快检：", "20 秒直觉快检: ", "快速自测：", "快速自测: "]
        for prefix in prefixes where quickCheck.prompt.hasPrefix(prefix) {
            return String(quickCheck.prompt.dropFirst(prefix.count))
        }
        return quickCheck.prompt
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

public extension CraftHookAndConceptView where ConceptSlot == ThreeLayerConceptCardView {
    init(
        lesson: MicroLesson, palette: SharedDesignTokens.WorldSpacePalette,
        selectedQuickCheckIndex: Int?, displayMode: DisplayMode = .all,
        onSelectQuickCheck: @escaping @MainActor (Int) -> Void,
        onResetQuickCheck: @escaping @MainActor () -> Void = {},
        onLayerExplored: (@MainActor (ThreeLayerConceptCardView.ExplanationLayer) -> Void)? = nil
    ) {
        self.init(
            hookBlock: lesson.hookBlock, estimatedMinutes: lesson.estimatedMinutes,
            tags: lesson.tags, quickCheck: lesson.quickCheck, palette: palette,
            selectedQuickCheckIndex: selectedQuickCheckIndex, displayMode: displayMode,
            onSelectQuickCheck: onSelectQuickCheck, onResetQuickCheck: onResetQuickCheck
        ) {
            ThreeLayerConceptCardView(lesson: lesson, palette: palette, onLayerExplored: onLayerExplored)
        }
    }
}
