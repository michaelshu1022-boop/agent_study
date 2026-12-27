import SwiftUI

/// Full-width editorial opening card framing the lesson's beginner intuition and
/// prerequisite context at the top of Step 1 without outer margin clutter.
public struct LessonEditorialHookView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let lesson: MicroLesson
    private let accentColor: Color

    public init(lesson: MicroLesson, accentColor: Color) {
        self.lesson = lesson
        self.accentColor = accentColor
    }

    public var body: some View {
        editorialHookCard
            .accessibilityElement(children: .combine)
            .accessibilityLabel(accessibilitySummary)
    }

    private var editorialHookCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let washOpacity = colorScheme == .dark ? 0.14 : 0.07
        let borderOpacity = differentiateWithoutColor ? 0.55 : (colorScheme == .dark ? 0.34 : 0.24)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            cardEyebrowRow

            Text(leadHookText)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4.5)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            if !openingBodyParagraphs.isEmpty {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(openingBodyParagraphs.enumerated()), id: \.offset) { _, paragraph in
                        Text(FocusedConceptCardView.parseEditorialInlineSpans(paragraph))
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .lineSpacing(5.5)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
        .padding(20)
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

    private var cardEyebrowRow: some View {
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
        let headline = lesson.hookBlock.headline.trimmingCharacters(in: .whitespacesAndNewlines)
        if !headline.isEmpty {
            return headline
        }
        if let authoredHook = lesson.conceptBlock.hookLine?.trimmingCharacters(in: .whitespacesAndNewlines),
           !authoredHook.isEmpty {
            return authoredHook
        }
        return lesson.title
    }

    private var openingBodyParagraphs: [String] {
        let trimmed = lesson.hookBlock.body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, trimmed != leadHookText else { return [] }
        return trimmed
            .components(separatedBy: "\n\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    private var accessibilitySummary: String {
        if !openingBodyParagraphs.isEmpty {
            let joined = openingBodyParagraphs
                .map { String(FocusedConceptCardView.parseEditorialInlineSpans($0).characters) }
                .joined(separator: " ")
            return "本课重点：\(leadHookText)。\(joined)"
        }
        return "本课重点：\(leadHookText)"
    }
}
