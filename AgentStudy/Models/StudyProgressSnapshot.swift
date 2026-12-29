import Foundation

/// Mastery progression state for collectible Craft Vault cards (`#01`–`#56`).
public enum CardMasteryLevel: String, CaseIterable, Codable, Hashable, Sendable {
    case unseen
    case learning
    case mastered

    public var displayTitle: String {
        switch self {
        case .unseen: "未开始"
        case .learning: "学习中"
        case .mastered: "已掌握"
        }
    }

    public var symbolName: String {
        switch self {
        case .unseen: "lock.fill"
        case .learning: "book.pages.fill"
        case .mastered: "checkmark.seal.fill"
        }
    }
}

/// Versioned local study progress snapshot persisted atomically to UTF-8 JSON.
public struct StudyProgressSnapshot: Codable, Hashable, Sendable {
    public static let currentSchemaVersion = 5
    public static let maxFreezeShields = 2

    public let schemaVersion: Int
    public var completedChapterIDs: Set<String>
    public var unlockedCardNumbers: Set<Int>
    public var favoriteCardNumbers: Set<Int>
    public var masteredCardNumbers: Set<Int>
    public var streakDays: Int
    public var freezeShields: Int
    public var activePillar: PillarID
    public var lastStudiedChapterID: String?
    public var lastStudyDayKey: String?
    public var lastShieldConsumedDayKey: String?
    public var previousStreakBeforeBreak: Int
    public var updatedAt: Date
    public var fsrsCardStates: [String: FSRSCardState]
    public var dailyReviewLedger: DailyReviewLedger?
    public var weekendShieldSnooze: Bool
    public var careerSelfAuditIDs: Set<String>
    public var learnerProfile: LearnerProfile
    public var skillMasteryStates: [String: SkillMasteryState]
    public var attemptRecords: [LearningAttemptRecord]
    public var skippedUnitPillars: Set<PillarID>
    public var unitExamScores: [PillarID: Int]
    public var completedCapstoneChecks: [String: Set<String>]
    public var completedLabIDs: Set<String>

    public static var initial: StudyProgressSnapshot {
        StudyProgressSnapshot()
    }

    public init(
        schemaVersion: Int = Self.currentSchemaVersion,
        completedChapterIDs: Set<String> = [],
        unlockedCardNumbers: Set<Int> = [],
        favoriteCardNumbers: Set<Int> = [],
        masteredCardNumbers: Set<Int> = [],
        streakDays: Int = 0,
        freezeShields: Int = 1,
        activePillar: PillarID = .llmFoundations,
        lastStudiedChapterID: String? = nil,
        lastStudyDayKey: String? = nil,
        lastShieldConsumedDayKey: String? = nil,
        previousStreakBeforeBreak: Int = 0,
        updatedAt: Date = .now,
        fsrsCardStates: [String: FSRSCardState] = [:],
        dailyReviewLedger: DailyReviewLedger? = nil,
        weekendShieldSnooze: Bool = false,
        careerSelfAuditIDs: Set<String> = [],
        learnerProfile: LearnerProfile = .default,
        skillMasteryStates: [String: SkillMasteryState] = [:],
        attemptRecords: [LearningAttemptRecord] = [],
        skippedUnitPillars: Set<PillarID> = [],
        unitExamScores: [PillarID: Int] = [:],
        completedCapstoneChecks: [String: Set<String>] = [:],
        completedLabIDs: Set<String> = []
    ) {
        self.schemaVersion = max(1, schemaVersion)
        self.completedChapterIDs = completedChapterIDs
        self.unlockedCardNumbers = unlockedCardNumbers
        self.favoriteCardNumbers = favoriteCardNumbers
        self.masteredCardNumbers = masteredCardNumbers
        self.streakDays = max(0, streakDays)
        self.freezeShields = min(Self.maxFreezeShields, max(0, freezeShields))
        self.activePillar = activePillar
        self.lastStudiedChapterID = lastStudiedChapterID
        self.lastStudyDayKey = lastStudyDayKey
        self.lastShieldConsumedDayKey = lastShieldConsumedDayKey
        self.previousStreakBeforeBreak = max(0, previousStreakBeforeBreak)
        self.updatedAt = updatedAt
        self.fsrsCardStates = fsrsCardStates
        self.dailyReviewLedger = dailyReviewLedger
        self.weekendShieldSnooze = weekendShieldSnooze
        self.careerSelfAuditIDs = careerSelfAuditIDs
        self.learnerProfile = learnerProfile
        self.skillMasteryStates = skillMasteryStates
        self.attemptRecords = attemptRecords
        self.skippedUnitPillars = skippedUnitPillars
        self.unitExamScores = Self.sanitizedExamScores(unitExamScores)
        self.completedCapstoneChecks = Self.sanitizedCapstoneChecks(completedCapstoneChecks)
        self.completedLabIDs = Set(
            completedLabIDs
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        )
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion
        case completedChapterIDs
        case unlockedCardNumbers
        case favoriteCardNumbers
        case masteredCardNumbers
        case streakDays
        case freezeShields
        case activePillar
        case lastStudiedChapterID
        case lastStudyDayKey
        case lastShieldConsumedDayKey
        case previousStreakBeforeBreak
        case updatedAt
        case fsrsCardStates
        case dailyReviewLedger
        case weekendShieldSnooze
        case careerSelfAuditIDs
        case learnerProfile
        case skillMasteryStates
        case attemptRecords
        case skippedUnitPillars
        case unitExamScores
        case completedCapstoneChecks
        case completedLabIDs
    }

