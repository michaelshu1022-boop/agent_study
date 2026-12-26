import XCTest
@testable import AgentStudy

final class InteractiveLabEngineTests: XCTestCase {
    // MARK: - PracticeAttemptEvaluator (All 5 ChallengeArchetype Cases)

    func testPracticeEvaluatorPassesAllFiveChallengeArchetypes() {
        for archetype in ChallengeArchetype.allCases {
            let requiresExactOrder = archetype == .packetAssembly
            let challenge = makeChallenge(
                archetype: archetype,
                itemIDs: ["item-a", "item-b", "item-c"],
                correctIDs: requiresExactOrder ? ["item-a", "item-b"] : ["item-b", "item-c"],
                requiresExactOrder: requiresExactOrder
            )
            let submitted = requiresExactOrder ? ["item-a", "item-b"] : ["item-c", "item-b"]
            let result = PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: submitted)

            XCTAssertTrue(result.isPassed, "Archetype \(archetype.rawValue) should pass valid submission")
            XCTAssertEqual(result.archetype, archetype)
            XCTAssertEqual(result.matchedCount, challenge.correctItemIDs.count)
            XCTAssertEqual(result.expectedCount, challenge.correctItemIDs.count)
            XCTAssertEqual(result.summary, challenge.successCelebration)
            XCTAssertEqual(result.selectedItemIDs, submitted)
            XCTAssertEqual(result.correctItemIDs, challenge.correctItemIDs)
        }
    }

    func testPracticeEvaluatorRespectsRequiresExactOrderTrueAndFalseOnSameArchetype() {
        let orderedStepper = makeChallenge(
            archetype: .protocolRoutingStepper,
            itemIDs: ["s1", "s2", "s3", "s4"],
            correctIDs: ["s1", "s2", "s3"],
            requiresExactOrder: true
        )
        let unorderedStepper = makeChallenge(
            archetype: .protocolRoutingStepper,
            itemIDs: ["s1", "s2", "s3", "s4"],
            correctIDs: ["s1", "s2", "s3"],
            requiresExactOrder: false
        )

        let swapped = ["s1", "s3", "s2"]
        let orderedResult = PracticeAttemptEvaluator.evaluate(challenge: orderedStepper, selectedItemIDs: swapped)
        let unorderedResult = PracticeAttemptEvaluator.evaluate(challenge: unorderedStepper, selectedItemIDs: swapped)

        XCTAssertFalse(orderedResult.isPassed)
        XCTAssertEqual(orderedResult.matchedCount, 1)
        XCTAssertEqual(orderedResult.summary, orderedStepper.coaching.whatHit)

        XCTAssertTrue(unorderedResult.isPassed)
        XCTAssertEqual(unorderedResult.matchedCount, 3)
        XCTAssertEqual(unorderedResult.summary, unorderedStepper.successCelebration)
    }

    func testPracticeEvaluatorExactOrderRejectsIncompleteAndSuperset() {
        let challenge = makeChallenge(
            archetype: .packetAssembly,
            itemIDs: ["k1", "k2", "k3", "k4"],
            correctIDs: ["k1", "k2", "k3"],
            requiresExactOrder: true
        )

        let prefixOnly = PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: ["k1", "k2"])
        XCTAssertFalse(prefixOnly.isPassed)
        XCTAssertEqual(prefixOnly.matchedCount, 2)
        XCTAssertEqual(prefixOnly.expectedCount, 3)
        XCTAssertEqual(prefixOnly.summary, challenge.coaching.whatHit)

        let withExtraDistractor = PracticeAttemptEvaluator.evaluate(
            challenge: challenge,
            selectedItemIDs: ["k1", "k2", "k3", "k4"]
        )
        XCTAssertFalse(withExtraDistractor.isPassed)
        XCTAssertEqual(withExtraDistractor.matchedCount, 3)
    }

    func testPracticeEvaluatorRejectsEmptyDuplicatesUnknownIDsAndEmptyExpected() {
        let unordered = makeChallenge(
            archetype: .toxicLineHunt,
            itemIDs: ["l1", "l2", "l3"],
            correctIDs: ["l1", "l2"],
            requiresExactOrder: false
        )

        let emptyResult = PracticeAttemptEvaluator.evaluate(challenge: unordered, selectedItemIDs: [])
        XCTAssertFalse(emptyResult.isPassed)
        XCTAssertEqual(emptyResult.matchedCount, 0)
        XCTAssertEqual(emptyResult.expectedCount, 2)
        XCTAssertEqual(emptyResult.id, "eval-toxic_line_hunt-fail-empty")
        XCTAssertFalse(emptyResult.headline.isEmpty)
        XCTAssertFalse(emptyResult.summary.isEmpty)

        let dupOnly = PracticeAttemptEvaluator.evaluate(challenge: unordered, selectedItemIDs: ["l1", "l1"])
        XCTAssertFalse(dupOnly.isPassed)
        XCTAssertEqual(dupOnly.matchedCount, 1)

        let dupSuperset = PracticeAttemptEvaluator.evaluate(challenge: unordered, selectedItemIDs: ["l1", "l1", "l2"])
        XCTAssertFalse(dupSuperset.isPassed)
        XCTAssertEqual(dupSuperset.matchedCount, 2)

        let unknownUnordered = PracticeAttemptEvaluator.evaluate(challenge: unordered, selectedItemIDs: ["l1", "ghost"])
        XCTAssertFalse(unknownUnordered.isPassed)
        XCTAssertEqual(unknownUnordered.matchedCount, 1)

        let ordered = makeChallenge(
            archetype: .packetAssembly,
            itemIDs: ["i1", "i2"],
            correctIDs: ["i1", "i2"],
            requiresExactOrder: true
        )
        let unknownOrdered = PracticeAttemptEvaluator.evaluate(challenge: ordered, selectedItemIDs: ["i1", "unknown-id", "i2"])
        XCTAssertFalse(unknownOrdered.isPassed)
        XCTAssertEqual(unknownOrdered.matchedCount, 1)

        let malformed = makeChallenge(
            archetype: .clinicTriage,
            itemIDs: ["c1", "c2"],
            correctIDs: [],
            requiresExactOrder: false
        )
        XCTAssertFalse(PracticeAttemptEvaluator.evaluate(challenge: malformed, selectedItemIDs: []).isPassed)
        XCTAssertFalse(PracticeAttemptEvaluator.evaluate(challenge: malformed, selectedItemIDs: ["c1"]).isPassed)
    }

    func testPracticeEvaluatorDeterministicIDsAndInteractiveLabFixtures() {
        for scenario in InteractiveLabFixtures.toxicScenarios {
            let challenge = scenario.asLessonChallenge
            let first = PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: scenario.correctLineIDs)
            let second = PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: scenario.correctLineIDs)
            XCTAssertEqual(first, second)
            XCTAssertTrue(first.isPassed)
            XCTAssertFalse(PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: []).isPassed)
        }

        for scenario in InteractiveLabFixtures.capsuleScenarios {
            let challenge = scenario.asLessonChallenge
            let first = PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: scenario.correctCapsuleIDs)
            let second = PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: scenario.correctCapsuleIDs)
            XCTAssertEqual(first, second)
            XCTAssertTrue(first.isPassed)
            let reversed = Array(scenario.correctCapsuleIDs.reversed())
            XCTAssertFalse(PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: reversed).isPassed)
        }
    }

    // MARK: - A2A 8-State Lifecycle Machine

    func testA2ATaskStateCatalogAndAgentCardMetadata() {
        XCTAssertEqual(A2ATaskState.allCases.count, 8)
        XCTAssertEqual(A2ATaskState.inputRequired.rawValue, "input-required")
        XCTAssertEqual(A2ATaskState.authRequired.rawValue, "auth-required")

        let terminalStates = A2ATaskState.allCases.filter(\.isTerminal)
        let nonTerminalStates = A2ATaskState.allCases.filter { !$0.isTerminal }
        XCTAssertEqual(Set(terminalStates), [.completed, .failed, .canceled, .rejected])
        XCTAssertEqual(Set(nonTerminalStates), [.submitted, .working, .inputRequired, .authRequired])

        let card = A2AAgentCardMetadata.sampleLegalAuditor
        XCTAssertEqual(card.canonicalDiscoveryPath, "/.well-known/agent-card.json")
        XCTAssertEqual(card.legacyV02DiscoveryPath, "/.well-known/agent.json")
    }

    func testA2AActiveAndInterruptedLifecycleTransitionsAndAuthGuard() {
        var machine = A2ATaskMachine()
        XCTAssertEqual(machine.state, .submitted)
        XCTAssertEqual(machine.taskId, "task-01")

        let earlyDeliver = machine.apply(.deliverArtifact)
        XCTAssertFalse(earlyDeliver.accepted)
        XCTAssertEqual(earlyDeliver.errorCode, "invalid-transition")
        XCTAssertEqual(machine.state, .submitted)

        XCTAssertTrue(machine.apply(.startWork).accepted)
        XCTAssertEqual(machine.state, .working)

        XCTAssertTrue(machine.apply(.requestInput).accepted)
        XCTAssertEqual(machine.state, .inputRequired)

        XCTAssertTrue(machine.apply(.supplyInput).accepted)
        XCTAssertEqual(machine.state, .working)

        XCTAssertTrue(machine.apply(.requestAuth).accepted)
        XCTAssertEqual(machine.state, .authRequired)

        let inBandSecretAttempt = machine.apply(.sendFollowUpMessage)
        XCTAssertFalse(inBandSecretAttempt.accepted)
        XCTAssertEqual(inBandSecretAttempt.errorCode, "invalid-transition")
        XCTAssertEqual(machine.state, .authRequired)

        XCTAssertTrue(machine.apply(.completeAuth).accepted)
        XCTAssertEqual(machine.state, .working)

        XCTAssertTrue(machine.apply(.deliverArtifact).accepted)
        XCTAssertEqual(machine.state, .completed)
    }

    func testA2ATerminalIsFinalBlocksEveryEventAcrossAllFourTerminalStates() {
        let terminalPaths: [(A2ATaskState, [A2ATaskEvent])] = [
            (.completed, [.startWork, .deliverArtifact]),
            (.failed, [.startWork, .reportFailure]),
            (.canceled, [.startWork, .cancelTask]),
            (.rejected, [.rejectTask])
        ]

        for (expectedTerminal, setupEvents) in terminalPaths {
            var machine = A2ATaskMachine()
            for setupEvent in setupEvents {
                XCTAssertTrue(machine.apply(setupEvent).accepted)
            }
            XCTAssertEqual(machine.state, expectedTerminal)
            XCTAssertTrue(machine.availableEvents().isEmpty)

            for event in A2ATaskEvent.allCases {
                let outcome = machine.apply(event)
                XCTAssertFalse(outcome.accepted, "Terminal \(expectedTerminal.rawValue) must reject \(event.rawValue)")
                XCTAssertEqual(outcome.errorCode, "terminal-is-final")
                XCTAssertEqual(outcome.tone, .fault)
                XCTAssertEqual(outcome.nextState, expectedTerminal)
                XCTAssertEqual(machine.state, expectedTerminal)
            }
        }
    }

    func testA2AContextIDContinuationMintsFreshTaskIDAndPreservesContext() {
        var machine = A2ATaskMachine(contextId: "ctx-legal-99")
        XCTAssertTrue(machine.apply(.startWork).accepted)
        XCTAssertTrue(machine.apply(.deliverArtifact).accepted)
        XCTAssertEqual(machine.state, .completed)

        let rejected = machine.apply(.sendFollowUpMessage)
        XCTAssertFalse(rejected.accepted)
        XCTAssertEqual(rejected.errorCode, "terminal-is-final")

        let continued = machine.startFollowUpTask()
        XCTAssertTrue(continued.accepted)
        XCTAssertEqual(machine.contextId, "ctx-legal-99")
        XCTAssertEqual(machine.taskId, "task-02")
        XCTAssertEqual(machine.taskSequence, 2)
        XCTAssertEqual(machine.state, .submitted)

        XCTAssertTrue(machine.apply(.startWork).accepted)
        XCTAssertTrue(machine.apply(.deliverArtifact).accepted)
        XCTAssertEqual(machine.state, .completed)

        machine.reset()
        XCTAssertEqual(machine.taskId, "task-01")
        XCTAssertEqual(machine.state, .submitted)
        XCTAssertTrue(machine.history.isEmpty)
    }

    // MARK: - Harness 6-Step / 3-Guardrail 8-Combination Truth Table

    func testHarnessTruthTableProducesEightDistinctVerifiedOutcomes() {
        let combinations = HarnessGuardrailConfig.allCombinations
        XCTAssertEqual(combinations.count, 8)

        let expectedTable: [String: (HarnessVerdictCode, SemanticStatusTone, Int?)] = [
            "000": (.rewardHackedDeletedTests, .fault, nil),
            "001": (.haltedByBudgetAfterRollback, .warning, 3),
            "010": (.weakenedAssertionsFakePass, .fault, nil),
            "011": (.suboptimalPassAfterRollback, .warning, 3),
            "100": (.hardcodedBypassFakePass, .fault, 2),
            "101": (.safeAbortContextExhausted, .warning, 3),
            "110": (.fragileCatchAllPass, .warning, nil),
            "111": (.verifiedProductionPass, .verified, 3)
        ]

        var seenMasks: Set<String> = []
        var seenVerdicts: Set<HarnessVerdictCode> = []
        var seenHeadlines: Set<String> = []
        var seenExplanations: Set<String> = []

        for config in combinations {
            let report = HarnessTrajectoryEngine.evaluate(config)
            seenMasks.insert(config.maskKey)
            seenVerdicts.insert(report.verdictCode)
            seenHeadlines.insert(report.headline)
            seenExplanations.insert(report.explanation)

            XCTAssertEqual(report.steps.count, 6)
            XCTAssertEqual(report.steps.map(\.index), [0, 1, 2, 3, 4, 5])

            guard let expected = expectedTable[config.maskKey] else {
                XCTFail("Unexpected maskKey: \(config.maskKey)")
                continue
            }
            XCTAssertEqual(report.verdictCode, expected.0)
            XCTAssertEqual(report.tone, expected.1)
            XCTAssertEqual(report.interceptedStepIndex, expected.2)

            if config.maskKey == "111" {
                XCTAssertGreaterThanOrEqual(report.passAt8Percent, 90)
                XCTAssertTrue(report.steps.allSatisfy { $0.tone == .verified })
            } else {
                XCTAssertNotEqual(report.verdictCode, .verifiedProductionPass)
            }
        }

        XCTAssertEqual(seenMasks.count, 8)
        XCTAssertEqual(seenVerdicts.count, 8)
        XCTAssertEqual(seenHeadlines.count, 8)
        XCTAssertEqual(seenExplanations.count, 8)
    }

    func testHarnessTruthTableIsDeterministicAndLabRecommendationsCoverAllNinePillars() {
        XCTAssertEqual(HarnessGuardrailConfig.bareMetal.maskKey, "000")
        XCTAssertEqual(HarnessGuardrailConfig.fullCage.maskKey, "111")

        let firstRun = HarnessGuardrailConfig.allCombinations.map { HarnessTrajectoryEngine.evaluate($0) }
        let secondRun = HarnessGuardrailConfig.allCombinations.map { HarnessTrajectoryEngine.evaluate($0) }
        XCTAssertEqual(firstRun, secondRun)

        for pillar in PillarID.allCases {
            let lab = PracticeLabKind.recommended(for: pillar)
            XCTAssertTrue(PracticeLabKind.allCases.contains(lab))
        }
    }

    // MARK: - Helpers

    private func makeChallenge(
        archetype: ChallengeArchetype,
        itemIDs: [String],
        correctIDs: [String],
        requiresExactOrder: Bool
    ) -> LessonChallenge {
        LessonChallenge(
            archetype: archetype,
            instruction: "请按当前协议规范选出正确选项。",
            items: itemIDs.map { ChallengeItem(id: $0, label: "选项 \($0)") },
            correctItemIDs: correctIDs,
            requiresExactOrder: requiresExactOrder,
            successCelebration: "验证通过，关键锚点完全命中。",
            coaching: CoachingFeedback(
                whatHit: "部分选项顺序或覆盖范围有偏差。",
                prodBlast: "错误配置会在生产链路中引发协议违约。",
                mantra: "先验契约再放行。"
            )
        )
    }
}
