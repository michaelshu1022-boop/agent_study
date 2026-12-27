import AppIntents
import SwiftUI
import WidgetKit

struct DailyFlashcardEntry: TimelineEntry, Sendable {
    let date: Date
    let snapshot: WidgetStudySnapshot
    let card: FlashcardItem
    let totalCards: Int
}

struct DailyFlashcardProvider: TimelineProvider {
    private static let fallbackCard = FlashcardItem(
        id: "fc-fallback",
        pillar: .llmFoundations,
        chapterCode: "1.5",
        prompt: "本地 stdio 模式下，为什么一句 print() 会导致 MCP 客户端直接断连？",
        takeaway: "stdout 仅承载 JSON-RPC 2.0 报文，所有调试日志必须写入 stderr。",
        protocolHint: "stdio · stderr-only"
    )

    func placeholder(in context: Context) -> DailyFlashcardEntry {
        makeEntry(at: Date.now)
    }

    func getSnapshot(in context: Context, completion: @escaping (DailyFlashcardEntry) -> Void) {
        completion(makeEntry(at: Date.now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DailyFlashcardEntry>) -> Void) {
        let now = Date.now
        let entry = makeEntry(at: now)
        let nextRefresh = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }

    private func makeEntry(at date: Date) -> DailyFlashcardEntry {
        let snapshot = SharedWidgetSnapshotStore.load()
        let cards = loadBundledFlashcards()
        let count = max(1, cards.count)
        let safeIndex = abs(snapshot.activeFlashcardIndex) % count
        let selected = cards.isEmpty ? Self.fallbackCard : cards[safeIndex]
        return DailyFlashcardEntry(
            date: date,
            snapshot: snapshot,
            card: selected,
            totalCards: count
        )
    }

    private func loadBundledFlashcards() -> [FlashcardItem] {
        guard
            let url = Bundle.main.url(forResource: "flashcards", withExtension: "json"),
            let data = try? Data(contentsOf: url),
            let decoded = try? JSONDecoder().decode([FlashcardItem].self, from: data),
            !decoded.isEmpty
        else {
            return [Self.fallbackCard]
        }
        return decoded
    }
}

struct DailyFlashcardWidgetView: View {
    @Environment(\.widgetFamily) private var family
    private let entry: DailyFlashcardEntry

    init(entry: DailyFlashcardEntry) {
        self.entry = entry
    }

    var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: entry.snapshot.effectiveThemeKey)

        Group {
            switch family {
            case .systemSmall:
                DailyFlashcardSmallView(entry: entry, palette: palette)
            case .systemLarge:
                DailyFlashcardLargeView(entry: entry, palette: palette)
            default:
                DailyFlashcardMediumView(entry: entry, palette: palette)
            }
        }
        .containerBackground(for: .widget) {
            WidgetContainerBackdrop(
                surfaceFinish: entry.snapshot.studioPreference.surfaceFinish,
                palette: palette
            )
        }
    }
}

struct DailyFlashcardWidget: Widget {
    let kind = "DailyFlashcardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DailyFlashcardProvider()) { entry in
            DailyFlashcardWidgetView(entry: entry)
        }
        .configurationDisplayName("每日闪卡")
        .description("在桌面查看每日一张重点闪卡，点按即可翻面查看解析。")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
