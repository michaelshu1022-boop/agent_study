import XCTest
@testable import AgentStudy

final class AllCurriculumDecodingTests: XCTestCase {
    private static let canonicalTags: Set<String> = [
        "#协议抓包",
        "#安全防毒",
        "#状态机铁律",
        "#架构选型",
        "#循环工程",
        "#状态图排雷",
        "#极简外骨骼",
        "#推理缓存",
        "#求职面试"
    ]

    private static let expectedEvolutionCodes: Set<String> = [
        "1.4", "1.6", "3.2", "6.6", "6.7",
        "7.1", "7.5", "7.6", "7.7",
        "8.1", "8.3", "8.5", "8.7"
    ]

    func testManifestDecodesNineWorldsSixtyThreeChaptersAndExactWorldTitles() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let manifest = try await repository.loadManifest()

        XCTAssertEqual(manifest.schemaVersion, 1)
        XCTAssertEqual(manifest.totalWorlds, 9)
        XCTAssertEqual(manifest.totalChapters, 63)
        XCTAssertEqual(manifest.worlds.count, 9)
        XCTAssertEqual(manifest.worlds.map(\.id), PillarID.allCases)

        for world in manifest.worlds {
            XCTAssertEqual(world.title, world.id.shortTitle, "World title mismatch for \(world.id.rawValue)")
            XCTAssertEqual(world.dataFile, "\(world.id.rawValue).json")
            XCTAssertFalse(world.tagline.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertEqual(world.chapters.count, 7, "Expected 7 chapters in \(world.id.rawValue)")
        }

        let world08 = try XCTUnwrap(manifest.worlds.first(where: { $0.id == .piDeepSeekHarness }))
        XCTAssertEqual(world08.title, "极简与推理外骨骼")

        let allChapters = manifest.worlds.flatMap(\.chapters)
        XCTAssertEqual(allChapters.count, 63)
        XCTAssertEqual(allChapters.map(\.vaultCardNumber), Array(1...63))
        XCTAssertTrue(allChapters.allSatisfy { !$0.keywords.isEmpty })
    }

    func testAllNineWorldDocumentsDecodeAndMatchManifestOneToOne() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let manifest = try await repository.loadManifest()
        let manifestByPillar = Dictionary(uniqueKeysWithValues: manifest.worlds.map { ($0.id, $0) })

        var allLessons: [MicroLesson] = []
        for pillar in PillarID.allCases {
            let document: WorldCurriculumDocument = try await repository.loadWorld(pillar)
            let manifestWorld = try XCTUnwrap(manifestByPillar[pillar])

            XCTAssertEqual(document.schemaVersion, 1)
            XCTAssertEqual(document.pillar, pillar)
            XCTAssertEqual(document.worldNumber, pillar.worldNumber)
            XCTAssertEqual(document.worldTitle, pillar.shortTitle)
            XCTAssertEqual(document.worldTitle, manifestWorld.title)
            XCTAssertFalse(document.worldBadgeTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            XCTAssertEqual(document.lessons.count, 7)

            for (lesson, entry) in zip(document.lessons, manifestWorld.chapters) {
                XCTAssertEqual(lesson.id, entry.id)
                XCTAssertEqual(lesson.pillar, entry.pillar)
                XCTAssertEqual(lesson.code, entry.code)
                XCTAssertEqual(lesson.title, entry.title)
                XCTAssertEqual(lesson.estimatedMinutes, entry.estimatedMinutes)
                XCTAssertEqual(lesson.vaultCard.number, entry.vaultCardNumber)
                XCTAssertEqual(lesson.vaultCard.title, entry.vaultCardTitle)
            }

            allLessons.append(contentsOf: document.lessons)
        }

        XCTAssertEqual(allLessons.count, 63)
        XCTAssertEqual(Set(allLessons.map(\.id)).count, 63)
        XCTAssertEqual(Set(allLessons.map(\.code)).count, 63)
        XCTAssertEqual(Set(allLessons.map(\.slug)).count, 63)
        XCTAssertEqual(Set(allLessons.map(\.fsrsSeed.cardId)).count, 63)
        XCTAssertEqual(allLessons.map(\.vaultCard.number), Array(1...63))
    }

    func testEveryLessonContentQuickCheckDrawerAndFSRSSeedAreComplete() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let allLessons = try await loadAllLessons(using: repository)
        XCTAssertEqual(allLessons.count, 63)

