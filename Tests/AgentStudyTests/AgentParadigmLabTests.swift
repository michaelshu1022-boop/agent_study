import XCTest
@testable import AgentStudy

final class AgentParadigmLabTests: XCTestCase {
    private static let bannedMedicalTerms = ["\u{6025}\u{8BCA}", "\u{6025}\u{75C7}"]

    func testAllFiveAgentParadigmsHaveCompleteMetadata() {
        let expected: [AgentParadigmKind] = [
            .routerWorkflow,
            .copilot,
            .autopilot,
            .orchestratorWorker,
            .swarm
        ]
        XCTAssertEqual(AgentParadigmKind.allCases, expected)
        XCTAssertEqual(Set(AgentParadigmKind.allCases.map(\.id)).count, 5)

        for paradigm in AgentParadigmKind.allCases {
            XCTAssertFalse(paradigm.chineseTitle.isEmpty, "Missing chineseTitle for \(paradigm.rawValue)")
            XCTAssertFalse(paradigm.shortTag.isEmpty, "Missing shortTag for \(paradigm.rawValue)")
            XCTAssertFalse(paradigm.controlOwnerLabel.isEmpty, "Missing controlOwnerLabel for \(paradigm.rawValue)")
            XCTAssertFalse(paradigm.contextTransferMode.isEmpty, "Missing contextTransferMode for \(paradigm.rawValue)")
            XCTAssertFalse(paradigm.bestForSummary.isEmpty, "Missing bestForSummary for \(paradigm.rawValue)")
            XCTAssertFalse(paradigm.primaryFailureMode.isEmpty, "Missing primaryFailureMode for \(paradigm.rawValue)")
            XCTAssertFalse(paradigm.sfSymbol.isEmpty, "Missing sfSymbol for \(paradigm.rawValue)")
            XCTAssertGreaterThanOrEqual(paradigm.guardrails.count, 3)
            XCTAssertTrue(paradigm.guardrails.allSatisfy { !$0.isEmpty })

            let combined = [
                paradigm.chineseTitle,
                paradigm.controlOwnerLabel,
                paradigm.bestForSummary,
                paradigm.primaryFailureMode
            ].joined(separator: " ") + " " + paradigm.guardrails.joined(separator: " ")
            for term in Self.bannedMedicalTerms {
                XCTAssertFalse(combined.contains(term), "Unexpected medical phrasing in \(paradigm.rawValue)")
            }
        }
    }

    func testSwarmHandoffLoopGuardDetectsBounceAndPreservesContext() {
        let bounce = AgentParadigmEngine.simulateSwarmHandoff(
            route: ["A", "B", "A"],
            maxHops: 4,
            preserveSummaryPayload: true
        )
        XCTAssertTrue(bounce.loopDetected)
        XCTAssertTrue(bounce.contextPreserved)
        XCTAssertEqual(bounce.executedHops, 2)
        XCTAssertFalse(bounce.terminatedReason.isEmpty)

        let hopLimit = AgentParadigmEngine.simulateSwarmHandoff(
            route: ["Triage", "Billing", "Risk", "Escalation"],
            maxHops: 2,
            preserveSummaryPayload: false
        )
        XCTAssertTrue(hopLimit.loopDetected)
        XCTAssertFalse(hopLimit.contextPreserved)
        XCTAssertEqual(hopLimit.executedHops, 2)

        let clean = AgentParadigmEngine.simulateSwarmHandoff(
            route: ["Triage", "Billing", "TechSupport"],
            maxHops: 4,
            preserveSummaryPayload: true
        )
        XCTAssertFalse(clean.loopDetected)
        XCTAssertTrue(clean.contextPreserved)
        XCTAssertEqual(clean.executedHops, 3)
        XCTAssertFalse(clean.terminatedReason.isEmpty)

        let empty = AgentParadigmEngine.simulateSwarmHandoff(
            route: [],
            maxHops: 3,
            preserveSummaryPayload: true
        )
        XCTAssertFalse(empty.loopDetected)
        XCTAssertEqual(empty.executedHops, 0)
        XCTAssertTrue(empty.contextPreserved)
    }

    func testCopilotSharedStateInvalidatesStaleSuggestionOnHumanEdit() {
        let editedCopilot = AgentParadigmEngine.simulateCopilotTurn(
            humanEditedSharedState: true,
            initialStateVersion: 1,
            isAutopilotMode: false
        )
        XCTAssertTrue(editedCopilot.humanRetainedControl)
        XCTAssertTrue(editedCopilot.suggestionInvalidatedOnEdit)
        XCTAssertEqual(editedCopilot.sharedStateVersion, 2)
        XCTAssertFalse(editedCopilot.summary.isEmpty)

        let idleCopilot = AgentParadigmEngine.simulateCopilotTurn(
            humanEditedSharedState: false,
            initialStateVersion: 3,
            isAutopilotMode: false
        )
        XCTAssertTrue(idleCopilot.humanRetainedControl)
        XCTAssertFalse(idleCopilot.suggestionInvalidatedOnEdit)
        XCTAssertEqual(idleCopilot.sharedStateVersion, 3)

        let autopilotTurn = AgentParadigmEngine.simulateCopilotTurn(
            humanEditedSharedState: true,
            initialStateVersion: 1,
            isAutopilotMode: true
        )
        XCTAssertFalse(autopilotTurn.humanRetainedControl)
        XCTAssertFalse(autopilotTurn.suggestionInvalidatedOnEdit)
        XCTAssertEqual(autopilotTurn.sharedStateVersion, 2)
        XCTAssertFalse(autopilotTurn.summary.isEmpty)
    }

