import SwiftUI

/// Constant-shape stepping-stone node card for the 9-World winding learning path.
/// Triple-encodes Completed, Current Focus, and Upcoming states without punitive lockouts.
internal struct SteppingStoneNodeView: View {
    internal enum NodeState: Hashable, Sendable {
        case completed
        case currentFocus
        case upcoming
    }

    private struct VisualStyle {
        let borderColor: Color
        let borderWidth: CGFloat
        let shadowColor: Color
        let shadowRadius: CGFloat
        let shadowYOffset: CGFloat
        let emblemFill: Color
        let emblemStroke: Color
        let pillForeground: Color
        let pillIconForeground: Color
        let pillTintFill: Color?
        let pillBaseFill: Color
        let pillBorder: Color
        let durationPillTitle: String
        let statusLabel: String
        let statusTone: SemanticStatusTone
        let statusSymbol: String
    }

    private let chapter: ChapterIndexEntry
    private let stepNumber: Int
    private let totalSteps: Int
    private let pillar: PillarID
    private let state: NodeState
    private let isCardUnlocked: Bool
    private let onSelect: @MainActor () -> Void

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .headline) private var emblemSize: CGFloat = 44

    internal init(
        chapter: ChapterIndexEntry,
        stepNumber: Int,
        totalSteps: Int,
        pillar: PillarID,
        state: NodeState,
        isCardUnlocked: Bool,
        onSelect: @escaping @MainActor () -> Void
    ) {
        self.chapter = chapter
        self.stepNumber = stepNumber
        self.totalSteps = totalSteps
        self.pillar = pillar
        self.state = state
        self.isCardUnlocked = isCardUnlocked
        self.onSelect = onSelect
    }

    internal var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let style = resolveStyle(for: palette)
        let cardShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.card,
            style: .continuous
        )

        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                topMetaHeader(palette: palette, style: style)
                chapterTitleLabel
                bottomActionFooter(style: style)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(
                maxWidth: .infinity,
                minHeight: SharedDesignTokens.minimumTapTarget,
                alignment: .leading
            )
            .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { cardShape.strokeBorder(style.borderColor, lineWidth: style.borderWidth) }
            .shadow(
                color: style.shadowColor,
                radius: style.shadowRadius,
                x: 0,
                y: style.shadowYOffset
            )
        }
        .buttonStyle(TactilePressButtonStyle())
        .frame(
            minWidth: SharedDesignTokens.minimumTapTarget,
            minHeight: SharedDesignTokens.minimumTapTarget
        )
        .contentShape(.rect)
        .accessibilityLabel(combinedAccessibilityLabel(statusLabel: style.statusLabel))
        .accessibilityHint("轻点进入第 \(chapter.code) 节微课")
    }

    private func topMetaHeader(
        palette: SharedDesignTokens.WorldSpacePalette,
        style: VisualStyle
    ) -> some View {
        let badge = SemanticStatusBadgeView(
            label: style.statusLabel,
            tone: style.statusTone,
            systemImage: style.statusSymbol
        )

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                stepIdentityCluster(palette: palette, style: style)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                badge
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                stepIdentityCluster(palette: palette, style: style)
                badge
            }
        }
    }

    private func stepIdentityCluster(
        palette: SharedDesignTokens.WorldSpacePalette,
        style: VisualStyle
    ) -> some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            stepEmblem(palette: palette, style: style)

            VStack(alignment: .leading, spacing: 2) {
                Text(stepMetaLabel)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(
                        state == .currentFocus
                            ? SharedDesignTokens.inkPrimary
                            : SharedDesignTokens.inkSecondary
                    )
                    .fixedSize(horizontal: false, vertical: true)

                Text(vaultNumberCaption)
                    .font(SharedTypography.footnote)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func stepEmblem(
        palette: SharedDesignTokens.WorldSpacePalette,
        style: VisualStyle
    ) -> some View {
        let clampedSize = min(max(emblemSize, 40), 56)
        let shape = RoundedRectangle(cornerRadius: clampedSize * 0.28, style: .continuous)

        return emblemGlyph(for: palette)
            .padding(.horizontal, SharedDesignTokens.Space.xxs4)
            .frame(minWidth: clampedSize, minHeight: clampedSize)
            .background {
                shape.fill(style.emblemFill)
            }
            .overlay {
                shape.strokeBorder(style.emblemStroke, lineWidth: state == .completed ? 1.5 : 1)
            }
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private func emblemGlyph(for palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        switch state {
        case .completed:
            Image(systemName: "checkmark.seal.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.statusVerified)
        case .currentFocus:
            Image(systemName: "play.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(
                    colorScheme == .dark
                        ? SharedDesignTokens.canvasPrimary
                        : Color.white
                )
        case .upcoming:
            Text(chapter.code)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    private var chapterTitleLabel: some View {
        Text(chapter.title)
            .font(SharedTypography.cardTitle)
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func bottomActionFooter(style: VisualStyle) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                vaultSummaryRow
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                durationActionPill(style: style)
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                vaultSummaryRow
                durationActionPill(style: style)
            }
        }
    }

    private var vaultSummaryRow: some View {
        let unlocked = isCardUnlocked || state == .completed
        return HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: unlocked ? "checkmark.seal.fill" : "doc.text")
                .font(SharedTypography.footnote)
                .foregroundStyle(
                    unlocked
                        ? SharedDesignTokens.statusVerified
                        : SharedDesignTokens.inkSecondary
                )
                .accessibilityHidden(true)

            Text(vaultSummaryText)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func durationActionPill(style: VisualStyle) -> some View {
        let shape = Capsule()
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Text(style.durationPillTitle)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(style.pillForeground)
                .fixedSize(horizontal: false, vertical: true)

            Image(systemName: "chevron.right")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(style.pillIconForeground)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            ZStack {
                shape.fill(style.pillBaseFill)
                if let tintFill = style.pillTintFill {
                    shape.fill(tintFill)
                }
            }
        }
        .overlay { shape.strokeBorder(style.pillBorder, lineWidth: 1) }
    }

    private func resolveStyle(
        for palette: SharedDesignTokens.WorldSpacePalette
    ) -> VisualStyle {
        switch state {
        case .completed:
            return VisualStyle(
                borderColor: differentiateWithoutColor
                    ? SharedDesignTokens.statusVerified
                    : SharedDesignTokens.borderHairline,
                borderWidth: differentiateWithoutColor ? 1.5 : 1.0,
                shadowColor: SharedDesignTokens.inkPrimary.opacity(0.04),
                shadowRadius: 4,
                shadowYOffset: 2,
                emblemFill: SharedDesignTokens.statusVerified.opacity(0.08),
                emblemStroke: SharedDesignTokens.statusVerified.opacity(0.65),
                pillForeground: SharedDesignTokens.inkPrimary,
                pillIconForeground: SharedDesignTokens.statusVerified,
                pillTintFill: SharedDesignTokens.statusVerified.opacity(0.08),
                pillBaseFill: SharedDesignTokens.surfaceCard,
                pillBorder: SharedDesignTokens.statusVerified.opacity(0.45),
                durationPillTitle: "约 \(chapter.estimatedMinutes) 分钟 · 复盘",
                statusLabel: "已通关",
                statusTone: .verified,
                statusSymbol: "checkmark.seal.fill"
            )
        case .currentFocus:
            return VisualStyle(
                borderColor: palette.accent,
                borderWidth: differentiateWithoutColor ? 2.0 : 1.5,
                shadowColor: palette.accent.opacity(0.18),
                shadowRadius: 10,
                shadowYOffset: 4,
                emblemFill: palette.accent,
                emblemStroke: Color.white.opacity(0.28),
                pillForeground: SharedDesignTokens.inkPrimary,
                pillIconForeground: palette.accent,
                pillTintFill: palette.accent.opacity(0.08),
                pillBaseFill: SharedDesignTokens.surfaceCard,
                pillBorder: palette.accent.opacity(0.55),
                durationPillTitle: "约 \(chapter.estimatedMinutes) 分钟 · 开搞",
                statusLabel: "当前焦点",
                statusTone: .accent(palette.accent),
                statusSymbol: "play.circle.fill"
            )
        case .upcoming:
            return VisualStyle(
                borderColor: SharedDesignTokens.borderHairline,
                borderWidth: 1.0,
                shadowColor: SharedDesignTokens.inkPrimary.opacity(0.04),
                shadowRadius: 4,
                shadowYOffset: 2,
                emblemFill: SharedDesignTokens.surfaceInset,
                emblemStroke: differentiateWithoutColor
                    ? palette.accent.opacity(0.55)
                    : SharedDesignTokens.borderHairline,
                pillForeground: SharedDesignTokens.inkSecondary,
                pillIconForeground: SharedDesignTokens.inkSecondary,
                pillTintFill: nil,
                pillBaseFill: SharedDesignTokens.surfaceInset,
                pillBorder: SharedDesignTokens.borderHairline,
                durationPillTitle: "约 \(chapter.estimatedMinutes) 分钟 · 直达",
                statusLabel: "待探索",
                statusTone: .neutral,
                statusSymbol: "safari.fill"
            )
        }
    }

    private var stepMetaLabel: String {
        stepNumber == totalSteps ? "第 \(chapter.code) 节 · 收官" : "第 \(chapter.code) 节"
    }

    private var vaultNumberCaption: String {
        let num = formattedCardNumber(chapter.vaultCardNumber)
        return (isCardUnlocked || state == .completed) ? "手账 #\(num) 已收录" : "手账 #\(num)"
    }

    private var vaultSummaryText: String {
        let num = formattedCardNumber(chapter.vaultCardNumber)
        return (isCardUnlocked || state == .completed)
            ? "手账 #\(num) 已收录 · \(chapter.vaultCardTitle)"
            : "解锁手账 #\(num) · \(chapter.vaultCardTitle)"
    }

    private func combinedAccessibilityLabel(statusLabel: String) -> String {
        let num = formattedCardNumber(chapter.vaultCardNumber)
        return "第 \(chapter.code) 节，\(statusLabel)，\(chapter.title)，预计 \(chapter.estimatedMinutes) 分钟，关联手账 #\(num) \(chapter.vaultCardTitle)"
    }

    private func formattedCardNumber(_ number: Int) -> String {
        let clamped = max(0, number)
        return clamped < 10 ? "0\(clamped)" : "\(clamped)"
    }
}
