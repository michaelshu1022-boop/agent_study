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
        case .microLessonPomodoro: "学习"
        case .emergencyClinic30s: "复习"
        case .traceDebugRunner: "练习"
        case .dailyStreakRescue: "连胜"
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

    public var deepLinkURL: URL? {
        switch workflow {
        case .emergencyClinic30s:
            return URL(string: "agentstudy://review/drill")
        case .traceDebugRunner:
            return URL(string: "agentstudy://lab/harnessTraceScrubber")
        case .microLessonPomodoro, .dailyStreakRescue:
            if !chapterCode.isEmpty,
               !chapterCode.contains("/"),
               let lessonURL = URL(string: "agentstudy://lesson/\(chapterCode)") {
                return lessonURL
            }
            return URL(string: "agentstudy://resume")
        }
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
    public let showTimer: Bool
    public let pausedRemainingSeconds: TimeInterval?

    public init(
        currentStep: Int,
        totalSteps: Int,
        endDate: Date,
        isPaused: Bool,
        statusCaption: String,
        worldSpaceThemeID: String,
        showTimer: Bool = true,
        pausedRemainingSeconds: TimeInterval? = nil
    ) {
        self.currentStep = currentStep
        self.totalSteps = max(1, totalSteps)
        self.endDate = endDate
        self.isPaused = isPaused
        self.statusCaption = statusCaption
        self.worldSpaceThemeID = worldSpaceThemeID
        self.showTimer = showTimer
        self.pausedRemainingSeconds = pausedRemainingSeconds
    }

    private enum CodingKeys: String, CodingKey {
        case currentStep
        case totalSteps
        case endDate
        case isPaused
        case statusCaption
        case worldSpaceThemeID
        case showTimer
        case pausedRemainingSeconds
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let currentStep = try container.decode(Int.self, forKey: .currentStep)
        let totalSteps = try container.decode(Int.self, forKey: .totalSteps)
        let endDate = try container.decode(Date.self, forKey: .endDate)
        let isPaused = try container.decode(Bool.self, forKey: .isPaused)
        let statusCaption = try container.decode(String.self, forKey: .statusCaption)
        let worldSpaceThemeID = try container.decode(String.self, forKey: .worldSpaceThemeID)
        let showTimer = try container.decodeIfPresent(Bool.self, forKey: .showTimer) ?? true
        let pausedRemainingSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .pausedRemainingSeconds)
        self.init(
            currentStep: currentStep,
            totalSteps: totalSteps,
            endDate: endDate,
            isPaused: isPaused,
            statusCaption: statusCaption,
            worldSpaceThemeID: worldSpaceThemeID,
            showTimer: showTimer,
            pausedRemainingSeconds: pausedRemainingSeconds
        )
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
