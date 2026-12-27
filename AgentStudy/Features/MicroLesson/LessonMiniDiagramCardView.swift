import SwiftUI

/// Native SwiftUI editorial visual anchor for Step 1 of every micro-lesson:
/// renders structured `diagramSteps` flow, `comparisonPair` pitfall-vs-production contrast,
/// or a clean dual-perspective + guardrail card for existing JSON lessons.
public struct LessonMiniDiagramCardView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var stepIconSize: CGFloat = 34
    @State private var hasAppeared = false

    private let lesson: MicroLesson
    private let accentColor: Color

    public init(lesson: MicroLesson, accentColor: Color) {
        self.lesson = lesson
        self.accentColor = accentColor
    }

    public var body: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let strokeWidth: CGFloat = differentiateWithoutColor ? 1.5 : 1

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            if let steps = authoredDiagramSteps {
                cardHeader(title: "原理拆解 · 流程速览", symbolName: "point.3.connected.trianglepath.dotted")
                diagramFlowSection(steps: steps)
                if let pair = lesson.conceptBlock.comparisonPair {
                    Divider().overlay(SharedDesignTokens.borderHairline)
                    cardHeader(title: "工程对照 · 避坑指南", symbolName: "arrow.left.arrow.right.circle.fill")
                    comparisonPairSection(pair: pair)
                }
            } else if let pair = lesson.conceptBlock.comparisonPair {
                cardHeader(title: "工程对照 · 避坑指南", symbolName: "arrow.left.arrow.right.circle.fill")
                comparisonPairSection(pair: pair)
            } else {
                cardHeader(title: "双视角速览", symbolName: "rectangle.split.2x1.fill")
                dualPerspectiveFallbackSection
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            shape
                .fill(SharedDesignTokens.surfaceCard)
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.16 : 0.04), radius: 9, x: 0, y: 4)
        }
        .overlay {
            shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: strokeWidth)
        }
        .onAppear {
            guard !hasAppeared else { return }
            withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                hasAppeared = true
            }
        }
    }

    private func cardHeader(title: String, symbolName: String) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbolName)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(accentColor)
                .accessibilityHidden(true)

            Text(title)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            Spacer(minLength: 0)
        }
    }

    private func diagramFlowSection(steps: [EditorialDiagramStep]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(steps.enumerated()), id: \.element.id) { index, step in
                diagramNodeRow(step: step, index: index)

                if index < steps.count - 1 {
                    diagramConnector
                }
            }
        }
    }

    private func diagramNodeRow(step: EditorialDiagramStep, index: Int) -> some View {
        let tileShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let iconShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let symbol = step.sfSymbol.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "sparkles" : step.sfSymbol
        let animatedOffset: CGFloat = (reduceMotion || hasAppeared) ? 0 : CGFloat(min(index + 1, 4)) * 5

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Image(systemName: symbol)
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(accentColor)
                .frame(width: stepIconSize, height: stepIconSize)
                .background { iconShape.fill(accentColor.opacity(colorScheme == .dark ? 0.20 : 0.12)) }
                .overlay { iconShape.strokeBorder(accentColor.opacity(0.28), lineWidth: 1) }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text(step.badge)
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(accentColor)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)

                    Text(step.title)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Text(FocusedConceptCardView.parseEditorialInlineSpans(step.caption, accentColor: accentColor))
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(4.5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .background { tileShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay(alignment: .leading) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(accentColor.opacity(0.55))
                .frame(width: 3)
                .padding(.vertical, 8)
                .padding(.leading, 1)
                .accessibilityHidden(true)
        }
        .overlay { tileShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .offset(y: animatedOffset)
        .opacity((reduceMotion || hasAppeared) ? 1 : 0.01)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("步骤 \(step.badge)：\(step.title)。\(step.caption)")
    }

    private var diagramConnector: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            VStack(spacing: 1) {
                Rectangle()
                    .fill(accentColor.opacity(0.35))
                    .frame(width: 2, height: 8)
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(accentColor.opacity(0.75))
            }
            .frame(width: stepIconSize)
            .padding(.leading, SharedDesignTokens.Space.compact12)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func comparisonPairSection(pair: EditorialComparisonPair) -> some View {
        let useHorizontalSplit = horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
        if useHorizontalSplit {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                contrastTile(title: pair.badTitle, bodyText: pair.badText, isPositive: false)
                contrastTile(title: pair.goodTitle, bodyText: pair.goodText, isPositive: true)
            }
        } else {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                contrastTile(title: pair.badTitle, bodyText: pair.badText, isPositive: false)
                contrastTile(title: pair.goodTitle, bodyText: pair.goodText, isPositive: true)
            }
        }
    }

    private func contrastTile(title: String, bodyText: String, isPositive: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let tint = isPositive ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
        let symbol = isPositive ? "checkmark.circle.fill" : "xmark.circle.fill"
        let resolvedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? (isPositive ? "生产做法" : "常见踩坑")
            : title

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(resolvedTitle)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(tint)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(FocusedConceptCardView.parseEditorialInlineSpans(bodyText, accentColor: tint))
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                shape.fill(tint.opacity(colorScheme == .dark ? 0.14 : 0.08))
            }
        }
        .overlay {
            shape.strokeBorder(tint.opacity(differentiateWithoutColor ? 0.55 : 0.28), lineWidth: 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(resolvedTitle)：\(bodyText)")
    }

    private var dualPerspectiveFallbackSection: some View {
        let boxShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let humanLabel = lesson.conceptBlock.humanViewLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelLabel = lesson.conceptBlock.modelViewLabel.trimmingCharacters(in: .whitespacesAndNewlines)
        let summaryLines = EditorialTextEngine.splitSentences(lesson.conceptBlock.humanViewSummary)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: "person.crop.circle.fill")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(accentColor)
                        .accessibilityHidden(true)
                    Text(humanLabel.isEmpty ? "业务视角" : humanLabel)
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(accentColor)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(summaryLines.enumerated()), id: \.offset) { _, line in
                        Text(FocusedConceptCardView.parseEditorialInlineSpans(line, accentColor: accentColor))
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(5)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    boxShape.fill(SharedDesignTokens.surfaceInset)
                    boxShape.fill(accentColor.opacity(colorScheme == .dark ? 0.12 : 0.06))
                }
            }
            .overlay { boxShape.strokeBorder(accentColor.opacity(0.22), lineWidth: 1) }

            modelBridgeRow(modelLabel: modelLabel.isEmpty ? "底层实现" : modelLabel)

            if !fallbackGuardrails.isEmpty {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(fallbackGuardrails.enumerated()), id: \.offset) { _, guardrail in
                        HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: "checkmark.shield.fill")
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.statusVerified)
                                .accessibilityHidden(true)
                            Text(FocusedConceptCardView.parseEditorialInlineSpans(guardrail, accentColor: accentColor))
                                .font(SharedTypography.footnote)
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                                .lineSpacing(4.5)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
    }

    private func modelBridgeRow(modelLabel: String) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let leadingPrompt = HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "arrow.down.circle.fill")
                .font(SharedTypography.footnote)
                .foregroundStyle(accentColor)
                .accessibilityHidden(true)
            Text("对应下方代码与协议")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)
                .fixedSize(horizontal: true, vertical: false)
        }
        let modelPill = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "terminal.fill")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(accentColor)
                .accessibilityHidden(true)
            Text(modelLabel)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, 4)
        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                leadingPrompt
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                modelPill
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                leadingPrompt
                modelPill
            }
        }
    }

    private var authoredDiagramSteps: [EditorialDiagramStep]? {
        guard let steps = lesson.conceptBlock.diagramSteps, !steps.isEmpty else { return nil }
        return steps
    }

    private var fallbackGuardrails: [String] {
        lesson.vaultCard.productionChecklist
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .prefix(2)
            .map { $0 }
    }
}
