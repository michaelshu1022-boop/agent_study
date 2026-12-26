import XCTest
@testable import AgentStudy

final class CraftVaultSearchTests: XCTestCase {
    @MainActor
    func testCraftVaultStoreFiltersAcrossAllNineWorlds() {
        let fixture = makeNineWorldFixture()
        let store = CraftVaultStore()
        store.sync(cards: fixture)

        XCTAssertEqual(store.filteredCards.count, fixture.count)
        XCTAssertEqual(store.metrics.totalCount, fixture.count)

        for pillar in PillarID.allCases {
            store.selectPillar(pillar)
            XCTAssertFalse(store.filteredCards.isEmpty, "Expected fixture cards for \(pillar.rawValue)")
            XCTAssertTrue(store.filteredCards.allSatisfy { $0.pillar == pillar })
            XCTAssertEqual(store.count(for: pillar), store.filteredCards.count)
        }

        store.selectPillar(nil)
        XCTAssertEqual(store.filteredCards.count, fixture.count)
    }

    @MainActor
    func testCraftVaultStoreCoversAllFiveStatusFilters() {
        XCTAssertEqual(
            CraftVaultStore.StatusFilter.allCases.map(\.title),
            ["全部", "已解锁", "已收藏", "已掌握", "含版本演进"]
        )

        let fixture = makeNineWorldFixture()
        let store = CraftVaultStore()
        store.sync(
            cards: fixture,
            unlockedCardNumbers: [3, 5, 48],
            favoriteCardNumbers: [5, 54],
            masteredCardNumbers: [3]
        )

        store.selectStatus(.all)
        XCTAssertEqual(store.filteredCards.count, fixture.count)

        store.selectStatus(.unlocked)
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [3, 5, 48])

