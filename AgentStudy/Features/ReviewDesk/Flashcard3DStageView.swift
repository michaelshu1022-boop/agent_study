import Foundation
import SwiftUI

/// Primary 3D tactile flashcard stage with de-densified, scannable typography:
/// - Front: compact unit + chapter header, visually separated Context Lead + bold left-aligned Core Question (+ Follow-up).
/// - Back: highlighted One-Line Core Conclusion callout + numbered breakdown points with highlighted technical terms/numbers.
public struct Flashcard3DStageView: View {
    private struct PromptBreakdown {
        let contextLead: String?
        let primaryQuestion: String
        let followUpQuestion: String?
    }

    private struct TakeawayBreakdown {
        let coreConclusion: String
        let points: [String]
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let card: FlashcardItem
    private let cardState: FSRSCardState?
    private let isFlipped: Bool
    private let onToggleFlip: @MainActor () -> Void

    public init(
        card: FlashcardItem,
        cardState: FSRSCardState?,
        isFlipped: Bool,
        onToggleFlip: @escaping @MainActor () -> Void
    ) {
        self.card = card
        self.cardState = cardState
        self.isFlipped = isFlipped
        self.onToggleFlip = onToggleFlip
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: card.pillar.rawValue)
    }

    private var unitAccent: Color {
        PathUnitVisualPalette.palette(for: card.pillar).readableForeground(for: colorScheme)
    }

    private var flipAnimation: Animation {
        reduceMotion
            ? .easeInOut(duration: 0.18)
            : .spring(response: 0.46, dampingFraction: 0.80)
    }

    public var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let borderColor: Color = isFlipped
            ? palette.accent
            : (differentiateWithoutColor ? SharedDesignTokens.inkPrimary.opacity(0.45) : SharedDesignTokens.borderHairline)

        Button {
            SoundEffectEngine.shared.play(.cardFlip)
            onToggleFlip()
        } label: {
            ZStack {
                frontFaceCard
                    .opacity(isFlipped ? 0 : 1)
                    .accessibilityHidden(isFlipped)

                backFaceCard
                    .rotation3DEffect(
                        .degrees(reduceMotion ? 0 : 180),
                        axis: (x: 0, y: 1, z: 0)
                    )
                    .opacity(isFlipped ? 1 : 0)
                    .accessibilityHidden(!isFlipped)
            }
            .rotation3DEffect(
                .degrees(reduceMotion ? 0 : (isFlipped ? 180 : 0)),
                axis: (x: 0, y: 1, z: 0),
                perspective: 0.55
            )
            .overlay {
                cardShape.strokeBorder(borderColor, lineWidth: isFlipped ? 1.5 : 1)
            }
            .contentShape(.rect)
            .animation(flipAnimation, value: isFlipped)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .keyboardShortcut(.space, modifiers: [])
        .accessibilityLabel(accessibilitySummary)
        .accessibilityHint(isFlipped ? "轻点或按空格键切回问题面" : "轻点或按空格键查看答案")
    }

    private var accessibilitySummary: String {
        if isFlipped {
            "核心结论：\(card.takeaway)。协议参考：\(card.protocolHint)"
        } else {
            "闪卡问题，\(card.pillar.shortTitle) 第 \(card.chapterCode) 课：\(card.prompt)"
        }
    }

    // MARK: - Front Face (De-Densified Question)

