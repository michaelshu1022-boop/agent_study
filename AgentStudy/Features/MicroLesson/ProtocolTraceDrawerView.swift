import SwiftUI

/// Interactive Protocol Inspector Card replacing the legacy plain text drawer:
/// displays a Direction Swimlane Header, a segmented toggle between 「结构解剖」
/// (semantic key-value anatomy) and 「原始报文」 (dark syntax-highlighted wire view,
/// zero Copy button), plus an interactive checkable 「上线核对清单」.
public struct ProtocolTraceDrawerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Binding private var isExpanded: Bool

    private let drawer: ProtocolDrawerBlock
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let checklistItems: [String]
    private let onExpanded: (@MainActor () -> Void)?

    public init(
        drawer: ProtocolDrawerBlock,
        palette: SharedDesignTokens.WorldSpacePalette,
        isExpanded: Binding<Bool>,
        checklistItems: [String] = [],
        onExpanded: (@MainActor () -> Void)? = nil
    ) {
        self.drawer = drawer
        self.palette = palette
        self._isExpanded = isExpanded
        self.checklistItems = checklistItems
        self.onExpanded = onExpanded
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let meta = ProtocolInspectorParser.inspectMeta(label: drawer.protocolLabel, payload: drawer.monoPayload)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            inspectorHeaderButton(meta: meta)

            if isExpanded {
                ProtocolInspectorBodyView(
                    protocolLabel: drawer.protocolLabel,
                    payload: drawer.monoPayload,
                    annotations: drawer.annotations,
                    checklistItems: checklistItems,
                    accentColor: palette.accent
                )
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceCard) }
        .overlay {
            shape.strokeBorder(
                isExpanded ? palette.accent.opacity(0.40) : SharedDesignTokens.borderHairline,
                lineWidth: isExpanded ? 1.5 : 1
            )
        }
        .sensoryFeedback(.selection, trigger: isExpanded)
    }

    private func inspectorHeaderButton(meta: ProtocolInspectorMeta) -> some View {
        Button {
            let nextExpanded = !isExpanded
            withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                isExpanded = nextExpanded
            }
            if nextExpanded { onExpanded?() }
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        HStack {
                            leadingBadge
                            Spacer(minLength: SharedDesignTokens.Space.xs8)
                            toggleIndicator
                        }
                        titleColumn(meta: meta)
                    }
                } else {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                        leadingBadge
                        titleColumn(meta: meta)
                        toggleIndicator
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("查看协议示例，\(meta.protocolTag)，\(drawer.protocolLabel)")
        .accessibilityValue(isExpanded ? "已展开" : "已收起")
        .accessibilityHint("轻点展开或收起结构解剖、原始报文与核对清单")
    }

    private var leadingBadge: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Image(systemName: "arrow.left.arrow.right.circle.fill")
            .font(SharedTypography.cardTitle)
            .foregroundStyle(palette.accent)
            .frame(width: 34, height: 34)
            .background { shape.fill(palette.accent.opacity(colorScheme == .dark ? 0.20 : 0.12)) }
            .overlay { shape.strokeBorder(palette.accent.opacity(0.28), lineWidth: 1) }
            .accessibilityHidden(true)
    }

    private func titleColumn(meta: ProtocolInspectorMeta) -> some View {
        let tagShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let subtitle = drawer.drawerTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? drawer.protocolLabel : drawer.drawerTitle

        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text("查看协议示例").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(meta.protocolTag).font(SharedTypography.protocolBadge).foregroundStyle(palette.accent)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                    .padding(.horizontal, 7).padding(.vertical, 2)
                    .background { tagShape.fill(palette.accent.opacity(colorScheme == .dark ? 0.18 : 0.10)) }
            }
            Text("\(meta.sourceActor) ──▶ \(meta.targetActor) · \(subtitle)")
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var toggleIndicator: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Text(isExpanded ? "收起" : "解剖").font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(isExpanded ? palette.accent : SharedDesignTokens.inkSecondary)
            Image(systemName: "chevron.down").font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(isExpanded ? palette.accent : SharedDesignTokens.inkSecondary)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
        }
        .padding(.horizontal, 9).padding(.vertical, 5)
        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
        .accessibilityHidden(true)
    }
}

// MARK: - Reusable Protocol Inspector Body (Shared with Takeaway Sheet)

