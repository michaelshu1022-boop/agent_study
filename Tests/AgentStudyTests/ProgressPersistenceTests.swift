import XCTest
@testable import AgentStudy

final class ProgressPersistenceTests: XCTestCase {
    func testMissingProgressFileLoadsTruthfulInitialSnapshot() async {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let snapshot = await ProgressPersistenceService(baseDirectoryURL: dir).loadProgress()
        XCTAssertEqual(snapshot.schemaVersion, StudyProgressSnapshot.currentSchemaVersion)
        XCTAssertEqual(snapshot.streakDays, 0)
        XCTAssertEqual(snapshot.freezeShields, 1)
        XCTAssertTrue(snapshot.completedChapterIDs.isEmpty)
        XCTAssertTrue(snapshot.unlockedCardNumbers.isEmpty)
        XCTAssertTrue(snapshot.favoriteCardNumbers.isEmpty)
        XCTAssertTrue(snapshot.masteredCardNumbers.isEmpty)
        XCTAssertEqual(snapshot.masteryLevel(for: 1), .unseen)
    }

    func testAtomicSaveAndColdStartReloadRoundTrip() async throws {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let expected = StudyProgressSnapshot(
            completedChapterIDs: ["ch-01-01", "ch-01-02"],
            unlockedCardNumbers: [1, 2],
            favoriteCardNumbers: [2],
            masteredCardNumbers: [1],
            streakDays: 4,
            freezeShields: 2,
            activePillar: .a2a,
            lastStudiedChapterID: "ch-01-02",
            lastStudyDayKey: "2026-12-26",
            updatedAt: Date(timeIntervalSince1970: 1_766_700_000)
        )

        try await ProgressPersistenceService(baseDirectoryURL: dir).saveProgress(expected)
        let restored = await ProgressPersistenceService(baseDirectoryURL: dir).loadProgress()

        XCTAssertEqual(restored, expected)
        XCTAssertEqual(restored.masteryLevel(for: 1), .mastered)
        XCTAssertEqual(restored.masteryLevel(for: 2), .learning)
        XCTAssertEqual(restored.masteryLevel(for: 3), .unseen)
    }

    func testCorruptJSONFileRecoversGracefullyToInitialSnapshot() async throws {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let service = ProgressPersistenceService(baseDirectoryURL: dir)
        try Data("{corrupt-json".utf8).write(to: service.fileURL, options: .atomic)

        let recovered = await service.loadProgress()
        XCTAssertEqual(recovered.streakDays, 0)
        XCTAssertEqual(recovered.freezeShields, 1)
        XCTAssertTrue(recovered.completedChapterIDs.isEmpty)
    }

