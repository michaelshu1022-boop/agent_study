import Foundation
import Observation

/// Main-actor observable state and lazily indexed bilingual search engine for Knowledge Notes (`#01`–`#63`).
/// Builds and caches per-card search haystacks on demand when a search query is active so SwiftUI views
/// read `filteredCards` and `metrics` directly at 120Hz with zero `.filter` work inside `var body`.
@MainActor
@Observable
public final class CraftVaultStore {
    /// Canonical 9 semantic tags matching all 9 curriculum unit JSONs 1:1.
    public static let canonicalTags: [String] = [
        "#协议规范", "#安全防护", "#状态机", "#架构选型",
        "#循环控制", "#状态图", "#轻量内核", "#缓存优化", "#求职面试"
    ]

    public enum StatusFilter: String, CaseIterable, Hashable, Identifiable, Sendable {
        case all, unlocked, favorited, mastered, withEvolutionTip

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .all: "全部"
            case .unlocked: "已解锁"
            case .favorited: "收藏"
            case .mastered: "已掌握"
            case .withEvolutionTip: "版本更新"
            }
        }

        public var symbolName: String {
            switch self {
            case .all: "square.grid.2x2.fill"
            case .unlocked: "lock.open.fill"
            case .favorited: "bookmark.fill"
            case .mastered: "checkmark.seal.fill"
            case .withEvolutionTip: "arrow.triangle.2.circlepath"
            }
        }
    }

    public struct ProgressMetrics: Equatable, Sendable {
        public let totalCount: Int
        public let unlockedCount: Int
        public let favoriteCount: Int
        public let masteredCount: Int
        public let evolutionCount: Int

        public static let empty = ProgressMetrics(
            totalCount: 0, unlockedCount: 0, favoriteCount: 0, masteredCount: 0, evolutionCount: 0
        )

        public init(
            totalCount: Int, unlockedCount: Int, favoriteCount: Int, masteredCount: Int, evolutionCount: Int
        ) {
            self.totalCount = totalCount
            self.unlockedCount = unlockedCount
            self.favoriteCount = favoriteCount
            self.masteredCount = masteredCount
            self.evolutionCount = evolutionCount
        }

        public var unlockedFraction: Double {
            totalCount > 0 ? Double(unlockedCount) / Double(totalCount) : 0
        }

        public var masteredFraction: Double {
            totalCount > 0 ? Double(masteredCount) / Double(totalCount) : 0
        }
    }

    public var selectedPillar: PillarID? = nil {
        didSet {
            guard !isBatchUpdating, selectedPillar != oldValue else { return }
            recomputeFilteredCards()
        }
    }

    public var selectedStatus: StatusFilter = .all {
        didSet {
            guard !isBatchUpdating, selectedStatus != oldValue else { return }
            recomputeFilteredCards()
        }
    }

    public var selectedTag: String? = nil {
        didSet {
            guard !isBatchUpdating, selectedTag != oldValue else { return }
            recomputeFilteredCards()
        }
    }

    public var searchQuery: String = "" {
        didSet {
            guard !isBatchUpdating, searchQuery != oldValue else { return }
            recomputeFilteredCards()
        }
    }

    public private(set) var filteredCards: [VaultCardCatalogEntry] = []
    public private(set) var metrics: ProgressMetrics = .empty

    @ObservationIgnored private var allCards: [VaultCardCatalogEntry] = []
    @ObservationIgnored private var cardsByNumber: [Int: VaultCardCatalogEntry] = [:]
    @ObservationIgnored private var haystacksByNumber: [Int: String] = [:]
    @ObservationIgnored private var cachedCatalogSignature: [Int] = []
    @ObservationIgnored private var unlockedNumbers: Set<Int> = []
    @ObservationIgnored private var favoriteNumbers: Set<Int> = []
    @ObservationIgnored private var masteredNumbers: Set<Int> = []
    @ObservationIgnored private var isBatchUpdating = false

    public init(
        selectedPillar: PillarID? = nil,
        selectedStatus: StatusFilter = .all,
        selectedTag: String? = nil,
        searchQuery: String = ""
    ) {
        isBatchUpdating = true
        self.selectedPillar = selectedPillar
        self.selectedStatus = selectedStatus
        self.selectedTag = selectedTag
        self.searchQuery = searchQuery
        isBatchUpdating = false
    }

    public var trimmedSearchQuery: String {
        searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public var hasActiveFilters: Bool {
        selectedPillar != nil || selectedStatus != .all || selectedTag != nil || !trimmedSearchQuery.isEmpty
    }

    public var activeFilterCount: Int {
        var count = 0
        if selectedPillar != nil { count += 1 }
        if selectedStatus != .all { count += 1 }
        if selectedTag != nil { count += 1 }
        if !trimmedSearchQuery.isEmpty { count += 1 }
        return count
    }

    public func sync(with appState: AppStateStore) {
        sync(
            cards: appState.vaultCards,
            unlockedCardNumbers: appState.unlockedCardNumbers,
            favoriteCardNumbers: appState.favoriteCardNumbers,
            masteredCardNumbers: appState.masteredCardNumbers
        )
    }

    public func sync(
        cards: [VaultCardCatalogEntry],
        unlockedCardNumbers: Set<Int> = [],
        favoriteCardNumbers: Set<Int> = [],
        masteredCardNumbers: Set<Int> = []
    ) {
        let signature = cards.map(\.cardNumber)
        if signature != cachedCatalogSignature {
            allCards = cards
            cachedCatalogSignature = signature
            var lookup: [Int: VaultCardCatalogEntry] = [:]
            lookup.reserveCapacity(cards.count)
            for entry in cards {
                lookup[entry.cardNumber] = entry
            }
            cardsByNumber = lookup
            haystacksByNumber.removeAll(keepingCapacity: true)
        }

        unlockedNumbers = unlockedCardNumbers
        favoriteNumbers = favoriteCardNumbers
        masteredNumbers = masteredCardNumbers

        let updatedMetrics = Self.computeMetrics(
            for: allCards,
            unlockedCardNumbers: unlockedCardNumbers,
            favoriteCardNumbers: favoriteCardNumbers,
            masteredCardNumbers: masteredCardNumbers
        )
        if metrics != updatedMetrics { metrics = updatedMetrics }
        recomputeFilteredCards()
    }

    public func selectPillar(_ pillar: PillarID?) {
        guard selectedPillar != pillar else { return }
        selectedPillar = pillar
    }

    public func selectStatus(_ status: StatusFilter) {
        guard selectedStatus != status else { return }
        selectedStatus = status
    }

    public func toggleTag(_ tag: String) {
        selectedTag = (selectedTag == tag) ? nil : tag
    }

    public func clearSearchQuery() {
        guard !searchQuery.isEmpty else { return }
        searchQuery = ""
    }

    public func resetFilters() {
        guard selectedPillar != nil || selectedStatus != .all || selectedTag != nil || !searchQuery.isEmpty else {
            return
        }
        isBatchUpdating = true
        selectedPillar = nil
        selectedStatus = .all
        selectedTag = nil
        searchQuery = ""
        isBatchUpdating = false
        recomputeFilteredCards()
    }

    public func card(numbered number: Int) -> VaultCardCatalogEntry? {
        cardsByNumber[number]
    }

    public func count(for status: StatusFilter) -> Int {
        switch status {
        case .all: metrics.totalCount
        case .unlocked: metrics.unlockedCount
        case .favorited: metrics.favoriteCount
        case .mastered: metrics.masteredCount
        case .withEvolutionTip: metrics.evolutionCount
        }
    }

    public func count(for pillar: PillarID) -> Int {
        var total = 0
        for entry in allCards where entry.pillar == pillar { total += 1 }
        return total
    }

    public static func resolveChapterEntry(
        for entry: VaultCardCatalogEntry,
        in manifest: CurriculumManifest?
    ) -> ChapterIndexEntry {
        if let world = manifest?.worlds.first(where: { $0.id == entry.pillar }),
           let chapter = world.chapters.first(where: { $0.id == entry.chapterID }) {
            return chapter
        }
        return ChapterIndexEntry(
            id: entry.chapterID,
            pillar: entry.pillar,
            code: entry.chapterCode,
            title: entry.chapterTitle,
            estimatedMinutes: entry.estimatedMinutes,
            vaultCardNumber: entry.cardNumber,
            vaultCardTitle: entry.card.title,
            keywords: entry.card.tags
        )
    }

    public static func markdownExport(
        for entry: VaultCardCatalogEntry,
        masteryLevel: CardMasteryLevel,
        isFavorited: Bool
    ) -> String {
        var lines: [String] = [
            "# \(entry.card.formattedNumber) \(entry.card.title)", "",
            "- **所属单元**：\(entry.pillar.learningUnitLabel) · \(entry.pillar.shortTitle)",
            "- **来源课程**：第 \(entry.chapterCode) 课 \(entry.chapterTitle)（约 \(entry.estimatedMinutes) 分钟）",
            "- **掌握状态**：\(masteryLevel.displayTitle)\(isFavorited ? " · 已收藏" : "")"
        ]
        if !entry.card.tags.isEmpty {
            lines.append("- **知识标签**：\(entry.card.tags.joined(separator: " "))")
        }
        lines.append(contentsOf: [
            "", "> **核心要点**：\(entry.card.oneLineMantra)", "",
            "## 通俗理解", "", entry.card.plainSummary, "",
            "## 协议模板", "", "```", entry.card.protocolTemplate, "```", "",
            "## 上线核对清单", ""
        ])
        for (index, item) in entry.card.productionChecklist.enumerated() {
            lines.append("\(index + 1). [ ] \(item)")
        }
        if let tip = entry.evolutionTip {
            lines.append(contentsOf: [
                "", "## 版本变更说明（\(tip.badgeMono)）", "",
                "### \(tip.title)",
                "- **旧版方式**：\(tip.legacyBehavior)",
                "- **当前标准**：\(tip.modernStandard)",
                "- **迁移建议**：\(tip.migrationAction)"
            ])
        }
        lines.append(contentsOf: ["", "---", "*导出自 AgentStudy 知识笔记*"])
        return lines.joined(separator: "\n")
    }

    public static func computeMetrics(
        for entries: [VaultCardCatalogEntry],
        unlockedCardNumbers: Set<Int>,
        favoriteCardNumbers: Set<Int>,
        masteredCardNumbers: Set<Int>
    ) -> ProgressMetrics {
        var unlockedCount = 0, favoriteCount = 0, masteredCount = 0, evolutionCount = 0
        for entry in entries {
            let number = entry.cardNumber
            if unlockedCardNumbers.contains(number) { unlockedCount += 1 }
            if favoriteCardNumbers.contains(number) { favoriteCount += 1 }
            if masteredCardNumbers.contains(number) { masteredCount += 1 }
            if entry.hasEvolutionTip { evolutionCount += 1 }
        }
        return ProgressMetrics(
            totalCount: entries.count,
            unlockedCount: unlockedCount,
            favoriteCount: favoriteCount,
            masteredCount: masteredCount,
            evolutionCount: evolutionCount
        )
    }

    public static func searchTokens(for query: String) -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public static func buildSearchHaystack(for entry: VaultCardCatalogEntry) -> String {
        var parts: [String] = [
            entry.card.formattedNumber, entry.chapterCode, entry.chapterTitle,
            entry.pillar.learningUnitLabel, entry.pillar.worldCode, entry.pillar.shortTitle, entry.pillar.rawValue,
            entry.card.title, entry.card.oneLineMantra, entry.card.plainSummary, entry.card.protocolTemplate
        ]
        parts.append(contentsOf: entry.card.productionChecklist)
        parts.append(contentsOf: entry.card.tags)
        if let tip = entry.evolutionTip {
            parts.append(contentsOf: [tip.badgeMono, tip.title, tip.legacyBehavior, tip.modernStandard, tip.migrationAction])
        }
        return parts.joined(separator: " ")
    }

    private func recomputeFilteredCards() {
        let tokens = Self.searchTokens(for: searchQuery)
        var result: [VaultCardCatalogEntry] = []
        result.reserveCapacity(allCards.count)

        for entry in allCards {
            if let pillar = selectedPillar, entry.pillar != pillar { continue }
            if !matchesStatus(entry) { continue }
            if let tag = selectedTag, !entry.card.tags.contains(tag) { continue }
            if !tokens.isEmpty {
                let haystack = cachedHaystack(for: entry)
                guard tokens.allSatisfy({ haystack.localizedStandardContains($0) }) else { continue }
            }
            result.append(entry)
        }

        if filteredCards != result { filteredCards = result }
    }

    private func cachedHaystack(for entry: VaultCardCatalogEntry) -> String {
        if let existing = haystacksByNumber[entry.cardNumber] {
            return existing
        }
        let built = Self.buildSearchHaystack(for: entry)
        haystacksByNumber[entry.cardNumber] = built
        return built
    }

    private func matchesStatus(_ entry: VaultCardCatalogEntry) -> Bool {
        switch selectedStatus {
        case .all: true
        case .unlocked: unlockedNumbers.contains(entry.cardNumber)
        case .favorited: favoriteNumbers.contains(entry.cardNumber)
        case .mastered: masteredNumbers.contains(entry.cardNumber)
        case .withEvolutionTip: entry.hasEvolutionTip
        }
    }
}
