import SwiftUI

/// Template 1 (Parsons Code Builder): dark syntax-highlighted code frame with numbered
/// drop slots and a warm inset bank of 3D tactile code token blocks.
public struct ParsonsCodeBuilderView: View {
    private enum Palette {
        static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)
        static let header = Color(red: 0.106, green: 0.129, blue: 0.176)
        static let filledSlot = Color(red: 0.129, green: 0.161, blue: 0.224)
        static let border = Color(red: 0.165, green: 0.196, blue: 0.255)
        static let mutedBorder = Color(red: 0.302, green: 0.365, blue: 0.459)
        static let titleInk = Color(red: 0.918, green: 0.941, blue: 0.976)
        static let mutedInk = Color(red: 0.580, green: 0.639, blue: 0.722)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var slotBadgeSize: CGFloat = 24
    private let challenge: LessonChallenge
    private let orderedItems: [ChallengeItem]
    private let selectedIDs: [String]
    private let accentColor: Color
    private let solidFillColor: Color
    private let isLocked: Bool
    private let onToggleItem: @MainActor (String) -> Void

    public init(
        challenge: LessonChallenge, orderedItems: [ChallengeItem], selectedIDs: [String],
        accentColor: Color, solidFillColor: Color = SharedDesignTokens.solidButtonFace(for: ""),
        isLocked: Bool, onToggleItem: @escaping @MainActor (String) -> Void
    ) {
        self.challenge = challenge; self.orderedItems = orderedItems; self.selectedIDs = selectedIDs
        self.accentColor = accentColor; self.solidFillColor = solidFillColor
        self.isLocked = isLocked; self.onToggleItem = onToggleItem
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            instructionHeader
            darkCodeFrameCard
            tokenBankTray
        }
        .appSensoryFeedback(.selection, trigger: selectedIDs)
    }

    private var payload: ParsonsPayload? { challenge.exercisePayload?.parsons }
    private var language: String { payload?.language ?? "json" }
    private var headerTitle: String { payload?.headerTitle ?? challenge.archetype.displayTitle }
    private var slotCount: Int { max(payload?.slotCount ?? challenge.correctItemIDs.count, 1) }

    private var itemsByID: [String: ChallengeItem] {
        var lookup = Dictionary(challenge.items.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for item in orderedItems { lookup[item.id] = item }
        return lookup
    }

    private var remainingBankItems: [ChallengeItem] {
        let selectedSet = Set(selectedIDs)
        return orderedItems.filter { !selectedSet.contains($0.id) }
    }

    private var instructionHeader: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(challenge.instruction)
                .font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            Text("按顺序点选下方代码块填入槽位，点击已填槽位可退回。")
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var darkCodeFrameCard: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            editorHeaderBar
            Rectangle().fill(Palette.border).frame(height: 1)
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array((payload?.prefixLines ?? []).enumerated()), id: \.offset) { _, line in fixedCodeLine(line) }
                ForEach(0..<slotCount, id: \.self) { index in dropSlotRow(at: index) }
                ForEach(Array((payload?.suffixLines ?? []).enumerated()), id: \.offset) { _, line in fixedCodeLine(line) }
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .background { shape.fill(Palette.surface) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(Palette.border, lineWidth: 1) }
        .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 6)
    }

    private var editorHeaderBar: some View {
        let pill = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let isComplete = selectedIDs.count == slotCount
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(language.uppercased())
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(Palette.titleInk)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background { pill.fill(accentColor.opacity(0.22)) }
                .overlay { pill.strokeBorder(accentColor.opacity(0.55), lineWidth: 1) }
            Text(headerTitle)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(Palette.titleInk)
                .lineLimit(1)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Text("\(min(selectedIDs.count, slotCount))/\(slotCount)")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(isComplete ? SharedDesignTokens.statusVerified : Palette.mutedInk)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .background(Palette.header)
    }

    private func fixedCodeLine(_ line: String) -> some View {
        ScrollView(.horizontal) {
            Text(SyntaxHighlightFormatter.highlight(line, language: language))
                .font(SharedTypography.protocolCode)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.trailing, SharedDesignTokens.Space.sm16)
        }
        .scrollIndicators(.visible)
        .overlay(alignment: .trailing) {
            LinearGradient(
                colors: [.clear, Palette.surface],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: 14)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func dropSlotRow(at index: Int) -> some View {
        if index < selectedIDs.count, let item = itemsByID[selectedIDs[index]] {
            filledSlotButton(index: index, item: item)
        } else {
            emptyDropSlot(index: index, isNextSlot: index == selectedIDs.count)
        }
    }

    private func filledSlotButton(index: Int, item: ChallengeItem) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onToggleItem(item.id) }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                slotBadge(index: index, isFilled: true)
                Text(SyntaxHighlightFormatter.highlight(item.label, language: language))
                    .font(SharedTypography.protocolCode)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if !isLocked {
                    Image(systemName: "xmark.circle.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(Palette.mutedInk)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(accentColor.opacity(0.28)).offset(y: 2)
                    shape.fill(Palette.filledSlot)
                }
            }
            .overlay { shape.strokeBorder(accentColor, lineWidth: differentiateWithoutColor ? 2 : 1.5) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isLocked)
        .accessibilityLabel("槽位 \(index + 1) 已填入 \(item.label)，点击退回代码块")
    }

    private func emptyDropSlot(index: Int, isNextSlot: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let promptText = isNextSlot ? "点击下方积木填入" : "等待填入槽位 \(index + 1)"
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            slotBadge(index: index, isFilled: false)
            Text(promptText)
                .font(SharedTypography.footnote.weight(isNextSlot ? .semibold : .regular))
                .foregroundStyle(isNextSlot ? Palette.titleInk : Palette.mutedInk)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
        .background { shape.fill(isNextSlot ? accentColor.opacity(0.10) : Color.white.opacity(0.03)) }
        .overlay {
            shape.stroke(
                isNextSlot ? accentColor.opacity(0.85) : Palette.mutedBorder,
                style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("槽位 \(index + 1)，\(promptText)")
    }

    private func slotBadge(index: Int, isFilled: Bool) -> some View {
        Text("\(index + 1)")
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(isFilled ? Color.white : Palette.mutedInk)
            .frame(width: slotBadgeSize, height: slotBadgeSize)
            .background { Circle().fill(isFilled ? solidFillColor : Color.white.opacity(0.08)) }
    }

    private var tokenBankTray: some View {
        let trayShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let isFull = selectedIDs.count >= slotCount
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack {
                Text("可选代码块")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: 0)
                if isFull && !remainingBankItems.isEmpty {
                    Text("槽位已满，点上方已填块可替换")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
            if remainingBankItems.isEmpty {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(SharedDesignTokens.statusVerified)
                        .accessibilityHidden(true)
                    Text("全部代码块已放入结构中")
                        .font(SharedTypography.footnote.weight(.medium))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .padding(.vertical, SharedDesignTokens.Space.xs8)
            } else {
                VStack(spacing: 10) {
                    ForEach(remainingBankItems) { item in bankTokenButton(item: item, isDisabled: isLocked || isFull) }
                }
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { trayShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trayShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func bankTokenButton(item: ChallengeItem, isDisabled: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onToggleItem(item.id) }
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.label)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                if let detail = item.detail, !detail.isEmpty {
                    Text(detail)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.borderHairline).offset(y: 2.5)
                    shape.fill(SharedDesignTokens.surfaceCard)
                }
            }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.2) }
            .opacity(isDisabled ? 0.55 : 1.0)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isDisabled)
        .accessibilityLabel("填入代码块 \(item.label)")
    }
}
