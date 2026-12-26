import XCTest
@testable import AgentStudy

final class FSRSSchedulerTests: XCTestCase {
    private static let baseTimestamp: TimeInterval = 1_766_700_000

    func testIntervalProgressionAcrossRatings() {
        let scheduler = FSRSSchedulerService()
        XCTAssertEqual(FSRSSchedulerService.intervalLadderDays, [1, 3, 7, 21, 60])
        XCTAssertEqual(FSRSReviewRating.allCases, [.again10m, .good3d, .easy14d])
        for rating in FSRSReviewRating.allCases {
            XCTAssertFalse(rating.title.isEmpty)
            XCTAssertFalse(rating.subtitle.isEmpty)
            XCTAssertFalse(rating.systemImage.isEmpty)
        }

        let start = Date(timeIntervalSince1970: Self.baseTimestamp)
        let lapsed = scheduler.schedule(cardID: "fc-mcp-stdio", current: nil, rating: .again10m, now: start)
        XCTAssertEqual(lapsed.intervalDays, 0)
        XCTAssertEqual(lapsed.repetitions, 0)
        XCTAssertEqual(lapsed.lapses, 1)
        XCTAssertTrue(lapsed.needsLessonReview)
        XCTAssertEqual(lapsed.dueAt.timeIntervalSince(start), 600, accuracy: 0.001)

        var state: FSRSCardState = lapsed
        var reviewTime = start.addingTimeInterval(600)
        let expectedLadder = [1, 3, 7, 21, 60, 60]
        for (index, expectedDays) in expectedLadder.enumerated() {
            state = scheduler.schedule(cardID: "fc-mcp-stdio", current: state, rating: .good3d, now: reviewTime)
            XCTAssertEqual(state.intervalDays, expectedDays)
            XCTAssertEqual(state.repetitions, index + 1)
            XCTAssertEqual(state.lapses, 1)
            XCTAssertFalse(state.needsLessonReview)
            XCTAssertEqual(
                state.dueAt.timeIntervalSince(reviewTime),
                TimeInterval(expectedDays) * FSRSCardState.secondsPerDay,
                accuracy: 0.001
            )
            reviewTime = state.dueAt
        }

        let freshGood = scheduler.schedule(cardID: "fc-fresh-good", current: nil, rating: .good3d, now: start)
        XCTAssertEqual(freshGood.intervalDays, 3)
        XCTAssertEqual(freshGood.repetitions, 1)
        XCTAssertEqual(freshGood.lapses, 0)

        let freshEasy = scheduler.schedule(cardID: "fc-fresh-easy", current: nil, rating: .easy14d, now: start)
        XCTAssertEqual(freshEasy.intervalDays, 14)
        XCTAssertEqual(freshEasy.repetitions, 1)
        XCTAssertFalse(freshEasy.needsLessonReview)

        let nextEasy = scheduler.schedule(cardID: "fc-fresh-easy", current: freshEasy, rating: .easy14d, now: freshEasy.dueAt)
        XCTAssertGreaterThanOrEqual(nextEasy.intervalDays, 21)
        XCTAssertLessThanOrEqual(nextEasy.intervalDays, 60)
        XCTAssertEqual(nextEasy.repetitions, 2)
    }

