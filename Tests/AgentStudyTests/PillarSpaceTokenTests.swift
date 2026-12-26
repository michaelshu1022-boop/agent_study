import XCTest
@testable import AgentStudy

final class PillarSpaceTokenTests: XCTestCase {
    func testAllNinePillarsHaveUniqueOrderAndNonEmptyCopy() {
        let all = PillarID.allCases
        XCTAssertEqual(all.count, 9)
        XCTAssertEqual(all.map(\.worldNumber), Array(1...9))

        for pillar in all {
            XCTAssertFalse(pillar.shortTitle.isEmpty)
            XCTAssertFalse(pillar.conciseSummary.isEmpty)
            XCTAssertFalse(pillar.symbolName.isEmpty)
            XCTAssertFalse(pillar.actLabel.isEmpty)
            _ = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        }
    }

    @MainActor
    func testAppStateStoreIsolatesNavigationStacksPerTab() {
        let store = AppStateStore(dataService: StubCurriculumService())
        let sampleChapter = ChapterIndexEntry(
            id: "ch-01-01",
            pillar: .mcp,
            code: "1.1",
            title: "大管家、接线员与外挂车间",
            estimatedMinutes: 4,
            vaultCardNumber: 1,
            vaultCardTitle: "MCP 三角主权速查卡",
            keywords: ["MCP", "Host", "Client", "Server"]
        )

        store.push(.chapterPreview(sampleChapter), on: .pathMap)

        XCTAssertEqual(store.path(for: .pathMap).count, 1)
        XCTAssertTrue(store.path(for: .craftVault).isEmpty)
        XCTAssertTrue(store.path(for: .reviewClinic).isEmpty)
    }
}

private struct StubCurriculumService: CurriculumDataServing {
    func loadManifest() async throws -> CurriculumManifest {
        CurriculumManifest(schemaVersion: 1, totalWorlds: 0, totalChapters: 0, worlds: [])
    }

    func loadFlashcards() async throws -> [FlashcardItem] {
        []
    }

    func search(query: String) async -> [CommandSearchResult] {
        []
    }
}
