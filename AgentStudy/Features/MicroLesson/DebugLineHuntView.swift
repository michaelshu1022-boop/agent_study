import SwiftUI

/// Template 3 (Debug Line Hunt): numbered dark code editor where tapping a line marks
/// suspicious faults with coral `#EF4444` glow and reveals an inline fault trace callout.
public struct DebugLineHuntView: View {
    private enum Palette {
        static let surface = Color(red: 0.078, green: 0.098, blue: 0.137)
        static let header = Color(red: 0.106, green: 0.129, blue: 0.176)
        static let border = Color(red: 0.165, green: 0.196, blue: 0.255)
        static let titleInk = Color(red: 0.918, green: 0.941, blue: 0.976)
        static let mutedInk = Color(red: 0.580, green: 0.639, blue: 0.722)
        static let coralFault = Color(red: 0.937, green: 0.267, blue: 0.267)
        static let amberWarn = Color(red: 0.961, green: 0.620, blue: 0.043)
        static let verifiedGreen = Color(red: 0.290, green: 0.871, blue: 0.502)
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var gutterWidth: CGFloat = 44

    private let challenge: LessonChallenge
    private let payload: DebugHuntPayload
    private let selectedIDs: [String]
    private let accentColor: Color
    private let isLocked: Bool
    private let showFaultCallout: Bool
    private let onToggleLine: @MainActor (String) -> Void

