import SwiftUI

/// Template 6: Connected vertical Agent execution pipeline diagram with numbered stage slots
/// (`01` -> `02` -> `03` ...) and a tactile unplaced stage capsule bank below.
public struct PipelineOrderingView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var slotBadgeSize: CGFloat = 32

    private let challenge: LessonChallenge
    private let orderedItems: [ChallengeItem]
    private let selectedIDs: [String]
    private let accentColor: Color
    private let solidFillColor: Color
    private let isLocked: Bool
    private let onToggleStage: @MainActor (String) -> Void

    public init(
        challenge: LessonChallenge,
        orderedItems: [ChallengeItem],
        selectedIDs: [String],
        accentColor: Color,
        solidFillColor: Color = SharedDesignTokens.solidButtonFace(for: ""),
        isLocked: Bool,
        onToggleStage: @escaping @MainActor (String) -> Void
    ) {
        self.challenge = challenge
        self.orderedItems = orderedItems
        self.selectedIDs = selectedIDs
        self.accentColor = accentColor
        self.solidFillColor = solidFillColor
        self.isLocked = isLocked
        self.onToggleStage = onToggleStage
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            headerSection
            pipelineDiagramCard
            stageCapsuleBankSection
        }
        .appSensoryFeedback(.selection, trigger: selectedIDs)
    }

    private var itemLookup: [String: ChallengeItem] {
        var lookup: [String: ChallengeItem] = [:]
        for item in challenge.items { lookup[item.id] = item }
        for item in orderedItems { lookup[item.id] = item }
        return lookup
    }

    private var maxSlots: Int {
        let targetCount = challenge.correctItemIDs.isEmpty ? orderedItems.count : challenge.correctItemIDs.count
        return max(1, targetCount)
    }

    private var expectedSlotCount: Int {
        max(maxSlots, selectedIDs.count)
    }

    private var isAtSlotCapacity: Bool {
        selectedIDs.count >= maxSlots
    }

    private var unplacedItems: [ChallengeItem] {
        orderedItems.filter { !selectedIDs.contains($0.id) }
    }

    private var nextOpenSlotIndex: Int? {
        selectedIDs.count < maxSlots ? selectedIDs.count : nil
    }

    private var headerSection: some View {
        let isComplete = selectedIDs.count == maxSlots
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "执行流水线排序",
                    tone: .accent(accentColor),
                    systemImage: "arrow.down.circle.fill"
                )
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                SemanticStatusBadgeView(
                    label: "已排 \(selectedIDs.count) / \(maxSlots) 步",
                    tone: isComplete ? .verified : .neutral,
                    systemImage: isComplete ? "checkmark.circle.fill" : "list.number"
                )
            }
            Text(challenge.instruction)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var pipelineDiagramCard: some View {
        let lookup = itemLookup
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(0..<expectedSlotCount, id: \.self) { index in
                    let placed = index < selectedIDs.count ? lookup[selectedIDs[index]] : nil
                    if let item = placed {
                        filledSlotButton(slotCode: formattedSlotCode(index), slotIndex: index, item: item)
                    } else {
                        emptySlotView(slotCode: formattedSlotCode(index), slotIndex: index, isNext: index == nextOpenSlotIndex)
                    }
                    if index + 1 < expectedSlotCount {
                        flowConnector(isActive: placed != nil)
                    }
                }
            }
        }
    }

    private func filledSlotButton(slotCode: String, slotIndex: Int, item: ChallengeItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeWidth: CGFloat = differentiateWithoutColor ? 2 : 1.5
        return Button { toggleStageAnimated(item.id) } label: {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                Text(slotCode)
                    .font(SharedTypography.protocolBadge.monospacedDigit())
                    .foregroundStyle(Color.white)
                    .frame(width: slotBadgeSize, height: slotBadgeSize)
                    .background { Circle().fill(solidFillColor) }

                stageTextColumn(item: item)

                if !isLocked {
                    Image(systemName: "xmark.circle.fill")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkSecondary.opacity(0.65))
                        .accessibilityHidden(true)
                }
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    shape.fill(accentColor.opacity(0.08))
                }
            }
            .overlay { shape.strokeBorder(accentColor, lineWidth: strokeWidth) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isLocked)
        .accessibilityLabel("第 \(slotIndex + 1) 阶段：\(item.label)")
        .accessibilityHint(isLocked ? "已锁定" : "轻点从流水线移除此阶段")
    }

    private func emptySlotView(slotCode: String, slotIndex: Int, isNext: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderColor = isNext ? accentColor.opacity(0.65) : SharedDesignTokens.borderHairline
        let placeholder = isNext ? "点击下方阶段填入第 \(slotIndex + 1) 步" : "等待第 \(slotIndex + 1) 步阶段"

        return HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            Text(slotCode)
                .font(SharedTypography.protocolBadge.monospacedDigit())
                .foregroundStyle(isNext ? accentColor : SharedDesignTokens.inkSecondary)
                .frame(width: slotBadgeSize, height: slotBadgeSize)
                .background { Circle().fill(SharedDesignTokens.surfaceInset) }
                .overlay { Circle().strokeBorder(borderColor, lineWidth: 1) }

            Text(placeholder)
                .font(SharedTypography.footnote.weight(isNext ? .semibold : .regular))
                .foregroundStyle(isNext ? accentColor : SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset.opacity(0.65)) }
        .overlay { shape.strokeBorder(borderColor, style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("第 \(slotIndex + 1) 阶段空槽位")
    }

    private func flowConnector(isActive: Bool) -> some View {
        let tint = isActive ? accentColor : SharedDesignTokens.borderHairline
        return HStack(spacing: 0) {
            VStack(spacing: 0) {
                Rectangle().fill(tint).frame(width: 2, height: 10)
                Image(systemName: "arrowtriangle.down.fill")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
            }
            .frame(width: slotBadgeSize)
            .padding(.leading, SharedDesignTokens.Space.compact12)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityHidden(true)
    }

    private var stageCapsuleBankSection: some View {
        let bankHint: String = if unplacedItems.isEmpty {
            "所有阶段已放入流水线，轻点上方槽位可撤回调序"
        } else if isAtSlotCapacity {
            "已排满 \(maxSlots) 步（含干扰项无需全选），轻点上方槽位可撤回调整"
        } else {
            "按执行顺序轻点阶段卡片加入流水线（已排 \(selectedIDs.count) / \(maxSlots) 步）"
        }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text("待排布阶段")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Text(bankHint)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !unplacedItems.isEmpty {
                VStack(spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(unplacedItems) { item in stageCapsuleCard(item) }
                }
            }
        }
    }

    private func stageCapsuleCard(_ item: ChallengeItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isChipDisabled = isLocked || isAtSlotCapacity
        return Button {
            guard !isAtSlotCapacity else { return }
            toggleStageAnimated(item.id)
        } label: {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "plus.circle.fill")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isChipDisabled ? SharedDesignTokens.inkSecondary : accentColor)
                    .accessibilityHidden(true)
                stageTextColumn(item: item)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .opacity(isAtSlotCapacity && !isLocked ? 0.48 : 1)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isChipDisabled)
        .accessibilityLabel("加入流水线：\(item.label)")
        .accessibilityHint(isAtSlotCapacity ? "已排满 \(maxSlots) 步，先轻点上方槽位撤回再替换" : "轻点加入流水线下一步")
    }

    private func stageTextColumn(item: ChallengeItem) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(item.label)
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            if let detail = item.detail, !detail.isEmpty {
                Text(detail)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func formattedSlotCode(_ index: Int) -> String {
        let number = index + 1
        return number < 10 ? "0\(number)" : "\(number)"
    }

    private func toggleStageAnimated(_ id: String) {
        if !selectedIDs.contains(id) && selectedIDs.count >= maxSlots { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onToggleStage(id) }
    }
}
