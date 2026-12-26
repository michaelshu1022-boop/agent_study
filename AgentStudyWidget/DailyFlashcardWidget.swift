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
        pillar: .mcp,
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
    @Environment(\.widgetRenderingMode) private var renderingMode
    private let entry: DailyFlashcardEntry

    init(entry: DailyFlashcardEntry) {
        self.entry = entry
    }

    var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: entry.card.pillar.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            headerBar(palette: palette)

            Text(entry.snapshot.isFlashcardFlipped ? entry.card.takeaway : entry.card.prompt)
                .font(family == .systemSmall ? SharedTypography.footnote.weight(.semibold) : SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(family == .systemSmall ? 4 : 3)
                .minimumScaleFactor(0.9)

            Spacer(minLength: 0)

            footerControls(palette: palette)
        }
        .containerBackground(for: .widget) {
            ZStack {
                SharedDesignTokens.canvasPrimary
                if renderingMode == .fullColor {
                    palette.bezelGradient.opacity(0.22)
                }
            }
        }
    }

    private func headerBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: entry.card.pillar.symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(palette.accent)

            Text(entry.snapshot.isFlashcardFlipped ? "破局口诀 · \(entry.card.chapterCode)" : entry.card.protocolHint)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1)

            Spacer(minLength: 0)

            if family != .systemSmall {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.accentTerracotta)
                        .accessibilityHidden(true)
                    Text("\(entry.snapshot.streakDays)天")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
        }
    }

    private func footerControls(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button(intent: FlipDailyCardIntent()) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: "arrow.triangle.2.circlepath")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text(entry.snapshot.isFlashcardFlipped ? "看题面" : "翻面解惑")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, 6)
                .background {
                    ZStack {
                        Capsule().fill(SharedDesignTokens.surfaceCard)
                        Capsule().fill(palette.accent.opacity(0.08))
                    }
                }
                .overlay {
                    Capsule().strokeBorder(palette.accent, lineWidth: 1.5)
                }
            }
            .buttonStyle(.plain)

            if family != .systemSmall {
                Button(intent: NextFlashcardIntent()) {
                    Label("下一张", systemImage: "forward.fill")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, 6)
                        .background(
                            Capsule().fill(SharedDesignTokens.surfaceCard)
                        )
                        .overlay(
                            Capsule().strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct DailyFlashcardWidget: Widget {
    let kind = "DailyFlashcardWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DailyFlashcardProvider()) { entry in
            DailyFlashcardWidgetView(entry: entry)
        }
        .configurationDisplayName("今日避坑闪卡")
        .description("免打开主应用，在桌面直接翻转并切换智能体协议与框架避坑闪卡。")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