    func testDailyAntiBacklogCapEnforcesFiveCardsAndOneDrill() {
        let scheduler = FSRSSchedulerService()
        let utc = makeUTCCalendar()
        let day1 = makeUTCDate(year: 2026, month: 12, day: 20, calendar: utc)
        let day2 = makeUTCDate(year: 2026, month: 12, day: 21, calendar: utc)
        let day1Key = FSRSSchedulerService.dayKey(for: day1, calendar: utc)

        XCTAssertEqual(DailyReviewLedger.maxDailyFlashcards, 5)
        XCTAssertEqual(DailyReviewLedger.maxDailyDrills, 1)

        let cards = makeFlashcards(count: 12)
        let lapsedState = FSRSCardState(
            cardID: "fc-test-11",
            stabilityDays: 0.4,
            intervalDays: 0,
            repetitions: 0,
            lapses: 2,
            dueAt: day1.addingTimeInterval(-3_600),
            lastReviewedAt: day1.addingTimeInterval(-4_200),
            needsLessonReview: true
        )
        let overdueState = FSRSCardState(
            cardID: "fc-test-09",
            stabilityDays: 3.0,
            intervalDays: 3,
            repetitions: 1,
            lapses: 0,
            dueAt: day1.addingTimeInterval(-7_200),
            lastReviewedAt: day1.addingTimeInterval(-266_400),
            needsLessonReview: false
        )
        let futureState = FSRSCardState(
            cardID: "fc-test-02",
            stabilityDays: 21.0,
            intervalDays: 21,
            repetitions: 4,
            lapses: 0,
            dueAt: day1.addingTimeInterval(86_400 * 5),
            lastReviewedAt: day1.addingTimeInterval(-86_400),
            needsLessonReview: false
        )
        let states: [String: FSRSCardState] = [
            lapsedState.cardID: lapsedState,
            overdueState.cardID: overdueState,
            futureState.cardID: futureState
        ]

        XCTAssertEqual(scheduler.dueCount(cards: cards, states: states, now: day1), 11)

        let freshQueue = scheduler.buildDailyQueue(cards: cards, states: states, ledger: nil, now: day1, calendar: utc)
        XCTAssertEqual(freshQueue.count, DailyReviewLedger.maxDailyFlashcards)
        XCTAssertEqual(freshQueue[0].id, "fc-test-11")
        XCTAssertEqual(freshQueue[1].id, "fc-test-09")
        XCTAssertFalse(freshQueue.contains(where: { $0.id == "fc-test-02" }))

        let partialLedger = DailyReviewLedger(
            dayKey: day1Key,
            completedFlashcardIDs: ["fc-test-11", "fc-test-09", "fc-test-01"],
            completedDrillCount: 0
        )
        XCTAssertEqual(partialLedger.remainingFlashcardQuota, 2)
        XCTAssertEqual(partialLedger.remainingDrillQuota, 1)
        XCTAssertFalse(partialLedger.isDailyGoalComplete)

        let remainingQueue = scheduler.buildDailyQueue(cards: cards, states: states, ledger: partialLedger, now: day1, calendar: utc)
        XCTAssertEqual(remainingQueue.count, 2)
        XCTAssertTrue(remainingQueue.allSatisfy { !partialLedger.completedFlashcardIDs.contains($0.id) })

        let fullLedger = DailyReviewLedger(
            dayKey: day1Key,
            completedFlashcardIDs: ["fc-test-01", "fc-test-03", "fc-test-04", "fc-test-05", "fc-test-06"],
            completedDrillCount: 1
        )
        XCTAssertEqual(fullLedger.remainingFlashcardQuota, 0)
        XCTAssertEqual(fullLedger.remainingDrillQuota, 0)
        XCTAssertTrue(fullLedger.isDailyGoalComplete)
        XCTAssertTrue(scheduler.buildDailyQueue(cards: cards, states: states, ledger: fullLedger, now: day1, calendar: utc).isEmpty)

        let nextDayQueue = scheduler.buildDailyQueue(cards: cards, states: states, ledger: fullLedger, now: day2, calendar: utc)
        XCTAssertEqual(nextDayQueue.count, DailyReviewLedger.maxDailyFlashcards)
    }

    func testFreezeShieldProtectionPreservesStreakOnGapAndSnooze() {
        let scheduler = FSRSSchedulerService()
        let utc = makeUTCCalendar()
        // 2026-12-18 is Friday, 2026-12-21 is Monday, 2026-12-22 is Tuesday, 2026-12-23 is Wednesday
        let monday = makeUTCDate(year: 2026, month: 12, day: 21, calendar: utc)
        let tuesday = makeUTCDate(year: 2026, month: 12, day: 22, calendar: utc)
        let wednesday = makeUTCDate(year: 2026, month: 12, day: 23, calendar: utc)
        let thursday = makeUTCDate(year: 2026, month: 12, day: 24, calendar: utc)

        let sameDay = scheduler.evaluateShieldProtection(
            streakDays: 5, lastStudyDayKey: "2026-12-21", freezeShields: 1,
            weekendSnoozeEnabled: false, now: monday, calendar: utc
        )
        XCTAssertTrue(sameDay.preservedStreak)
        XCTAssertEqual(sameDay.consumedShields, 0)
        XCTAssertEqual(sameDay.updatedStreakDays, 5)

        let consecutive = scheduler.evaluateShieldProtection(
            streakDays: 5, lastStudyDayKey: "2026-12-21", freezeShields: 1,
            weekendSnoozeEnabled: false, now: tuesday, calendar: utc
        )
        XCTAssertTrue(consecutive.preservedStreak)
        XCTAssertEqual(consecutive.consumedShields, 0)
        XCTAssertEqual(consecutive.updatedStreakDays, 6)

        let oneDayGapShielded = scheduler.evaluateShieldProtection(
            streakDays: 5, lastStudyDayKey: "2026-12-21", freezeShields: 1,
            weekendSnoozeEnabled: false, now: wednesday, calendar: utc
        )
        XCTAssertTrue(oneDayGapShielded.preservedStreak)
        XCTAssertEqual(oneDayGapShielded.consumedShields, 1)
        XCTAssertEqual(oneDayGapShielded.remainingShields, 0)
        XCTAssertEqual(oneDayGapShielded.updatedStreakDays, 6)

        let weekendSnoozed = scheduler.evaluateShieldProtection(
            streakDays: 5, lastStudyDayKey: "2026-12-18", freezeShields: 1,
            weekendSnoozeEnabled: true, now: monday, calendar: utc
        )
        XCTAssertTrue(weekendSnoozed.preservedStreak)
        XCTAssertEqual(weekendSnoozed.consumedShields, 0)
        XCTAssertEqual(weekendSnoozed.remainingShields, 1)
        XCTAssertEqual(weekendSnoozed.updatedStreakDays, 6)

        let zeroShieldMultiDay = scheduler.evaluateShieldProtection(
            streakDays: 8, lastStudyDayKey: "2026-12-21", freezeShields: 0,
            weekendSnoozeEnabled: false, now: thursday, calendar: utc
        )
        XCTAssertFalse(zeroShieldMultiDay.preservedStreak)
        XCTAssertEqual(zeroShieldMultiDay.consumedShields, 0)
        XCTAssertEqual(zeroShieldMultiDay.remainingShields, 0)
        XCTAssertEqual(zeroShieldMultiDay.updatedStreakDays, 1)
    }

