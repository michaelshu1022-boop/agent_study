import SwiftUI

/// Single-surface Duolingo-clarity concept card that replaces multi-tab concept chrome
/// and cleanly separates plain-language explanation from dedicated interactive code blocks.
public struct FocusedConceptCardView: View {
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .title3) private var iconTileSize: CGFloat = 44

    private let lesson: MicroLesson
    private let accentColor: Color

    public init(lesson: MicroLesson, accentColor: Color) {
        self.lesson = lesson
        self.accentColor = accentColor
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            headerMetaRow

            Text(lesson.hookBlock.headline)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)

            conceptSurfaceCard
        }
    }

    private var headerMetaRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                conceptPillBadge
                durationLabel
                Spacer(minLength: 0)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                conceptPillBadge
                durationLabel
            }
        }
    }

    private var conceptPillBadge: some View {
        SemanticStatusBadgeView(
            label: "核心概念",
            tone: .accent(accentColor),
            systemImage: "sparkles"
        )
    }

    private var durationLabel: some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "clock")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)
            Text("\(lesson.code) · 约 \(lesson.estimatedMinutes) 分钟")
                .font(SharedTypography.footnote.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    private var conceptSurfaceCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let strokeWidth: CGFloat = differentiateWithoutColor ? 1.5 : 1

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            explanationHeaderRow

            if !takeawayBullets.isEmpty {
                Divider()
                    .overlay(SharedDesignTokens.borderHairline)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(takeawayBullets.enumerated()), id: \.offset) { _, point in
                        takeawayRow(text: point)
                    }
                }
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            shape
                .fill(SharedDesignTokens.surfaceCard)
                .shadow(color: Color.black.opacity(0.05), radius: 10, x: 0, y: 4)
        }
        .overlay {
            shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: strokeWidth)
        }
    }

    private var explanationHeaderRow: some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Text(lesson.conceptBlock.plainExplanation)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(6)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: SharedDesignTokens.Space.xxs4)

            symbolIconTile
        }
    }

    private var symbolIconTile: some View {
        let tileShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let symbolName = lesson.hookBlock.sfSymbol.isEmpty ? "cpu" : lesson.hookBlock.sfSymbol

        return Image(systemName: symbolName)
            .font(SharedTypography.cardTitle.weight(.semibold))
            .foregroundStyle(accentColor)
            .frame(width: iconTileSize, height: iconTileSize)
            .background {
                ZStack {
                    tileShape.fill(SharedDesignTokens.surfaceInset)
                    tileShape.fill(accentColor.opacity(0.12))
                }
            }
            .overlay {
                tileShape.strokeBorder(accentColor.opacity(0.28), lineWidth: 1)
            }
            .accessibilityHidden(true)
    }

    private func takeawayRow(text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "checkmark.circle.fill")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(accentColor)
                .accessibilityHidden(true)

            Text(text)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(4)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var takeawayBullets: [String] {
        var result: [String] = []
        let checklistItems = lesson.vaultCard.productionChecklist
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        for item in checklistItems.prefix(2) {
            if !result.contains(item) {
                result.append(item)
            }
        }
        let summary = lesson.conceptBlock.humanViewSummary
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if !summary.isEmpty,
           summary != lesson.conceptBlock.plainExplanation.trimmingCharacters(in: .whitespacesAndNewlines),
           !result.contains(summary),
           result.count < 3 {
            result.append(summary)
        }
        return result
    }
}
