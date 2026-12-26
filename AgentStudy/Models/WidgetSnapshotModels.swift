import Foundation

/// Lightweight App Group snapshot shared between `AgentStudy` and `AgentStudyWidget`
/// (`<= 16 KB` budget, pure `Codable & Sendable` with zero SwiftUI/UIKit types).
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

    public init(
        updatedAt: Date = Date(),
        activePillar: PillarID = .mcp,
        streakDays: Int = 12,
        freezeShields: Int = 2,
        completedChapters: Int = 6,
        totalChapters: Int = 63,
        dueReviewCount: Int = 3,
        activeFlashcardIndex: Int = 0,
        isFlashcardFlipped: Bool = false,
        nextChapterCode: String = "1.7",
        nextChapterTitle: String = "工具投毒与防拔地毯"
    ) {
        self.updatedAt = updatedAt
        self.activePillar = activePillar
        self.streakDays = streakDays
        self.freezeShields = freezeShields
        self.completedChapters = completedChapters
        self.totalChapters = max(1, totalChapters)
        self.dueReviewCount = dueReviewCount
        self.activeFlashcardIndex = activeFlashcardIndex
        self.isFlashcardFlipped = isFlashcardFlipped
        self.nextChapterCode = nextChapterCode
        self.nextChapterTitle = nextChapterTitle
    }

    public static let fallback = WidgetStudySnapshot()
}

/// Pure file helper usable inside both main app and WidgetKit extension without UIKit.
public enum SharedWidgetSnapshotStore: Sendable {
    public static func load() -> WidgetStudySnapshot {
        guard
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            )
        else {
            return .fallback
        }
        let fileURL = container.appendingPathComponent(WidgetStudySnapshot.snapshotFileName)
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
        let fileURL = container.appendingPathComponent(WidgetStudySnapshot.snapshotFileName)
        do {
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