    private struct DiagnosticScoreProbe: Decodable {
        let diagnosticScoreByPillar: [String: Double]?
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedSchema = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        var completed = try container.decodeIfPresent(Set<String>.self, forKey: .completedChapterIDs) ?? []
        var unlocked = try container.decodeIfPresent(Set<Int>.self, forKey: .unlockedCardNumbers) ?? []
        var favorites = try container.decodeIfPresent(Set<Int>.self, forKey: .favoriteCardNumbers) ?? []
        var mastered = try container.decodeIfPresent(Set<Int>.self, forKey: .masteredCardNumbers) ?? []
        let decodedStreak = try container.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0
        let decodedShields = try container.decodeIfPresent(Int.self, forKey: .freezeShields) ?? 1
        let decodedPillar = try container.decodeIfPresent(PillarID.self, forKey: .activePillar) ?? .llmFoundations
        var lastChapter = try container.decodeIfPresent(String.self, forKey: .lastStudiedChapterID)
        let decodedLastDayKey = try container.decodeIfPresent(String.self, forKey: .lastStudyDayKey)
        let decodedLastShieldDayKey = try container.decodeIfPresent(String.self, forKey: .lastShieldConsumedDayKey)
        let decodedPreviousStreak = try container.decodeIfPresent(Int.self, forKey: .previousStreakBeforeBreak) ?? 0
        let decodedUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .now
        var fsrsStates = try container.decodeIfPresent([String: FSRSCardState].self, forKey: .fsrsCardStates) ?? [:]
        var ledger = try container.decodeIfPresent(DailyReviewLedger.self, forKey: .dailyReviewLedger)
        let decodedSnooze = try container.decodeIfPresent(Bool.self, forKey: .weekendShieldSnooze) ?? false
        let decodedAuditIDs = try container.decodeIfPresent(Set<String>.self, forKey: .careerSelfAuditIDs) ?? []
        var profile = try container.decodeIfPresent(LearnerProfile.self, forKey: .learnerProfile) ?? .default
        var masteryStates = try container.decodeIfPresent([String: SkillMasteryState].self, forKey: .skillMasteryStates) ?? [:]
        var attempts = try container.decodeIfPresent([LearningAttemptRecord].self, forKey: .attemptRecords) ?? []
        let decodedSkipped = try container.decodeIfPresent(Set<PillarID>.self, forKey: .skippedUnitPillars) ?? []
        var capstoneChecks = try container.decodeIfPresent(
            [String: Set<String>].self,
            forKey: .completedCapstoneChecks
        ) ?? [:]
        let decodedCompletedLabs = try container.decodeIfPresent(
            Set<String>.self,
            forKey: .completedLabIDs
        ) ?? []

