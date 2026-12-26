import XCTest
@testable import AgentStudy

final class PillarSpaceTokenTests: XCTestCase {
    func testAllNinePillarsHaveUniqueOrderAndNonEmptyCopy() {
        let all = PillarID.allCases
        XCTAssertEqual(all.count, 9)
        XCTAssertEqual(all.map(\.worldNumber), Array(1...9))
        XCTAssertEqual(
            all.map(\.worldCode),
            [
                "World 01", "World 02", "World 03",
                "World 04", "World 05", "World 06",
                "World 07", "World 08", "World 09"
            ]
        )
        XCTAssertEqual(PillarID.piDeepSeekHarness.shortTitle, "极简与推理外骨骼")

        for pillar in all {
            XCTAssertFalse(pillar.shortTitle.isEmpty)
            XCTAssertFalse(pillar.conciseSummary.isEmpty)
            XCTAssertFalse(pillar.symbolName.isEmpty)
            XCTAssertFalse(pillar.actLabel.isEmpty)
            _ = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        }
    }

    func testPrimaryTabAndChallengeArchetypeUseUnifiedReviewDeskCopy() {
        XCTAssertEqual(PrimaryTab.allCases.map(\.title), ["星图", "手账", "沙盒", "复盘"])
        XCTAssertEqual(
            PrimaryTab.allCases.map(\.symbolName),
            ["map.fill", "books.vertical.fill", "slider.horizontal.3", "arrow.counterclockwise.circle.fill"]
        )
        XCTAssertEqual(PrimaryTab.reviewClinic.accessibilityLabel, "闪卡复盘台，间隔复习与故障复盘")
        XCTAssertEqual(PrimaryTab.reviewClinic.symbolName, "arrow.counterclockwise.circle.fill")
        XCTAssertEqual(AppDestinationRouterView.displayTitle(for: .reviewClinic), "复盘")
        XCTAssertEqual(
            AppDestinationRouterView.displayAccessibilityLabel(for: .reviewClinic),
            "闪卡复盘台，间隔复习与故障复盘"
        )
        XCTAssertEqual(
            AppDestinationRouterView.displaySymbolName(for: .reviewClinic),
            "arrow.counterclockwise.circle.fill"
        )
        XCTAssertEqual(ChallengeArchetype.clinicTriage.displayTitle, "生产故障复盘")
        XCTAssertEqual(ChallengeArchetype.clinicTriage.symbolName, "wrench.and.screwdriver.fill")
        XCTAssertEqual(
            ChallengeArchetype.allCases.map(\.symbolName),
            [
                "puzzlepiece.extension.fill",
                "exclamationmark.shield.fill",
                "arrow.triangle.branch",
                "slider.horizontal.3",
                "wrench.and.screwdriver.fill"
            ]
        )
        XCTAssertEqual(StudyActivityWorkflow.emergencyClinic30s.compactTag, "复盘")

        let allLabels = PrimaryTab.allCases.flatMap { [$0.title, $0.accessibilityLabel, $0.symbolName] }
            + ChallengeArchetype.allCases.flatMap { [$0.displayTitle, $0.symbolName] }
            + [StudyActivityWorkflow.emergencyClinic30s.compactTag]
        for text in allLabels {
            XCTAssertFalse(text.isEmpty)
            XCTAssertFalse(text.contains("stetho"))
            XCTAssertFalse(text.contains("bolt.heart"))
        }
    }

    @MainActor
    func testAppStateStoreIsolatesNavigationStacksPerTab() {
        let store = AppStateStore(dataService: StubCurriculumService())
        let sampleChapter = makeSampleChapter()

        store.push(.microLesson(sampleChapter), on: .pathMap)

        XCTAssertEqual(store.path(for: .pathMap).count, 1)
        XCTAssertTrue(store.path(for: .craftVault).isEmpty)
        XCTAssertTrue(store.path(for: .reviewClinic).isEmpty)
    }

    @MainActor
    func testAppStateStoreTruthfulDefaultsSubscriptAndEqualityGuards() {
        let store = AppStateStore(dataService: StubCurriculumService())
        XCTAssertEqual(store.streakDays, 0)
        XCTAssertEqual(store.freezeShields, 1)
        XCTAssertTrue(store.completedChapterIDs.isEmpty)
        XCTAssertTrue(store.unlockedCardNumbers.isEmpty)

        let chapter = makeSampleChapter()
        let lessonRoute = AppDestination.microLesson(chapter)

        // Duplicate top push must be ignored by equality guard
        store.push(lessonRoute, on: .pathMap)
        store.push(lessonRoute, on: .pathMap)
        XCTAssertEqual(store[pathFor: .pathMap], [lessonRoute])

        // Subscript setter updates and deduplicates cleanly
        let vaultRoute = AppDestination.vaultCardDetail(chapter.vaultCardNumber)
        store[pathFor: .craftVault] = [vaultRoute]
        XCTAssertEqual(store.path(for: .craftVault), [vaultRoute])

        // Empty setPath on untouched tab remains clean
        store.setPath([], for: .practiceLab)
        XCTAssertTrue(store[pathFor: .practiceLab].isEmpty)
    }

    private func makeSampleChapter() -> ChapterIndexEntry {
        ChapterIndexEntry(
            id: "ch-01-01",
            pillar: .mcp,
            code: "1.1",
            title: "大管家、接线员与外挂车间",
            estimatedMinutes: 4,
            vaultCardNumber: 1,
            vaultCardTitle: "MCP 三角主权速查卡",
            keywords: ["MCP", "Host", "Client", "Server"]
        )
    }
}

private struct StubCurriculumService: CurriculumDataServing {
    func loadManifest() async throws -> CurriculumManifest {
        CurriculumManifest(schemaVersion: 1, totalWorlds: 0, totalChapters: 0, worlds: [])
    }

    func loadFlashcards() async throws -> [FlashcardItem] {
        []
    }

    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        throw CurriculumRepositoryError.resourceNotFound("\(pillar.rawValue).json")
    }

    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
    }

    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] {
        []
    }

    func search(query: String) async -> [CommandSearchResult] {
        []
    }
}