    @MainActor
    func testAppStateStoreCompletionStreakShieldsAndReloadPersistence() async {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let persistence = ProgressPersistenceService(baseDirectoryURL: dir)
        let spyBridge = SpyWidgetSnapshotBridge()
        let store = AppStateStore(
            dataService: PersistenceStubCurriculumService(),
            progressService: persistence,
            snapshotBridge: spyBridge
        )
        await store.loadInitialDataIfNeeded()
        XCTAssertEqual(store.completedCount(for: .mcp), 0)

        let day1 = makeUTCDate(year: 2026, month: 12, day: 20, calendar: utc)
        let day2 = makeUTCDate(year: 2026, month: 12, day: 21, calendar: utc)
        let day4 = makeUTCDate(year: 2026, month: 12, day: 23, calendar: utc)

        await store.completeLesson(chapterID: "ch-01-01", vaultCardNumber: 1, completedAt: day1, calendar: utc)
        await store.completeLesson(chapterID: "ch-01-01", vaultCardNumber: 1, completedAt: day1, calendar: utc)
        XCTAssertEqual(store.completedChapterIDs.count, 1)
        XCTAssertEqual(store.completedCount(for: .mcp), 1)
        XCTAssertEqual(store.streakDays, 1)
        XCTAssertEqual(store.freezeShields, 1)

        await store.completeLesson(chapterID: "ch-01-02", vaultCardNumber: 2, completedAt: day2, calendar: utc)
        XCTAssertEqual(store.streakDays, 2)

        // Missed Dec 22 -> consumes 1 shield (0), increments streak (3), and 3rd unique chapter awards +1 shield (1)
        await store.completeLesson(chapterID: "ch-01-03", vaultCardNumber: 3, completedAt: day4, calendar: utc)
        XCTAssertEqual(store.streakDays, 3)
        XCTAssertEqual(store.freezeShields, 1)

        // 6th unique chapter awards +1 shield capped at maxFreezeShields (2)
        await store.completeLesson(chapterID: "ch-01-04", vaultCardNumber: 4, completedAt: day4, calendar: utc)
        await store.completeLesson(chapterID: "ch-01-05", vaultCardNumber: 5, completedAt: day4, calendar: utc)
        await store.completeLesson(chapterID: "ch-01-06", vaultCardNumber: 6, completedAt: day4, calendar: utc)
        XCTAssertEqual(store.completedCount(for: .mcp), 6)
        XCTAssertEqual(store.completedCount(for: .a2a), 0)
        XCTAssertEqual(store.freezeShields, StudyProgressSnapshot.maxFreezeShields)

        await store.toggleFavorite(cardNumber: 2)
        await store.toggleMastery(cardNumber: 1)
        let snapshot = store.makeWidgetSnapshot(now: day4)
        let publishedDefault = await spyBridge.publish(snapshot)
        let publishedForced = await spyBridge.publish(snapshot, forceReload: true)
        XCTAssertTrue(publishedDefault)
        XCTAssertTrue(publishedForced)
        let publishedCount = await spyBridge.publishedSnapshots.count
        let recordedFlags = await spyBridge.forceReloadFlags
        XCTAssertGreaterThanOrEqual(publishedCount, 5)
        XCTAssertEqual(Array(recordedFlags.suffix(2)), [false, true])

        let reloaded = AppStateStore(
            dataService: PersistenceStubCurriculumService(),
            progressService: persistence,
            snapshotBridge: spyBridge
        )
        await reloaded.loadInitialDataIfNeeded()
        XCTAssertEqual(reloaded.completedChapterIDs.count, 6)
        XCTAssertEqual(reloaded.completedCount(for: .mcp), 6)
        XCTAssertEqual(reloaded.streakDays, 3)
        XCTAssertEqual(reloaded.freezeShields, 2)
        XCTAssertTrue(reloaded.isCardFavorited(2))
        XCTAssertTrue(reloaded.isCardMastered(1))
        XCTAssertEqual(reloaded.lastStudyDayKey, "2026-12-23")
    }

    func testWidgetSnapshotBridgeBudgetAndBackwardCompatibleDecoding() async throws {
        let progress = StudyProgressSnapshot(
            completedChapterIDs: ["ch-01-01"],
            unlockedCardNumbers: [1, 2],
            masteredCardNumbers: [1],
            streakDays: 5,
            freezeShields: 2,
            activePillar: .mcp
        )
        let flashcards = [
            FlashcardItem(id: "fc-1", pillar: .mcp, chapterCode: "1.1", prompt: "Q1", takeaway: "A1", protocolHint: "stdio"),
            FlashcardItem(id: "fc-2", pillar: .skills, chapterCode: "2.1", prompt: "Q2", takeaway: "A2", protocolHint: "SKILL.md")
        ]
        let snapshot = AppGroupSnapshotBridge.makeSnapshot(
            from: progress,
            manifest: nil,
            flashcards: flashcards,
            now: Date(timeIntervalSince1970: 1_766_700_000)
        )

        XCTAssertEqual(snapshot.streakDays, 5)
        XCTAssertEqual(snapshot.dueReviewCount, 1)
        XCTAssertEqual(snapshot.totalFlashcards, 2)
        XCTAssertLessThanOrEqual(try JSONEncoder().encode(snapshot).count, 16_384)

        // Verify concrete AppGroupSnapshotBridge resolves 1-arg extension and 2-arg method unambiguously
        let concreteBridge = AppGroupSnapshotBridge()
        _ = await concreteBridge.publish(snapshot)
        _ = await concreteBridge.publish(snapshot, forceReload: true)

        let legacyJSON = """
        {"updatedAt":1766700000,"activePillar":"mcp","streakDays":3,"freezeShields":1,\
        "completedChapters":2,"totalChapters":63,"dueReviewCount":1,"activeFlashcardIndex":4,\
        "isFlashcardFlipped":true,"nextChapterCode":"1.3","nextChapterTitle":"Tools 与 Resources 边界"}
        """
        let decodedLegacy = try JSONDecoder().decode(WidgetStudySnapshot.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decodedLegacy.totalFlashcards, 12)
        XCTAssertEqual(decodedLegacy.nextChapterCode, "1.3")
        XCTAssertTrue(decodedLegacy.isFlashcardFlipped)
    }

