import Foundation

/// Mastery progression state for collectible Craft Vault cards (`#01`–`#63`).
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
    public static let currentSchemaVersion = 1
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
    public var updatedAt: Date
    public var fsrsCardStates: [String: FSRSCardState]
    public var dailyReviewLedger: DailyReviewLedger?
    public var weekendShieldSnooze: Bool
    public var careerSelfAuditIDs: Set<String>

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
        activePillar: PillarID = .mcp,
        lastStudiedChapterID: String? = nil,
        lastStudyDayKey: String? = nil,
        updatedAt: Date = .now,
        fsrsCardStates: [String: FSRSCardState] = [:],
        dailyReviewLedger: DailyReviewLedger? = nil,
        weekendShieldSnooze: Bool = false,
        careerSelfAuditIDs: Set<String> = []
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
        self.updatedAt = updatedAt
        self.fsrsCardStates = fsrsCardStates
        self.dailyReviewLedger = dailyReviewLedger
        self.weekendShieldSnooze = weekendShieldSnooze
        self.careerSelfAuditIDs = careerSelfAuditIDs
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
        case updatedAt
        case fsrsCardStates
        case dailyReviewLedger
        case weekendShieldSnooze
        case careerSelfAuditIDs
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let decodedSchema = try container.decodeIfPresent(Int.self, forKey: .schemaVersion)
        let decodedCompleted = try container.decodeIfPresent(Set<String>.self, forKey: .completedChapterIDs)
        let decodedUnlocked = try container.decodeIfPresent(Set<Int>.self, forKey: .unlockedCardNumbers)
        let decodedFavorites = try container.decodeIfPresent(Set<Int>.self, forKey: .favoriteCardNumbers)
        let decodedMastered = try container.decodeIfPresent(Set<Int>.self, forKey: .masteredCardNumbers)
        let decodedStreak = try container.decodeIfPresent(Int.self, forKey: .streakDays)
        let decodedShields = try container.decodeIfPresent(Int.self, forKey: .freezeShields)
        let decodedPillar = try container.decodeIfPresent(PillarID.self, forKey: .activePillar)
        let decodedLastChapter = try container.decodeIfPresent(String.self, forKey: .lastStudiedChapterID)
        let decodedLastDayKey = try container.decodeIfPresent(String.self, forKey: .lastStudyDayKey)
        let decodedUpdatedAt = try container.decodeIfPresent(Date.self, forKey: .updatedAt)
        let decodedFSRSStates = try container.decodeIfPresent([String: FSRSCardState].self, forKey: .fsrsCardStates)
        let decodedLedger = try container.decodeIfPresent(DailyReviewLedger.self, forKey: .dailyReviewLedger)
        let decodedSnooze = try container.decodeIfPresent(Bool.self, forKey: .weekendShieldSnooze)
        let decodedAuditIDs = try container.decodeIfPresent(Set<String>.self, forKey: .careerSelfAuditIDs)

        self.init(
            schemaVersion: decodedSchema ?? Self.currentSchemaVersion,
            completedChapterIDs: decodedCompleted ?? [],
            unlockedCardNumbers: decodedUnlocked ?? [],
            favoriteCardNumbers: decodedFavorites ?? [],
            masteredCardNumbers: decodedMastered ?? [],
            streakDays: decodedStreak ?? 0,
            freezeShields: decodedShields ?? 1,
            activePillar: decodedPillar ?? .mcp,
            lastStudiedChapterID: decodedLastChapter,
            lastStudyDayKey: decodedLastDayKey,
            updatedAt: decodedUpdatedAt ?? .now,
            fsrsCardStates: decodedFSRSStates ?? [:],
            dailyReviewLedger: decodedLedger,
            weekendShieldSnooze: decodedSnooze ?? false,
            careerSelfAuditIDs: decodedAuditIDs ?? []
        )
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
