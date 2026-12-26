import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Supported Live Activity / Dynamic Island study workflows.
public enum StudyActivityWorkflow: String, Codable, Hashable, Sendable {
    case microLessonPomodoro
    case emergencyClinic30s
    case traceDebugRunner
    case dailyStreakRescue

    public var compactTag: String {
        switch self {
        case .microLessonPomodoro: "微课"
        case .emergencyClinic30s: "急诊"
        case .traceDebugRunner: "沙盒"
        case .dailyStreakRescue: "火花"
        }
    }
}

/// Extension-shared ActivityKit model engineered to stay well under the
/// `<= 2.5 KB` safe serialization cap (`4 KB` Apple hard limit).
public struct StudySessionPayload: Codable, Hashable, Sendable {
    public let sessionID: String
    public let pillar: PillarID
    public let workflow: StudyActivityWorkflow
    public let chapterCode: String
    public let conciseTitle: String

    public init(
        sessionID: String,
        pillar: PillarID,
        workflow: StudyActivityWorkflow,
        chapterCode: String,
        conciseTitle: String
    ) {
        self.sessionID = sessionID
        self.pillar = pillar
        self.workflow = workflow
        self.chapterCode = chapterCode
        self.conciseTitle = conciseTitle
    }
}

/// Dynamic content state updated during an active study session.
public struct StudySessionProgressState: Codable, Hashable, Sendable {
    public let currentStep: Int
    public let totalSteps: Int
    public let endDate: Date
    public let isPaused: Bool
    public let statusCaption: String
    public let worldSpaceThemeID: String

    public init(
        currentStep: Int,
        totalSteps: Int,
        endDate: Date,
        isPaused: Bool,
        statusCaption: String,
        worldSpaceThemeID: String
    ) {
        self.currentStep = currentStep
        self.totalSteps = max(1, totalSteps)
        self.endDate = endDate
        self.isPaused = isPaused
        self.statusCaption = statusCaption
        self.worldSpaceThemeID = worldSpaceThemeID
    }

    public var progressFraction: Double {
        min(max(Double(currentStep) / Double(totalSteps), 0), 1)
    }
}

#if canImport(ActivityKit)
public struct StudySessionAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = StudySessionProgressState

    public let payload: StudySessionPayload

    public init(payload: StudySessionPayload) {
        self.payload = payload
    }
}
#endif
