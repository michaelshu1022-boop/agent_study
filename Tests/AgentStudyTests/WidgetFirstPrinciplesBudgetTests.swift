import Foundation
import XCTest
@testable import AgentStudy

final class WidgetFirstPrinciplesBudgetTests: XCTestCase {
    func testWidgetBudgetConstantsMatchFirstPrinciplesRedlines() {
        XCTAssertEqual(WidgetStudySnapshot.Budget.maxSnapshotBytes, 16_384)
        XCTAssertEqual(WidgetStudySnapshot.Budget.maxActivityPayloadBytes, 2_560)
        XCTAssertEqual(WidgetStudySnapshot.Budget.maxLockScreenHeightPoints, 160.0, accuracy: 0.001)
        XCTAssertEqual(WidgetStudySnapshot.Budget.maxExtensionRAMMegabytes, 24)
        XCTAssertEqual(WidgetStudySnapshot.Budget.maxPrimarySignalsPerSmallWidget, 1)
        XCTAssertEqual(WidgetStudySnapshot.Budget.maxPrimaryActionsPerWidget, 2)
    }

    func testFocusActionModesAndSurfaceFinishesExposeCleanMetadata() {
        let modes = WidgetStudySnapshot.FocusActionMode.allCases
        XCTAssertEqual(modes.map(\.rawValue), ["flashcard-flip", "next-lesson", "quick-review-30s"])
        XCTAssertEqual(modes.map(\.deepLinkPath), [
            "agentstudy://review",
            "agentstudy://resume",
            "agentstudy://review/drill"
        ])
        for mode in modes {
            XCTAssertEqual(mode.id, mode.rawValue)
            XCTAssertFalse(mode.displayTitle.isEmpty)
            XCTAssertFalse(mode.conciseActionLabel.isEmpty)
            XCTAssertFalse(mode.symbolName.isEmpty)
            XCTAssertTrue(mode.deepLinkPath.hasPrefix("agentstudy://"))
        }

        let finishes = WidgetStudySnapshot.SurfaceFinish.allCases
        XCTAssertEqual(finishes.map(\.rawValue), ["atelier-paper", "world-tinted", "liquid-glass"])
        for finish in finishes {
            XCTAssertEqual(finish.id, finish.rawValue)
            XCTAssertFalse(finish.displayTitle.isEmpty)
        }
    }

    func testWidgetSnapshotRoundTripWithCustomStudioPreferenceAndLegacyV1Decode() throws {
        let customPref = WidgetStudySnapshot.StudioPreference(
            focusMode: .quickReview30s,
            surfaceFinish: .liquidGlass,
            accentWorldKey: PillarID.reactLoopLangGraph.rawValue,
            preferredWorkflow: .emergencyClinic30s,
            showFloatingCapsuleOnPad: true,
            showTimerInIsland: false
        )
        let snapshot = WidgetStudySnapshot(
            updatedAt: Date(timeIntervalSince1970: 1_766_750_000),
            activePillar: .mcp,
            streakDays: 6,
            freezeShields: 2,
            completedChapters: 14,
            totalChapters: 63,
            dueReviewCount: 3,
            activeFlashcardIndex: 5,
            isFlashcardFlipped: true,
            nextChapterCode: "7.2",
            nextChapterTitle: "LangGraph 状态图与中断恢复",
            totalFlashcards: 24,
            studioPreference: customPref
        )

        let data = try JSONEncoder().encode(snapshot)
        XCTAssertLessThanOrEqual(data.count, WidgetStudySnapshot.Budget.maxSnapshotBytes)

        let decoded = try JSONDecoder().decode(WidgetStudySnapshot.self, from: data)
        XCTAssertEqual(decoded, snapshot)
        XCTAssertEqual(decoded.studioPreference, customPref)
        XCTAssertEqual(decoded.effectiveThemeKey, PillarID.reactLoopLangGraph.rawValue)
        XCTAssertEqual(decoded.primaryDeepLinkURL?.absoluteString, "agentstudy://review/drill")

        let legacyV1JSON = """
        {"updatedAt":1766700000,"activePillar":"a2a","streakDays":4,"freezeShields":1,\
        "completedChapters":9,"totalChapters":63,"dueReviewCount":2,"activeFlashcardIndex":1,\
        "isFlashcardFlipped":false,"nextChapterCode":"3.2","nextChapterTitle":"Agent Card 能力声明"}
        """
        let decodedLegacy = try JSONDecoder().decode(WidgetStudySnapshot.self, from: Data(legacyV1JSON.utf8))
        XCTAssertEqual(decodedLegacy.studioPreference, .default)
        XCTAssertEqual(decodedLegacy.effectiveThemeKey, PillarID.a2a.rawValue)
        XCTAssertEqual(decodedLegacy.primaryDeepLinkURL?.absoluteString, "agentstudy://review")
    }