    public init(
        challenge: LessonChallenge, payload: DebugHuntPayload, selectedIDs: [String],
        accentColor: Color, isLocked: Bool, showFaultCallout: Bool,
        onToggleLine: @escaping @MainActor (String) -> Void
    ) {
        self.challenge = challenge
        self.payload = payload
        self.selectedIDs = selectedIDs
        self.accentColor = accentColor
        self.isLocked = isLocked
        self.showFaultCallout = showFaultCallout
        self.onToggleLine = onToggleLine
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            instructionHeader
            darkEditorCard
            if showFaultCallout {
                faultTraceCalloutCard
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .top)))
            }
        }
        .appSensoryFeedback(.selection, trigger: selectedIDs)
    }

    private var selectedSet: Set<String> { Set(selectedIDs) }
    private var bugIDSet: Set<String> { Set(payload.bugLineIDs) }

    private var instructionHeader: some View {
        let hintLabel = payload.hintBadge.isEmpty ? "点击存在隐患的代码行" : payload.hintBadge
        let countLabel = "已标记 \(selectedIDs.count)/\(max(payload.bugLineIDs.count, 1)) 行"
        let countTone: SemanticStatusTone = selectedIDs.isEmpty ? .neutral : .fault

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(challenge.instruction)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    SemanticStatusBadgeView(label: hintLabel, tone: .warning, systemImage: "exclamationmark.triangle.fill")
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    SemanticStatusBadgeView(label: countLabel, tone: countTone, systemImage: "scope")
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    SemanticStatusBadgeView(label: hintLabel, tone: .warning, systemImage: "exclamationmark.triangle.fill")
                    SemanticStatusBadgeView(label: countLabel, tone: countTone, systemImage: "scope")
                }
            }
        }
    }

    private var darkEditorCard: some View {
        let shape = RoundedRectangle(cornerRadius: 18, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            editorHeaderBar
            Rectangle().fill(Palette.border).frame(height: 1)
            VStack(alignment: .leading, spacing: 4) {
                ForEach(payload.lines) { line in codeLineRow(line: line) }
            }
            .padding(SharedDesignTokens.Space.compact12)
        }
        .background { shape.fill(Palette.surface) }
        .clipShape(shape)
        .overlay { shape.strokeBorder(Palette.border, lineWidth: 1) }
        .shadow(color: Color.black.opacity(0.14), radius: 12, x: 0, y: 6)
    }

    private var editorHeaderBar: some View {
        let pill = RoundedRectangle(cornerRadius: 6, style: .continuous)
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
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(Palette.titleInk)
                .lineLimit(1)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Text("点选异常行")
                .font(SharedTypography.footnote)
                .foregroundStyle(Palette.mutedInk)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .background(Palette.header)
    }

    private func codeLineRow(line: DebugHuntLine) -> some View {
        let isSelected = selectedSet.contains(line.id)
        let isActualBug = bugIDSet.contains(line.id)
        let showMissedBug = showFaultCallout && isActualBug && !isSelected
        let rowShape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        let fillTint = isSelected ? Palette.coralFault.opacity(0.16) : (showMissedBug ? Palette.amberWarn.opacity(0.14) : Color.clear)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onToggleLine(line.id) }
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                lineGutter(lineNumber: line.lineNumber, showArrow: isSelected || showMissedBug, isAmberMissed: showMissedBug)
                Text(SyntaxHighlightFormatter.highlight(line.code, language: payload.language))
                    .font(SharedTypography.protocolCode)
                    .lineSpacing(3)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                if showFaultCallout { postCheckIcon(isSelected: isSelected, isActualBug: isActualBug) }
            }
            .padding(.horizontal, 10).padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { rowShape.fill(fillTint) }
            .overlay { lineBorderOverlay(shape: rowShape, isSelected: isSelected, showMissedBug: showMissedBug) }
            .shadow(color: isSelected ? Palette.coralFault.opacity(0.28) : .clear, radius: 6)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .disabled(isLocked)
        .accessibilityLabel("第 \(line.lineNumber) 行，\(isSelected ? "已标记为隐患行" : "未标记")：\(line.code)")
    }

    private func lineGutter(lineNumber: Int, showArrow: Bool, isAmberMissed: Bool) -> some View {
        let tint = isAmberMissed ? Palette.amberWarn : (showArrow ? Palette.coralFault : Palette.mutedInk)
        return HStack(spacing: 4) {
            Text(String(format: "%02d", lineNumber))
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(tint)
            if showArrow {
                Image(systemName: "arrow.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: gutterWidth, alignment: .leading)
    }

    @ViewBuilder
    private func postCheckIcon(isSelected: Bool, isActualBug: Bool) -> some View {
        if isSelected && isActualBug {
            Image(systemName: "checkmark.circle.fill")
                .font(SharedTypography.footnote.weight(.bold))
                .foregroundStyle(Palette.verifiedGreen)
                .accessibilityHidden(true)
        } else if !isSelected && isActualBug {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(SharedTypography.footnote.weight(.bold))
                .foregroundStyle(Palette.amberWarn)
                .accessibilityHidden(true)
        } else if isSelected && !isActualBug {
            Image(systemName: "xmark.circle.fill")
                .font(SharedTypography.footnote.weight(.bold))
                .foregroundStyle(Palette.coralFault.opacity(0.85))
                .accessibilityHidden(true)
        }
    }

    @ViewBuilder
    private func lineBorderOverlay(shape: RoundedRectangle, isSelected: Bool, showMissedBug: Bool) -> some View {
        let width: CGFloat = differentiateWithoutColor ? 2 : 1.5
        if isSelected {
            shape.strokeBorder(Palette.coralFault, lineWidth: width)
        } else if showMissedBug {
            shape.stroke(Palette.amberWarn, style: StrokeStyle(lineWidth: width, dash: [6, 3]))
        }
    }

    private var faultTraceCalloutCard: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(Palette.coralFault)
                    .accessibilityHidden(true)
                Text("故障根因追踪")
                    .font(SharedTypography.subheadline.weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            ForEach(faultyLinesForCallout) { line in
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                    Text(String(format: "L%02d", line.lineNumber))
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(Palette.coralFault)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background {
                            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Palette.coralFault.opacity(0.14))
                        }
                    Text(line.faultCallout ?? challenge.coaching.whatHit)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(Palette.amberWarn.opacity(0.12))
            }
        }
        .overlay { shape.strokeBorder(Palette.amberWarn.opacity(0.55), lineWidth: 1.2) }
    }

    private var faultyLinesForCallout: [DebugHuntLine] {
        let flagged = payload.lines.filter { line in
            bugIDSet.contains(line.id) || !(line.faultCallout?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ?? true)
        }
        return flagged.isEmpty ? Array(payload.lines.prefix(1)) : flagged
    }
}
