import Foundation

/// Engineering skill category attached to each curriculum learning objective.
public enum LearningObjectiveKind: String, CaseIterable, Codable, Hashable, Sendable {
    case concept, protocolSpec, security, architecture, debugging

    public var displayTitle: String {
        switch self {
        case .concept: "核心概念"
        case .protocolSpec: "协议规范"
        case .security: "安全防护"
        case .architecture: "系统架构"
        case .debugging: "排障调试"
        }
    }
}

/// Canonical learning objective linking a curriculum chapter, knowledge card, and FSRS seed.
public struct LearningObjective: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let chapterID: String
    public let chapterCode: String
    public let title: String
    public let kind: LearningObjectiveKind
    public let vaultCardNumber: Int
    public let fsrsCardID: String
    public let estimatedMinutes: Int

    public init(
        id: String, pillar: PillarID, chapterID: String, chapterCode: String, title: String,
        kind: LearningObjectiveKind, vaultCardNumber: Int, fsrsCardID: String, estimatedMinutes: Int
    ) {
        self.id = id; self.pillar = pillar; self.chapterID = chapterID; self.chapterCode = chapterCode
        self.title = title; self.kind = kind; self.vaultCardNumber = vaultCardNumber
        self.fsrsCardID = fsrsCardID; self.estimatedMinutes = max(1, estimatedMinutes)
    }
}

/// Comparable mastery progression tier derived from `SkillMasteryState`.
public enum MasteryBand: String, CaseIterable, Codable, Hashable, Comparable, Sendable {
    case unstarted, developing, proficient, mastered

    public var rank: Int {
        switch self {
        case .unstarted: 0
        case .developing: 1
        case .proficient: 2
        case .mastered: 3
        }
    }

    public var displayTitle: String {
        switch self {
        case .unstarted: "未开始"
        case .developing: "巩固中"
        case .proficient: "熟练"
        case .mastered: "已掌握"
        }
    }

    public static func < (lhs: MasteryBand, rhs: MasteryBand) -> Bool { lhs.rank < rhs.rank }
}

/// Assessment or practice activity source that generated a `LearningAttemptRecord`.
public enum LearningAttemptSource: String, CaseIterable, Codable, Hashable, Sendable {
    case quickCheck, lessonChallenge, remediationCheck, flashcardReview
    case interactiveLab, unitExam, placementDiagnostic
}

/// Persisted immutable record of a single graded learning attempt.
public struct LearningAttemptRecord: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let timestamp: Date
    public let pillar: PillarID
    public let chapterID: String?
    public let objectiveID: String
    public let source: LearningAttemptSource
    public let isCorrect: Bool
    public let matchedCount: Int
    public let expectedCount: Int
    public let mistakeTag: String?

    public init(
        id: String = UUID().uuidString, timestamp: Date = .now, pillar: PillarID,
        chapterID: String? = nil, objectiveID: String, source: LearningAttemptSource,
        isCorrect: Bool, matchedCount: Int = 0, expectedCount: Int = 1, mistakeTag: String? = nil
    ) {
        self.id = id; self.timestamp = timestamp; self.pillar = pillar; self.chapterID = chapterID
        self.objectiveID = objectiveID; self.source = source; self.isCorrect = isCorrect
        self.matchedCount = max(0, matchedCount); self.expectedCount = max(0, expectedCount)
        self.mistakeTag = mistakeTag
    }

    private enum CodingKeys: String, CodingKey {
        case id, timestamp, pillar, chapterID, objectiveID, source, isCorrect, matchedCount, expectedCount, mistakeTag
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawPillar = try? c.decodeIfPresent(String.self, forKey: .pillar)
        let pillar = rawPillar.flatMap { PillarID.migrating(rawValue: $0) }
            ?? (try? c.decodeIfPresent(PillarID.self, forKey: .pillar))
            ?? .llmFoundations
        let chapterID = try c.decodeIfPresent(String.self, forKey: .chapterID)
        let isCorrect = try c.decodeIfPresent(Bool.self, forKey: .isCorrect) ?? false
        let fallbackObj = chapterID.map { LearningObjectiveCatalogBuilder.objectiveID(forChapterID: $0) } ?? "obj-\(pillar.rawValue)"
        self.init(
            id: try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString,
            timestamp: try c.decodeIfPresent(Date.self, forKey: .timestamp) ?? Date(timeIntervalSince1970: 0),
            pillar: pillar, chapterID: chapterID,
            objectiveID: try c.decodeIfPresent(String.self, forKey: .objectiveID) ?? fallbackObj,
            source: try c.decodeIfPresent(LearningAttemptSource.self, forKey: .source) ?? .lessonChallenge,
            isCorrect: isCorrect,
            matchedCount: try c.decodeIfPresent(Int.self, forKey: .matchedCount) ?? (isCorrect ? 1 : 0),
            expectedCount: try c.decodeIfPresent(Int.self, forKey: .expectedCount) ?? 1,
            mistakeTag: try c.decodeIfPresent(String.self, forKey: .mistakeTag)
        )
    }
}