    func testBackwardCompatibleV1SnapshotDecodeAndRoundTrip() async throws {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let service = ProgressPersistenceService(baseDirectoryURL: dir)
        let legacyV1JSON = """
        {"schemaVersion":1,"completedChapterIDs":["ch-01-01"],"unlockedCardNumbers":[1],\
        "favoriteCardNumbers":[1],"masteredCardNumbers":[],"streakDays":4,"freezeShields":2,\
        "activePillar":"mcp","lastStudiedChapterID":"ch-01-01","lastStudyDayKey":"2026-12-20",\
        "updatedAt":"2025-12-25T22:00:00Z"}
        """
        try Data(legacyV1JSON.utf8).write(to: service.fileURL, options: .atomic)

        let decodedLegacy = await service.loadProgress()
        XCTAssertEqual(decodedLegacy.schemaVersion, StudyProgressSnapshot.currentSchemaVersion)
        XCTAssertEqual(decodedLegacy.completedChapterIDs, ["ch-01-01"])
        XCTAssertEqual(decodedLegacy.streakDays, 4)
        XCTAssertEqual(decodedLegacy.freezeShields, 2)
        XCTAssertTrue(decodedLegacy.fsrsCardStates.isEmpty)
        XCTAssertNil(decodedLegacy.dailyReviewLedger)
        XCTAssertFalse(decodedLegacy.weekendShieldSnooze)
        XCTAssertTrue(decodedLegacy.careerSelfAuditIDs.isEmpty)

        let reviewedAt = Date(timeIntervalSince1970: Self.baseTimestamp)
        let cardState = FSRSSchedulerService().schedule(cardID: "fc-mcp-stdio", current: nil, rating: .good3d, now: reviewedAt)
        let populated = StudyProgressSnapshot(
            completedChapterIDs: ["ch-01-01", "ch-05-01"],
            unlockedCardNumbers: [1, 29],
            favoriteCardNumbers: [1],
            masteredCardNumbers: [1],
            streakDays: 6,
            freezeShields: 1,
            activePillar: .multiAgent,
            lastStudiedChapterID: "ch-05-01",
            lastStudyDayKey: "2026-12-21",
            updatedAt: reviewedAt,
            fsrsCardStates: [cardState.cardID: cardState],
            dailyReviewLedger: DailyReviewLedger(dayKey: "2026-12-21", completedFlashcardIDs: ["fc-mcp-stdio"], completedDrillCount: 1),
            weekendShieldSnooze: true,
            careerSelfAuditIDs: ["audit-bounded-loop"]
        )
        try await service.saveProgress(populated)
        let reloaded = await service.loadProgress()
        XCTAssertEqual(reloaded, populated)

        try Data("{corrupt-stage2-json".utf8).write(to: service.fileURL, options: .atomic)
        let recovered = await service.loadProgress()
        XCTAssertEqual(recovered.streakDays, 0)
        XCTAssertTrue(recovered.fsrsCardStates.isEmpty)
        XCTAssertNil(recovered.dailyReviewLedger)
    }

