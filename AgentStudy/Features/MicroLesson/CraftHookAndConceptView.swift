import SwiftUI

/// Renders Sections 1–3 of the Craft tactile brick micro-lesson:
/// Wild Hook Callout (inset sandstone well with zero 4pt left bar),
/// the injected Dual-Perspective Concept slot, and the 20-second Intuition Quick Check.
public struct CraftHookAndConceptView<ConceptSlot: View>: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var optionBadgeSize: CGFloat = 28

    private let hookBlock: HookBlock
    private let estimatedMinutes: Int
    private let tags: [String]
    private let quickCheck: QuickCheckItem
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let selectedQuickCheckIndex: Int?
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
        self.onSelectQuickCheck = onSelectQuickCheck
        self.onResetQuickCheck = onResetQuickCheck
        self.conceptSlot = conceptSlot()
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
            wildHookSection
            conceptSlot
            quickCheckSection
        }
    }

    private var wildHookSection: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                        hookMetaIdentity
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        hookBadge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        hookMetaIdentity
                        hookBadge
                    }
                }

                Text(hookBlock.headline)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(hookBlock.body)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)

                if !tags.isEmpty {
                    hookTagStrip
                }
            }
        }
    }

    private var hookMetaIdentity: some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(symbolName: hookBlock.sfSymbol, palette: palette, size: 38)
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(hookBlock.kickerMono)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("约 \(estimatedMinutes) 分钟 · 实战微课")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
        }
    }

    private var hookBadge: some View {
        SemanticStatusBadgeView(label: "暴论引子", tone: .accent(palette.accent), systemImage: "bolt.fill")
    }

    private var hookTagStrip: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(tags.enumerated()), id: \.offset) { _, tag in
                    Text(tag)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .padding(.horizontal, SharedDesignTokens.Space.xs8)
                        .padding(.vertical, SharedDesignTokens.Space.xxs4)
                        .background { pillShape.fill(SharedDesignTokens.surfaceCard) }
                        .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var quickCheckSection: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                quickCheckHeader

                Text(cleanedQuickCheckPrompt)
                    .font(SharedTypography.cardTitle)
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
        let label = !isAnswered ? "20 秒直觉快检" : (isCorrect ? "直觉命中" : "视角校正")
        let tone: SemanticStatusTone = !isAnswered ? .neutral : (isCorrect ? .verified : .warning)
        let symbol = !isAnswered ? "timer" : (isCorrect ? "checkmark.seal.fill" : "lightbulb.fill")
        return SemanticStatusBadgeView(label: label, tone: tone, systemImage: symbol)
    }

    private var quickCheckHelperCaption: some View {
        Text("轻点检验第一直觉，不扣分")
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
            ? (differentiateWithoutColor ? 2 : 1.5)
            : 1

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
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)

                optionTrailingIndicator(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
            }
            .padding(SharedDesignTokens.Space.compact12)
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
                        badgeShape.fill(tint.opacity(0.10))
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
        let tint = showsCheck ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
        return Image(systemName: symbolName)
            .font(SharedTypography.cardTitle)
            .foregroundStyle(tint)
            .opacity(showsCheck || showsWrong ? 1 : 0)
            .accessibilityHidden(true)
    }

    private var quickCheckExplanationWell: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isCorrect = selectedQuickCheckIndex == quickCheck.correctIndex

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: isCorrect ? "checkmark.seal.fill" : "lightbulb.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(isCorrect ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning)
                        .accessibilityHidden(true)
                    Text(isCorrect ? "解析复盘" : "为什么是另一项")
                        .font(SharedTypography.protocolBadge)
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
                            Text("重选检验")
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
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var cleanedQuickCheckPrompt: String {
        let prefixes = ["20 秒直觉快检：", "20秒直觉快检：", "20 秒直觉快检: "]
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
        if isAnswered && isSelected && !isCorrectOption { return SharedDesignTokens.statusWarning }
        return isSelected ? palette.accent : SharedDesignTokens.borderHairline
    }

    private func optionFillColor(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> Color {
        if isAnswered && isCorrectOption { return SharedDesignTokens.statusVerified.opacity(0.10) }
        if isAnswered && isSelected && !isCorrectOption { return SharedDesignTokens.statusWarning.opacity(0.10) }
        return SharedDesignTokens.surfaceInset
    }

    private func optionAccessibilityValue(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> String {
        if !isAnswered { return "未作答" }
        if isSelected && isCorrectOption { return "已选，直觉命中" }
        if isSelected { return "已选，请查看下方解析" }
        return isCorrectOption ? "正确项" : "未选中"
    }
}
