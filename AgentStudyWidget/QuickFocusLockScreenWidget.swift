import SwiftUI
import WidgetKit

struct QuickFocusEntry: TimelineEntry, Sendable {
    let date: Date
    let snapshot: WidgetStudySnapshot
    let mood: PandaStreakMood
    let effectiveStreakDays: Int
    let effectiveMissedDays: Int
}

struct QuickFocusProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickFocusEntry {
        makeEntry(snapshot: SharedWidgetSnapshotStore.load(), at: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickFocusEntry) -> Void) {
        let snapshot = SharedWidgetSnapshotStore.load()
        if context.isPreview, snapshot.updatedAt == .distantPast, snapshot.previewMoodOverride == nil {
            completion(
                QuickFocusEntry(
                    date: .now,
                    snapshot: snapshot,
                    mood: .momentumFire,
                    effectiveStreakDays: PandaStreakMood.momentumFire.sampleStreakDays,
                    effectiveMissedDays: PandaStreakMood.momentumFire.sampleMissedDays
                )
            )
            return
        }
        completion(makeEntry(snapshot: snapshot, at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickFocusEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let snapshot = SharedWidgetSnapshotStore.load()
        let currentEntry = makeEntry(snapshot: snapshot, at: now, calendar: calendar)
        let nextTransition = PandaStreakMood.nextMoodTransitionDate(
            from: snapshot,
            after: now,
            calendar: calendar
        )

        var entries = [currentEntry]
        if nextTransition > now {
            entries.append(makeEntry(snapshot: snapshot, at: nextTransition, calendar: calendar))
        }
        let reloadDate = nextTransition > now
            ? nextTransition
            : (calendar.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800))
        completion(Timeline(entries: entries, policy: .after(reloadDate)))
    }

    private func makeEntry(
        snapshot: WidgetStudySnapshot,
        at date: Date,
        calendar: Calendar = .current
    ) -> QuickFocusEntry {
        let resolvedMood = PandaStreakMood.resolve(from: snapshot, at: date, calendar: calendar)
        let isPreview = snapshot.previewMoodOverride != nil
        let streakDays = isPreview ? resolvedMood.sampleStreakDays : snapshot.streakDays
        let missedDays = isPreview
            ? resolvedMood.sampleMissedDays
            : PandaStreakMood.missedDays(from: snapshot.lastStudyDayKey, at: date, calendar: calendar)
        return QuickFocusEntry(
            date: date,
            snapshot: snapshot,
            mood: resolvedMood,
            effectiveStreakDays: streakDays,
            effectiveMissedDays: missedDays
        )
    }
}

struct QuickFocusLockScreenView: View {
    private static let resumeURL = URL(string: "agentstudy://resume")
    @Environment(\.widgetFamily) private var family
    private let entry: QuickFocusEntry