    func testWorldCurriculumDocumentDecodesCanonicalSchemaWithAndWithoutEvolutionTip() throws {
        let json = """
        {"schemaVersion":1,"pillar":"mcp","worldNumber":1,"worldTitle":"MCP 插排岛",\
        "worldBadgeTitle":"插排防炸与反投毒鉴毒师","lessons":[\
        {"id":"ch-01-01","pillar":"mcp","code":"1.1","slug":"mcp-1-1-triangle-sovereignty",\
        "title":"大管家、接线员与外挂车间","estimatedMinutes":4,"tags":["#协议抓包","#架构选型"],\
        "hookBlock":{"kickerMono":"MCP · LESSON 1.1","sfSymbol":"powerplug.fill",\
        "headline":"把工具权限与执行切开","body":"Host 管策略，Client 管会话，Server 管能力暴露。"},\
        "conceptBlock":{"sectionTitle":"三角主权边界","plainExplanation":"三层解耦降低故障半径。",\
        "humanViewLabel":"人类视角 UI","humanViewSummary":"用户只看到一次工具授权弹窗。",\
        "modelViewLabel":"模型视角 JSON","modelViewMono":"{\\"jsonrpc\\":\\"2.0\\",\\"method\\":\\"initialize\\"}",\
        "keyPoints":["Host 持有审批权","Client 一对一连 Server"]},\
        "quickCheck":{"prompt":"谁负责最终向用户弹窗确认敏感调用？","options":["Server","Host","stdio"],\
        "correctIndex":1,"explanation":"审批主权始终归属于 Host 应用。"},\
        "protocolDrawer":{"drawerTitle":"掀开引擎盖 · JSON-RPC 2.0 握手",\
        "protocolLabel":"JSON-RPC 2.0 · initialize","monoPayload":"{\\"method\\":\\"initialize\\"}",\
        "annotations":[{"marker":"01","label":"protocolVersion","detail":"声明兼容协议版本日期"}]},\
        "challenge":{"archetype":"packet_assembly","instruction":"按握手顺序拼装初始化步骤",\
        "items":[{"id":"i1","label":"initialize 请求","detail":"客户端发起"},\
        {"id":"i2","label":"notifications/initialized","detail":null}],\
        "correctItemIDs":["i1","i2"],"requiresExactOrder":true,"successCelebration":"握手完成！",\
        "coaching":{"whatHit":"未完成初始化即调用 tools/list","prodBlast":"服务端拒绝会话",\
        "mantra":"先握手再发通知，最后才拉工具表"}},\
        "vaultCard":{"number":1,"title":"MCP 三角主权速查卡","oneLineMantra":"Host 审批、Client 连线、Server 供能。",\
        "plainSummary":"把权限决策与工具执行分离。","protocolTemplate":"{\\"method\\":\\"initialize\\"}",\
        "productionChecklist":["开启 Host 侧审批","隔离 Server 进程"],"tags":["#协议抓包"]},\
        "evolutionTip":null,\
        "fsrsSeed":{"cardId":"fsrs-01-01","frontPrompt":"谁拥有用户授权审批主权？",\
        "backAnswer":"Host 应用进程。","protocolHint":"Host -> Client -> Server","initialIntervalsDays":[1,3,7,21]}},\
        {"id":"ch-01-06","pillar":"mcp","code":"1.6","slug":"mcp-1-6-streamable-http",\
        "title":"拍死双端点老古董 —— 单端点 /mcp Streamable HTTP、会话头与 OAuth 2.1","estimatedMinutes":4,"tags":["#协议抓包"],\
        "hookBlock":{"kickerMono":"MCP · LESSON 1.6","sfSymbol":"network",\
        "headline":"单端点统一请求与流式推送","body":"告别旧版双端点 SSE 断连重排烦恼。"},\
        "conceptBlock":{"sectionTitle":"Streamable HTTP 演进","plainExplanation":"所有请求汇聚单一端点。",\
        "humanViewLabel":"人类视角 UI","humanViewSummary":"长任务进度条稳定续传。",\
        "modelViewLabel":"模型视角 JSON","modelViewMono":"POST /mcp","keyPoints":["单端点路由","Mcp-Session-Id"]},\
        "quickCheck":{"prompt":"新版远程传输推荐使用哪一项？","options":["双端点 HTTP+SSE","Streamable HTTP"],\
        "correctIndex":1,"explanation":"Streamable HTTP 已取代旧版双端点 SSE。"},\
        "protocolDrawer":{"drawerTitle":"掀开引擎盖 · Mcp-Session-Id","protocolLabel":"Streamable HTTP",\
        "monoPayload":"POST /mcp","annotations":[{"marker":"01","label":"Mcp-Session-Id","detail":"跨请求维持会话"}]},\
        "challenge":{"archetype":"toxic_line_hunt","instruction":"揪出过时的双端点配置行",\
        "items":[{"id":"l1","label":"GET /sse + POST /messages","detail":"旧版配置"}],\
        "correctItemIDs":["l1"],"requiresExactOrder":false,"successCelebration":"精准排雷！",\
        "coaching":{"whatHit":"保留分离 SSE 端点","prodBlast":"负载均衡路由错乱","mantra":"新项目一律用 Streamable HTTP"}},\
        "vaultCard":{"number":6,"title":"Streamable HTTP 网关通关令","oneLineMantra":"单端点承载 JSON 与按需 SSE。",\
        "plainSummary":"简化网关并支持断线恢复。","protocolTemplate":"POST /mcp",\
        "productionChecklist":["透传 Mcp-Session-Id"],"tags":["#协议抓包"]},\
        "evolutionTip":{"badgeMono":"MCP 2024-11 -> 2025-11","title":"从双端点 HTTP+SSE 迁移至 Streamable HTTP",\
        "legacyBehavior":"必须先建持久 GET /sse 再向另一 URL 发 POST。",\
        "modernStandard":"单一 /mcp 端点按需返回 JSON 或升级 SSE 流。",\
        "migrationAction":"在网关保留兼容路由，新客户端优先启用 Streamable HTTP。"},\
        "fsrsSeed":{"cardId":"fsrs-01-06","frontPrompt":"Streamable HTTP 的核心改进是什么？",\
        "backAnswer":"收口为单端点并支持按需升级 SSE 与会话恢复。","protocolHint":"POST /mcp","initialIntervalsDays":[1,3,7,21]}}]}
        """

        let decoded = try JSONDecoder().decode(WorldCurriculumDocument.self, from: Data(json.utf8))
        XCTAssertEqual(decoded.pillar, .mcp)
        XCTAssertEqual(decoded.lessons.count, 2)
        XCTAssertNil(decoded.lessons[0].evolutionTip)
        XCTAssertEqual(decoded.lessons[0].vaultCard.formattedNumber, "#01")
        XCTAssertEqual(decoded.lessons[0].fsrsSeed.id, "fsrs-01-01")
        XCTAssertEqual(decoded.lessons[0].protocolDrawer.annotations.first?.id, "01-protocolVersion")
        XCTAssertNil(decoded.lessons[0].challenge.items[1].detail)
        XCTAssertEqual(decoded.lessons[1].id, "ch-01-06")
        XCTAssertEqual(decoded.lessons[1].code, "1.6")
        XCTAssertEqual(decoded.lessons[1].vaultCard.number, 6)
        XCTAssertEqual(decoded.lessons[1].vaultCard.formattedNumber, "#06")
        XCTAssertEqual(decoded.lessons[1].fsrsSeed.id, "fsrs-01-06")
        XCTAssertEqual(decoded.lessons[1].evolutionTip?.badgeMono, "MCP 2024-11 -> 2025-11")
    }

