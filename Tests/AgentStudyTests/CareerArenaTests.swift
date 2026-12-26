import XCTest
@testable import AgentStudy

final class CareerArenaTests: XCTestCase {
    func testNineAxisRadarScoresAreMonotonicAndClamped() {
        let empty = CareerReadinessEngine.evaluate(completedByPillar: [:], masteredByPillar: [:])
        XCTAssertEqual(empty.axes.count, 9)
        XCTAssertEqual(empty.axes.map(\.pillar), PillarID.allCases)
        XCTAssertEqual(empty.overallScore, 0.0, accuracy: 0.0001)
        XCTAssertEqual(empty.level, .l0Explorer)
        XCTAssertTrue(empty.axes.allSatisfy { $0.normalizedScore == 0.0 })

        let partialCompleted = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 3) })
        let step1 = CareerReadinessEngine.evaluate(
            completedByPillar: partialCompleted,
            masteredByPillar: [:],
            totalLessonsPerPillar: 7,
            selfAuditCompletedCount: 2,
            selfAuditTotalCount: 7
        )
        XCTAssertGreaterThan(step1.overallScore, empty.overallScore)
        for (a0, a1) in zip(empty.axes, step1.axes) {
            XCTAssertGreaterThan(a1.normalizedScore, a0.normalizedScore)
            XCTAssertLessThanOrEqual(a1.normalizedScore, 1.0)
        }

        let fullCompleted = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 7) })
        let fullMastered = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 7) })
        let step2 = CareerReadinessEngine.evaluate(
            completedByPillar: fullCompleted,
            masteredByPillar: fullMastered,
            totalLessonsPerPillar: 7,
            selfAuditCompletedCount: 7,
            selfAuditTotalCount: 7
        )
        XCTAssertGreaterThan(step2.overallScore, step1.overallScore)
        XCTAssertEqual(step2.overallScore, 1.0, accuracy: 0.0001)
        XCTAssertTrue(step2.axes.allSatisfy { $0.normalizedScore == 1.0 })

        let overflowCompleted = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 99) })
        let overflowMastered = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 99) })
        let clamped = CareerReadinessEngine.evaluate(
            completedByPillar: overflowCompleted,
            masteredByPillar: overflowMastered,
            totalLessonsPerPillar: 7,
            selfAuditCompletedCount: 99,
            selfAuditTotalCount: 7
        )
        XCTAssertLessThanOrEqual(clamped.overallScore, 1.0)
        XCTAssertTrue(clamped.axes.allSatisfy { $0.normalizedScore >= 0.0 && $0.normalizedScore <= 1.0 })
    }

    func testReadinessTierThresholdsAndBreadthGuard() {
        XCTAssertTrue(CareerReadinessLevel.l0Explorer < .l1JuniorBuilder)
        XCTAssertTrue(CareerReadinessLevel.l1JuniorBuilder < .l2ProductionEngineer)
        XCTAssertTrue(CareerReadinessLevel.l2ProductionEngineer < .l3SystemArchitect)
        for level in CareerReadinessLevel.allCases {
            XCTAssertFalse(level.code.isEmpty)
            XCTAssertFalse(level.chineseTitle.isEmpty)
            XCTAssertFalse(level.roleSummary.isEmpty)
            XCTAssertFalse(level.nextMilestoneHint.isEmpty)
        }

        let l0 = CareerReadinessEngine.evaluate(completedByPillar: [.mcp: 1], masteredByPillar: [:])
        XCTAssertEqual(l0.level, .l0Explorer)

        let l1Completed = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 3) })
        let l1 = CareerReadinessEngine.evaluate(completedByPillar: l1Completed, masteredByPillar: [:])
        XCTAssertEqual(l1.level, .l1JuniorBuilder)

        let l2Completed = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 6) })
        let l2Mastered = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 3) })
        let l2 = CareerReadinessEngine.evaluate(completedByPillar: l2Completed, masteredByPillar: l2Mastered)
        XCTAssertEqual(l2.level, .l2ProductionEngineer)

        let l3Completed = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 7) })
        let l3Mastered = Dictionary(uniqueKeysWithValues: PillarID.allCases.map { ($0, 7) })
        let l3 = CareerReadinessEngine.evaluate(
            completedByPillar: l3Completed,
            masteredByPillar: l3Mastered,
            selfAuditCompletedCount: 7,
            selfAuditTotalCount: 7
        )
        XCTAssertEqual(l3.level, .l3SystemArchitect)

        // Breadth guard: grinding 1-2 worlds to 100% with others at 0% cannot reach L3
        let twoWorldGrind = CareerReadinessEngine.evaluate(
            completedByPillar: [.mcp: 7, .skills: 7],
            masteredByPillar: [.mcp: 7, .skills: 7],
            selfAuditCompletedCount: 7,
            selfAuditTotalCount: 7
        )
        XCTAssertNotEqual(twoWorldGrind.level, .l3SystemArchitect)
        XCTAssertLessThan(twoWorldGrind.level, .l2ProductionEngineer)

        // Even grinding 8/9 worlds to 100% (overallScore ~0.90 >= 0.85) with 1 world at 0% cannot reach L3
        var eightWorldCompleted = l3Completed
        var eightWorldMastered = l3Mastered
        eightWorldCompleted[.careerInterviewArena] = 0
        eightWorldMastered[.careerInterviewArena] = 0
        let lopsided = CareerReadinessEngine.evaluate(
            completedByPillar: eightWorldCompleted,
            masteredByPillar: eightWorldMastered,
            selfAuditCompletedCount: 7,
            selfAuditTotalCount: 7
        )
        XCTAssertGreaterThanOrEqual(lopsided.overallScore, 0.85)
        XCTAssertEqual(lopsided.weakestPillar, .careerInterviewArena)
        XCTAssertNotEqual(lopsided.level, .l3SystemArchitect)
    }

    @MainActor
    func testFiveDimensionFrameworkAndParadigmDecisionTree() {
        let cases: [(FrameworkDecisionInput, String)] = [
            (FrameworkDecisionInput(isDeterministicWorkflow: true), "router-workflow"),
            (FrameworkDecisionInput(requiresHumanCoDriving: true), "copilot-codriving"),
            (FrameworkDecisionInput(requiresDurableApprovalResume: true), "langgraph-supervisor"),
            (FrameworkDecisionInput(requiresDecentralizedHandoff: true), "swarm-handoff"),
            (FrameworkDecisionInput(usesReasoningModelTools: true), "deepseek-harness"),
            (FrameworkDecisionInput(prefersMinimalTokenFootprint: true), "pi-raw-loop"),
            (FrameworkDecisionInput(), "autopilot-orchestrator")
        ]

        var seenIDs: Set<String> = []
        for (input, expectedID) in cases {
            let rec = FrameworkDecisionEngine.recommend(for: input)
            XCTAssertEqual(rec.id, expectedID)
            XCTAssertFalse(rec.primaryStack.isEmpty)
            XCTAssertFalse(rec.paradigmTag.isEmpty)
            XCTAssertFalse(rec.whyChoose.isEmpty)
            XCTAssertFalse(rec.tradeoffWarning.isEmpty)
            XCTAssertTrue((1...63).contains(rec.linkedVaultCardNumber))
            seenIDs.insert(rec.id)
        }
        XCTAssertEqual(seenIDs.count, 7)

        let store = CareerArenaStore()
        store.answerBinaryDecisionStep(false) // not deterministic
        store.answerBinaryDecisionStep(true)  // human co-driving -> Copilot
        XCTAssertTrue(store.isDecisionComplete)
        XCTAssertEqual(store.recommendation.id, "copilot-codriving")

        store.stepBackDecisionTree()
        XCTAssertFalse(store.isDecisionComplete)
        store.resetDecisionTree()
        XCTAssertEqual(store.decisionStepIndex, 0)
        store.toggleSelfAudit(id: "audit-bounded-loop")
        XCTAssertTrue(store.completedSelfAuditIDs.contains("audit-bounded-loop"))
    }

    func testScoreStarRubricEvaluator() {
        let scenarios = ScoreStarRubricEvaluator.scenarios
        XCTAssertGreaterThanOrEqual(scenarios.count, 4)
        XCTAssertEqual(Set(scenarios.map(\.id)).count, scenarios.count)

        for scenario in scenarios {
            XCTAssertFalse(scenario.title.isEmpty)
            XCTAssertFalse(scenario.interviewQuestion.isEmpty)
            XCTAssertFalse(scenario.weakAnswer.isEmpty)
            XCTAssertFalse(scenario.strongAnswer.isEmpty)
            XCTAssertGreaterThanOrEqual(scenario.rubricChecks.count, 4)

            let required = scenario.requiredCheckIDs
            let emptyEval = ScoreStarRubricEvaluator.evaluate(selectedCheckIDs: [], requiredCheckIDs: required)
            XCTAssertEqual(emptyEval.completionRatio, 0.0, accuracy: 0.0001)
            XCTAssertFalse(emptyEval.isStrongHireSignal)
            XCTAssertEqual(emptyEval.missingPrompts.count, required.count)

            let halfSelection = Set(scenario.rubricChecks.prefix(2).map(\.id))
            let weakEval = ScoreStarRubricEvaluator.evaluate(selectedCheckIDs: halfSelection, requiredCheckIDs: required)
            XCTAssertFalse(weakEval.isStrongHireSignal)
            XCTAssertEqual(weakEval.missingPrompts.count, required.count - 2)

            let strongSelection = Set(scenario.rubricChecks.prefix(3).map(\.id))
            let strongEval = ScoreStarRubricEvaluator.evaluate(selectedCheckIDs: strongSelection, requiredCheckIDs: required)
            XCTAssertTrue(strongEval.isStrongHireSignal)
            XCTAssertEqual(strongEval.missingPrompts.count, required.count - 3)

            let fullEval = ScoreStarRubricEvaluator.evaluate(selectedCheckIDs: required, requiredCheckIDs: required)
            XCTAssertEqual(fullEval.completionRatio, 1.0, accuracy: 0.0001)
            XCTAssertTrue(fullEval.isStrongHireSignal)
            XCTAssertTrue(fullEval.missingPrompts.isEmpty)
        }
    }

    func testExpandedFlashcardsCoverAgentParadigmsWithinBudget() async throws {
        let url = Bundle.main.url(forResource: "flashcards", withExtension: "json", subdirectory: "Curriculum")
            ?? Bundle.main.url(forResource: "flashcards", withExtension: "json")
        let unwrappedURL = try XCTUnwrap(url, "Expected bundled Curriculum/flashcards.json in Bundle.main")
        let rawData = try Data(contentsOf: unwrappedURL)
        XCTAssertGreaterThan(rawData.count, 0)
        XCTAssertLessThanOrEqual(rawData.count, 20_480)

        let repository = CurriculumRepository(bundle: .main)
        let manifest = try await repository.loadManifest()
        let flashcards: [FlashcardItem] = try await repository.loadFlashcards()

        XCTAssertGreaterThanOrEqual(flashcards.count, 24)
        XCTAssertEqual(Set(flashcards.map(\.id)).count, flashcards.count)
        XCTAssertEqual(Set(flashcards.map(\.pillar)), Set(PillarID.allCases))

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
                "Flashcard \(card.id) references unknown manifest pair \(card.pillar.rawValue)|\(card.chapterCode)"
            )
        }

        let corpus = flashcards
            .map { "\($0.id) \($0.prompt) \($0.takeaway) \($0.protocolHint)" }
            .joined(separator: " ")
            .lowercased()
        XCTAssertTrue(corpus.contains("swarm"), "Expanded flashcards must cover Swarm paradigm")
        XCTAssertTrue(corpus.contains("copilot"), "Expanded flashcards must cover Copilot paradigm")
    }
}