/// Persisted mastery state for a single learning objective, evolved from real attempts.
public struct SkillMasteryState: Codable, Hashable, Identifiable, Sendable {
    public let objectiveID: String
    public let pillar: PillarID
    public let chapterID: String?
    public var masteryScore: Double
    public var attemptCount: Int
    public var correctCount: Int
    public var consecutiveMisses: Int
    public var lastAttemptAt: Date?
    public var needsRemediation: Bool
    public var remediationCompletedAt: Date?

    public var id: String { objectiveID }
    public var accuracy: Double { attemptCount > 0 ? Double(correctCount) / Double(attemptCount) : 0 }
    public var band: MasteryBand {
        if attemptCount == 0 && masteryScore <= 0.01 { return .unstarted }
        if masteryScore >= 0.85 && !needsRemediation { return .mastered }
        return masteryScore >= 0.60 ? .proficient : .developing
    }

    public init(
        objectiveID: String, pillar: PillarID, chapterID: String? = nil,
        masteryScore: Double = 0.0, attemptCount: Int = 0, correctCount: Int = 0,
        consecutiveMisses: Int = 0, lastAttemptAt: Date? = nil,
        needsRemediation: Bool = false, remediationCompletedAt: Date? = nil
    ) {
        self.objectiveID = objectiveID; self.pillar = pillar; self.chapterID = chapterID
        self.masteryScore = masteryScore.isFinite ? min(1.0, max(0.0, masteryScore)) : 0.0
        let safeAttempts = max(0, attemptCount)
        self.attemptCount = safeAttempts; self.correctCount = min(safeAttempts, max(0, correctCount))
        self.consecutiveMisses = max(0, consecutiveMisses); self.lastAttemptAt = lastAttemptAt
        self.needsRemediation = needsRemediation; self.remediationCompletedAt = remediationCompletedAt
    }

    private enum CodingKeys: String, CodingKey {
        case objectiveID, pillar, chapterID, masteryScore, attemptCount, correctCount, consecutiveMisses, lastAttemptAt, needsRemediation, remediationCompletedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let rawPillar = try? c.decodeIfPresent(String.self, forKey: .pillar)
        let decodedPillar = rawPillar.flatMap { PillarID.migrating(rawValue: $0) }
            ?? (try? c.decodeIfPresent(PillarID.self, forKey: .pillar))
            ?? .llmFoundations
        self.init(
            objectiveID: try c.decodeIfPresent(String.self, forKey: .objectiveID) ?? "obj-unknown",
            pillar: decodedPillar,
            chapterID: try c.decodeIfPresent(String.self, forKey: .chapterID),
            masteryScore: try c.decodeIfPresent(Double.self, forKey: .masteryScore) ?? 0.0,
            attemptCount: try c.decodeIfPresent(Int.self, forKey: .attemptCount) ?? 0,
            correctCount: try c.decodeIfPresent(Int.self, forKey: .correctCount) ?? 0,
            consecutiveMisses: try c.decodeIfPresent(Int.self, forKey: .consecutiveMisses) ?? 0,
            lastAttemptAt: try c.decodeIfPresent(Date.self, forKey: .lastAttemptAt),
            needsRemediation: try c.decodeIfPresent(Bool.self, forKey: .needsRemediation) ?? false,
            remediationCompletedAt: try c.decodeIfPresent(Date.self, forKey: .remediationCompletedAt)
        )
    }