    @MainActor
    func testConcurrentColdStartLoadInitialDataDoesNotClobberWidgetProgress() async {
        let saved = StudyProgressSnapshot(
            completedChapterIDs: ["ch-01-01", "ch-01-02"], unlockedCardNumbers: [1, 2],
            favoriteCardNumbers: [1], masteredCardNumbers: [], streakDays: 7, freezeShields: 2,
            activePillar: .a2a, lastStudiedChapterID: "ch-01-02", lastStudyDayKey: "2026-12-26",
            updatedAt: Date(timeIntervalSince1970: 1_766_700_000)
        )
        let spyBridge = SpyWidgetSnapshotBridge()
        let store = AppStateStore(
            dataService: PersistenceStubCurriculumService(),
            progressService: DelayedProgressService(snapshot: saved),
            snapshotBridge: spyBridge
        )
        async let firstLoad: () = store.loadInitialDataIfNeeded()
        async let secondLoad: () = store.loadInitialDataIfNeeded()
        _ = await (firstLoad, secondLoad)

        XCTAssertEqual(store.streakDays, 7)
        XCTAssertEqual(store.completedChapterIDs.count, 2)
        XCTAssertEqual(store.activePillar, .a2a)
        let snapshots = await spyBridge.publishedSnapshots
        XCTAssertEqual(snapshots.count, 1)
        XCTAssertEqual(snapshots.first?.streakDays, 7)
        XCTAssertEqual(snapshots.first?.completedChapters, 2)
        XCTAssertEqual(snapshots.first?.activePillar, .a2a)
    }

