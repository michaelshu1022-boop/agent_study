import Foundation
import Observation

/// Main-actor observable state, real mastery aggregator, and lazily indexed bilingual search engine
/// for Knowledge Mastery Notes (`#01`–`#56`). Precomputes mastery stages, unit groups, and search
/// results off-render so SwiftUI views read `groupedFilteredCards` and `metrics` at 120Hz.
@MainActor
@Observable
public final class CraftVaultStore {
    public static let canonicalTags: [String] = [
        "#Token计费", "#Agentic工作流", "#反思模式", "#工具与MCP",
        "#评测与误差分析", "#CodeAct", "#多智能体", "#记忆架构", "#OWASP安全"
    ]

    public enum KnowledgeMasteryStage: String, CaseIterable, Hashable, Identifiable, Sendable {
        case mastered, consolidating, learning, notStarted
        public var id: String { rawValue }
        public var isLearned: Bool { self != .notStarted }

        public var displayTitle: String {
            switch self {
            case .mastered: "已掌握"
            case .consolidating: "巩固中"
            case .learning: "学习中"
            case .notStarted: "未学习"
            }
        }

        public var symbolName: String {
            switch self {
            case .mastered: "checkmark.seal.fill"
            case .consolidating: "arrow.triangle.2.circlepath"
            case .learning: "book.pages.fill"
            case .notStarted: "circle.dashed"
            }
        }
    }

