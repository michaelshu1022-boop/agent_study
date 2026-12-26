import SwiftUI
import WidgetKit

struct QuickFocusEntry: TimelineEntry, Sendable {
    let date: Date
    let snapshot: WidgetStudySnapshot
}

struct QuickFocusProvider: TimelineProvider {
    func placeholder(in context: Context) -> QuickFocusEntry {
        QuickFocusEntry(date: Date.now, snapshot: SharedWidgetSnapshotStore.load())
    }

    func getSnapshot(in context: Context, completion: @escaping (QuickFocusEntry) -> Void) {
        completion(QuickFocusEntry(date: Date.now, snapshot: SharedWidgetSnapshotStore.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<QuickFocusEntry>) -> Void) {
        let now = Date.now
        let entry = QuickFocusEntry(date: now, snapshot: SharedWidgetSnapshotStore.load())
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct QuickFocusLockScreenView: View {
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

    private var completionFraction: Double {
        let total = max(1, entry.snapshot.totalChapters)
        let ratio = Double(entry.snapshot.completedChapters) / Double(total)
        return min(max(ratio, 0), 1)
    }

    private var circularAccessory: some View {
        let hasDue = entry.snapshot.dueReviewCount > 0
        let centerText = hasDue ? "\(entry.snapshot.dueReviewCount)" : entry.snapshot.nextChapterCode

        return Gauge(value: completionFraction) {
            Image(systemName: entry.snapshot.activePillar.symbolName)
                .widgetAccentable()
        } currentValueLabel: {
            Text(centerText)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
        }
        .gaugeStyle(.accessoryCircular)
        .widgetAccentable()
        .widgetURL(URL(string: "agentstudy://review/drill"))
        .accessibilityLabel(
            hasDue
                ? "今日待复盘 \(entry.snapshot.dueReviewCount) 张闪卡"
                : "已完成 \(entry.snapshot.completedChapters) 节，下一节 \(entry.snapshot.nextChapterCode)"
        )
    }

    private var rectangularAccessory: some View {
        let focus = entry.snapshot.studioPreference.focusMode
        let detailLine: String = if entry.snapshot.dueReviewCount > 0 && focus != .nextLesson {
            "待复盘 \(entry.snapshot.dueReviewCount) 张 · 第 \(entry.snapshot.nextChapterCode) 节"
        } else {
            "第 \(entry.snapshot.nextChapterCode) 节 · \(entry.snapshot.nextChapterTitle)"
        }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Label(focus.displayTitle, systemImage: entry.snapshot.activePillar.symbolName)
                .font(SharedTypography.footnote.weight(.semibold))
                .lineLimit(1)
                .widgetAccentable()

            Text(detailLine)
                .font(SharedTypography.footnote)
                .lineLimit(1)
                .minimumScaleFactor(0.88)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .widgetURL(entry.snapshot.primaryDeepLinkURL ?? URL(string: "agentstudy://resume"))
    }

    private var inlineAccessory: some View {
        Label(
            "\(entry.snapshot.nextChapterCode) · \(entry.snapshot.studioPreference.focusMode.conciseActionLabel)",
            systemImage: entry.snapshot.activePillar.symbolName
        )
        .widgetURL(entry.snapshot.primaryDeepLinkURL ?? URL(string: "agentstudy://resume"))
    }
}

struct QuickFocusLockScreenWidget: Widget {
    let kind = "QuickFocusLockScreenWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: QuickFocusProvider()) { entry in
            QuickFocusLockScreenView(entry: entry)
        }
        .configurationDisplayName("锁屏专注速览")
        .description("在锁屏一眼看清下一节微课或待复盘闪卡，抬手直达学习闭环。")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}