internal struct ProtocolInspectorBodyView: View {
    private enum InspectorTab: Hashable { case anatomy, rawWire }

    private enum DarkWire {
        static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)
        static let border = Color(red: 0.165, green: 0.196, blue: 0.255)
        static let gutter = Color(red: 0.580, green: 0.639, blue: 0.722)
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedTab: InspectorTab = .anatomy
    @State private var checkedIndices: Set<Int> = []

    let protocolLabel, payload: String
    let annotations: [ProtocolAnnotation]
    let checklistItems: [String]
    let accentColor: Color

    var body: some View {
        let meta = ProtocolInspectorParser.inspectMeta(label: protocolLabel, payload: payload)
        let anatomyRows = ProtocolInspectorParser.parseAnatomy(payload: payload)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            directionSwimlaneHeader(meta: meta)
            segmentedViewToggle
            if selectedTab == .anatomy { anatomySection(rows: anatomyRows) }
            else { rawWireSection(language: meta.syntaxLanguage) }
            if !resolvedChecklistEntries.isEmpty { interactiveChecklistSection(entries: resolvedChecklistEntries) }
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
        .sensoryFeedback(.selection, trigger: checkedIndices.count)
    }

    private func directionSwimlaneHeader(meta: ProtocolInspectorMeta) -> some View {
        let barShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let tagShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                swimlaneActorsRow(meta: meta); Spacer(minLength: SharedDesignTokens.Space.xs8)
                protocolTagPill(tag: meta.protocolTag, shape: tagShape)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                swimlaneActorsRow(meta: meta); protocolTagPill(tag: meta.protocolTag, shape: tagShape)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { ZStack { barShape.fill(SharedDesignTokens.surfaceInset); barShape.fill(accentColor.opacity(colorScheme == .dark ? 0.12 : 0.05)) } }
        .overlay { barShape.strokeBorder(accentColor.opacity(0.22), lineWidth: 1) }
    }

    private func swimlaneActorsRow(meta: ProtocolInspectorMeta) -> some View {
        HStack(spacing: 6) {
            actorChip(label: meta.sourceActor, symbol: "cpu")
            HStack(spacing: 2) {
                Rectangle().fill(accentColor.opacity(0.45)).frame(width: 14, height: 1.5)
                Image(systemName: "arrowtriangle.right.fill").font(.system(size: 7, weight: .bold)).foregroundStyle(accentColor)
            }.accessibilityHidden(true)
            actorChip(label: meta.targetActor, symbol: "server.rack")
        }
    }

