import SwiftUI

/// Duolingo × Craft editorial opening block pairing our velvety-matte Panda mascot
/// with a warm speech-bubble hook and human opening context for Step 1 of a micro-lesson.
public struct LessonEditorialHookView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let lesson: MicroLesson
    private let accentColor: Color

    public init(lesson: MicroLesson, accentColor: Color) {
        self.lesson = lesson
        self.accentColor = accentColor
    }

    public var body: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    pandaAvatar
                    speechBubbleCard
                }
            } else {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    pandaAvatar
                        .padding(.top, SharedDesignTokens.Space.xxs4)
                    speechBubbleCard
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilitySummary)
    }

    private var pandaAvatar: some View {
        PandaMascotView(pose: .encouraging, size: 54)
            .accessibilityHidden(true)
    }

    private var speechBubbleCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let washOpacity = colorScheme == .dark ? 0.14 : 0.07
        let borderOpacity = differentiateWithoutColor ? 0.55 : (colorScheme == .dark ? 0.34 : 0.24)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            bubbleEyebrowRow

            Text(leadHookText)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            if let openingBodyText {
                Text(openingBodyText)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(5)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(accentColor.opacity(washOpacity))
            }
            .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.16 : 0.04), radius: 8, x: 0, y: 3)
        }
        .overlay {
            shape.strokeBorder(accentColor.opacity(borderOpacity), lineWidth: differentiateWithoutColor ? 1.5 : 1)
        }
    }

    private var bubbleEyebrowRow: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "quote.bubble.fill")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .accessibilityHidden(true)

                Text("先抓住重点")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(accentColor)
                    .lineLimit(1)
                    .fixedSize(horizontal: true, vertical: false)
            }

            Spacer(minLength: SharedDesignTokens.Space.xs8)

            codeChip
        }
    }

    private var codeChip: some View {
        let chipShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Text(lesson.code)
            .font(SharedTypography.protocolBadge)
            .monospacedDigit()
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, 2)
            .background { chipShape.fill(SharedDesignTokens.surfaceCard.opacity(colorScheme == .dark ? 0.7 : 0.9)) }
            .overlay { chipShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var leadHookText: String {
        if let authoredHook = lesson.conceptBlock.hookLine?.trimmingCharacters(in: .whitespacesAndNewlines),
           !authoredHook.isEmpty {
            return authoredHook
        }
        return lesson.hookBlock.headline.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var openingBodyText: String? {
        let trimmed = lesson.hookBlock.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != leadHookText else { return nil }
        return trimmed
    }

    private var accessibilitySummary: String {
        if let openingBodyText {
            return "学习引子：\(leadHookText)。\(openingBodyText)"
        }
        return "学习引子：\(leadHookText)"
    }
}