    func testFloatingStudyCapsulePayloadsStayWithinActivityBudgetAcrossAllFourWorkflows() throws {
        let workflows: [StudyActivityWorkflow] = [
            .microLessonPomodoro,
            .emergencyClinic30s,
            .traceDebugRunner,
            .dailyStreakRescue
        ]
        XCTAssertEqual(StudyActivityWorkflow.emergencyClinic30s.compactTag, "复盘")

        let baseNow = Date(timeIntervalSince1970: 1_766_750_000)
        let encoder = JSONEncoder()

        for (index, workflow) in workflows.enumerated() {
            let session = FloatingStudyCapsuleSession(
                sessionID: "capsule-session-\(index)",
                pillar: .agentHarness,
                workflow: workflow,
                chapterCode: "4.4",
                conciseTitle: "Agent Harness 三道核心护栏步进演练",
                currentStep: 2,
                totalSteps: 4,
                endDate: baseNow.addingTimeInterval(210),
                isPaused: false,
                statusCaption: "保持单焦点节奏，正在验证工具边界"
            )

            let payload = session.toActivityPayload()
            let progressState = session.toActivityProgressState()
            let combinedBytes = try encoder.encode(payload).count + encoder.encode(progressState).count

            XCTAssertLessThanOrEqual(combinedBytes, WidgetStudySnapshot.Budget.maxActivityPayloadBytes)
            XCTAssertEqual(payload.workflow, workflow)
            XCTAssertEqual(progressState.worldSpaceThemeID, PillarID.agentHarness.rawValue)
            XCTAssertEqual(session.progressFraction, 0.5, accuracy: 0.001)
            XCTAssertEqual(session.remainingSeconds(at: baseNow), 210, accuracy: 0.001)
        }
    }

    func testAppDeepLinkParsesAllSupportedURLsAndRejectsInvalidSchemes() throws {
        let validPairs: [(String, AppDeepLink)] = [
            ("agentstudy://resume", .resumeNextLesson),
            ("agentstudy://lesson/1.1", .microLesson(chapterID: "1.1")),
            ("agentstudy://review", .reviewDesk),
            ("agentstudy://review/drill", .quickReviewDrill),
            ("agentstudy://vault", .craftVault),
            ("agentstudy://vault/12", .vaultCard(number: 12)),
            ("agentstudy://lab/mcp", .practiceLab(labID: "mcp")),
            ("agentstudy://studio", .customizationStudio),
            ("agentstudy://career", .careerArena),
            ("agentstudy://command", .commandPalette)
        ]

        for (rawURL, expected) in validPairs {
            let url = try XCTUnwrap(URL(string: rawURL))
            let parsed = AppDeepLink.parse(url)
            XCTAssertEqual(parsed, expected, "Failed to parse \(rawURL)")
            let roundTripURL = try XCTUnwrap(expected.url)
            XCTAssertEqual(AppDeepLink.parse(roundTripURL), expected)
        }

        let invalidURLs = [
            "https://example.com/studio",
            "http://agentstudy.app/review",
            "agentstudy://unknown-route",
            "agentstudy://vault/not-a-number",
            "agentstudy://lesson"
        ]
        for rawInvalid in invalidURLs {
            let url = try XCTUnwrap(URL(string: rawInvalid))
            XCTAssertNil(AppDeepLink.parse(url), "Expected nil for \(rawInvalid)")
        }
    }

    func testAppDeepLinkPercentEncodesSlashInPathSegments() throws {
        let lessonURL = try XCTUnwrap(AppDeepLink.microLesson(chapterID: "01/03").url)
        XCTAssertEqual(lessonURL.absoluteString, "agentstudy://lesson/01%2F03")

        let labURL = try XCTUnwrap(AppDeepLink.practiceLab(labID: "swarm/handoff").url)
        XCTAssertEqual(labURL.absoluteString, "agentstudy://lab/swarm%2Fhandoff")
    }
}
