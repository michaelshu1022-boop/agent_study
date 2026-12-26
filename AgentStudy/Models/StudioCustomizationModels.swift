import Foundation

/// Preview canvas stage modes available inside the Widget & Dynamic Island Customization Studio.
public enum StudioPreviewStageMode: String, CaseIterable, Hashable, Identifiable, Sendable {
    case widgetSmall
    case widgetMedium
    case widgetLarge
    case lockScreen
    case dynamicIsland
    case padFloatingCapsule

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .widgetSmall: "小号组件"
        case .widgetMedium: "中号组件"
        case .widgetLarge: "大号组件"
        case .lockScreen: "锁屏组件"
        case .dynamicIsland: "灵动岛"
        case .padFloatingCapsule: "悬浮胶囊"
        }
    }

    public var symbolName: String {
        switch self {
        case .widgetSmall: "square.grid.2x2"
        case .widgetMedium: "rectangle.split.2x1"
        case .widgetLarge: "rectangle.grid.2x2"
        case .lockScreen: "lock.rectangle.on.rectangle"
        case .dynamicIsland: "capsule.inset.filled"
        case .padFloatingCapsule: "pip.enter"
        }
    }

    public var isWidgetFamilyMode: Bool {
        switch self {
        case .widgetSmall, .widgetMedium, .widgetLarge, .lockScreen:
            true
        case .dynamicIsland, .padFloatingCapsule:
            false
        }
    }
}

/// Interactive preview states for the iPhone 17 Dynamic Island & Lock Screen Live Activity.
public enum DynamicIslandPreviewState: String, CaseIterable, Hashable, Identifiable, Sendable {
    case compact
    case minimal
    case expanded
    case lockScreen

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .compact: "紧凑态"
        case .minimal: "极简态"
        case .expanded: "展开态"
        case .lockScreen: "锁屏卡片"
        }
    }
}

/// Pure Foundation session state shared by the iPadOS 17.7 in-app Floating Study Capsule
/// and ActivityKit Live Activity synchronization (`<= 2.5 KB` serialized payload budget).
public struct FloatingStudyCapsuleSession: Codable, Equatable, Hashable, Sendable {
    public static let supportedWorkflows: [StudyActivityWorkflow] = [
        .microLessonPomodoro,
        .emergencyClinic30s,
        .traceDebugRunner,
        .dailyStreakRescue
    ]

    public let sessionID: String
    public let pillar: PillarID
    public let workflow: StudyActivityWorkflow
    public let chapterCode: String
    public let conciseTitle: String
    public let currentStep: Int
    public let totalSteps: Int
    public let endDate: Date
    public let isPaused: Bool
    public let statusCaption: String

    public init(
        sessionID: String,
        pillar: PillarID,
        workflow: StudyActivityWorkflow,
        chapterCode: String,
        conciseTitle: String,
        currentStep: Int,
        totalSteps: Int,
        endDate: Date,
        isPaused: Bool,
        statusCaption: String
    ) {
        let clampedTotal = max(1, totalSteps)
        let clampedStep = min(max(1, currentStep), clampedTotal)
        self.sessionID = sessionID
        self.pillar = pillar
        self.workflow = workflow
        self.chapterCode = chapterCode
        self.conciseTitle = conciseTitle
        self.currentStep = clampedStep
        self.totalSteps = clampedTotal
        self.endDate = endDate
        self.isPaused = isPaused
        self.statusCaption = statusCaption
    }

    public var progressFraction: Double {
        min(max(Double(currentStep) / Double(totalSteps), 0), 1)
    }

    public func remainingSeconds(at now: Date = .now) -> TimeInterval {
        max(0, endDate.timeIntervalSince(now))
    }

    public func advanced(now: Date = .now) -> FloatingStudyCapsuleSession {
        let nextStep = currentStep < totalSteps ? currentStep + 1 : 1
        let updatedCaption = nextStep == totalSteps
            ? "最后一步，完成即可点亮手账卡"
            : "已进入第 \(nextStep)/\(totalSteps) 步"
        let nextEndDate = isPaused ? endDate : max(endDate, now.addingTimeInterval(180))

        return FloatingStudyCapsuleSession(
            sessionID: sessionID,
            pillar: pillar,
            workflow: workflow,
            chapterCode: chapterCode,
            conciseTitle: conciseTitle,
            currentStep: nextStep,
            totalSteps: totalSteps,
            endDate: nextEndDate,
            isPaused: isPaused,
            statusCaption: updatedCaption
        )
    }

    public func toggledPause(now: Date = .now) -> FloatingStudyCapsuleSession {
        let nextPaused = !isPaused
        let remaining = max(30, remainingSeconds(at: now))
        let nextEndDate = nextPaused ? now.addingTimeInterval(remaining) : now.addingTimeInterval(remaining)
        let nextCaption = nextPaused ? "已暂停计时，轻点即可恢复" : "进行中 · 保持专注节奏"

        return FloatingStudyCapsuleSession(
            sessionID: sessionID,
            pillar: pillar,
            workflow: workflow,
            chapterCode: chapterCode,
            conciseTitle: conciseTitle,
            currentStep: currentStep,
            totalSteps: totalSteps,
            endDate: nextEndDate,
            isPaused: nextPaused,
            statusCaption: nextCaption
        )
    }

    public func toActivityPayload() -> StudySessionPayload {
        StudySessionPayload(
            sessionID: sessionID,
            pillar: pillar,
            workflow: workflow,
            chapterCode: chapterCode,
            conciseTitle: conciseTitle
        )
    }

    public func toActivityProgressState() -> StudySessionProgressState {
        StudySessionProgressState(
            currentStep: currentStep,
            totalSteps: totalSteps,
            endDate: endDate,
            isPaused: isPaused,
            statusCaption: statusCaption,
            worldSpaceThemeID: pillar.rawValue
        )
    }

    public static func workflowDisplayTitle(for workflow: StudyActivityWorkflow) -> String {
        switch workflow {
        case .microLessonPomodoro: "微课专注倒计时"
        case .emergencyClinic30s: "30 秒闪卡复盘"
        case .traceDebugRunner: "沙盒排障步进"
        case .dailyStreakRescue: "每日火花守护"
        }
    }

    public static func workflowSymbolName(for workflow: StudyActivityWorkflow) -> String {
        switch workflow {
        case .microLessonPomodoro: "timer"
        case .emergencyClinic30s: "bolt.circle.fill"
        case .traceDebugRunner: "wrench.and.screwdriver.fill"
        case .dailyStreakRescue: "flame.fill"
        }
    }
}