        for lesson in allLessons {
            XCTAssertTrue((3...5).contains(lesson.estimatedMinutes), "Out-of-range minutes on \(lesson.id)")

            XCTAssertFalse(lesson.hookBlock.kickerMono.isEmpty, "Empty kickerMono on \(lesson.id)")
            XCTAssertFalse(lesson.hookBlock.sfSymbol.isEmpty, "Empty sfSymbol on \(lesson.id)")
            XCTAssertFalse(lesson.hookBlock.headline.isEmpty, "Empty headline on \(lesson.id)")
            XCTAssertFalse(lesson.hookBlock.body.isEmpty, "Empty hook body on \(lesson.id)")

            XCTAssertFalse(lesson.conceptBlock.sectionTitle.isEmpty, "Empty sectionTitle on \(lesson.id)")
            XCTAssertFalse(lesson.conceptBlock.plainExplanation.isEmpty, "Empty plainExplanation on \(lesson.id)")
            XCTAssertFalse(lesson.conceptBlock.humanViewLabel.isEmpty, "Empty humanViewLabel on \(lesson.id)")
            XCTAssertFalse(lesson.conceptBlock.humanViewSummary.isEmpty, "Empty humanViewSummary on \(lesson.id)")
            XCTAssertFalse(lesson.conceptBlock.modelViewLabel.isEmpty, "Empty modelViewLabel on \(lesson.id)")
            XCTAssertFalse(lesson.conceptBlock.modelViewMono.isEmpty, "Empty modelViewMono on \(lesson.id)")
            XCTAssertGreaterThanOrEqual(lesson.conceptBlock.keyPoints.count, 3)
            XCTAssertTrue(lesson.conceptBlock.keyPoints.allSatisfy { !$0.isEmpty })

            XCTAssertFalse(lesson.quickCheck.prompt.isEmpty)
            XCTAssertFalse(lesson.quickCheck.explanation.isEmpty)
            XCTAssertGreaterThanOrEqual(lesson.quickCheck.options.count, 2)
            XCTAssertTrue((0..<lesson.quickCheck.options.count).contains(lesson.quickCheck.correctIndex))
            XCTAssertTrue(lesson.quickCheck.options.allSatisfy { !$0.isEmpty })

            XCTAssertFalse(lesson.protocolDrawer.drawerTitle.isEmpty)
            XCTAssertFalse(lesson.protocolDrawer.protocolLabel.isEmpty)
            XCTAssertFalse(lesson.protocolDrawer.monoPayload.isEmpty)
            XCTAssertGreaterThanOrEqual(lesson.protocolDrawer.annotations.count, 2)
            XCTAssertTrue(
                lesson.protocolDrawer.annotations.allSatisfy {
                    !$0.marker.isEmpty && !$0.label.isEmpty && !$0.detail.isEmpty
                }
            )

            let expectedNumber = lesson.vaultCard.number < 10
                ? "#0\(lesson.vaultCard.number)"
                : "#\(lesson.vaultCard.number)"
            XCTAssertEqual(lesson.vaultCard.formattedNumber, expectedNumber)
            XCTAssertFalse(lesson.vaultCard.title.isEmpty)
            XCTAssertFalse(lesson.vaultCard.oneLineMantra.isEmpty)
            XCTAssertFalse(lesson.vaultCard.plainSummary.isEmpty)
            XCTAssertFalse(lesson.vaultCard.protocolTemplate.isEmpty)
            XCTAssertGreaterThanOrEqual(lesson.vaultCard.productionChecklist.count, 3)
            XCTAssertTrue(lesson.vaultCard.productionChecklist.allSatisfy { !$0.isEmpty })

            XCTAssertFalse(lesson.fsrsSeed.cardId.isEmpty)
            XCTAssertFalse(lesson.fsrsSeed.frontPrompt.isEmpty)
            XCTAssertFalse(lesson.fsrsSeed.backAnswer.isEmpty)
            XCTAssertFalse(lesson.fsrsSeed.protocolHint.isEmpty)
            XCTAssertEqual(lesson.fsrsSeed.initialIntervalsDays, [1, 3, 7, 21])
        }
    }

    func testAllFiveChallengeArchetypesAndItemIntegrityAcrossSixtyThreeLessons() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let allLessons = try await loadAllLessons(using: repository)
        XCTAssertEqual(allLessons.count, 63)

        var countsByArchetype: [ChallengeArchetype: Int] = [:]
        for lesson in allLessons {
            let challenge = lesson.challenge
            countsByArchetype[challenge.archetype, default: 0] += 1

            XCTAssertFalse(challenge.instruction.isEmpty, "Empty challenge instruction on \(lesson.id)")
            XCTAssertFalse(challenge.successCelebration.isEmpty, "Empty celebration on \(lesson.id)")
            XCTAssertFalse(challenge.coaching.whatHit.isEmpty, "Empty coaching.whatHit on \(lesson.id)")
            XCTAssertFalse(challenge.coaching.prodBlast.isEmpty, "Empty coaching.prodBlast on \(lesson.id)")
            XCTAssertFalse(challenge.coaching.mantra.isEmpty, "Empty coaching.mantra on \(lesson.id)")

            XCTAssertGreaterThanOrEqual(challenge.items.count, 3, "Expected >= 3 items on \(lesson.id)")
            let itemIDs = Set(challenge.items.map(\.id))
            XCTAssertEqual(itemIDs.count, challenge.items.count, "Duplicate item IDs on \(lesson.id)")
            XCTAssertTrue(challenge.items.allSatisfy { !$0.label.isEmpty })

            XCTAssertFalse(challenge.correctItemIDs.isEmpty, "Empty correctItemIDs on \(lesson.id)")
            XCTAssertTrue(
                Set(challenge.correctItemIDs).isSubset(of: itemIDs),
                "Unknown correctItemIDs on \(lesson.id)"
            )
        }

        XCTAssertEqual(Set(countsByArchetype.keys), Set(ChallengeArchetype.allCases))
        XCTAssertEqual(countsByArchetype[.packetAssembly], 9)
        XCTAssertEqual(countsByArchetype[.toxicLineHunt], 14)
        XCTAssertEqual(countsByArchetype[.protocolRoutingStepper], 17)
        XCTAssertEqual(countsByArchetype[.guardSwitchReplay], 15)
        XCTAssertEqual(countsByArchetype[.clinicTriage], 8)
        XCTAssertEqual(countsByArchetype.values.reduce(0, +), 63)
    }

    func testExactThirteenEvolutionTipsAndCanonicalNineTagsCoverage() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let allLessons = try await loadAllLessons(using: repository)

        let evolutionLessons = allLessons.filter { $0.evolutionTip != nil }
        XCTAssertEqual(evolutionLessons.count, 13)
        XCTAssertEqual(Set(evolutionLessons.map(\.code)), Self.expectedEvolutionCodes)

        for lesson in evolutionLessons {
            let tip = try XCTUnwrap(lesson.evolutionTip)
            XCTAssertFalse(tip.badgeMono.isEmpty, "Empty badgeMono on \(lesson.id)")
            XCTAssertFalse(tip.title.isEmpty, "Empty tip title on \(lesson.id)")
            XCTAssertFalse(tip.legacyBehavior.isEmpty, "Empty legacyBehavior on \(lesson.id)")
            XCTAssertFalse(tip.modernStandard.isEmpty, "Empty modernStandard on \(lesson.id)")
            XCTAssertFalse(tip.migrationAction.isEmpty, "Empty migrationAction on \(lesson.id)")
        }

        var usedLessonTags: Set<String> = []
        var usedVaultTags: Set<String> = []
        for lesson in allLessons {
            XCTAssertFalse(lesson.tags.isEmpty, "Empty lesson tags on \(lesson.id)")
            XCTAssertTrue(
                Set(lesson.tags).isSubset(of: Self.canonicalTags),
                "Non-canonical lesson tags on \(lesson.id): \(lesson.tags)"
            )
            usedLessonTags.formUnion(lesson.tags)

            XCTAssertFalse(lesson.vaultCard.tags.isEmpty, "Empty vaultCard tags on \(lesson.id)")
            XCTAssertTrue(
                Set(lesson.vaultCard.tags).isSubset(of: Self.canonicalTags),
                "Non-canonical vault tags on \(lesson.id): \(lesson.vaultCard.tags)"
            )
            usedVaultTags.formUnion(lesson.vaultCard.tags)
        }

        XCTAssertEqual(usedLessonTags, Self.canonicalTags)
        XCTAssertEqual(usedVaultTags, Self.canonicalTags)
    }

    func testLoadAllVaultCardsAndLoadLessonRepositoryParity() async throws {
        let repository = CurriculumRepository(bundle: .main)
        let catalog: [VaultCardCatalogEntry] = try await repository.loadAllVaultCards()

        XCTAssertEqual(catalog.count, 63)
        XCTAssertEqual(catalog.map(\.cardNumber), Array(1...63))
        XCTAssertEqual(catalog.filter(\.hasEvolutionTip).count, 13)

        for entry in catalog {
            let lesson = try await repository.loadLesson(pillar: entry.pillar, chapterID: entry.chapterID)
            XCTAssertEqual(lesson.id, entry.chapterID)
            XCTAssertEqual(lesson.code, entry.chapterCode)
            XCTAssertEqual(lesson.vaultCard, entry.card)
            XCTAssertEqual(lesson.evolutionTip, entry.evolutionTip)
        }

        do {
            _ = try await repository.loadLesson(pillar: .mcp, chapterID: "ch-99-99")
            XCTFail("Expected CurriculumRepositoryError.lessonNotFound for missing chapter")
        } catch let error as CurriculumRepositoryError {
            XCTAssertEqual(error, .lessonNotFound(pillar: .mcp, chapterID: "ch-99-99"))
        }
    }

    func testFlashcardsDecodeAllNineWorldsHarnessCodeAndStayWithinTwentyKB() async throws {
        let url = Bundle.main.url(forResource: "flashcards", withExtension: "json", subdirectory: "Curriculum")
            ?? Bundle.main.url(forResource: "flashcards", withExtension: "json")
        let unwrappedURL = try XCTUnwrap(url, "Expected bundled Curriculum/flashcards.json in Bundle.main")
        let rawData = try Data(contentsOf: unwrappedURL)
        XCTAssertGreaterThan(rawData.count, 0)
        XCTAssertLessThanOrEqual(rawData.count, 20_480)

        let repository = CurriculumRepository(bundle: .main)
        let manifest = try await repository.loadManifest()
        let flashcards: [FlashcardItem] = try await repository.loadFlashcards()

        XCTAssertEqual(flashcards.count, 28)
        XCTAssertEqual(Set(flashcards.map(\.id)).count, 28)
        XCTAssertEqual(Set(flashcards.map(\.pillar)), Set(PillarID.allCases))

        for pillar in PillarID.allCases {
            XCTAssertGreaterThanOrEqual(
                flashcards.filter { $0.pillar == pillar }.count,
                2,
                "Expected at least 2 flashcards for \(pillar.rawValue)"
            )
        }

        let harnessLoop = try XCTUnwrap(flashcards.first(where: { $0.id == "fc-harness-loop" }))
        XCTAssertEqual(harnessLoop.pillar, .agentHarness)
        XCTAssertEqual(harnessLoop.chapterCode, "4.4")

        let validPairs = Set(
            manifest.worlds.flatMap { world in
                world.chapters.map { "\(world.id.rawValue)|\($0.code)" }
            }
        )
        for card in flashcards {
            XCTAssertFalse(card.prompt.isEmpty)
            XCTAssertFalse(card.takeaway.isEmpty)
            XCTAssertFalse(card.protocolHint.isEmpty)
            XCTAssertTrue(
                validPairs.contains("\(card.pillar.rawValue)|\(card.chapterCode)"),
                "Flashcard \(card.id) points to missing chapter \(card.pillar.rawValue) \(card.chapterCode)"
            )
        }
    }

    func testAllElevenBundledCurriculumJSONFilesArePresentAndNonEmpty() throws {
        let resourceNames = ["curriculum-manifest", "flashcards"] + PillarID.allCases.map(\.rawValue)
        XCTAssertEqual(resourceNames.count, 11)

        for name in resourceNames {
            let url = Bundle.main.url(forResource: name, withExtension: "json", subdirectory: "Curriculum")
                ?? Bundle.main.url(forResource: name, withExtension: "json")
            let resolvedURL = try XCTUnwrap(url, "Missing bundled resource \(name).json")
            let rawData = try Data(contentsOf: resolvedURL)
            XCTAssertGreaterThan(rawData.count, 0, "Empty bundled resource \(name).json")
        }
    }

    private func loadAllLessons(using repository: CurriculumRepository) async throws -> [MicroLesson] {
        var lessons: [MicroLesson] = []
        for pillar in PillarID.allCases {
            let document = try await repository.loadWorld(pillar)
            lessons.append(contentsOf: document.lessons)
        }
        return lessons
    }
}