        let decodedExamScores: [PillarID: Int]
        if let rawExamMap = try? container.decodeIfPresent([String: Int].self, forKey: .unitExamScores) {
            decodedExamScores = CurriculumMigrationEngine.migrateUnitExamScores(rawExamMap)
        } else if let directExamMap = try? container.decodeIfPresent([PillarID: Int].self, forKey: .unitExamScores) {
            decodedExamScores = Self.sanitizedExamScores(directExamMap)
        } else {
            decodedExamScores = [:]
        }

        if let rawDiag = try? container.decodeIfPresent(DiagnosticScoreProbe.self, forKey: .learnerProfile)?.diagnosticScoreByPillar {
            let migratedDiag = CurriculumMigrationEngine.migrateDiagnosticScores(rawDiag)
            if !migratedDiag.isEmpty {
                profile.diagnosticScoreByPillar = migratedDiag
            }
        }

        if decodedSchema < 3 {
            completed = CurriculumMigrationEngine.migrateChapterIDs(completed)
            unlocked = CurriculumMigrationEngine.migrateCardNumbers(unlocked)
            favorites = CurriculumMigrationEngine.migrateCardNumbers(favorites)
            mastered = CurriculumMigrationEngine.migrateCardNumbers(mastered)
            lastChapter = lastChapter.map(CurriculumMigrationEngine.migrateChapterID)
            fsrsStates = CurriculumMigrationEngine.migrateFSRSCardStates(fsrsStates)
            ledger = CurriculumMigrationEngine.migrateDailyReviewLedger(ledger)
            masteryStates = CurriculumMigrationEngine.migrateSkillMasteryStates(masteryStates)
            attempts = CurriculumMigrationEngine.migrateAttemptRecords(attempts)
            capstoneChecks = CurriculumMigrationEngine.migrateCapstoneChecks(capstoneChecks)
        }

        let decodedSnapshot = StudyProgressSnapshot(
            schemaVersion: max(decodedSchema, Self.currentSchemaVersion),
            completedChapterIDs: completed,
            unlockedCardNumbers: unlocked,
            favoriteCardNumbers: favorites,
            masteredCardNumbers: mastered,
            streakDays: decodedStreak,
            freezeShields: decodedShields,
            activePillar: decodedPillar,
            lastStudiedChapterID: lastChapter,
            lastStudyDayKey: decodedLastDayKey,
            lastShieldConsumedDayKey: decodedLastShieldDayKey,
            previousStreakBeforeBreak: decodedPreviousStreak,
            updatedAt: decodedUpdatedAt,
            fsrsCardStates: fsrsStates,
            dailyReviewLedger: ledger,
            weekendShieldSnooze: decodedSnooze,
            careerSelfAuditIDs: decodedAuditIDs,
            learnerProfile: profile,
            skillMasteryStates: masteryStates,
            attemptRecords: attempts,
            skippedUnitPillars: decodedSkipped,
            unitExamScores: decodedExamScores,
            completedCapstoneChecks: capstoneChecks,
            completedLabIDs: decodedCompletedLabs
        )