    init(entry: QuickFocusEntry) {
        self.entry = entry
    }

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                circularAccessory
            case .accessoryRectangular:
                rectangularAccessory
            case .accessoryInline:
                inlineAccessory
            default:
                rectangularAccessory
            }
        }
        .containerBackground(for: .widget) {
            Color.clear
        }
    }

    private var activeMood: PandaStreakMood {
        entry.mood
    }

    private var focusMode: WidgetStudySnapshot.FocusActionMode {
        entry.snapshot.studioPreference.focusMode
    }

    private var surfaceFinish: WidgetStudySnapshot.SurfaceFinish {
        entry.snapshot.studioPreference.surfaceFinish
    }

    private var worldAccent: Color {
        SharedDesignTokens.spacePalette(for: entry.snapshot.effectiveThemeKey).accent
    }

    private var primaryURL: URL? {
        entry.snapshot.primaryDeepLinkURL ?? Self.resumeURL
    }

    private var counterText: String {
        activeMood.formattedCounterText(
            streakDays: entry.effectiveStreakDays,
            missedDays: entry.effectiveMissedDays,
            previousStreak: entry.snapshot.previousStreakBeforeBreak
        )
    }

    private var headlineText: String {
        activeMood.resolvedHeadline(
            streakDays: entry.effectiveStreakDays,
            missedDays: entry.effectiveMissedDays,
            previousStreak: entry.snapshot.previousStreakBeforeBreak
        )
    }

    private var rectangularTitle: String {
        switch focusMode {
        case .streakCompanion:
            "\(activeMood.shortBadgeLabel) · \(counterText)"
        case .nextLesson:
            "继续学习 · \(counterText)"
        case .quickReview30s:
            "快速复习 · \(counterText)"
        }
    }

    private var rectangularSymbolName: String {
        focusMode == .streakCompanion ? activeMood.symbolName : focusMode.symbolName
    }

    private var rectangularPrimaryLine: String {
        switch focusMode {
        case .streakCompanion:
            headlineText
        case .nextLesson:
            "第 \(entry.snapshot.nextChapterCode) 课 · \(entry.snapshot.nextChapterTitle)"
        case .quickReview30s:
            entry.snapshot.dueReviewCount > 0
                ? "待复习 \(entry.snapshot.dueReviewCount) 张 · 轻点速练"
                : "快速复习 · 轻点巩固"
        }
    }

    private var rectangularSecondaryLine: String {
        switch focusMode {
        case .streakCompanion:
            "第 \(entry.snapshot.nextChapterCode) 课 · \(entry.snapshot.nextChapterTitle)"
        case .nextLesson, .quickReview30s:
            headlineText
        }
    }

    private var inlineText: String {
        switch focusMode {
        case .streakCompanion:
            "\(counterText) · \(activeMood.shortBadgeLabel)"
        case .nextLesson:
            "第 \(entry.snapshot.nextChapterCode) 课 · \(counterText)"
        case .quickReview30s:
            entry.snapshot.dueReviewCount > 0
                ? "待复习 \(entry.snapshot.dueReviewCount) 张 · \(counterText)"
                : "快速复习 · \(counterText)"
        }
    }

    private var completionFraction: Double {
        let total = max(1, entry.snapshot.totalChapters)
        let ratio = Double(entry.snapshot.completedChapters) / Double(total)
        return min(max(ratio, 0), 1)
    }

    private var circularAccessory: some View {
        Gauge(value: completionFraction) {
            Image(systemName: rectangularSymbolName)
                .widgetAccentable()
        } currentValueLabel: {
            Text(counterText)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
        .gaugeStyle(.accessoryCircular)
        .tint(surfaceFinish == .worldTinted ? worldAccent : Color.primary)
        .widgetAccentable()
        .widgetURL(primaryURL)
        .accessibilityLabel("\(focusMode.displayTitle)，\(activeMood.displayName)，\(counterText)，\(rectangularPrimaryLine)")
    }

    private var rectangularAccessory: some View {
        let content = VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Label(rectangularTitle, systemImage: rectangularSymbolName)
                .font(SharedTypography.footnote.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.82)
                .foregroundStyle(surfaceFinish == .worldTinted ? worldAccent : Color.primary)
                .widgetAccentable()

            Text(rectangularPrimaryLine)
                .font(SharedTypography.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.84)

            Text(rectangularSecondaryLine)
                .font(SharedTypography.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.84)
        }
        .frame(maxWidth: .infinity, alignment: .leading)

        return Group {
            if surfaceFinish == .liquidGlass {
                ZStack {
                    AccessoryWidgetBackground()
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    content
                        .padding(.horizontal, 8)
                        .padding(.vertical, 6)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.24), lineWidth: 1)
                )
            } else if surfaceFinish == .worldTinted {
                HStack(spacing: 6) {
                    Capsule()
                        .fill(worldAccent)
                        .frame(width: 3)
                        .widgetAccentable()
                    content
                }
            } else {
                content
            }
        }
        .widgetURL(primaryURL)
    }

    private var inlineAccessory: some View {
        Label(inlineText, systemImage: rectangularSymbolName)
            .widgetURL(primaryURL)
    }
}

struct QuickFocusLockScreenWidget: Widget {
    let kind = "QuickFocusLockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickFocusProvider()) { entry in
            QuickFocusLockScreenView(entry: entry)
        }
        .configurationDisplayName("锁屏熊猫连胜")
        .description("在锁屏实时查看熊猫连胜状态，轻点一键继续学习。")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