    public enum StatusFilter: String, CaseIterable, Hashable, Identifiable, Sendable {
        case allLearned, mastered, needsReview, favorited, withEvolutionTip
        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .allLearned: "全部已学"
            case .mastered: "已掌握"
            case .needsReview: "待巩固"
            case .favorited: "已收藏"
            case .withEvolutionTip: "版本变更"
            }
        }

        public var symbolName: String {
            switch self {
            case .allLearned: "books.vertical.fill"
            case .mastered: "checkmark.seal.fill"
            case .needsReview: "arrow.triangle.2.circlepath"
            case .favorited: "bookmark.fill"
            case .withEvolutionTip: "clock.arrow.2.circlepath"
            }
        }
    }

    public struct UnitCardGroup: Equatable, Identifiable, Sendable {
        public let pillar: PillarID
        public let entries: [VaultCardCatalogEntry]
        public let masteredInUnit: Int
        public let totalInUnit: Int
        public var id: PillarID { pillar }
    }

    public struct ProgressMetrics: Equatable, Sendable {
        public let totalCount, learnedCount, unlockedCount, favoriteCount: Int
        public let masteredCount, consolidatingCount, learningCount, evolutionCount: Int

        public static let empty = ProgressMetrics(
            totalCount: 0, learnedCount: 0, unlockedCount: 0, favoriteCount: 0,
            masteredCount: 0, consolidatingCount: 0, learningCount: 0, evolutionCount: 0
        )

        public init(
            totalCount: Int, learnedCount: Int, unlockedCount: Int, favoriteCount: Int,
            masteredCount: Int, consolidatingCount: Int, learningCount: Int, evolutionCount: Int
        ) {
            self.totalCount = totalCount; self.learnedCount = learnedCount
            self.unlockedCount = unlockedCount; self.favoriteCount = favoriteCount
            self.masteredCount = masteredCount; self.consolidatingCount = consolidatingCount
            self.learningCount = learningCount; self.evolutionCount = evolutionCount
        }

        public var needsReviewCount: Int { consolidatingCount + learningCount }
        public var unlockedFraction: Double { totalCount > 0 ? Double(unlockedCount) / Double(totalCount) : 0 }
        public var learnedFraction: Double { totalCount > 0 ? Double(learnedCount) / Double(totalCount) : 0 }
        public var masteredFraction: Double { totalCount > 0 ? Double(masteredCount) / Double(totalCount) : 0 }
    }

    public var selectedPillar: PillarID? = nil {
        didSet { if !isBatchUpdating && selectedPillar != oldValue { recomputeFilteredCards() } }
    }
    public var selectedStatus: StatusFilter = .allLearned {
        didSet { if !isBatchUpdating && selectedStatus != oldValue { recomputeFilteredCards() } }
    }
    public var selectedTag: String? = nil {
        didSet { if !isBatchUpdating && selectedTag != oldValue { recomputeFilteredCards() } }
    }
    public var searchQuery: String = "" {
        didSet { if !isBatchUpdating && searchQuery != oldValue { recomputeFilteredCards() } }
    }

    public private(set) var filteredCards: [VaultCardCatalogEntry] = []
    public private(set) var groupedFilteredCards: [UnitCardGroup] = []
    public private(set) var accessibleCardCount: Int = 0
    public private(set) var availableTags: [String] = CraftVaultStore.canonicalTags
    public private(set) var metrics: ProgressMetrics = .empty

    @ObservationIgnored private var allCards: [VaultCardCatalogEntry] = []
    @ObservationIgnored private var cardsByNumber: [Int: VaultCardCatalogEntry] = [:]
    @ObservationIgnored private var haystacksByNumber: [Int: String] = [:]
    @ObservationIgnored private var cachedCatalogSignature: [Int] = []
    @ObservationIgnored private var completedChapters: Set<String> = []
    @ObservationIgnored private var unlockedNumbers: Set<Int> = []
    @ObservationIgnored private var favoriteNumbers: Set<Int> = []
    @ObservationIgnored private var masteredNumbers: Set<Int> = []
    @ObservationIgnored private var notedNumbers: Set<Int> = []
    @ObservationIgnored private var masteryStates: [String: SkillMasteryState] = [:]
    @ObservationIgnored private var stageByCardNumber: [Int: KnowledgeMasteryStage] = [:]
    @ObservationIgnored private var scoreByCardNumber: [Int: Int] = [:]
    @ObservationIgnored private var remediationCardNumbers: Set<Int> = []
    @ObservationIgnored private var isBatchUpdating = false

    public init(
        selectedPillar: PillarID? = nil,
        selectedStatus: StatusFilter = .allLearned,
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

    public var trimmedSearchQuery: String { searchQuery.trimmingCharacters(in: .whitespacesAndNewlines) }

    public var hasActiveFilters: Bool {
        selectedPillar != nil || selectedTag != nil || !trimmedSearchQuery.isEmpty
            || (selectedStatus != .allLearned && selectedStatus != .mastered && selectedStatus != .needsReview)
    }

    public var secondaryFilterCount: Int {
        var count = (selectedPillar != nil ? 1 : 0) + (selectedTag != nil ? 1 : 0)
        if selectedStatus == .favorited || selectedStatus == .withEvolutionTip {
            count += 1
        }
        return count
    }

    public func sync(with appState: AppStateStore) {
        let linkedNoteCards = Set(appState.personalNotes.compactMap(\.linkedCardNumber))
        sync(
            cards: appState.vaultCards,
            completedChapterIDs: appState.completedChapterIDs,
            unlockedCardNumbers: appState.unlockedCardNumbers,
            favoriteCardNumbers: appState.favoriteCardNumbers,
            masteredCardNumbers: appState.masteredCardNumbers,
            skillMasteryStates: appState.skillMasteryStates,
            notedCardNumbers: linkedNoteCards
        )
    }

    public func sync(
        cards: [VaultCardCatalogEntry],
        completedChapterIDs: Set<String> = [],
        unlockedCardNumbers: Set<Int> = [],
        favoriteCardNumbers: Set<Int> = [],
        masteredCardNumbers: Set<Int> = [],
        skillMasteryStates: [String: SkillMasteryState] = [:],
        notedCardNumbers: Set<Int> = []
    ) {
        let signature = cards.map(\.cardNumber)
        if signature != cachedCatalogSignature {
            allCards = cards
            cachedCatalogSignature = signature
            cardsByNumber = Dictionary(uniqueKeysWithValues: cards.map { ($0.cardNumber, $0) })
            haystacksByNumber.removeAll(keepingCapacity: true)
            availableTags = Self.extractTopTags(from: cards)
        }
        completedChapters = completedChapterIDs
        unlockedNumbers = unlockedCardNumbers
        favoriteNumbers = favoriteCardNumbers
        masteredNumbers = masteredCardNumbers
        masteryStates = skillMasteryStates
        notedNumbers = notedCardNumbers

        rebuildMasteryCaches()
        recomputeFilteredCards()
    }

    public func selectPillar(_ pillar: PillarID?) { if selectedPillar != pillar { selectedPillar = pillar } }
    public func selectStatus(_ status: StatusFilter) { if selectedStatus != status { selectedStatus = status } }
    public func toggleTag(_ tag: String) { selectedTag = (selectedTag == tag) ? nil : tag }
    public func clearSearchQuery() { if !searchQuery.isEmpty { searchQuery = "" } }

    public func resetFilters(keepPrimaryStatus: Bool = false) {
        isBatchUpdating = true
        selectedPillar = nil
        if !keepPrimaryStatus { selectedStatus = .allLearned }
        selectedTag = nil
        searchQuery = ""
        isBatchUpdating = false
        recomputeFilteredCards()
    }

    public func card(numbered number: Int) -> VaultCardCatalogEntry? { cardsByNumber[number] }
    public func masteryStage(for cardNumber: Int) -> KnowledgeMasteryStage { stageByCardNumber[cardNumber] ?? .notStarted }
    public func masteryScorePercent(for cardNumber: Int) -> Int? { scoreByCardNumber[cardNumber] }
    public func needsRemediation(for cardNumber: Int) -> Bool { remediationCardNumbers.contains(cardNumber) }

    public func count(for status: StatusFilter) -> Int {
        switch status {
        case .allLearned: accessibleCardCount
        case .mastered: metrics.masteredCount
        case .needsReview: metrics.needsReviewCount
        case .favorited: metrics.favoriteCount
        case .withEvolutionTip: metrics.evolutionCount
        }
    }

    public static func masteryStage(
        for entry: VaultCardCatalogEntry,
        completedChapterIDs: Set<String>,
        unlockedCardNumbers: Set<Int>,
        masteredCardNumbers: Set<Int>,
        skillMasteryStates: [String: SkillMasteryState]
    ) -> KnowledgeMasteryStage {
        let objID = LearningObjectiveCatalogBuilder.objectiveID(forChapterID: entry.chapterID)
        let skill = skillMasteryStates[objID]
        if masteredCardNumbers.contains(entry.cardNumber) || skill?.band == .mastered { return .mastered }
        let isStudied = completedChapterIDs.contains(entry.chapterID)
            || unlockedCardNumbers.contains(entry.cardNumber)
            || (skill?.attemptCount ?? 0) > 0
        guard isStudied else { return .notStarted }
        if let skill, (skill.needsRemediation || skill.consecutiveMisses > 0 || skill.band == .proficient || skill.attemptCount >= 2) {
            return .consolidating
        }
        return .learning
    }

    public static func topicSymbol(for entry: VaultCardCatalogEntry) -> String {
        let text = ([entry.card.title, entry.chapterTitle] + entry.card.tags).joined(separator: " ").lowercased()
        let rules: [([String], String)] = [
            (["sql", "duckdb", "sqlite", "查询", "abs("], "tablecells.fill"),
            (["图表", "多模态", "视觉", "matplotlib", "chart"], "chart.xyaxis.line"),
            (["反思", "reflection", "外部反馈", "自检", "v2"], "arrow.triangle.2.circlepath.circle.fill"),
            (["codeact", "代码即行动", "沙盒执行", "脚本执行"], "terminal.fill"),
            (["规划", "planning", "分解", "拆解", "dag"], "list.bullet.indent"),
            (["误差", "归因", "trace", "span", "otel", "可观测", "轨迹"], "waveform.path.ecg"),
            (["评测", "评估", "eval", "f1", "judge", "2×2", "2x2", "门禁", "基准", "pass^k"], "checkmark.shield.fill"),
            (["mcp", "协议", "握手"], "cable.connector"),
            (["安全", "注入", "owasp", "沙盒", "camel", "密钥", "hitl", "审批"], "lock.shield.fill"),
            (["多智能体", "multi-agent", "swarm", "a2a", "协同", "handoff"], "person.3.sequence.fill"),
            (["tool", "aisuite", "api", "幂等", "函数", "工具"], "wrench.and.screwdriver.fill"),
            (["工作流", "workflow", "自治", "路由", "langgraph", "状态图"], "point.3.connected.trianglepath.dotted"),
            (["kv", "缓存", "记忆", "memory", "压缩", "上下文", "窗口"], "memorychip.fill"),
            (["token", "成本", "计费"], "chart.bar.doc.horizontal.fill"),
            (["prompt", "提示词", "角色", "system"], "text.bubble.fill"),
            (["结构化", "json", "schema", "pydantic"], "curlybraces"),
            (["skill", "技能"], "sparkles.rectangle.stack.fill")
        ]
        for (keywords, symbol) in rules where keywords.contains(where: { text.contains($0) }) { return symbol }
        return entry.pillar.symbolName
    }

    public static func inferCodeLanguage(for template: String) -> (id: String, badge: String) {
        let trimmed = template.trimmingCharacters(in: .whitespacesAndNewlines)
        let upper = trimmed.uppercased()
        if trimmed.hasPrefix("POST ") || trimmed.hasPrefix("GET ") || trimmed.hasPrefix("HTTP/") { return ("http", "HTTP") }
        if trimmed.hasPrefix("{") || (trimmed.hasPrefix("[") && trimmed.contains("\":")) { return ("json", "JSON") }
        if trimmed.hasPrefix("$ ") || trimmed.hasPrefix("curl ") || trimmed.hasPrefix("pytest ") { return ("bash", "BASH") }
        if trimmed.contains("def ") || trimmed.contains("class ") || trimmed.contains("while ") || trimmed.contains("for ")
            || trimmed.contains("import ") || trimmed.contains("from ") && trimmed.contains(" import ")
            || trimmed.contains(" = ") { return ("python", "PYTHON") }
        if upper.hasPrefix("SELECT ") || upper.hasPrefix("WITH ") || upper.hasPrefix("CREATE ")
            || upper.hasPrefix("INSERT ") || upper.hasPrefix("UPDATE ") || upper.hasPrefix("-- ") { return ("sql", "SQL") }
        if trimmed.hasPrefix("---") || (trimmed.contains(":\n") && !trimmed.contains("def ")) { return ("yaml", "YAML") }
        if trimmed.contains("if ") { return ("python", "PYTHON") }
        return ("yaml", "模板")
    }

    public static func codePreviewSnippet(for template: String, maxLines: Int = 2) -> String {
        let lines = template.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        guard !lines.isEmpty else { return "" }
        let joined = Array(lines.prefix(maxLines)).joined(separator: "\n")
        return lines.count > maxLines ? joined + " …" : joined
    }

    public static func resolveChapterEntry(for entry: VaultCardCatalogEntry, in manifest: CurriculumManifest?) -> ChapterIndexEntry {
        if let world = manifest?.worlds.first(where: { $0.id == entry.pillar }),
           let chapter = world.chapters.first(where: { $0.id == entry.chapterID }) {
            return chapter
        }
        return ChapterIndexEntry(
            id: entry.chapterID, pillar: entry.pillar, code: entry.chapterCode,
            title: entry.chapterTitle, estimatedMinutes: entry.estimatedMinutes,
            vaultCardNumber: entry.cardNumber, vaultCardTitle: entry.card.title, keywords: entry.card.tags
        )
    }

    public static func markdownExport(for entry: VaultCardCatalogEntry, masteryLevel: CardMasteryLevel, isFavorited: Bool) -> String {
        let mapped: KnowledgeMasteryStage = masteryLevel == .mastered ? .mastered : (masteryLevel == .learning ? .learning : .notStarted)
        return markdownExport(for: entry, masteryStage: mapped, scorePercent: nil, isFavorited: isFavorited)
    }

    public static func markdownExport(
        for entry: VaultCardCatalogEntry, masteryStage: KnowledgeMasteryStage, scorePercent: Int?, isFavorited: Bool
    ) -> String {
        let scoreSuffix = scorePercent.map { "（\($0)%）" } ?? ""
        var lines: [String] = [
            "# \(entry.card.formattedNumber) \(entry.card.title)", "",
            "- **所属单元**：\(entry.pillar.learningUnitLabel) · \(entry.pillar.shortTitle)",
            "- **来源课程**：第 \(entry.chapterCode) 课 \(entry.chapterTitle)（约 \(entry.estimatedMinutes) 分钟）",
            "- **掌握状态**：\(masteryStage.displayTitle)\(scoreSuffix)\(isFavorited ? " · 已收藏" : "")"
        ]
        if !entry.card.tags.isEmpty { lines.append("- **知识标签**：\(entry.card.tags.joined(separator: " "))") }
        lines.append(contentsOf: [
            "", "> **核心洞察**：\(entry.card.oneLineMantra)", "",
            "## 通俗理解", "", entry.card.plainSummary, "",
            "## 代码与协议模板", "", "```", entry.card.protocolTemplate, "```", "", "## 上线核对清单", ""
        ])
        for (idx, item) in entry.card.productionChecklist.enumerated() { lines.append("\(idx + 1). [ ] \(item)") }
        if let tip = entry.evolutionTip {
            lines.append(contentsOf: [
                "", "## 版本变更说明（\(tip.badgeMono)）", "", "### \(tip.title)",
                "- **旧版方式**：\(tip.legacyBehavior)", "- **当前标准**：\(tip.modernStandard)", "- **迁移建议**：\(tip.migrationAction)"
            ])
        }
        lines.append(contentsOf: ["", "---", "*导出自 AgentStudy 知识点笔记*"])
        return lines.joined(separator: "\n")
    }

    public static func searchTokens(for query: String) -> [String] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? [] : trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
    }

    public static func buildSearchHaystack(for entry: VaultCardCatalogEntry) -> String {
        var parts = [
            entry.card.formattedNumber, entry.chapterCode, entry.chapterTitle,
            entry.pillar.learningUnitLabel, entry.pillar.worldCode, entry.pillar.shortTitle, entry.pillar.rawValue,
            entry.card.title, entry.card.oneLineMantra, entry.card.plainSummary, entry.card.protocolTemplate
        ] + entry.card.productionChecklist + entry.card.tags
        if let tip = entry.evolutionTip {
            parts.append(contentsOf: [tip.badgeMono, tip.title, tip.legacyBehavior, tip.modernStandard, tip.migrationAction])
        }
        return parts.joined(separator: " ")
    }

    private func rebuildMasteryCaches() {
        var stages: [Int: KnowledgeMasteryStage] = [:]
        var scores: [Int: Int] = [:]
        var remediation: Set<Int> = []
        var mCount = 0, cCount = 0, lCount = 0, uCount = 0, fCount = 0, eCount = 0, aCount = 0

        for entry in allCards {
            let num = entry.cardNumber
            let objID = LearningObjectiveCatalogBuilder.objectiveID(forChapterID: entry.chapterID)
            let skill = masteryStates[objID]
            let stage = Self.masteryStage(
                for: entry, completedChapterIDs: completedChapters,
                unlockedCardNumbers: unlockedNumbers, masteredCardNumbers: masteredNumbers,
                skillMasteryStates: masteryStates
            )
            stages[num] = stage
            if let skill, skill.attemptCount > 0 {
                scores[num] = Int((skill.masteryScore * 100).rounded())
                if skill.needsRemediation { remediation.insert(num) }
            } else if stage == .mastered {
                scores[num] = 100
            }
            switch stage {
            case .mastered: mCount += 1
            case .consolidating: cCount += 1
            case .learning: lCount += 1
            case .notStarted: break
            }
            let isFavorite = favoriteNumbers.contains(num)
            let isEligible = stage.isLearned || isFavorite || notedNumbers.contains(num)
            if isEligible { aCount += 1 }
            if unlockedNumbers.contains(num) || completedChapters.contains(entry.chapterID) { uCount += 1 }
            if isFavorite { fCount += 1 }
            if isEligible && entry.hasEvolutionTip { eCount += 1 }
        }

        stageByCardNumber = stages; scoreByCardNumber = scores; remediationCardNumbers = remediation
        if accessibleCardCount != aCount { accessibleCardCount = aCount }
        let updated = ProgressMetrics(
            totalCount: allCards.count, learnedCount: mCount + cCount + lCount,
            unlockedCount: uCount, favoriteCount: fCount,
            masteredCount: mCount, consolidatingCount: cCount, learningCount: lCount, evolutionCount: eCount
        )
        if metrics != updated { metrics = updated }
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

        if selectedStatus == .needsReview {
            result.sort { lhs, rhs in
                let lRank = remediationCardNumbers.contains(lhs.cardNumber) ? 0 : (stageByCardNumber[lhs.cardNumber] == .consolidating ? 1 : 2)
                let rRank = remediationCardNumbers.contains(rhs.cardNumber) ? 0 : (stageByCardNumber[rhs.cardNumber] == .consolidating ? 1 : 2)
                return lRank != rRank ? lRank < rRank : lhs.cardNumber < rhs.cardNumber
            }
        }

        if filteredCards != result { filteredCards = result }
        let groups = buildUnitGroups(from: result)
        if groupedFilteredCards != groups { groupedFilteredCards = groups }
    }

    private func buildUnitGroups(from entries: [VaultCardCatalogEntry]) -> [UnitCardGroup] {
        var byPillar: [PillarID: [VaultCardCatalogEntry]] = [:]
        for entry in entries { byPillar[entry.pillar, default: []].append(entry) }

        var totalByPillar: [PillarID: Int] = [:], masteredByPillar: [PillarID: Int] = [:]
        for entry in allCards {
            totalByPillar[entry.pillar, default: 0] += 1
            if stageByCardNumber[entry.cardNumber] == .mastered { masteredByPillar[entry.pillar, default: 0] += 1 }
        }
        return PillarID.learningOrder.compactMap { pillar in
            guard let items = byPillar[pillar], !items.isEmpty else { return nil }
            return UnitCardGroup(
                pillar: pillar, entries: items,
                masteredInUnit: masteredByPillar[pillar] ?? 0, totalInUnit: totalByPillar[pillar] ?? items.count
            )
        }
    }

    private func cachedHaystack(for entry: VaultCardCatalogEntry) -> String {
        if let existing = haystacksByNumber[entry.cardNumber] { return existing }
        let built = Self.buildSearchHaystack(for: entry)
        haystacksByNumber[entry.cardNumber] = built
        return built
    }

    private func isEligibleForNotes(_ entry: VaultCardCatalogEntry) -> Bool {
        let stage = stageByCardNumber[entry.cardNumber] ?? .notStarted
        return stage.isLearned
            || favoriteNumbers.contains(entry.cardNumber)
            || notedNumbers.contains(entry.cardNumber)
    }

    private func matchesStatus(_ entry: VaultCardCatalogEntry) -> Bool {
        let stage = stageByCardNumber[entry.cardNumber] ?? .notStarted
        switch selectedStatus {
        case .allLearned: return isEligibleForNotes(entry)
        case .mastered: return stage == .mastered
        case .needsReview: return stage == .consolidating || stage == .learning
        case .favorited: return favoriteNumbers.contains(entry.cardNumber)
        case .withEvolutionTip: return isEligibleForNotes(entry) && entry.hasEvolutionTip
        }
    }

    private static func extractTopTags(from cards: [VaultCardCatalogEntry]) -> [String] {
        var counts: [String: Int] = [:], order: [String] = []
        for entry in cards {
            for tag in entry.card.tags {
                if counts[tag] == nil { order.append(tag) }
                counts[tag, default: 0] += 1
            }
        }
        let top = Array(order.sorted { (counts[$0] ?? 0) != (counts[$1] ?? 0) ? (counts[$0] ?? 0) > (counts[$1] ?? 0) : $0 < $1 }.prefix(12))
        return top.isEmpty ? canonicalTags : top
    }
}