        if decodedSchema == 3 {
            let migratedV4 = CurriculumMigrationEngine.migrateV3ProgressSnapshotToV4(decodedSnapshot)
            self = CurriculumMigrationEngine.migrateV4ProgressSnapshotToV5(migratedV4)
        } else if decodedSchema == 4 {
            self = CurriculumMigrationEngine.migrateV4ProgressSnapshotToV5(decodedSnapshot)
        } else {
            self = decodedSnapshot
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(completedChapterIDs, forKey: .completedChapterIDs)
        try container.encode(unlockedCardNumbers, forKey: .unlockedCardNumbers)
        try container.encode(favoriteCardNumbers, forKey: .favoriteCardNumbers)
        try container.encode(masteredCardNumbers, forKey: .masteredCardNumbers)
        try container.encode(streakDays, forKey: .streakDays)
        try container.encode(freezeShields, forKey: .freezeShields)
        try container.encode(activePillar, forKey: .activePillar)
        try container.encodeIfPresent(lastStudiedChapterID, forKey: .lastStudiedChapterID)
        try container.encodeIfPresent(lastStudyDayKey, forKey: .lastStudyDayKey)
        try container.encodeIfPresent(lastShieldConsumedDayKey, forKey: .lastShieldConsumedDayKey)
        try container.encode(previousStreakBeforeBreak, forKey: .previousStreakBeforeBreak)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(fsrsCardStates, forKey: .fsrsCardStates)
        try container.encodeIfPresent(dailyReviewLedger, forKey: .dailyReviewLedger)
        try container.encode(weekendShieldSnooze, forKey: .weekendShieldSnooze)
        try container.encode(careerSelfAuditIDs, forKey: .careerSelfAuditIDs)
        try container.encode(learnerProfile, forKey: .learnerProfile)
        try container.encode(skillMasteryStates, forKey: .skillMasteryStates)
        try container.encode(attemptRecords, forKey: .attemptRecords)
        try container.encode(skippedUnitPillars, forKey: .skippedUnitPillars)
        let rawExamScores = Dictionary(
            uniqueKeysWithValues: unitExamScores.map { ($0.key.rawValue, min(100, max(0, $0.value))) }
        )
        try container.encode(rawExamScores, forKey: .unitExamScores)
        try container.encode(completedCapstoneChecks, forKey: .completedCapstoneChecks)
        try container.encode(completedLabIDs, forKey: .completedLabIDs)
    }

    public func masteryLevel(for cardNumber: Int) -> CardMasteryLevel {
        if masteredCardNumbers.contains(cardNumber) {
            .mastered
        } else if unlockedCardNumbers.contains(cardNumber) {
            .learning
        } else {
            .unseen
        }
    }

    private static func sanitizedExamScores(_ raw: [PillarID: Int]) -> [PillarID: Int] {
        var result: [PillarID: Int] = [:]
        for (pillar, score) in raw {
            result[pillar] = min(100, max(0, score))
        }
        return result
    }

    private static func sanitizedCapstoneChecks(_ raw: [String: Set<String>]) -> [String: Set<String>] {
        var result: [String: Set<String>] = [:]
        for (projectID, checkIDs) in raw {
            let trimmedKey = projectID.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedKey.isEmpty else { continue }
            let cleanedIDs = Set(
                checkIDs
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
            )
            if !cleanedIDs.isEmpty {
                result[trimmedKey] = cleanedIDs
            }
        }
        return result
    }
}

/// Protocol decoupling `Models/AppStateStore` from `Services/ProgressPersistenceService`
/// so the one-way dependency DAG (`Services --> Models`) remains strictly acyclic.
public protocol ProgressPersistenceServing: Sendable {
    func loadProgress() async -> StudyProgressSnapshot
    func saveProgress(_ snapshot: StudyProgressSnapshot) async throws
}

/// Protocol decoupling `Models/AppStateStore` from `Services/AppGroupSnapshotBridge`
/// so WidgetKit synchronization stays outside the `Models/` layer.
public protocol WidgetSnapshotPublishing: Sendable {
    @discardableResult
    func publish(_ snapshot: WidgetStudySnapshot, forceReload: Bool) async -> Bool
}

public extension WidgetSnapshotPublishing {
    @discardableResult
    func publish(_ snapshot: WidgetStudySnapshot) async -> Bool {
        await publish(snapshot, forceReload: false)
    }
}