    @MainActor
    func testPartialHydrationEmptyVaultCardsAllowsSubsequentRetry() async {
        let flakyService = FlakyVaultCurriculumService()
        let store = AppStateStore(dataService: flakyService)

        await store.loadInitialDataIfNeeded()
        XCTAssertNotNil(store.manifest)
        XCTAssertEqual(store.flashcards.count, 1)
        XCTAssertTrue(store.vaultCards.isEmpty)

        await store.loadInitialDataIfNeeded()
        XCTAssertEqual(store.vaultCards.count, 1)
        XCTAssertEqual(store.vaultCards.first?.cardNumber, 1)
        let manifestCalls = await flakyService.manifestCallCount
        XCTAssertEqual(manifestCalls, 1)
    }

    private func makeTempDirectory() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "agent-study-tests-\(UUID().uuidString)")
    }

    private func makeUTCDate(year: Int, month: Int, day: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12)) ?? .now
    }
}

private actor SpyWidgetSnapshotBridge: WidgetSnapshotPublishing {
    var publishedSnapshots: [WidgetStudySnapshot] = []
    var forceReloadFlags: [Bool] = []
    func publish(_ snapshot: WidgetStudySnapshot, forceReload: Bool) async -> Bool {
        publishedSnapshots.append(snapshot)
        forceReloadFlags.append(forceReload)
        return true
    }
}

private struct PersistenceStubCurriculumService: CurriculumDataServing {
    func loadManifest() async throws -> CurriculumManifest {
        let chapters = (1...7).map { index in
            ChapterIndexEntry(
                id: "ch-01-0\(index)", pillar: .mcp, code: "1.\(index)", title: "MCP 示例章节 1.\(index)",
                estimatedMinutes: 4, vaultCardNumber: index, vaultCardTitle: "MCP 示例手账卡 #0\(index)", keywords: ["MCP"]
            )
        }
        let mcpWorld = WorldSummary(
            id: .mcp, title: "MCP 插排岛", tagline: "给大模型接上安全可控的外部工具与上下文插排",
            dataFile: "mcp.json", chapters: chapters
        )
        return CurriculumManifest(schemaVersion: 1, totalWorlds: 1, totalChapters: 63, worlds: [mcpWorld])
    }
    func loadFlashcards() async throws -> [FlashcardItem] { [] }
    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        throw CurriculumRepositoryError.resourceNotFound("\(pillar.rawValue).json")
    }
    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
    }
    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] { [] }
    func search(query: String) async -> [CommandSearchResult] { [] }
}

private actor DelayedProgressService: ProgressPersistenceServing {
    private let snapshot: StudyProgressSnapshot
    init(snapshot: StudyProgressSnapshot) { self.snapshot = snapshot }
    func loadProgress() async -> StudyProgressSnapshot {
        try? await Task.sleep(for: .milliseconds(30))
        return snapshot
    }
    func saveProgress(_ snapshot: StudyProgressSnapshot) async throws {}
}

private actor FlakyVaultCurriculumService: CurriculumDataServing {
    var manifestCallCount = 0
    private var vaultAttemptCount = 0
    func loadManifest() async throws -> CurriculumManifest {
        manifestCallCount += 1
        return try await PersistenceStubCurriculumService().loadManifest()
    }
    func loadFlashcards() async throws -> [FlashcardItem] {
        [FlashcardItem(id: "fc-1", pillar: .mcp, chapterCode: "1.1", prompt: "Q1", takeaway: "A1", protocolHint: "stdio")]
    }
    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        throw CurriculumRepositoryError.resourceNotFound("\(pillar.rawValue).json")
    }
    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
    }
    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] {
        vaultAttemptCount += 1
        if vaultAttemptCount == 1 { throw CurriculumRepositoryError.resourceNotFound("transient-vault-error") }
        let card = VaultCardPayload(
            number: 1, title: "MCP 三角主权速查卡", oneLineMantra: "Host 审批、Client 连线、Server 供能。",
            plainSummary: "三层职责解耦。", protocolTemplate: "{\"method\":\"initialize\"}",
            productionChecklist: ["Host 侧审批"], tags: ["#协议抓包"]
        )
        return [VaultCardCatalogEntry(
            pillar: .mcp, chapterID: "ch-01-01", chapterCode: "1.1",
            chapterTitle: "大管家、接线员与外挂车间", estimatedMinutes: 4, card: card, evolutionTip: nil
        )]
    }
    func search(query: String) async -> [CommandSearchResult] { [] }
}
