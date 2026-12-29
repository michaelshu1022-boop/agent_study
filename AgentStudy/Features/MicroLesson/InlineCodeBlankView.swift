import SwiftUI

/// Template 2 (Inline Code Fill-in-the-Blank): dark syntax-highlighted code editor with
/// inline interactive `{{blank_id}}` pills and an auto-advancing precision token chip bank.
public struct InlineCodeBlankView: View {
    private enum Palette {
        static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)
        static let header = Color(red: 0.106, green: 0.129, blue: 0.176)
        static let border = Color(red: 0.165, green: 0.196, blue: 0.255)
        static let titleInk = Color(red: 0.918, green: 0.941, blue: 0.976)
        static let mutedInk = Color(red: 0.580, green: 0.639, blue: 0.722)
        static let terracotta = Color(red: 0.945, green: 0.486, blue: 0.349)
    }

    private enum Segment: Identifiable {
        case text(id: String, value: String)
        case blank(id: String, blankID: String)
        var id: String { switch self { case .text(let id, _), .blank(let id, _): id } }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var lineNumberWidth: CGFloat = 26
    @State private var focusedBlankID: String?

    private let challenge: LessonChallenge
    private let payload: InlineBlankPayload
    private let shuffledTokens: [ChallengeItem]
    private let selections: [String: String]
    private let accentColor: Color
    private let isLocked: Bool
    private let onAssignBlank: @MainActor (String, String?) -> Void

    public init(
        challenge: LessonChallenge, payload: InlineBlankPayload, shuffledTokens: [ChallengeItem],
        selections: [String: String], accentColor: Color, isLocked: Bool,
        onAssignBlank: @escaping @MainActor (String, String?) -> Void
    ) {
        self.challenge = challenge; self.payload = payload; self.shuffledTokens = shuffledTokens
        self.selections = selections; self.accentColor = accentColor; self.isLocked = isLocked
        self.onAssignBlank = onAssignBlank
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            instructionHeader
            darkCodeEditorCard
            tokenBankTray
        }
        .appSensoryFeedback(.selection, trigger: selections)
    }

    private var blanksByID: [String: InlineBlankSlot] {
        Dictionary(payload.blanks.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    private var tokensByID: [String: ChallengeItem] {
        var map = Dictionary(payload.tokenBank.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        for token in shuffledTokens { map[token.id] = token }
        return map
    }

    private var activeBlankID: String? {
        if let focusedBlankID, blanksByID[focusedBlankID] != nil { return focusedBlankID }
        return payload.blanks.first(where: { selections[$0.id] == nil })?.id
    }

    private var filledCount: Int { payload.blanks.filter { selections[$0.id] != nil }.count }
    private var usedTokenIDs: Set<String> { Set(selections.values) }

    private var instructionHeader: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(challenge.instruction)
                .font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
            Text("点选高亮空位并从下方选择精准代码词，点击已填空位可清除。")
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var darkCodeEditorCard: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            editorHeaderBar
            Rectangle().fill(Palette.border).frame(height: 1)
            ScrollView(.horizontal) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(Array(payload.codeLines.enumerated()), id: \.offset) { idx, line in
                        codeLineRow(lineNumber: idx + 1, rawLine: line)
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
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
        .background { shape.fill(Palette.surface) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(Palette.border, lineWidth: 1) }
        .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 6)
    }

    private var editorHeaderBar: some View {
        let pill = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let isFull = filledCount == payload.blanks.count
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(payload.language.uppercased())
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(Palette.titleInk)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 7).padding(.vertical, 3)
                .background { pill.fill(accentColor.opacity(0.22)) }
                .overlay { pill.strokeBorder(accentColor.opacity(0.55), lineWidth: 1) }
            Text(payload.headerTitle)
                .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(Palette.titleInk).lineLimit(1)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Text("\(filledCount)/\(payload.blanks.count)")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(isFull ? SharedDesignTokens.statusVerified : Palette.mutedInk)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.header)
    }

    private func codeLineRow(lineNumber: Int, rawLine: String) -> some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            Text(String(format: "%02d", lineNumber))
                .font(SharedTypography.codeBlock)
                .monospacedDigit()
                .foregroundStyle(Palette.mutedInk.opacity(0.75))
                .frame(width: lineNumberWidth, alignment: .trailing)
                .accessibilityHidden(true)
            HStack(spacing: 4) {
                ForEach(parseSegments(in: rawLine, lineNumber: lineNumber)) { segment in
                    switch segment {
                    case .text(_, let value):
                        Text(SyntaxHighlightFormatter.highlight(value, language: payload.language))
                            .font(SharedTypography.codeBlock)
                            .fixedSize(horizontal: true, vertical: false)
                    case .blank(_, let blankID):
                        inlineBlankPill(blankID: blankID)
                    }
                }
            }
            .padding(.vertical, 2)
        }
    }

    private func inlineBlankPill(blankID: String) -> some View {
        let slot = blanksByID[blankID]
        let assigned = selections[blankID].flatMap { tokensByID[$0] }
        let isFocused = activeBlankID == blankID
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let border = isFocused ? Palette.terracotta : (assigned != nil ? accentColor : Palette.mutedInk.opacity(0.6))
        let fill = assigned != nil ? accentColor.opacity(0.24) : (isFocused ? Palette.terracotta.opacity(0.18) : Color.white.opacity(0.06))
        let ink = assigned != nil ? Color.white : (isFocused ? Palette.terracotta : Palette.mutedInk)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                focusedBlankID = blankID
                if assigned != nil { onAssignBlank(blankID, nil) }
            }
        } label: {
            HStack(spacing: 5) {
                Text(assigned?.label ?? slot?.label ?? "选择填入")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
                if assigned != nil && !isLocked {
                    Image(systemName: "xmark").font(.caption2.weight(.bold)).foregroundStyle(Color.white.opacity(0.75)).accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background { shape.fill(fill) }
            .overlay {
                if assigned == nil && !isFocused {
                    shape.stroke(border, style: StrokeStyle(lineWidth: 1.2, dash: [5, 3]))
                } else {
                    shape.strokeBorder(border, lineWidth: isFocused ? 2 : (differentiateWithoutColor ? 1.8 : 1.2))
                }
            }
            .shadow(color: isFocused ? Palette.terracotta.opacity(0.35) : .clear, radius: 6)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isLocked)
        .accessibilityLabel(blankA11yLabel(slot: slot, assigned: assigned, isFocused: isFocused))
    }

    private var tokenBankTray: some View {
        let trayShape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        let activeSlot = activeBlankID.flatMap { blanksByID[$0] }
        let columns = [GridItem(.adaptive(minimum: 132), spacing: 10)]

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Circle()
                    .fill(activeSlot != nil ? Palette.terracotta : SharedDesignTokens.statusVerified)
                    .frame(width: 8, height: 8).accessibilityHidden(true)
                Text(activeSlot.map { "当前待填：\($0.label)" } ?? "全部空位已填完")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(shuffledTokens) { token in tokenChipButton(token: token) }
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { trayShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trayShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func tokenChipButton(token: ChallengeItem) -> some View {
        let isUsed = usedTokenIDs.contains(token.id)
        let isAllFilled = activeBlankID == nil
        let isDisabled = isLocked || isUsed || isAllFilled
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button {
            guard let targetBlankID = activeBlankID else { return }
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onAssignBlank(targetBlankID, token.id)
                focusedBlankID = nextEmptyBlankID(after: targetBlankID)
            }
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Text(token.label)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(isUsed ? SharedDesignTokens.inkSecondary : SharedDesignTokens.inkPrimary)
                        .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if isUsed {
                        Image(systemName: "checkmark").font(SharedTypography.footnote.weight(.bold))
                            .foregroundStyle(accentColor).accessibilityHidden(true)
                    }
                }
                if let detail = token.detail, !detail.isEmpty {
                    Text(detail)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    if !isDisabled { shape.fill(SharedDesignTokens.borderHairline).offset(y: 2) }
                    shape.fill(isUsed ? SharedDesignTokens.surfaceInset : SharedDesignTokens.surfaceCard)
                }
            }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline.opacity(isDisabled ? 0.6 : 1), lineWidth: 1.2) }
            .opacity(isUsed ? 0.55 : (isAllFilled ? 0.65 : 1.0))
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isDisabled)
        .accessibilityLabel(isUsed ? "\(token.label)，已使用" : (isAllFilled ? "\(token.label)，空位已全部填完" : "填入 \(token.label)"))
    }

    private func nextEmptyBlankID(after filledID: String) -> String? {
        guard let idx = payload.blanks.firstIndex(where: { $0.id == filledID }) else {
            return payload.blanks.first(where: { $0.id != filledID && selections[$0.id] == nil })?.id
        }
        let rest = Array(payload.blanks[(idx + 1)...]) + Array(payload.blanks[..<idx])
        return rest.first(where: { selections[$0.id] == nil })?.id
    }

    private func blankA11yLabel(slot: InlineBlankSlot?, assigned: ChallengeItem?, isFocused: Bool) -> String {
        let name = slot?.label ?? "空位"
        if let assigned { return "\(name) 已填入 \(assigned.label)，点击清除" }
        return isFocused ? "当前聚焦空位 \(name)" : "点击选择空位 \(name)"
    }

    private func parseSegments(in line: String, lineNumber: Int) -> [Segment] {
        var result: [Segment] = []; var cursor = line.startIndex; var count = 0
        while cursor < line.endIndex {
            guard let open = line.range(of: "{{", range: cursor..<line.endIndex),
                  let close = line.range(of: "}}", range: open.upperBound..<line.endIndex) else {
                let tail = String(line[cursor...])
                if !tail.isEmpty { result.append(.text(id: "\(lineNumber)-t-\(count)", value: tail)) }
                break
            }
            if cursor < open.lowerBound {
                result.append(.text(id: "\(lineNumber)-t-\(count)", value: String(line[cursor..<open.lowerBound])))
                count += 1
            }
            let blankID = String(line[open.upperBound..<close.lowerBound]).trimmingCharacters(in: .whitespaces)
            result.append(.blank(id: "\(lineNumber)-b-\(count)-\(blankID)", blankID: blankID))
            count += 1; cursor = close.upperBound
        }
        return result
    }
}