    func testScenarioEvaluationCoversAllFiveParadigms() {
        let scenarios = AgentParadigmEngine.scenarios
        XCTAssertEqual(scenarios.count, 5)
        XCTAssertEqual(Set(scenarios.map(\.id)).count, 5)
        XCTAssertEqual(Set(scenarios.map(\.recommendedParadigm)), Set(AgentParadigmKind.allCases))

        for scenario in scenarios {
            XCTAssertFalse(scenario.title.isEmpty)
            XCTAssertFalse(scenario.missionBrief.isEmpty)
            XCTAssertFalse(scenario.rationale.isEmpty)
            XCTAssertFalse(scenario.antiPatternWarning.isEmpty)

            let firstPass = AgentParadigmEngine.evaluateSelection(
                scenario: scenario,
                chosen: scenario.recommendedParadigm
            )
            let secondPass = AgentParadigmEngine.evaluateSelection(
                scenario: scenario,
                chosen: scenario.recommendedParadigm
            )
            XCTAssertEqual(firstPass, secondPass)
            XCTAssertTrue(firstPass.isPassed)
            XCTAssertEqual(firstPass.matchedCount, 1)
            XCTAssertEqual(firstPass.expectedCount, 1)

            if let wrong = AgentParadigmKind.allCases.first(where: { $0 != scenario.recommendedParadigm }) {
                let failResult = AgentParadigmEngine.evaluateSelection(scenario: scenario, chosen: wrong)
                XCTAssertFalse(failResult.isPassed)
                XCTAssertEqual(failResult.matchedCount, 0)
                XCTAssertEqual(failResult.expectedCount, 1)
                XCTAssertFalse(failResult.coaching.mantra.isEmpty)
            }
        }
    }

    func testProductionFrameworkAndIncidentReplayEngines() {
        XCTAssertEqual(PracticeLabKind.allCases.count, 6)
        XCTAssertTrue(PracticeLabKind.allCases.contains(.agentParadigmLab))
        XCTAssertTrue(PracticeLabKind.allCases.contains(.incidentReplayDesk))
        for pillar in PillarID.allCases {
            XCTAssertTrue(PracticeLabKind.allCases.contains(PracticeLabKind.recommended(for: pillar)))
        }

        XCTAssertGreaterThanOrEqual(ProductionFrameworkGuardEngine.frameworkToxicScenarios.count, 2)
        for scenario in ProductionFrameworkGuardEngine.frameworkToxicScenarios {
            let pass = PracticeAttemptEvaluator.evaluate(
                challenge: scenario.asLessonChallenge,
                selectedItemIDs: scenario.correctLineIDs
            )
            XCTAssertTrue(pass.isPassed)
            let emptyFail = PracticeAttemptEvaluator.evaluate(
                challenge: scenario.asLessonChallenge,
                selectedItemIDs: []
            )
            XCTAssertFalse(emptyFail.isPassed)
        }

        XCTAssertGreaterThanOrEqual(ProductionFrameworkGuardEngine.frameworkCapsuleScenarios.count, 2)
        for scenario in ProductionFrameworkGuardEngine.frameworkCapsuleScenarios {
            let pass = PracticeAttemptEvaluator.evaluate(
                challenge: scenario.asLessonChallenge,
                selectedItemIDs: scenario.correctCapsuleIDs
            )
            XCTAssertTrue(pass.isPassed)
            let reversedFail = PracticeAttemptEvaluator.evaluate(
                challenge: scenario.asLessonChallenge,
                selectedItemIDs: Array(scenario.correctCapsuleIDs.reversed())
            )
            XCTAssertFalse(reversedFail.isPassed)
        }

        XCTAssertFalse(ProductionFrameworkGuardEngine.validateLangGraphInterruptReplay(
            hasSideEffectBeforeInterrupt: true,
            wrappedInTaskNode: false
        ))
        XCTAssertTrue(ProductionFrameworkGuardEngine.validateLangGraphInterruptReplay(
            hasSideEffectBeforeInterrupt: true,
            wrappedInTaskNode: true
        ))
        XCTAssertTrue(ProductionFrameworkGuardEngine.validateLangGraphInterruptReplay(
            hasSideEffectBeforeInterrupt: false,
            wrappedInTaskNode: false
        ))

        XCTAssertTrue(ProductionFrameworkGuardEngine.validateDeepSeekToolReplay(
            includesPriorReasoningContent: true,
            hasWellFormedDSMLTags: true
        ))
        XCTAssertFalse(ProductionFrameworkGuardEngine.validateDeepSeekToolReplay(
            includesPriorReasoningContent: false,
            hasWellFormedDSMLTags: true
        ))
        XCTAssertFalse(ProductionFrameworkGuardEngine.validateDeepSeekToolReplay(
            includesPriorReasoningContent: true,
            hasWellFormedDSMLTags: false
        ))

        let tickets = IncidentReplayEngine.tickets
        XCTAssertEqual(tickets.count, 8)
        XCTAssertEqual(Set(tickets.map(\.id)).count, 8)
        for ticket in tickets {
            let pass = IncidentReplayEngine.evaluate(ticket: ticket, selectedOptionID: ticket.correctOptionID)
            XCTAssertTrue(pass.isPassed, "Ticket \(ticket.id) should pass with correct option")
            if let wrong = ticket.options.first(where: { $0.id != ticket.correctOptionID }) {
                let fail = IncidentReplayEngine.evaluate(ticket: ticket, selectedOptionID: wrong.id)
                XCTAssertFalse(fail.isPassed, "Ticket \(ticket.id) should fail with wrong option")
            }
            for term in Self.bannedMedicalTerms {
                XCTAssertFalse(ticket.title.contains(term))
                XCTAssertFalse(ticket.symptomSummary.contains(term))
            }
        }
    }
}
