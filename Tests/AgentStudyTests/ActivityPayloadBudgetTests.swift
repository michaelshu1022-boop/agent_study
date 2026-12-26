import XCTest
@testable import AgentStudy

final class ActivityPayloadBudgetTests: XCTestCase {
    func testLiveActivityPayloadStaysWithinSafeByteBudget() throws {
        let payload = StudySessionPayload(
            sessionID: "session-world08-ch05",
            pillar: .piDeepSeekHarness,
            workflow: .traceDebugRunner,
            chapterCode: "8.5",
            conciseTitle: "DeepSeek 思考工具循环 reasoning_content 续传"
        )
        let state = StudySessionProgressState(
            currentStep: 4,
            totalSteps: 7,
            endDate: Date.now.addingTimeInterval(240),
            isPaused: false,
            statusCaption: "验证第 2 轮工具返回后的上下文续传",
            worldSpaceThemeID: PillarID.piDeepSeekHarness.rawValue
        )

        let encoder = JSONEncoder()
        let payloadData = try encoder.encode(payload)
        let stateData = try encoder.encode(state)
        let combinedBytes = payloadData.count + stateData.count

        XCTAssertLessThanOrEqual(combinedBytes, 2_560)
        XCTAssertEqual(state.progressFraction, 4.0 / 7.0, accuracy: 0.001)
    }

    func testReviewWorkflowCompactTagAndPayloadBudget() throws {
        XCTAssertEqual(StudyActivityWorkflow.emergencyClinic30s.compactTag, "复盘")
        let payload = StudySessionPayload(
            sessionID: "session-review-30s",
            pillar: .agentHarness,
            workflow: .emergencyClinic30s,
            chapterCode: "4.4",
            conciseTitle: "30 秒闪卡复盘 · 外骨骼三道护栏"
        )
        let state = StudySessionProgressState(
            currentStep: 2,
            totalSteps: 3,
            endDate: Date.now.addingTimeInterval(30),
            isPaused: false,
            statusCaption: "闪卡复盘台进行中",
            worldSpaceThemeID: PillarID.agentHarness.rawValue
        )

        let encoder = JSONEncoder()
        let combinedBytes = try encoder.encode(payload).count + encoder.encode(state).count
        XCTAssertLessThanOrEqual(combinedBytes, 2_560)
    }

    func testWidgetStudySnapshotStaysWithinAppGroupByteBudget() throws {
        let snapshot = WidgetStudySnapshot.fallback
        let data = try JSONEncoder().encode(snapshot)
        XCTAssertLessThanOrEqual(data.count, 16_384)
    }
}
