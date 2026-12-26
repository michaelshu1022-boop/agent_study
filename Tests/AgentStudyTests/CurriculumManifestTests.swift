import XCTest
@testable import AgentStudy

final class CurriculumManifestTests: XCTestCase {
    func testManifestDecodesAllNineWorldsAndSixtyThreeChapters() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let manifest = try await repository.loadManifest()

        XCTAssertEqual(manifest.totalWorlds, 9)
        XCTAssertEqual(manifest.worlds.count, 9)
        XCTAssertEqual(manifest.totalChapters, 63)

        let chapters = manifest.worlds.flatMap(\.chapters)
        XCTAssertEqual(chapters.count, 63)

        let cardNumbers = Set(chapters.map(\.vaultCardNumber))
        XCTAssertEqual(cardNumbers.count, 63)
        XCTAssertEqual(cardNumbers.min(), 1)
        XCTAssertEqual(cardNumbers.max(), 63)
    }

    func testStarterFlashcardsAndCommandSearchReturnMatches() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let flashcards = try await repository.loadFlashcards()

        XCTAssertGreaterThanOrEqual(flashcards.count, 12)
        XCTAssertTrue(flashcards.allSatisfy { !$0.prompt.isEmpty && !$0.takeaway.isEmpty })

        let mcpResults = await repository.search(query: "stderr")
        XCTAssertFalse(mcpResults.isEmpty)

        let deepSeekResults = await repository.search(query: "reasoning_content")
        XCTAssertFalse(deepSeekResults.isEmpty)
    }
}
