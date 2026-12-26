import Foundation

/// Lightweight App Group snapshot shared between `AgentStudy` and `AgentStudyWidget`
/// (`<= 16 KB` budget, pure Foundation `Codable & Sendable` value types).
public struct WidgetStudySnapshot: Codable, Hashable, Sendable {
    public static let appGroupIdentifier = "group.com.michaelshu.agentstudy"
    public static let snapshotFileName = "widget-study-snapshot.json"

    public let updatedAt: Date
    public let activePillar: PillarID
    public let streakDays: Int
    public let freezeShields: Int
    public let completedChapters: Int
    public let totalChapters: Int
    public let dueReviewCount: Int
    public let activeFlashcardIndex: Int
    public let isFlashcardFlipped: Bool
    public let nextChapterCode: String
    public let nextChapterTitle: String
    public let totalFlashcards: Int

    public init(
        updatedAt: Date = .now,
        activePillar: PillarID = .mcp,
        streakDays: Int = 0,
        freezeShields: Int = 1,
        completedChapters: Int = 0,
        totalChapters: Int = 63,
        dueReviewCount: Int = 0,
        activeFlashcardIndex: Int = 0,
        isFlashcardFlipped: Bool = false,
        nextChapterCode: String = "1.1",
        nextChapterTitle: String = "大管家、接线员与外挂车间",
        totalFlashcards: Int = 18
    ) {
        self.updatedAt = updatedAt
        self.activePillar = activePillar
        self.streakDays = max(0, streakDays)
        self.freezeShields = max(0, freezeShields)
        self.completedChapters = max(0, completedChapters)
        self.totalChapters = max(1, totalChapters)
        self.dueReviewCount = max(0, dueReviewCount)
        self.activeFlashcardIndex = max(0, activeFlashcardIndex)
        self.isFlashcardFlipped = isFlashcardFlipped
        self.nextChapterCode = nextChapterCode
        self.nextChapterTitle = nextChapterTitle
        self.totalFlashcards = max(1, totalFlashcards)
    }

    private enum CodingKeys: String, CodingKey {
        case updatedAt
        case activePillar
        case streakDays
        case freezeShields
        case completedChapters
        case totalChapters
        case dueReviewCount
        case activeFlashcardIndex
        case isFlashcardFlipped
        case nextChapterCode
        case nextChapterTitle
        case totalFlashcards
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        let activePillar = try container.decode(PillarID.self, forKey: .activePillar)
        let streakDays = try container.decode(Int.self, forKey: .streakDays)
        let freezeShields = try container.decode(Int.self, forKey: .freezeShields)
        let completedChapters = try container.decode(Int.self, forKey: .completedChapters)
        let totalChapters = try container.decode(Int.self, forKey: .totalChapters)
        let dueReviewCount = try container.decode(Int.self, forKey: .dueReviewCount)
        let activeFlashcardIndex = try container.decode(Int.self, forKey: .activeFlashcardIndex)
        let isFlashcardFlipped = try container.decode(Bool.self, forKey: .isFlashcardFlipped)
        let nextChapterCode = try container.decode(String.self, forKey: .nextChapterCode)
        let nextChapterTitle = try container.decode(String.self, forKey: .nextChapterTitle)
        let decodedFlashcards = try container.decodeIfPresent(Int.self, forKey: .totalFlashcards) ?? 12

        self.init(
            updatedAt: updatedAt,
            activePillar: activePillar,
            streakDays: streakDays,
            freezeShields: freezeShields,
            completedChapters: completedChapters,
            totalChapters: totalChapters,
            dueReviewCount: dueReviewCount,
            activeFlashcardIndex: activeFlashcardIndex,
            isFlashcardFlipped: isFlashcardFlipped,
            nextChapterCode: nextChapterCode,
            nextChapterTitle: nextChapterTitle,
            totalFlashcards: decodedFlashcards
        )
    }

    public static let fallback = WidgetStudySnapshot(updatedAt: .distantPast)
}

/// Pure Foundation file helper usable inside both main app and WidgetKit extension.
public enum SharedWidgetSnapshotStore: Sendable {
    public static func load() -> WidgetStudySnapshot {
        guard
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            )
        else {
            return .fallback
        }
        let fileURL = container.appending(path: WidgetStudySnapshot.snapshotFileName)
        guard
            let data = try? Data(contentsOf: fileURL),
            let decoded = try? JSONDecoder().decode(WidgetStudySnapshot.self, from: data)
        else {
            return .fallback
        }
        return decoded
    }

    @discardableResult
    public static func save(_ snapshot: WidgetStudySnapshot) -> Bool {
        guard
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            ),
            let data = try? JSONEncoder().encode(snapshot),
            data.count <= 16_384
        else {
            return false
        }
        let fileURL = container.appending(path: WidgetStudySnapshot.snapshotFileName)
        do {
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
