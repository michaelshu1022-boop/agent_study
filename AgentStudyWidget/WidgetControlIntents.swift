#if canImport(ActivityKit)
import ActivityKit
#endif
import AppIntents
import Foundation
import WidgetKit

/// Launches the main app straight into the 30-second review drill from Control Center,
/// Lock Screen, or the Action Button.
public struct LaunchQuickReviewIntent: AppIntent {
    public static let title: LocalizedStringResource = "开始快速复习"
    public static let description = IntentDescription("从控制中心或操作按钮一键开始今日闪卡复习。")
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
            showTimerInIsland: current.studioPreference.showTimerInIsland,
            previewMoodOverride: current.studioPreference.previewMoodOverride
        )
        let updated = WidgetControlSnapshotHelper.rebuilding(
            current,
            isFlashcardFlipped: current.isFlashcardFlipped,
            studioPreference: updatedPreference
        )
        SharedWidgetSnapshotStore.save(updated)
        WidgetControlSnapshotHelper.reloadStreakWidgets()
        return .result()
    }
}

/// Cycles the widget focus mode across Panda streak companion, next lesson, and quick review,
/// persisting atomically to the App Group snapshot and refreshing widget timelines.
public struct AdvanceWidgetFocusIntent: AppIntent {
    public static let title: LocalizedStringResource = "切换小组件显示内容"
    public static let description = IntentDescription("在熊猫连胜、继续学习与快速复习之间切换小组件显示内容。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let allModes = WidgetStudySnapshot.FocusActionMode.allCases
        let nextMode: WidgetStudySnapshot.FocusActionMode = if let currentIndex = allModes.firstIndex(of: current.studioPreference.focusMode), !allModes.isEmpty {
            allModes[(currentIndex + 1) % allModes.count]
        } else {
            .streakCompanion
        }

        let updatedPreference = WidgetStudySnapshot.StudioPreference(
            focusMode: nextMode,
            surfaceFinish: current.studioPreference.surfaceFinish,
            accentWorldKey: current.studioPreference.accentWorldKey,
            preferredWorkflow: current.studioPreference.preferredWorkflow,
            showFloatingCapsuleOnPad: current.studioPreference.showFloatingCapsuleOnPad,
            showTimerInIsland: current.studioPreference.showTimerInIsland,
            previewMoodOverride: current.studioPreference.previewMoodOverride
        )
        let updated = WidgetControlSnapshotHelper.rebuilding(
            current,
            isFlashcardFlipped: false,
            studioPreference: updatedPreference
        )
        SharedWidgetSnapshotStore.save(updated)
        WidgetControlSnapshotHelper.reloadStreakWidgets()
        return .result()
    }
}

#if canImport(ActivityKit)
/// Interactive Dynamic Island control toggling pause/resume on the active study Live Activity.
public struct ToggleStudyPauseControlIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "暂停或继续学习"
    public static let description = IntentDescription("在灵动岛直接暂停或继续当前学习计时。")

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
            let caption = nextPaused ? "已暂停计时，轻点即可恢复" : "学习进行中"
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
        let current = SharedWidgetSnapshotStore.load()
        let refreshed = WidgetControlSnapshotHelper.rebuilding(
            current,
            isFlashcardFlipped: current.isFlashcardFlipped,
            studioPreference: current.studioPreference
        )
        SharedWidgetSnapshotStore.save(refreshed)
        WidgetControlSnapshotHelper.reloadStreakWidgets()
        return .result()
    }
}
#endif

private enum WidgetControlSnapshotHelper: Sendable {
    static func rebuilding(
        _ current: WidgetStudySnapshot,
        isFlashcardFlipped: Bool,
        studioPreference: WidgetStudySnapshot.StudioPreference
    ) -> WidgetStudySnapshot {
        WidgetStudySnapshot(
            updatedAt: .now,
            activePillar: current.activePillar,
            streakDays: current.streakDays,
            freezeShields: current.freezeShields,
            completedChapters: current.completedChapters,
            totalChapters: current.totalChapters,
            dueReviewCount: current.dueReviewCount,
            activeFlashcardIndex: current.activeFlashcardIndex,
            isFlashcardFlipped: isFlashcardFlipped,
            nextChapterCode: current.nextChapterCode,
            nextChapterTitle: current.nextChapterTitle,
            totalFlashcards: current.totalFlashcards,
            studioPreference: studioPreference,
            lastStudyDayKey: current.lastStudyDayKey,
            lastShieldConsumedDayKey: current.lastShieldConsumedDayKey,
            previousStreakBeforeBreak: current.previousStreakBeforeBreak,
            weekendShieldSnooze: current.weekendShieldSnooze,
            previewMoodOverride: current.previewMoodOverride
        )
    }

    static func reloadStreakWidgets() {
        WidgetCenter.shared.reloadTimelines(ofKind: "PandaStreakWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "QuickFocusLockScreenWidget")
    }
}

