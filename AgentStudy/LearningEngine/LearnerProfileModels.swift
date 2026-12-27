import Foundation

/// Daily study pace selectable by the learner on the Today screen or Profile settings.
public enum DailyPaceOption: Int, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case light5m = 5
    case standard15m = 15
    case deep30m = 30

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .light5m: "5 分钟"
        case .standard15m: "15 分钟"
        case .deep30m: "30 分钟"
        }
    }

    public var shortLabel: String {
        switch self {
        case .light5m: "5m"
        case .standard15m: "15m"
        case .deep30m: "30m"
        }
    }

    public var subtitle: String {
        switch self {
        case .light5m: "轻节奏 · 1 节微课或 3 张闪卡"
        case .standard15m: "标准节奏 · 1 节微课 + 5 张闪卡"
        case .deep30m: "深度进阶 · 2 节微课 + 复盘与演练"
        }
    }

    public var dailyLessonTarget: Int {
        switch self {
        case .light5m: 1
        case .standard15m: 1
        case .deep30m: 2
        }
    }

    public var dailyReviewTarget: Int {
        switch self {
        case .light5m: 3
        case .standard15m: 5
        case .deep30m: 8
        }
    }
}

/// Self-reported or diagnosed starting experience tier mapping to a recommended starting unit.
public enum LearnerExperienceLevel: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case beginner
    case developer
    case agentBuilder

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .beginner: "零基础入门"
        case .developer: "有后端/应用开发经验"
        case .agentBuilder: "写过 Agent 原型"
        }
    }

    public var summary: String {
        switch self {
        case .beginner:
            "从 LLM 基础、API 规范与 Agentic 工作流起步，稳步建立多步工作流与工程心智。"
        case .developer:
            "已熟悉大模型 API 调用，可跳过第 1 单元直入吴恩达 Module 1（Agentic 工作流）与反思、工具调用主线。"
        case .agentBuilder:
            "已写过基础工作流与工具调用原型，重点强化 2×2 评测误差分析、CodeAct 多智能体与生产级安全架构。"
        }
    }

    public var recommendedStartingPillar: PillarID {
        switch self {
        case .beginner: .llmFoundations
        case .developer: .agenticWorkflows
        case .agentBuilder: .evalsErrorAnalysis
        }
    }
}

/// Persisted learner preferences, daily pace, goal pause state, and diagnostic calibration.
public struct LearnerProfile: Codable, Hashable, Sendable {
    public var dailyPace: DailyPaceOption
    public var experienceLevel: LearnerExperienceLevel
    public var isGoalPaused: Bool
    public var pausedSince: Date?
    public var hasCompletedOnboardingDiagnostic: Bool
    public var hasSkippedOnboardingDiagnostic: Bool
    public var diagnosticCompletedAt: Date?
    public var diagnosticScoreByPillar: [PillarID: Double]
    public var preferredFocusPillar: PillarID?
    public var updatedAt: Date

    public static let `default` = LearnerProfile(
        dailyPace: .standard15m,
        experienceLevel: .beginner,
        isGoalPaused: false,
        pausedSince: nil,
        hasCompletedOnboardingDiagnostic: false,
        hasSkippedOnboardingDiagnostic: false,
        diagnosticCompletedAt: nil,
        diagnosticScoreByPillar: [:],
        preferredFocusPillar: nil,
        updatedAt: Date(timeIntervalSince1970: 0)
    )

    public var shouldOfferQuickDiagnostic: Bool {
        !hasCompletedOnboardingDiagnostic && !hasSkippedOnboardingDiagnostic
    }

