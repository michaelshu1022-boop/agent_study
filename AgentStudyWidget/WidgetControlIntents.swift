#if canImport(ActivityKit)
import ActivityKit
#endif
import AppIntents
import Foundation
import WidgetKit

/// Launches the main app straight into the 30-second review drill from Control Center,
/// Lock Screen, or the Action Button without mutating user widget preferences.
public struct LaunchQuickReviewIntent: AppIntent {
    public static let title: LocalizedStringResource = "开始快速复习"
    public static let description = IntentDescription("从控制中心或操作按钮一键开始今日闪卡复习。")
    public static let openAppWhenRun: Bool = true

    public init() {}

    public func perform() async throws -> some IntentResult {
        SharedWidgetSnapshotStore.enqueuePendingDeepLink("agentstudy://review/drill")
        await MainActor.run {
            NotificationCenter.default.post(name: .agentStudyPendingDeepLink, object: nil)
        }
        return .result()
    }
}

#if canImport(ActivityKit)
/// Interactive Dynamic Island control toggling pause/resume on the active study Live Activity
/// while preserving exact remaining countdown seconds across pause intervals.
public struct ToggleStudyPauseControlIntent: LiveActivityIntent {
    public static let title: LocalizedStringResource = "暂停或继续学习"
    public static let description = IntentDescription("在灵动岛直接暂停或继续当前学习计时。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let activities = Activity<StudySessionAttributes>.activities
        let now = Date.now
        for activity in activities {
            let current = activity.content.state
            let nextPaused = !current.isPaused
            let refreshedEndDate: Date
            let nextPausedRemaining: TimeInterval?
            if nextPaused {
                let remaining = max(30, current.endDate.timeIntervalSince(now))
                refreshedEndDate = current.endDate
                nextPausedRemaining = remaining
            } else {
                let remaining = max(30, current.pausedRemainingSeconds ?? current.endDate.timeIntervalSince(now))
                refreshedEndDate = now.addingTimeInterval(remaining)
                nextPausedRemaining = nil
            }
            let caption = nextPaused ? "已暂停计时，轻点即可恢复" : "学习进行中"
            let nextState = StudySessionProgressState(
                currentStep: current.currentStep,
                totalSteps: current.totalSteps,
                endDate: refreshedEndDate,
                isPaused: nextPaused,
                statusCaption: caption,
                worldSpaceThemeID: current.worldSpaceThemeID,
                showTimer: current.showTimer,
                pausedRemainingSeconds: nextPausedRemaining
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

