#if canImport(ActivityKit)
import ActivityKit
#endif
import AppIntents
import Foundation
import WidgetKit

/// Launches the main app straight into the 30-second flashcard review drill from Control Center,
/// Lock Screen, or the Action Button.
public struct LaunchQuickReviewIntent: AppIntent {
    public static let title: LocalizedStringResource = "启动 30 秒闪卡复盘"
    public static let description = IntentDescription("从控制中心或操作按钮一键直达今日闪卡复盘。")
    public static let openAppWhenRun: Bool = true

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let updatedPreference = WidgetStudySnapshot.StudioPreference(
            focusMode: .quickReview30s,
            surfaceFinish: current.studioPreference.surfaceFinish,
            accentWorldKey: current.studioPreference.accentWorldKey,
            preferredWorkflow: .emergencyClinic30s,
            showFloatingCapsuleOnPad: current.studioPreference.showFloatingCapsuleOnPad,
            showTimerInIsland: current.studioPreference.showTimerInIsland
        )
        let updated = WidgetStudySnapshot(
            updatedAt: .now,
            activePillar: current.activePillar,
            streakDays: current.streakDays,
            freezeShields: current.freezeShields,
            completedChapters: current.completedChapters,
            totalChapters: current.totalChapters,
            dueReviewCount: current.dueReviewCount,
            activeFlashcardIndex: current.activeFlashcardIndex,
            isFlashcardFlipped: current.isFlashcardFlipped,
            nextChapterCode: current.nextChapterCode,
            nextChapterTitle: current.nextChapterTitle,
            totalFlashcards: current.totalFlashcards,
            studioPreference: updatedPreference
        )
        SharedWidgetSnapshotStore.save(updated)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

/// Cycles the widget focus mode across flashcard flip, next lesson, and 30-second quick review,
/// persisting atomically to the App Group snapshot and refreshing timelines.
public struct AdvanceWidgetFocusIntent: AppIntent {
    public static let title: LocalizedStringResource = "切换小组件焦点模式"
    public static let description = IntentDescription("在避坑闪卡、断点续学与 30 秒复盘之间切换单一高价值焦点。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let allModes = WidgetStudySnapshot.FocusActionMode.allCases
        let currentIndex = allModes.firstIndex(of: current.studioPreference.focusMode) ?? 0
        let nextMode = allModes[(currentIndex + 1) % max(1, allModes.count)]

        let updatedPreference = WidgetStudySnapshot.StudioPreference(
            focusMode: nextMode,
            surfaceFinish: current.studioPreference.surfaceFinish,
            accentWorldKey: current.studioPreference.accentWorldKey,
            preferredWorkflow: current.studioPreference.preferredWorkflow,
            showFloatingCapsuleOnPad: current.studioPreference.showFloatingCapsuleOnPad,
            showTimerInIsland: current.studioPreference.showTimerInIsland
        )
        let updated = WidgetStudySnapshot(
            updatedAt: .now,
            activePillar: current.activePillar,
            streakDays: current.streakDays,
            freezeShields: current.freezeShields,
            completedChapters: current.completedChapters,
            totalChapters: current.totalChapters,
            dueReviewCount: current.dueReviewCount,
            activeFlashcardIndex: current.activeFlashcardIndex,
            isFlashcardFlipped: false,
            nextChapterCode: current.nextChapterCode,
            nextChapterTitle: current.nextChapterTitle,
            totalFlashcards: current.totalFlashcards,
            studioPreference: updatedPreference
        )
        SharedWidgetSnapshotStore.save(updated)
        WidgetCenter.shared.reloadAllTimelines()
        return .result()
    }
}

#if canImport(ActivityKit)
/// Interactive Dynamic Island control toggling pause/resume on the active study Live Activity.
public struct ToggleStudyPauseControlIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "暂停或恢复专注学习"
    public static let description = IntentDescription("在灵动岛直接暂停或恢复当前微课与闪卡复盘倒计时。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let activities = Activity<StudySessionAttributes>.activities
        let now = Date.now
        for activity in activities {
            let state = activity.content.state
            let nextPaused = !state.isPaused
            let refreshedEndDate: Date = if !nextPaused && state.endDate <= now {
                now.addingTimeInterval(300)
            } else {
                state.endDate
            }
            let caption = nextPaused ? "已暂停计时，轻点即可恢复" : "专注进行中 · 继续推进当前节点"
            let nextState = StudySessionProgressState(
                currentStep: state.currentStep,
                totalSteps: state.totalSteps,
                endDate: refreshedEndDate,
                isPaused: nextPaused,
                statusCaption: caption,
                worldSpaceThemeID: state.worldSpaceThemeID
            )
            let content = ActivityContent(state: nextState, staleDate: nil)
            nonisolated(unsafe) let target = activity
            await target.update(content)
        }
        return .result()
    }
}
#endif