    private var frontFaceCard: some View {
        let parsed = Self.decomposePrompt(card.prompt)
        let contextShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                cardHeader(showingBack: false)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    if let lead = parsed.contextLead {
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                            RoundedRectangle(cornerRadius: 2, style: .continuous)
                                .fill(unitAccent.opacity(0.75))
                                .frame(width: 3)
                                .accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text("场景前提")
                                    .font(SharedTypography.protocolBadge)
                                    .foregroundStyle(unitAccent)
                                Text(Self.styledStudyText(lead, highlightColor: unitAccent))
                                    .font(SharedTypography.subheadline)
                                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                                    .lineSpacing(4)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background { contextShape.fill(SharedDesignTokens.surfaceInset) }
                    }

                    Text(Self.styledStudyText(parsed.primaryQuestion, highlightColor: unitAccent))
                        .font(SharedTypography.sectionTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(6)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    if let followUp = parsed.followUpQuestion {
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: "arrow.turn.down.right")
                                .font(SharedTypography.footnote.weight(.bold))
                                .foregroundStyle(unitAccent)
                                .padding(.top, 3)
                                .accessibilityHidden(true)
                            Text(Self.styledStudyText(followUp, highlightColor: unitAccent))
                                .font(SharedTypography.cardTitle)
                                .foregroundStyle(SharedDesignTokens.inkPrimary.opacity(0.88))
                                .lineSpacing(5)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background { contextShape.fill(SharedDesignTokens.surfaceInset.opacity(0.65)) }
                    }
                }
                .frame(minHeight: 112, alignment: .topLeading)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    protocolHintPill(text: card.protocolHint)
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "hand.tap.fill")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(unitAccent)
                            .accessibilityHidden(true)
                        Text("轻点卡片或下方按钮查看解析")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
            }
        }
    }

    // MARK: - Back Face (Structured Conclusion + Scannable Breakdown)

    private var backFaceCard: some View {
        let breakdown = Self.decomposeTakeaway(card.takeaway)
        let calloutShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                cardHeader(showingBack: true)

                Text(card.prompt)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                // One-Line Core Conclusion Callout
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "sparkles")
                        .font(SharedTypography.subheadline.weight(.bold))
                        .foregroundStyle(SharedDesignTokens.statusVerified)
                        .padding(.top, 2)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("核心结论")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.statusVerified)
                        Text(Self.styledStudyText(breakdown.coreConclusion, highlightColor: unitAccent))
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(5)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(SharedDesignTokens.Space.compact12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ZStack {
                        calloutShape.fill(SharedDesignTokens.surfaceInset)
                        calloutShape.fill(SharedDesignTokens.statusVerified.opacity(colorScheme == .dark ? 0.14 : 0.08))
                    }
                }
                .overlay {
                    calloutShape.strokeBorder(SharedDesignTokens.statusVerified.opacity(0.35), lineWidth: 1)
                }

                // Scannable Breakdown Points
                if !breakdown.points.isEmpty {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(Array(breakdown.points.enumerated()), id: \.offset) { idx, point in
                            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                                Text("\(idx + 1)")
                                    .font(SharedTypography.protocolBadge)
                                    .monospacedDigit()
                                    .foregroundStyle(unitAccent)
                                    .frame(width: 22, height: 22)
                                    .background { Circle().fill(unitAccent.opacity(colorScheme == .dark ? 0.18 : 0.11)) }
                                    .padding(.top, 1)
                                    .accessibilityHidden(true)

                                Text(Self.styledStudyText(point, highlightColor: unitAccent))
                                    .font(SharedTypography.subheadline)
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .lineSpacing(5)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .padding(.vertical, SharedDesignTokens.Space.xs8)
                            .background { calloutShape.fill(SharedDesignTokens.surfaceInset.opacity(0.75)) }
                        }
                    }
                }

                protocolHintPill(text: card.protocolHint)

                if let state = cardState, state.repetitions > 0 || state.lapses > 0 {
                    memoryRhythmRow(state: state)
                }
            }
        }
    }

    // MARK: - Header & Metadata Primitives

    private func cardHeader(showingBack: Bool) -> some View {
        let badge: SemanticStatusBadgeView
        if showingBack {
            badge = SemanticStatusBadgeView(label: "核心解析", tone: .verified, systemImage: "checkmark.seal.fill")
        } else if cardState?.needsLessonReview == true {
            badge = SemanticStatusBadgeView(label: "重点复习", tone: .warning, systemImage: "arrow.counterclockwise")
        } else {
            badge = SemanticStatusBadgeView(label: "快速自测", tone: .neutral, systemImage: "questionmark.circle.fill")
        }
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        let unitCluster = HStack(spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: card.pillar.symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(unitAccent)
                    .accessibilityHidden(true)
                Text(card.pillar.shortTitle)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, 5)
            .background { pillShape.fill(unitAccent.opacity(colorScheme == .dark ? 0.16 : 0.10)) }

            Text("第 \(card.chapterCode) 课")
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.vertical, 5)
                .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                unitCluster
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                badge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                unitCluster
                badge
            }
        }
    }

    private func protocolHintPill(text: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "terminal.fill")
                .font(SharedTypography.footnote)
                .foregroundStyle(unitAccent)
                .accessibilityHidden(true)
            Text(text)
                .font(SharedTypography.protocolCode)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func memoryRhythmRow(state: FSRSCardState) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "clock.arrow.circlepath")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)
            Text("当前间隔 \(state.intervalDays) 天 · 已复习 \(state.repetitions) 次")
                .font(SharedTypography.footnote)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    // MARK: - Editorial Text Decomposition & Term Highlighting

    private static let questionTriggers = [
        "为什么", "为何", "怎么", "如何", "应该", "怎样", "什么", "哪", "是否", "快速判断", "该怎么", "该如何"
    ]

    private static func decomposePrompt(_ raw: String) -> PromptBreakdown {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let questionParts = splitPreservingDelimiter(trimmed, delimiter: "？")
        if questionParts.count >= 2 {
            let firstParsed = splitContextAndQuestion(questionParts[0])
            let remainder = questionParts.dropFirst().joined(separator: "")
            return PromptBreakdown(
                contextLead: firstParsed.context,
                primaryQuestion: firstParsed.question,
                followUpQuestion: remainder.isEmpty ? nil : remainder
            )
        }
        let single = splitContextAndQuestion(trimmed)
        return PromptBreakdown(contextLead: single.context, primaryQuestion: single.question, followUpQuestion: nil)
    }

    private static func splitContextAndQuestion(_ text: String) -> (context: String?, question: String) {
        guard let commaIdx = text.firstIndex(of: "，") else { return (nil, text) }
        let lead = String(text[..<commaIdx]).trimmingCharacters(in: .whitespaces)
        let rest = String(text[text.index(after: commaIdx)...]).trimmingCharacters(in: .whitespaces)
        guard lead.count >= 8, rest.count >= 8 else { return (nil, text) }
        let startsWithQuestion = questionTriggers.contains { rest.hasPrefix($0) }
        let leadAlreadyQuestion = questionTriggers.contains { lead.hasPrefix($0) }
        if startsWithQuestion && !leadAlreadyQuestion {
            return (lead, rest)
        }
        return (nil, text)
    }

    private static func splitPreservingDelimiter(_ text: String, delimiter: Character) -> [String] {
        var result: [String] = []
        var buffer = ""
        for ch in text {
            buffer.append(ch)
            if ch == delimiter {
                let item = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if !item.isEmpty { result.append(item) }
                buffer = ""
            }
        }
        let tail = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
        if !tail.isEmpty { result.append(tail) }
        return result
    }

    private static func decomposeTakeaway(_ raw: String) -> TakeawayBreakdown {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawSegments = trimmed
            .components(separatedBy: CharacterSet(charactersIn: "。；"))
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard let first = rawSegments.first else {
            return TakeawayBreakdown(coreConclusion: trimmed, points: [])
        }
        let rest = Array(rawSegments.dropFirst())
        return TakeawayBreakdown(coreConclusion: first, points: rest)
    }

    private static func styledStudyText(_ source: String, highlightColor: Color) -> AttributedString {
        var attributed = AttributedString(source)
        let pattern = #"(?:\d+(?:[\.\-–到]\d+)?(?:%|K|M|x|X|倍|天|次|秒|词|项)?|[A-Za-z][A-Za-z0-9_\-\.\^:/+]{1,}(?:\s+[A-Za-z][A-Za-z0-9_\-]+)?)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return attributed }
        let nsRange = NSRange(source.startIndex..<source.endIndex, in: source)
        for match in regex.matches(in: source, range: nsRange) {
            guard let swiftRange = Range(match.range, in: source),
                  let attrRange = Range(swiftRange, in: attributed) else { continue }
            attributed[attrRange].foregroundColor = highlightColor
            attributed[attrRange].inlinePresentationIntent = .stronglyEmphasized
        }
        return attributed
    }
}