    @MainActor
    func testReviewDeskStoreFlipAndRatingFlow() async {
        let dir = makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: dir) }

        let utc = makeUTCCalendar()
        let day1 = makeUTCDate(year: 2026, month: 12, day: 21, calendar: utc)
        let appState = AppStateStore(
            dataService: FSRSStubCurriculumService(cards: makeFlashcards(count: 7)),
            progressService: ProgressPersistenceService(baseDirectoryURL: dir)
        )
        await appState.loadInitialDataIfNeeded()

        let reviewStore = ReviewDeskStore(scheduler: FSRSSchedulerService())
        reviewStore.refresh(from: appState, now: day1, calendar: utc)
        XCTAssertTrue(reviewStore.hasLoadedInitialDeck)
        XCTAssertEqual(reviewStore.dailyQueue.count, 5)
        XCTAssertEqual(reviewStore.totalDueCount, 7)
        XCTAssertFalse(reviewStore.isCardFlipped)

        let firstID = reviewStore.currentCard?.id
        XCTAssertEqual(firstID, "fc-test-01")

        reviewStore.toggleFlip()
        XCTAssertTrue(reviewStore.isCardFlipped)
        XCTAssertEqual(reviewStore.flipTriggerCount, 1)

        await reviewStore.submitRating(.good3d, using: appState, now: day1, calendar: utc)
        XCTAssertFalse(reviewStore.isCardFlipped)
        XCTAssertEqual(reviewStore.ratingTriggerCount, 1)
        XCTAssertEqual(reviewStore.todayCompletedFlashcards, 1)
        XCTAssertEqual(reviewStore.dailyQueue.count, 4)
        XCTAssertEqual(appState.fsrsCardStates["fc-test-01"]?.intervalDays, 3)
        XCTAssertTrue(appState.dailyReviewLedger?.completedFlashcardIDs.contains("fc-test-01") == true)
        XCTAssertNotNil(reviewStore.lastFeedbackMessage)

        reviewStore.setUntimedAccessibilityMode(true)
        XCTAssertTrue(reviewStore.untimedAccessibilityMode)
        reviewStore.openSettings()
        XCTAssertTrue(reviewStore.isSettingsSheetPresented)
        reviewStore.dismissSettings()
        XCTAssertFalse(reviewStore.isSettingsSheetPresented)

        await appState.recordFaultDrillCompletion(completedAt: day1, calendar: utc)
        reviewStore.refresh(from: appState, now: day1, calendar: utc)
        XCTAssertEqual(reviewStore.todayCompletedDrills, 1)
    }

    private func makeUTCCalendar() -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return cal
    }

    private func makeUTCDate(year: Int, month: Int, day: Int, calendar: Calendar) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))
            ?? Date(timeIntervalSince1970: Self.baseTimestamp)
    }

    private func makeTempDirectory() -> URL {
        FileManager.default.temporaryDirectory.appending(path: "agent-study-fsrs-\(UUID().uuidString)")
    }

    private func makeFlashcards(count: Int) -> [FlashcardItem] {
        (1...count).map { idx in
            let code = idx < 10 ? "0\(idx)" : "\(idx)"
            return FlashcardItem(
                id: "fc-test-\(code)",
                pillar: .mcp,
                chapterCode: "1.1",
                prompt: "测试闪卡问题 #\(code)",
                takeaway: "测试闪卡结论 #\(code)",
                protocolHint: "JSON-RPC 2.0"
            )
        }
    }
}

private struct FSRSStubCurriculumService: CurriculumDataServing {
    let cards: [FlashcardItem]
    func loadManifest() async throws -> CurriculumManifest {
        let entry = ChapterIndexEntry(
            id: "ch-01-01", pillar: .mcp, code: "1.1", title: "大管家、接线员与外挂车间",
            estimatedMinutes: 4, vaultCardNumber: 1, vaultCardTitle: "MCP 三角主权速查卡", keywords: ["MCP"]
        )
        let world = WorldSummary(id: .mcp, title: "MCP 插排岛", tagline: "安全可控的工具插排", dataFile: "mcp.json", chapters: [entry])
        return CurriculumManifest(schemaVersion: 1, totalWorlds: 1, totalChapters: 63, worlds: [world])
    }
    func loadFlashcards() async throws -> [FlashcardItem] { cards }
    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        throw CurriculumRepositoryError.resourceNotFound("\(pillar.rawValue).json")
    }
    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
    }
    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] { [] }
    func search(query: String) async -> [CommandSearchResult] { [] }
}