    /// Deterministically evolves mastery state from a newly recorded attempt.
    public static func evolved(current: SkillMasteryState?, attempt: LearningAttemptRecord) -> SkillMasteryState {
        let prev = current?.masteryScore ?? 0.0
        let weight = sourceWeight(for: attempt.source)
        let nextScore: Double
        let nextMisses: Int
        let nextRemediation: Bool
        var completedAt = current?.remediationCompletedAt

        if attempt.isCorrect {
            let gained = prev + (1.0 - prev) * weight
            let floorBoost = (attempt.source == .lessonChallenge || attempt.source == .unitExam) ? 0.45 : 0.25
            nextScore = min(1.0, max(gained, min(floorBoost, prev + weight)))
            nextMisses = 0
            if attempt.source == .remediationCheck {
                nextRemediation = false
                completedAt = attempt.timestamp
            } else {
                let clears = attempt.source == .lessonChallenge || attempt.source == .unitExam || nextScore >= 0.65
                nextRemediation = clears ? false : (current?.needsRemediation ?? false)
            }
        } else {
            let partial = attempt.expectedCount > 0
                ? min(1.0, max(0.0, Double(attempt.matchedCount) / Double(attempt.expectedCount))) : 0.0
            nextScore = max(0.05, prev - weight * (0.75 - partial * 0.35))
            nextMisses = (current?.consecutiveMisses ?? 0) + 1
            let triggers = attempt.source == .lessonChallenge || attempt.source == .quickCheck
                || attempt.source == .remediationCheck || attempt.source == .unitExam || nextMisses >= 2
            nextRemediation = triggers ? true : (current?.needsRemediation ?? false)
        }

        return SkillMasteryState(
            objectiveID: attempt.objectiveID, pillar: attempt.pillar,
            chapterID: attempt.chapterID ?? current?.chapterID, masteryScore: nextScore,
            attemptCount: (current?.attemptCount ?? 0) + 1,
            correctCount: (current?.correctCount ?? 0) + (attempt.isCorrect ? 1 : 0),
            consecutiveMisses: nextMisses, lastAttemptAt: attempt.timestamp,
            needsRemediation: nextRemediation, remediationCompletedAt: completedAt
        )
    }

    private static func sourceWeight(for source: LearningAttemptSource) -> Double {
        switch source {
        case .unitExam: 0.42
        case .lessonChallenge: 0.36
        case .interactiveLab: 0.30
        case .placementDiagnostic: 0.28
        case .remediationCheck: 0.24
        case .quickCheck: 0.22
        case .flashcardReview: 0.20
        }
    }
}

/// Deterministic catalog builder mapping manifest chapters into typed `LearningObjective` items.
public enum LearningObjectiveCatalogBuilder: Sendable {
    public static func objectiveID(forChapterID chapterID: String) -> String { "obj-\(chapterID)" }

    public static func buildObjectives(from manifest: CurriculumManifest?) -> [LearningObjective] {
        guard let manifest else { return [] }
        return manifest.worlds.flatMap { world in
            world.chapters.map { ch in
                let fsrsID = ch.id.hasPrefix("ch-") ? "fsrs-\(ch.id.dropFirst(3))" : "fsrs-\(ch.id)"
                return LearningObjective(
                    id: objectiveID(forChapterID: ch.id), pillar: ch.pillar, chapterID: ch.id,
                    chapterCode: ch.code, title: ch.title, kind: classifyKind(for: ch),
                    vaultCardNumber: ch.vaultCardNumber, fsrsCardID: fsrsID, estimatedMinutes: ch.estimatedMinutes
                )
            }
        }
    }

    private static func classifyKind(for chapter: ChapterIndexEntry) -> LearningObjectiveKind {
        let text = ([chapter.title, chapter.vaultCardTitle] + chapter.keywords).joined(separator: " ").lowercased()
        let security = ["安全", "投毒", "篡改", "注入", "沙箱", "凭据", "camel", "oauth", "ssrf", "黑客", "零信任", "权限", "hitl", "审批", "xss"]
        let debug = ["故障", "排障", "容错", "复盘", "日志", "stderr", "评测", "熔断", "trace", "截断", "打断", "误差", "归因", "rubric", "f1", "eval", "abs"]
        let proto = ["协议", "json-rpc", "stdio", "http", "agent card", "skill.md", "yaml", "状态机", "握手", "原语", "mcp", "schema", "aisuite", "function calling"]
        let arch = ["架构", "编排", "协作", "多智能体", "选型", "langgraph", "工作流", "swarm", "循环", "内核", "缓存", "反思", "reflection", "规划", "codeact", "拓扑", "自主度"]
        if security.contains(where: { text.contains($0) }) { return .security }
        if debug.contains(where: { text.contains($0) }) { return .debugging }
        if proto.contains(where: { text.contains($0) }) { return .protocolSpec }
        if arch.contains(where: { text.contains($0) }) { return .architecture }
        return .concept
    }
}
