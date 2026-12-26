import SwiftUI

/// Data-driven interactive challenge view supporting all 5 `ChallengeArchetype`
/// variants and all 3 selection modes (`.singleSelect`, `.multiSelect`, `.orderedSequence`)
/// with clean Duolingo-style choice tiles and full AX5 wrapping.
public struct MicroLessonChallengeView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var leadingBadgeSize: CGFloat = 30

    private let challenge: LessonChallenge
    private let selectionMode: MicroLessonSessionStore.ChallengeSelectionMode
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let selectedItemIDs: [String]
    private let isPassed: Bool
    private let isHistoricallyCompleted: Bool
    private let onSelectItem: @MainActor (String) -> Void
    private let onResetSelection: @MainActor () -> Void

    public init(
        challenge: LessonChallenge,
        selectionMode: MicroLessonSessionStore.ChallengeSelectionMode,
        palette: SharedDesignTokens.WorldSpacePalette,
        selectedItemIDs: [String],
        isPassed: Bool,
        isHistoricallyCompleted: Bool = false,
        onSelectItem: @escaping @MainActor (String) -> Void,
        onResetSelection: @escaping @MainActor () -> Void
    ) {
        self.challenge = challenge
        self.selectionMode = selectionMode
        self.palette = palette
        self.selectedItemIDs = selectedItemIDs
        self.isPassed = isPassed
        self.isHistoricallyCompleted = isHistoricallyCompleted
        self.onSelectItem = onSelectItem
        self.onResetSelection = onResetSelection
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            challengeHeader

            Text(challenge.instruction)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            selectionRuleCaption

            if case .orderedSequence(let expectedCount) = selectionMode {
                orderedSequenceTray(expectedCount: expectedCount)
            }

            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(challenge.items.enumerated()), id: \.element.id) { _, item in
                    challengeItemRow(item: item)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedItemIDs)
    }

    private var challengeHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                archetypeBadge
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if !selectedItemIDs.isEmpty { resetButton }
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                archetypeBadge
                if !selectedItemIDs.isEmpty { resetButton }
            }
        }
    }

    private var archetypeBadge: some View {
        let title = challenge.archetype.displayTitle
        let showsCompleted = isPassed || isHistoricallyCompleted
        return SemanticStatusBadgeView(
            label: showsCompleted ? "\(title) · 已通过" : title,
            tone: showsCompleted ? .verified : .accent(palette.accent),
            systemImage: showsCompleted ? "checkmark.circle.fill" : challenge.archetype.symbolName
        )
    }

    private var resetButton: some View {
        let resetTitle: String
        if case .orderedSequence = selectionMode {
            resetTitle = "重新排序"
        } else {
            resetTitle = "清空已选"
        }
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onResetSelection()
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(resetTitle)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var selectionRuleCaption: some View {
        let symbolName = challenge.archetype == .guardSwitchReplay ? "switch.2" : selectionMode.ruleSymbolName
        let countText = selectionMode.counterLabel(selectedCount: selectedItemIDs.count)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ruleLabel(symbolName: symbolName)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                selectionCounterBadge(text: countText)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                ruleLabel(symbolName: symbolName)
                selectionCounterBadge(text: countText)
            }
        }
    }

    private func selectionCounterBadge(text: String) -> some View {
        let count = selectedItemIDs.count
        let expected = selectionMode.expectedCount
        let tone: SemanticStatusTone = count > expected ? .warning : (count == expected ? .verified : .neutral)
        return SemanticStatusBadgeView(label: text, tone: tone, systemImage: tone.defaultSymbolName)
    }

    private func ruleLabel(symbolName: String) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbolName)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text(selectionMode.ruleHeadline)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func orderedSequenceTray(expectedCount: Int) -> some View {
        let trayShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let lookup = Dictionary(challenge.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let orderedItems: [ChallengeItem] = selectedItemIDs.compactMap { lookup[$0] }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("当前顺序")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            if orderedItems.isEmpty {
                Text("依次点选下方选项，你的 \(expectedCount) 个步骤会按顺序排在这里。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(Array(orderedItems.enumerated()), id: \.element.id) { stepIndex, item in
                            HStack(spacing: SharedDesignTokens.Space.xs8) {
                                sequenceStepChip(stepNumber: stepIndex + 1, item: item)
                                if stepIndex + 1 < orderedItems.count {
                                    Image(systemName: "chevron.right")
                                        .font(SharedTypography.footnote)
                                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                                        .accessibilityHidden(true)
                                }
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { trayShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trayShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func sequenceStepChip(stepNumber: Int, item: ChallengeItem) -> some View {
        let chipShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let compactLabel = item.label.split(separator: "\n").first.map(String.init) ?? item.label

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onSelectItem(item.id)
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Text("\(stepNumber)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: 20, minHeight: 20)
                    .background {
                        ZStack { Circle().fill(SharedDesignTokens.surfaceCard); Circle().fill(palette.accent.opacity(0.12)) }
                    }
                    .overlay { Circle().strokeBorder(palette.accent, lineWidth: 1.5) }
                Text(compactLabel)
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
            .background { chipShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { chipShape.strokeBorder(palette.accent.opacity(0.45), lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("移除步骤 \(stepNumber)：\(compactLabel)")
    }

    private func challengeItemRow(item: ChallengeItem) -> some View {
        let orderIndex = selectedItemIDs.firstIndex(of: item.id)
        let isSelected = orderIndex != nil
        let rowShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let accentColor = isPassed && isSelected ? SharedDesignTokens.statusVerified : palette.accent
        let strokeWidth: CGFloat = isSelected ? (differentiateWithoutColor ? 2.5 : 2) : 1.5

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onSelectItem(item.id)
            }
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                            leadingIndicator(orderIndex: orderIndex, isSelected: isSelected, accentColor: accentColor)
                            Spacer(minLength: 0)
                            if isSelected {
                                selectedStepBadge(orderIndex: orderIndex, accentColor: accentColor)
                            }
                        }
                        challengeItemTextStack(item: item)
                    }
                } else {
                    HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                        leadingIndicator(orderIndex: orderIndex, isSelected: isSelected, accentColor: accentColor)
                        challengeItemTextStack(item: item)
                        if isSelected {
                            selectedStepBadge(orderIndex: orderIndex, accentColor: accentColor)
                        }
                    }
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
            .background {
                if isSelected {
                    ZStack { rowShape.fill(SharedDesignTokens.surfaceCard); rowShape.fill(accentColor.opacity(0.08)) }
                } else {
                    rowShape.fill(SharedDesignTokens.surfaceCard)
                }
            }
            .overlay { rowShape.strokeBorder(isSelected ? accentColor : SharedDesignTokens.borderHairline, lineWidth: strokeWidth) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(itemAccessibilityLabel(for: item))
        .accessibilityValue(itemAccessibilityValue(orderIndex: orderIndex, isSelected: isSelected))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func challengeItemTextStack(item: ChallengeItem) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(item.label)
                .font(useMonospaceFont(for: item) ? SharedTypography.protocolCode : SharedTypography.body.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            if let detail = item.detail, !detail.isEmpty {
                Text(detail)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func leadingIndicator(orderIndex: Int?, isSelected: Bool, accentColor: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let indexLabel = orderIndex.map { "\($0 + 1)" } ?? "+"
        let borderColor = isSelected ? accentColor : SharedDesignTokens.borderHairline
        return Group {
            if case .orderedSequence = selectionMode {
                Text(indexLabel)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
            } else {
                Image(systemName: leadingSymbolName(isSelected: isSelected))
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? accentColor : SharedDesignTokens.inkSecondary)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.xxs4)
        .frame(minWidth: leadingBadgeSize, minHeight: leadingBadgeSize)
        .background { ZStack { shape.fill(SharedDesignTokens.surfaceCard); if isSelected { shape.fill(accentColor.opacity(0.12)) } } }
        .overlay { shape.strokeBorder(borderColor, lineWidth: isSelected ? 1.5 : 1) }
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func selectedStepBadge(orderIndex: Int?, accentColor: Color) -> some View {
        if case .orderedSequence = selectionMode, let orderIndex {
            let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
            Text("步骤 \(orderIndex + 1)")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.vertical, SharedDesignTokens.Space.xxs4)
                .background {
                    ZStack {
                        pillShape.fill(SharedDesignTokens.surfaceCard)
                        pillShape.fill(accentColor.opacity(0.10))
                    }
                }
                .overlay { pillShape.strokeBorder(accentColor, lineWidth: 1.5) }
                .accessibilityHidden(true)
        } else if challenge.archetype == .guardSwitchReplay {
            let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
            Text("已开启")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.vertical, SharedDesignTokens.Space.xxs4)
                .background {
                    ZStack {
                        pillShape.fill(SharedDesignTokens.surfaceCard)
                        pillShape.fill(accentColor.opacity(0.10))
                    }
                }
                .overlay { pillShape.strokeBorder(accentColor, lineWidth: 1.5) }
                .accessibilityHidden(true)
        }
    }

    private func leadingSymbolName(isSelected: Bool) -> String {
        switch selectionMode {
        case .singleSelect:
            return isSelected ? "checkmark.circle.fill" : "circle"
        case .multiSelect:
            if challenge.archetype == .guardSwitchReplay {
                return isSelected ? "checkmark.shield.fill" : "shield"
            }
            return isSelected ? "checkmark.square.fill" : "square"
        case .orderedSequence:
            return isSelected ? "checkmark.circle.fill" : "plus"
        }
    }

    private func useMonospaceFont(for item: ChallengeItem) -> Bool {
        if challenge.archetype == .toxicLineHunt || item.label.contains("\n") { return true }
        let prefix = item.label.prefix(4)
        return prefix.count >= 4 && prefix.prefix(2).allSatisfy(\.isNumber) && prefix.dropFirst(2) == "  "
    }

    private func itemAccessibilityLabel(for item: ChallengeItem) -> String {
        guard let detail = item.detail, !detail.isEmpty else { return item.label }
        return "\(item.label)，\(detail)"
    }

    private func itemAccessibilityValue(orderIndex: Int?, isSelected: Bool) -> String {
        if case .orderedSequence = selectionMode {
            return orderIndex.map { "已排在步骤 \($0 + 1)" } ?? "未加入顺序"
        }
        if challenge.archetype == .guardSwitchReplay {
            return isSelected ? "护栏已开启" : "护栏已关闭"
        }
        return isSelected ? "已选中" : "未选中"
    }
}