        store.selectStatus(.favorited)
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [5, 54])

        store.selectStatus(.mastered)
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [3])

        store.selectStatus(.withEvolutionTip)
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [41, 48, 54, 56])
        XCTAssertEqual(store.metrics.evolutionCount, 4)
        XCTAssertEqual(store.count(for: .withEvolutionTip), 4)
    }

    @MainActor
    func testCraftVaultStoreFiltersAllNineCanonicalTags() {
        let expectedTags = [
            "#协议抓包", "#安全防毒", "#状态机铁律", "#架构选型",
            "#循环工程", "#状态图排雷", "#极简外骨骼", "#推理缓存", "#求职面试"
        ]
        XCTAssertEqual(CraftVaultStore.canonicalTags.count, 9)
        XCTAssertEqual(CraftVaultStore.canonicalTags, expectedTags)

        let fixture = makeNineWorldFixture()
        let store = CraftVaultStore()
        store.sync(cards: fixture)

        for tag in CraftVaultStore.canonicalTags {
            store.toggleTag(tag)
            XCTAssertEqual(store.selectedTag, tag)
            XCTAssertFalse(store.filteredCards.isEmpty, "Expected fixture match for tag \(tag)")
            XCTAssertTrue(store.filteredCards.allSatisfy { $0.card.tags.contains(tag) })
            store.toggleTag(tag)
            XCTAssertNil(store.selectedTag)
        }
    }

    @MainActor
    func testCraftVaultStoreLocalizedStandardContainsBilingualSearch() {
        let fixture = makeNineWorldFixture()
        let store = CraftVaultStore()
        store.sync(cards: fixture)

        let expectations: [(query: String, cardNumber: Int)] = [
            ("iserror", 3), ("skill.md", 9), ("stderr", 5),
            ("REASONING_CONTENT", 54), ("dsml", 56), ("interrupt()", 48), ("camel", 41)
        ]

        for item in expectations {
            store.searchQuery = item.query
            XCTAssertTrue(
                store.filteredCards.contains { $0.cardNumber == item.cardNumber },
                "Expected card #\(item.cardNumber) for query \(item.query)"
            )
        }

        store.searchQuery = "  MCP   stderr  "
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [5])

        store.searchQuery = "#54 reasoning_content"
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [54])

        store.searchQuery = "不存在的协议关键词xyz999"
        XCTAssertTrue(store.filteredCards.isEmpty)
    }

    @MainActor
    func testCraftVaultStoreMultiFilterCombinationAndResetFilters() {
        let fixture = makeNineWorldFixture()
        let store = CraftVaultStore()
        store.sync(cards: fixture, unlockedCardNumbers: [54], favoriteCardNumbers: [54])

        store.selectPillar(.piDeepSeekHarness)
        store.selectStatus(.withEvolutionTip)
        store.toggleTag("#推理缓存")
        store.searchQuery = "reasoning_content"

        XCTAssertTrue(store.hasActiveFilters)
        XCTAssertEqual(store.activeFilterCount, 4)
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [54])

        store.toggleTag("#推理缓存")
        store.toggleTag("#安全防毒")
        XCTAssertTrue(store.filteredCards.isEmpty)

        store.resetFilters()
        XCTAssertNil(store.selectedPillar)
        XCTAssertEqual(store.selectedStatus, .all)
        XCTAssertNil(store.selectedTag)
        XCTAssertEqual(store.searchQuery, "")
        XCTAssertFalse(store.hasActiveFilters)
        XCTAssertEqual(store.activeFilterCount, 0)
        XCTAssertEqual(store.filteredCards.count, fixture.count)
    }

    @MainActor
    func testCraftVaultStorePreConfiguredInitSyncsSynchronously() {
        let fixture = makeNineWorldFixture()
        let store = CraftVaultStore(
            selectedPillar: .piDeepSeekHarness,
            selectedStatus: .withEvolutionTip,
            selectedTag: "#推理缓存",
            searchQuery: "reasoning_content"
        )
        XCTAssertTrue(store.filteredCards.isEmpty)

        store.sync(cards: fixture, unlockedCardNumbers: [54], favoriteCardNumbers: [54])
        XCTAssertEqual(store.filteredCards.map(\.cardNumber), [54])
        XCTAssertEqual(store.metrics.totalCount, fixture.count)
        XCTAssertEqual(store.metrics.unlockedCount, 1)
    }

    @MainActor
    func testFavoriteAndMasteryPersistenceRoundTripWithProgressService() async {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let fixture = makeNineWorldFixture()
        let persistence = ProgressPersistenceService(baseDirectoryURL: dir)
        let service = StubVaultCurriculumService(cards: fixture)
        let appState = AppStateStore(dataService: service, progressService: persistence)
        await appState.loadInitialDataIfNeeded()

        await appState.completeLesson(chapterID: "ch-01-03", vaultCardNumber: 3)
        await appState.toggleFavorite(cardNumber: 3)
        await appState.toggleMastery(cardNumber: 3)

        let reloaded = AppStateStore(dataService: service, progressService: persistence)
        await reloaded.loadInitialDataIfNeeded()
        XCTAssertTrue(reloaded.isCardUnlocked(3))
        XCTAssertTrue(reloaded.isCardFavorited(3))
        XCTAssertTrue(reloaded.isCardMastered(3))
        XCTAssertEqual(reloaded.masteryLevel(for: 3), .mastered)

        let vaultStore = CraftVaultStore()
        vaultStore.sync(with: reloaded)
        vaultStore.selectStatus(.favorited)
        XCTAssertEqual(vaultStore.filteredCards.map(\.cardNumber), [3])

        vaultStore.selectStatus(.mastered)
        XCTAssertEqual(vaultStore.filteredCards.map(\.cardNumber), [3])

        await reloaded.toggleFavorite(cardNumber: 3)
        let reloadedAfterUnfavorite = AppStateStore(dataService: service, progressService: persistence)
        await reloadedAfterUnfavorite.loadInitialDataIfNeeded()
        XCTAssertFalse(reloadedAfterUnfavorite.isCardFavorited(3))
        XCTAssertTrue(reloadedAfterUnfavorite.isCardMastered(3))
    }

    @MainActor
    func testMarkdownExportIncludesStructuredFieldsAndOptionalEvolutionTip() {
        let fixture = makeNineWorldFixture()
        let entryWithEvo = fixture.first { $0.cardNumber == 54 }
        let entryWithoutEvo = fixture.first { $0.cardNumber == 3 }
        XCTAssertNotNil(entryWithEvo)
        XCTAssertNotNil(entryWithoutEvo)

        if let evoEntry = entryWithEvo, let tip = evoEntry.evolutionTip {
            let markdown = CraftVaultStore.markdownExport(for: evoEntry, masteryLevel: .mastered, isFavorited: true)
            for token in [
                "#54", evoEntry.card.title, evoEntry.card.oneLineMantra, evoEntry.card.plainSummary,
                evoEntry.card.protocolTemplate, "已掌握 · 已收藏",
                tip.badgeMono, tip.legacyBehavior, tip.modernStandard, tip.migrationAction
            ] + evoEntry.card.productionChecklist {
                XCTAssertTrue(markdown.contains(token), "Expected markdown export to contain \(token)")
            }

            let resolved = CraftVaultStore.resolveChapterEntry(for: evoEntry, in: nil)
            XCTAssertEqual(resolved.id, evoEntry.chapterID)
            XCTAssertEqual(resolved.code, evoEntry.chapterCode)
        }

        if let plainEntry = entryWithoutEvo {
            let markdown = CraftVaultStore.markdownExport(for: plainEntry, masteryLevel: .learning, isFavorited: false)
            XCTAssertTrue(markdown.contains("#03"))
            XCTAssertFalse(markdown.contains("跨版本演进贴士"))
            XCTAssertFalse(markdown.contains("已收藏"))
        }
    }

    @MainActor
    func testRealCurriculumRepositoryVaultCardsAndFilterIntegration() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let cards = try await repository.loadAllVaultCards()

        XCTAssertEqual(cards.count, 63)
        XCTAssertEqual(cards.map(\.cardNumber), Array(1...63))

        let store = CraftVaultStore()
        store.sync(cards: cards)
        XCTAssertGreaterThanOrEqual(store.metrics.evolutionCount, 13)

        for pillar in PillarID.allCases {
            store.selectPillar(pillar)
            XCTAssertEqual(store.filteredCards.count, 7, "Expected 7 cards in \(pillar.rawValue)")
        }
        store.resetFilters()

        for tag in CraftVaultStore.canonicalTags {
            store.toggleTag(tag)
            XCTAssertGreaterThanOrEqual(store.filteredCards.count, 1, "Expected >= 1 card for \(tag)")
            store.toggleTag(tag)
        }

        for keyword in ["isError", "SKILL.md", "stderr", "reasoning_content", "DSML", "interrupt()", "CaMeL"] {
            store.searchQuery = keyword
            XCTAssertFalse(store.filteredCards.isEmpty, "Expected CraftVaultStore match for \(keyword)")
        }
    }

    func testCurriculumRepositorySearchReturnsVaultCardAndChapterHitsForAllSevenKeywords() async {
        let repository = CurriculumRepository(bundle: .main)
        let keywords = ["isError", "SKILL.md", "stderr", "reasoning_content", "DSML", "interrupt()", "CaMeL"]

        for keyword in keywords {
            let results = await repository.search(query: keyword)
            XCTAssertTrue(results.contains { $0.kind == .chapter }, "Expected .chapter hit for \(keyword)")
            XCTAssertTrue(
                results.contains { if case .vaultCard = $0.kind { true } else { false } },
                "Expected .vaultCard hit for \(keyword)"
            )
        }

        let defaultResults = await repository.search(query: "   ")
        XCTAssertFalse(defaultResults.isEmpty)
        XCTAssertLessThanOrEqual(defaultResults.count, 12)
        let emptyResults = await repository.search(query: "不存在的协议关键词xyz999")
        XCTAssertTrue(emptyResults.isEmpty)
    }

    private func makeTempDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appending(path: "agent-study-vault-tests-\(UUID().uuidString)")
    }

    private func makeNineWorldFixture() -> [VaultCardCatalogEntry] {
        [
            makeEntry(.mcp, "ch-01-03", "1.3", 3, "工具报错与 isError 隔离卡",
                      "业务报错走 isError: true，别用协议异常炸断会话。",
                      "把业务校验失败包装进 isError 结果体让模型自愈。",
                      "{\"isError\": true}", ["#协议抓包", "#安全防毒"]),
            makeEntry(.mcp, "ch-01-05", "1.5", 5, "stdio 防污染卡",
                      "日志全部打进 stderr，stdout 只留 JSON-RPC。",
                      "任何打印到 stdout 的杂音都会立刻毁掉 stdio 帧解析。",
                      "console.error('ready on stderr')", ["#协议抓包"]),
            makeEntry(.skills, "ch-02-02", "2.2", 9, "SKILL.md 渐进披露卡",
                      "先读 SKILL.md 摘要，按需再加载附件脚本。",
                      "三层披露避免把整本说明书一次性塞爆上下文窗口。",
                      "description: SKILL.md metadata", ["#架构选型"]),
            makeEntry(.a2a, "ch-03-04", "3.4", 18, "A2A 终态不可逆卡",
                      "终态任务不复活，跨轮续聊靠 contextId。",
                      "completed、failed、canceled、rejected 一旦落定即终态。",
                      "{\"state\": \"completed\", \"contextId\": \"ctx-9\"}", ["#状态机铁律"]),
            makeEntry(.agentHarness, "ch-04-04", "4.4", 25, "Harness 三道防线卡",
                      "步数上限、成本护栏与死循环熔断缺一不可。",
                      "外层运行框架通过确定性护栏兜住模型发散。",
                      "max_steps: 12", ["#循环工程"]),
            makeEntry(.multiAgent, "ch-05-03", "5.3", 31, "委派交接协议卡",
                      "子智能体只领明确边界与预算，不继承全量历史。",
                      "用结构化任务包避免多智能体传话失真。",
                      "{\"delegate\": \"verifier\"}", ["#架构选型"]),
            makeEntry(.frontierTopics, "ch-06-06", "6.6", 41, "CaMeL 能力边界卡",
                      "用 CaMeL 数据流隔离取代软性提示词劝诫。",
                      "控制流与不可信数据分离，阻断间接提示词注入。",
                      "policy.verify(source: .untrusted)", ["#安全防毒"],
                      EvolutionTip(badgeMono: "EVO · Prompt Guardrails → CaMeL (2025)",
                                   title: "从提示词劝诫升级到能力流隔离",
                                   legacyBehavior: "仅靠 System Prompt 声明忽略网页指令。",
                                   modernStandard: "由 CaMeL 双模型区分规划控制流与不可信数据值。",
                                   migrationAction: "对高危工具参数接入来源标签校验。")),
            makeEntry(.reactLoopLangGraph, "ch-07-06", "7.6", 48, "LangGraph interrupt() 断点卡",
                      "副作用放 interrupt() 之后，恢复重放才不重复扣款。",
                      "检查点重放会从节点头部重跑，必须守护幂等边界。",
                      "decision = interrupt({\"action\": \"refund\"})", ["#状态图排雷"],
                      EvolutionTip(badgeMono: "EVO · NodeInterrupt → v1.0+ interrupt()",
                                   title: "切换至 interrupt() 防重放标准",
                                   legacyBehavior: "手工抛出 NodeInterrupt 导致恢复语义脆弱。",
                                   modernStandard: "使用 interrupt() 配合 Command(resume=...) 恢复执行。",
                                   migrationAction: "把外部写操作全部移到 interrupt() 返回之后。")),
            makeEntry(.piDeepSeekHarness, "ch-08-05", "8.5", 54, "DeepSeek reasoning_content 缓存卡",
                      "带工具续轮必须完整回传 reasoning_content。",
                      "丢弃思维链字段会导致上下文前缀缓存失效与推理断裂。",
                      "{\"reasoning_content\": \"...\", \"tool_calls\": []}", ["#极简外骨骼", "#推理缓存"],
                      EvolutionTip(badgeMono: "EVO · DeepSeek-V3.2 → DeepSeek-V4 Thinking",
                                   title: "工具多轮中的 reasoning_content 回传规范",
                                   legacyBehavior: "旧版客户端在持久化消息时直接裁剪思考字段。",
                                   modernStandard: "同一工具循环回合内完整回传 reasoning_content 保持前缀命中。",
                                   migrationAction: "在消息序列化层显式保留 reasoning_content 字段。")),
            makeEntry(.piDeepSeekHarness, "ch-08-07", "8.7", 56, "DSML 容错与 strict 受限解码卡",
                      "开启 strict: true 并配容错解析，杜绝 DSML 裸漏。",
                      "模型偶发输出未闭合 DSML 标签时由外骨骼兜底修复。",
                      "{\"function\": {\"strict\": true}}", ["#极简外骨骼"],
                      EvolutionTip(badgeMono: "EVO · Raw DSML Leak → strict: true",
                                   title: "从裸标签泄漏升级到受限解码双保险",
                                   legacyBehavior: "仅用正则提取工具调用，遇到半截 DSML 直接崩溃。",
                                   modernStandard: "schema 开启 strict: true 并叠加状态机容错修复器。",
                                   migrationAction: "为所有生产工具开启 strict schema 校验并记录解析告警。")),
            makeEntry(.careerInterviewArena, "ch-09-01", "9.1", 57, "Agent 架构白板答题卡",
                      "先画协议与状态边界，再落观测与护栏指标。",
                      "面试系统设计题用协议、护栏、回放三层讲透工程落地。",
                      "Protocol -> Guardrail -> Trace Replay", ["#求职面试"])
        ]
    }

    private func makeEntry(
        _ pillar: PillarID, _ chapterID: String, _ code: String, _ number: Int,
        _ title: String, _ mantra: String, _ summary: String, _ template: String,
        _ tags: [String], _ evolutionTip: EvolutionTip? = nil
    ) -> VaultCardCatalogEntry {
        VaultCardCatalogEntry(
            pillar: pillar, chapterID: chapterID, chapterCode: code, chapterTitle: "\(title)微课",
            estimatedMinutes: 4,
            card: VaultCardPayload(
                number: number, title: title, oneLineMantra: mantra, plainSummary: summary,
                protocolTemplate: template,
                productionChecklist: ["确认协议字段边界", "补齐回归用例", "打开监控告警"],
                tags: tags
            ),
            evolutionTip: evolutionTip
        )
    }
}

private struct StubVaultCurriculumService: CurriculumDataServing {
    let cards: [VaultCardCatalogEntry]
    func loadManifest() async throws -> CurriculumManifest {
        CurriculumManifest(schemaVersion: 1, totalWorlds: 9, totalChapters: 63, worlds: [])
    }
    func loadFlashcards() async throws -> [FlashcardItem] { [] }
    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        throw CurriculumRepositoryError.resourceNotFound("\(pillar.rawValue).json")
    }
    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
    }
    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] { cards }
    func search(query: String) async -> [CommandSearchResult] { [] }
}
