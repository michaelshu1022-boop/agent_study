import SwiftUI

/// Primary 3D tactile flashcard stage with damped spring `.rotation3DEffect`,
/// `accessibilityReduceMotion` 0.18s opacity crossfade fallback, and iPad hardware
/// keyboard `Space` shortcut.
public struct Flashcard3DStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .headline) private var squircleSize: CGFloat = 38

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

        Button(action: onToggleFlip) {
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
            "核心要点：\(card.takeaway)。协议示例：\(card.protocolHint)"
        } else {
            "闪卡问题，\(card.pillar.shortTitle) 第 \(card.chapterCode) 课：\(card.prompt)"
        }
    }

    private var frontFaceCard: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                cardHeader(showingBack: false)

                Text(card.prompt)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(minHeight: 120, alignment: .topLeading)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    monoStripRow(
                        label: "协议示例",
                        symbolName: "terminal.fill",
                        text: card.protocolHint,
                        fillColor: SharedDesignTokens.surfaceInset
                    )
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "hand.tap.fill")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                        Text("点击查看答案")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private var backFaceCard: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                cardHeader(showingBack: true)

                Text(card.prompt)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("核心要点")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                        Text(card.takeaway)
                            .font(SharedTypography.body)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(5)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                monoStripRow(
                    label: "协议示例",
                    symbolName: "terminal.fill",
                    text: card.protocolHint,
                    fillColor: SharedDesignTokens.surfaceCard
                )

                if let state = cardState, state.repetitions > 0 || state.lapses > 0 {
                    memoryRhythmRow(state: state)
                }
            }
        }
    }

    private func cardHeader(showingBack: Bool) -> some View {
        let badge: SemanticStatusBadgeView
        if showingBack {
            badge = SemanticStatusBadgeView(
                label: "核心要点",
                tone: .verified,
                systemImage: "checkmark.seal.fill"
            )
        } else if cardState?.needsLessonReview == true {
            badge = SemanticStatusBadgeView(
                label: "重点复习",
                tone: .warning,
                systemImage: "arrow.counterclockwise"
            )
        } else {
            badge = SemanticStatusBadgeView(
                label: "快速自测",
                tone: .neutral,
                systemImage: "questionmark.circle.fill"
            )
        }

        let originCluster = HStack(spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(
                symbolName: card.pillar.symbolName,
                palette: palette,
                size: min(max(squircleSize, 34), 44)
            )
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text("\(card.pillar.learningUnitLabel) · \(card.pillar.shortTitle)")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("第 \(card.chapterCode) 课")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                originCluster
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                badge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                originCluster
                badge
            }
        }
    }

    private func monoStripRow(label: String, symbolName: String, text: String, fillColor: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(label)
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            Text(text)
                .font(SharedTypography.protocolCode)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(fillColor) }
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
}
