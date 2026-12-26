import AppIntents
import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Interactive iOS 17.0+ Widget intent flipping the currently displayed FSRS flashcard
/// directly on the Home Screen without opening the main app.
public struct FlipDailyCardIntent: AppIntent {
    public static let title: LocalizedStringResource = "翻转每日闪卡"
    public static let description = IntentDescription("在桌面小组件直接翻转当前学习闪卡，查看协议要点与核心结论。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let updated = WidgetStudySnapshot(
            updatedAt: .now,
            activePillar: current.activePillar,
            streakDays: current.streakDays,
            freezeShields: current.freezeShields,
            completedChapters: current.completedChapters,
            totalChapters: current.totalChapters,
            dueReviewCount: current.dueReviewCount,
            activeFlashcardIndex: current.activeFlashcardIndex,
            isFlashcardFlipped: !current.isFlashcardFlipped,
            nextChapterCode: current.nextChapterCode,
            nextChapterTitle: current.nextChapterTitle,
            totalFlashcards: current.totalFlashcards,
            studioPreference: current.studioPreference
        )
        SharedWidgetSnapshotStore.save(updated)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        return .result()
    }
}

/// Interactive iOS 17.0+ Widget intent advancing to the next FSRS flashcard.
public struct NextFlashcardIntent: AppIntent {
    public static let title: LocalizedStringResource = "切换下一张闪卡"
    public static let description = IntentDescription("切换至下一张待复习的 Agent 工程学习闪卡。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let flashcardCount = max(1, current.totalFlashcards)
        let updated = WidgetStudySnapshot(
            updatedAt: .now,
            activePillar: current.activePillar,
            streakDays: current.streakDays,
            freezeShields: current.freezeShields,
            completedChapters: current.completedChapters,
            totalChapters: current.totalChapters,
            dueReviewCount: current.dueReviewCount,
            activeFlashcardIndex: (current.activeFlashcardIndex + 1) % flashcardCount,
            isFlashcardFlipped: false,
            nextChapterCode: current.nextChapterCode,
            nextChapterTitle: current.nextChapterTitle,
            totalFlashcards: flashcardCount,
            studioPreference: current.studioPreference
        )
        SharedWidgetSnapshotStore.save(updated)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
        return .result()
    }
}
