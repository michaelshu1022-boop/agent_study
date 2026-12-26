import AppIntents
import SwiftUI
import WidgetKit

/// Small (`systemSmall`) first-principles card: chapter code + single active pitfall prompt/takeaway
/// + 1 primary flip action. Zero filler stats, streaks, or badges.
struct DailyFlashcardSmallView: View {
    private let entry: DailyFlashcardEntry
    private let palette: SharedDesignTokens.WorldSpacePalette

    init(
        entry: DailyFlashcardEntry,
        palette: SharedDesignTokens.WorldSpacePalette
    ) {
        self.entry = entry
        self.palette = palette
    }

    var body: some View {
        let isFlipped = entry.snapshot.isFlashcardFlipped

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                WidgetTintedAccentImage(
                    systemName: entry.card.pillar.symbolName,
                    tint: palette.accent
                )
                Text(isFlipped ? "要点解析 · \(entry.card.chapterCode)" : "第 \(entry.card.chapterCode) 课")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }

            Text(isFlipped ? entry.card.takeaway : entry.card.prompt)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.9)

            Spacer(minLength: 0)

            WidgetPrimaryActionButton(
                title: isFlipped ? "看题目" : "查看答案",
                systemImage: "arrow.triangle.2.circlepath",
                intent: FlipDailyCardIntent(),
                accent: palette.accent,
                isProminent: true
            )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(URL(string: "agentstudy://review"))
    }
}

/// Medium (`systemMedium`) editorial card: unit tag + active flashcard prompt/takeaway
/// + focused 2-action row (`FlipDailyCardIntent` + `NextFlashcardIntent`).
struct DailyFlashcardMediumView: View {
    private let entry: DailyFlashcardEntry
    private let palette: SharedDesignTokens.WorldSpacePalette

    init(
        entry: DailyFlashcardEntry,
        palette: SharedDesignTokens.WorldSpacePalette
    ) {
        self.entry = entry
        self.palette = palette
    }

    var body: some View {
        let isFlipped = entry.snapshot.isFlashcardFlipped

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                WidgetTintedAccentImage(
                    systemName: entry.card.pillar.symbolName,
                    tint: palette.accent
                )
                Text(isFlipped ? "要点解析 · \(entry.card.chapterCode)" : "\(entry.card.pillar.shortTitle) · \(entry.card.chapterCode)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text(entry.card.protocolHint)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }

            Text(isFlipped ? entry.card.takeaway : entry.card.prompt)
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.92)

            Spacer(minLength: 0)

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                WidgetPrimaryActionButton(
                    title: isFlipped ? "看题目" : "查看答案",
                    systemImage: "arrow.triangle.2.circlepath",
                    intent: FlipDailyCardIntent(),
                    accent: palette.accent,
                    isProminent: true
                )
                WidgetPrimaryActionButton(
                    title: "下一张",
                    systemImage: "forward.fill",
                    intent: NextFlashcardIntent(),
                    accent: palette.accent,
                    isProminent: false
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(entry.snapshot.primaryDeepLinkURL ?? URL(string: "agentstudy://review"))
    }
}

/// Large (`systemLarge`) calm 2-block vertical rhythm:
/// Block 1 = today's featured flashcard;
/// Block 2 = 1-tap jump into the next lesson chapter via safe `Link`.
struct DailyFlashcardLargeView: View {
    private let entry: DailyFlashcardEntry
    private let palette: SharedDesignTokens.WorldSpacePalette

    init(
        entry: DailyFlashcardEntry,
        palette: SharedDesignTokens.WorldSpacePalette
    ) {
        self.entry = entry
        self.palette = palette
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            primaryFlashcardBlock
            nextChapterJumpBlock
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(entry.snapshot.primaryDeepLinkURL ?? URL(string: "agentstudy://review"))
    }

    private var primaryFlashcardBlock: some View {
        let isFlipped = entry.snapshot.isFlashcardFlipped

        return WidgetAdaptiveCardChrome(
            surfaceFinish: entry.snapshot.studioPreference.surfaceFinish,
            palette: palette,
            cornerRadius: SharedDesignTokens.Radius.card
        ) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    WidgetTintedAccentImage(
                        systemName: entry.card.pillar.symbolName,
                        tint: palette.accent
                    )
                    Text("\(entry.card.pillar.shortTitle) · 第 \(entry.card.chapterCode) 课")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text(entry.card.protocolHint)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                }

                Text(isFlipped ? "要点解析" : "每日闪卡")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                Text(isFlipped ? entry.card.takeaway : entry.card.prompt)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(5)
                    .minimumScaleFactor(0.9)

                Spacer(minLength: 0)

                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    WidgetPrimaryActionButton(
                        title: isFlipped ? "看题目" : "查看答案",
                        systemImage: "arrow.triangle.2.circlepath",
                        intent: FlipDailyCardIntent(),
                        accent: palette.accent,
                        isProminent: true
                    )
                    WidgetPrimaryActionButton(
                        title: "下一张",
                        systemImage: "forward.fill",
                        intent: NextFlashcardIntent(),
                        accent: palette.accent,
                        isProminent: false
                    )
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private var nextChapterJumpBlock: some View {
        if let resumeURL = URL(string: "agentstudy://resume") {
            Link(destination: resumeURL) {
                nextChapterRow
            }
        } else {
            nextChapterRow
        }
    }

    private var nextChapterRow: some View {
        WidgetAdaptiveCardChrome(
            surfaceFinish: entry.snapshot.studioPreference.surfaceFinish,
            palette: palette,
            cornerRadius: SharedDesignTokens.Radius.inset
        ) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("继续学习 · 第 \(entry.snapshot.nextChapterCode) 课")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                    Text(entry.snapshot.nextChapterTitle)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                WidgetTintedAccentImage(
                    systemName: "arrow.right.circle.fill",
                    tint: palette.accent,
                    font: SharedTypography.subheadline
                )
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("继续学习第 \(entry.snapshot.nextChapterCode) 课 \(entry.snapshot.nextChapterTitle)")
    }
}