    public init(
        dailyPace: DailyPaceOption = .standard15m,
        experienceLevel: LearnerExperienceLevel = .beginner,
        isGoalPaused: Bool = false,
        pausedSince: Date? = nil,
        hasCompletedOnboardingDiagnostic: Bool = false,
        hasSkippedOnboardingDiagnostic: Bool = false,
        diagnosticCompletedAt: Date? = nil,
        diagnosticScoreByPillar: [PillarID: Double] = [:],
        preferredFocusPillar: PillarID? = nil,
        updatedAt: Date = .now
    ) {
        self.dailyPace = dailyPace
        self.experienceLevel = experienceLevel
        self.isGoalPaused = isGoalPaused
        self.pausedSince = isGoalPaused ? pausedSince : nil
        self.hasCompletedOnboardingDiagnostic = hasCompletedOnboardingDiagnostic
        self.hasSkippedOnboardingDiagnostic = hasSkippedOnboardingDiagnostic
        self.diagnosticCompletedAt = diagnosticCompletedAt
        self.diagnosticScoreByPillar = Self.sanitizedScores(diagnosticScoreByPillar)
        self.preferredFocusPillar = preferredFocusPillar
        self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case dailyPace
        case experienceLevel
        case isGoalPaused
        case pausedSince
        case hasCompletedOnboardingDiagnostic
        case hasSkippedOnboardingDiagnostic
        case diagnosticCompletedAt
        case diagnosticScoreByPillar
        case preferredFocusPillar
        case updatedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let pace = try container.decodeIfPresent(DailyPaceOption.self, forKey: .dailyPace) ?? .standard15m
        let level = try container.decodeIfPresent(LearnerExperienceLevel.self, forKey: .experienceLevel) ?? .beginner
        let paused = try container.decodeIfPresent(Bool.self, forKey: .isGoalPaused) ?? false
        let pausedAt = try container.decodeIfPresent(Date.self, forKey: .pausedSince)
        let completedDiag = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboardingDiagnostic) ?? false
        let skippedDiag = try container.decodeIfPresent(Bool.self, forKey: .hasSkippedOnboardingDiagnostic) ?? false
        let diagAt = try container.decodeIfPresent(Date.self, forKey: .diagnosticCompletedAt)
        let rawFocus = try? container.decodeIfPresent(String.self, forKey: .preferredFocusPillar)
        let focus = rawFocus.flatMap { PillarID.migrating(rawValue: $0) }
            ?? (try? container.decodeIfPresent(PillarID.self, forKey: .preferredFocusPillar))
        let updated = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? Date(timeIntervalSince1970: 0)

        let decodedScores: [PillarID: Double]
        if let stringKeyed = try? container.decodeIfPresent([String: Double].self, forKey: .diagnosticScoreByPillar) {
            var mapped: [PillarID: Double] = [:]
            for (rawKey, rawScore) in stringKeyed {
                if let pillar = PillarID.migrating(rawValue: rawKey), rawScore.isFinite {
                    let clamped = min(1.0, max(0.0, rawScore))
                    mapped[pillar] = max(mapped[pillar] ?? 0.0, clamped)
                }
            }
            decodedScores = mapped
        } else if let direct = try? container.decodeIfPresent([PillarID: Double].self, forKey: .diagnosticScoreByPillar) {
            decodedScores = Self.sanitizedScores(direct)
        } else {
            decodedScores = [:]
        }

        self.init(
            dailyPace: pace,
            experienceLevel: level,
            isGoalPaused: paused,
            pausedSince: pausedAt,
            hasCompletedOnboardingDiagnostic: completedDiag,
            hasSkippedOnboardingDiagnostic: skippedDiag,
            diagnosticCompletedAt: diagAt,
            diagnosticScoreByPillar: decodedScores,
            preferredFocusPillar: focus,
            updatedAt: updated
        )
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(dailyPace, forKey: .dailyPace)
        try container.encode(experienceLevel, forKey: .experienceLevel)
        try container.encode(isGoalPaused, forKey: .isGoalPaused)
        try container.encodeIfPresent(pausedSince, forKey: .pausedSince)
        try container.encode(hasCompletedOnboardingDiagnostic, forKey: .hasCompletedOnboardingDiagnostic)
        try container.encode(hasSkippedOnboardingDiagnostic, forKey: .hasSkippedOnboardingDiagnostic)
        try container.encodeIfPresent(diagnosticCompletedAt, forKey: .diagnosticCompletedAt)
        let rawScores = Dictionary(
            uniqueKeysWithValues: diagnosticScoreByPillar.map { ($0.key.rawValue, $0.value) }
        )
        try container.encode(rawScores, forKey: .diagnosticScoreByPillar)
        try container.encodeIfPresent(preferredFocusPillar, forKey: .preferredFocusPillar)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    private static func sanitizedScores(_ raw: [PillarID: Double]) -> [PillarID: Double] {
        var result: [PillarID: Double] = [:]
        for (pillar, value) in raw where value.isFinite {
            result[pillar] = min(1.0, max(0.0, value))
        }
        return result
    }
}