    private func actorChip(label: String, symbol: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: 4) {
            Image(systemName: symbol).font(.caption2.weight(.semibold)).foregroundStyle(accentColor).accessibilityHidden(true)
            Text(label).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1).fixedSize(horizontal: true, vertical: false)
        }
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background { shape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func protocolTagPill(tag: String, shape: RoundedRectangle) -> some View {
        Text(tag).font(SharedTypography.protocolBadge).foregroundStyle(accentColor)
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background { shape.fill(accentColor.opacity(colorScheme == .dark ? 0.22 : 0.12)) }
            .overlay { shape.strokeBorder(accentColor.opacity(0.32), lineWidth: 1) }
    }

    private var segmentedViewToggle: some View {
        let containerShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: 4) {
            segmentButton(title: "结构解剖", symbol: "list.bullet.indent", tab: .anatomy)
            segmentButton(title: "原始报文", symbol: "chevron.left.forwardslash.chevron.right", tab: .rawWire)
        }
        .padding(4)
        .background { containerShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { containerShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func segmentButton(title: String, symbol: String, tab: InspectorTab) -> some View {
        let isSelected = selectedTab == tab
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                selectedTab = tab
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: 36)
            .background {
                if isSelected {
                    pillShape
                        .fill(SharedDesignTokens.surfaceCard)
                        .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.22 : 0.06), radius: 3, x: 0, y: 1)
                }
            }
            .overlay {
                if isSelected {
                    pillShape.strokeBorder(accentColor.opacity(0.35), lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func anatomySection(rows: [ProtocolAnatomyRow]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(rows) { row in
                anatomyRowCard(row)
            }
        }
    }

    private func anatomyRowCard(_ row: ProtocolAnatomyRow) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let chipShape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        let typeTint = toneColor(for: row.tone)

        return VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                Text(row.fieldName)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background { chipShape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { chipShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }

                Text(row.typeBadge)
                    .font(.caption2.monospaced().weight(.bold))
                    .foregroundStyle(typeTint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background { chipShape.fill(typeTint.opacity(colorScheme == .dark ? 0.20 : 0.12)) }

                Spacer(minLength: 0)
            }

            if !row.valueText.isEmpty {
                Text(EditorialTextEngine.parseInlineSpans(row.valueText, accentColor: accentColor))
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(4)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { cardShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func rawWireSection(language: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let lines = payload.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(lines.enumerated()), id: \.offset) { idx, line in
                let display = line.isEmpty ? " " : line
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                    Text(String(format: "%02d", idx + 1))
                        .font(SharedTypography.codeBlock)
                        .monospacedDigit()
                        .foregroundStyle(DarkWire.gutter.opacity(0.65))
                        .frame(width: 24, alignment: .trailing)
                        .accessibilityHidden(true)

                    Text(SyntaxHighlightFormatter.highlight(display, language: language))
                        .font(SharedTypography.codeBlock)
                        .lineSpacing(4.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(.vertical, 2)
            }
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(DarkWire.surface) }
        .overlay { shape.strokeBorder(DarkWire.border, lineWidth: 1) }
    }

    private func interactiveChecklistSection(entries: [ProtocolChecklistEntry]) -> some View {
        let total = entries.count
        let doneCount = checkedIndices.filter { $0 < total }.count
        let isAllDone = total > 0 && doneCount == total
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let progressTint = isAllDone ? SharedDesignTokens.statusVerified : accentColor

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "checklist")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(progressTint)
                    .accessibilityHidden(true)
                Text("上线核对清单")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("已核对 \(doneCount)/\(total)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(progressTint)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background { pillShape.fill(progressTint.opacity(colorScheme == .dark ? 0.20 : 0.12)) }
            }

            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(entries.enumerated()), id: \.offset) { idx, entry in
                    checklistRowButton(index: idx, entry: entry)
                }
            }
        }
    }

    private func checklistRowButton(index: Int, entry: ProtocolChecklistEntry) -> some View {
        let isChecked = checkedIndices.contains(index)
        let rowShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                if isChecked { checkedIndices.remove(index) } else { checkedIndices.insert(index) }
            }
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isChecked ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                    .padding(.top, 1)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    if let title = entry.title {
                        Text(EditorialTextEngine.parseInlineSpans(title, accentColor: accentColor))
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(isChecked ? SharedDesignTokens.inkSecondary : SharedDesignTokens.inkPrimary)
                            .strikethrough(isChecked, color: SharedDesignTokens.inkSecondary.opacity(0.6))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(EditorialTextEngine.parseInlineSpans(entry.detail, accentColor: accentColor))
                        .font(entry.title == nil ? SharedTypography.subheadline : SharedTypography.footnote)
                        .foregroundStyle(isChecked ? SharedDesignTokens.inkSecondary.opacity(0.85) : SharedDesignTokens.inkPrimary)
                        .lineSpacing(4.5)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    rowShape.fill(SharedDesignTokens.surfaceInset)
                    if isChecked {
                        rowShape.fill(SharedDesignTokens.statusVerified.opacity(colorScheme == .dark ? 0.14 : 0.08))
                    }
                }
            }
            .overlay {
                rowShape.strokeBorder(
                    isChecked ? SharedDesignTokens.statusVerified.opacity(0.45) : SharedDesignTokens.borderHairline,
                    lineWidth: 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityValue(isChecked ? "已核对" : "未核对")
    }

    private var resolvedChecklistEntries: [ProtocolChecklistEntry] {
        if !checklistItems.isEmpty {
            return checklistItems.map { item in
                let split = EditorialTextEngine.splitKeyPoint(item)
                return ProtocolChecklistEntry(title: split.lead, detail: split.body)
            }
        }
        return annotations.map { ProtocolChecklistEntry(title: $0.label, detail: $0.detail) }
    }

    private func toneColor(for tone: ProtocolFieldTone) -> Color {
        switch tone {
        case .accent: accentColor
        case .verified: SharedDesignTokens.statusVerified
        case .warning: SharedDesignTokens.statusWarning
        case .neutral: SharedDesignTokens.inkSecondary
        }
    }
}
