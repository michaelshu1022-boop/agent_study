import Foundation
import OSLog
#if canImport(WidgetKit)
import WidgetKit
#endif
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Coordinates atomic App Group preference snapshots (`<= 16 KB`) and ActivityKit Live Activity
/// lifecycles (`<= 2.5 KB` payload budget) for iPhone 17 Dynamic Island and iPadOS 17.7 fallback.
public actor StudioPreferenceSyncService: Sendable {
    public static let pandaStreakWidgetKind = "PandaStreakWidget"
    public static let lockScreenWidgetKind = "QuickFocusLockScreenWidget"

    private let snapshotBridge: any WidgetSnapshotPublishing
    private static let logger = Logger(subsystem: "com.michaelshu.agentstudy", category: "StudioSync")

    public init(snapshotBridge: any WidgetSnapshotPublishing = AppGroupSnapshotBridge()) {
        self.snapshotBridge = snapshotBridge
    }

    /// Builds an updated `WidgetStudySnapshot` applying `preference` while preserving
    /// all 5 streak timeline fields (`lastStudyDayKey`, `lastShieldConsumedDayKey`,
    /// `previousStreakBeforeBreak`, `weekendShieldSnooze`, `previewMoodOverride`).
    public static func makeUpdatedSnapshot(
        from base: WidgetStudySnapshot,
        applying preference: WidgetStudySnapshot.StudioPreference,
        now: Date = .now
    ) -> WidgetStudySnapshot {
        WidgetStudySnapshot(
            updatedAt: now,
            activePillar: base.activePillar,
            streakDays: base.streakDays,
            freezeShields: base.freezeShields,
            completedChapters: base.completedChapters,
            totalChapters: base.totalChapters,
            dueReviewCount: base.dueReviewCount,
            activeFlashcardIndex: base.activeFlashcardIndex,
            isFlashcardFlipped: base.isFlashcardFlipped,
            nextChapterCode: base.nextChapterCode,
            nextChapterTitle: base.nextChapterTitle,
            totalFlashcards: base.totalFlashcards,
            studioPreference: preference,
            lastStudyDayKey: base.lastStudyDayKey,
            lastShieldConsumedDayKey: base.lastShieldConsumedDayKey,
            previousStreakBeforeBreak: base.previousStreakBeforeBreak,
            weekendShieldSnooze: base.weekendShieldSnooze,
            previewMoodOverride: preference.previewMoodOverride
        )
    }

    @discardableResult
    public func syncPreference(
        _ preference: WidgetStudySnapshot.StudioPreference,
        base: WidgetStudySnapshot,
        now: Date = .now,
        forceReload: Bool = true
    ) async -> Bool {
        let updated = Self.makeUpdatedSnapshot(from: base, applying: preference, now: now)
        let synced = await syncSnapshot(updated, forceReload: forceReload)
        await syncLiveActivityTimerVisibility(preference.showTimerInIsland)
        return synced
    }

    @discardableResult
    public func syncSnapshot(_ snapshot: WidgetStudySnapshot, forceReload: Bool = true) async -> Bool {
        let encodedBytes = Self.encodedSnapshotByteCount(for: snapshot)
        guard encodedBytes <= WidgetStudySnapshot.Budget.maxSnapshotBytes else {
            Self.logger.error("Snapshot byte budget exceeded: \(encodedBytes, privacy: .public) bytes")
            return false
        }
        let published = await snapshotBridge.publish(snapshot, forceReload: forceReload)
        if published && forceReload {
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadTimelines(ofKind: Self.pandaStreakWidgetKind)
            WidgetCenter.shared.reloadTimelines(ofKind: Self.lockScreenWidgetKind)
            #endif
        }
        return published
    }

    @discardableResult
    public func sync(snapshot: WidgetStudySnapshot, forceReload: Bool = true) async -> Bool {
        await syncSnapshot(snapshot, forceReload: forceReload)
    }

    public static func encodedSnapshotByteCount(for snapshot: WidgetStudySnapshot) -> Int {
        guard let data = try? JSONEncoder().encode(snapshot) else {
            return Int.max
        }
        return data.count
    }

    public static func encodedActivityPayloadByteCount(for session: FloatingStudyCapsuleSession) -> Int {
        let encoder = JSONEncoder()
        guard
            let payloadData = try? encoder.encode(session.toActivityPayload()),
            let stateData = try? encoder.encode(session.toActivityProgressState())
        else {
            return Int.max
        }
        return payloadData.count + stateData.count
    }

    #if canImport(ActivityKit)
    @discardableResult
    public nonisolated func startOrUpdateLiveActivity(for session: FloatingStudyCapsuleSession) async -> Bool {
        let byteCount = Self.encodedActivityPayloadByteCount(for: session)
        guard byteCount <= WidgetStudySnapshot.Budget.maxActivityPayloadBytes else {
            Self.logger.error("Live Activity payload budget exceeded: \(byteCount, privacy: .public) bytes")
            return false
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            return false
        }

        let state = session.toActivityProgressState()
        let staleDate = session.endDate.addingTimeInterval(300)
        let content = ActivityContent(state: state, staleDate: staleDate)

        if let existing = Activity<StudySessionAttributes>.activities.first(where: {
            $0.attributes.payload.sessionID == session.sessionID
        }) {
            nonisolated(unsafe) let target = existing
            await target.update(content)
            return true
        }

        let attributes = StudySessionAttributes(payload: session.toActivityPayload())
        do {
            _ = try Activity<StudySessionAttributes>.request(
                attributes: attributes,
                content: content,
                pushType: nil
            )
            return true
        } catch {
            Self.logger.error("Live Activity request failed: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    public nonisolated func endLiveActivity(
        sessionID: String,
        finalState: StudySessionProgressState? = nil
    ) async {
        for activity in Activity<StudySessionAttributes>.activities
        where activity.attributes.payload.sessionID == sessionID {
            let resolvedState = finalState ?? activity.content.state
            let finalContent = ActivityContent(state: resolvedState, staleDate: nil)
            let dismissalPolicy: ActivityUIDismissalPolicy = (
                finalState != nil && resolvedState.currentStep >= resolvedState.totalSteps
            ) ? .after(.now.addingTimeInterval(4)) : .immediate
            nonisolated(unsafe) let target = activity
            await target.end(finalContent, dismissalPolicy: dismissalPolicy)
        }
    }

    public nonisolated func endLiveActivities(sessionIDPrefix: String) async {
        for activity in Activity<StudySessionAttributes>.activities
        where activity.attributes.payload.sessionID.hasPrefix(sessionIDPrefix) {
            let finalContent = ActivityContent(state: activity.content.state, staleDate: nil)
            nonisolated(unsafe) let target = activity
            await target.end(finalContent, dismissalPolicy: .immediate)
        }
    }

    public nonisolated func syncLiveActivityTimerVisibility(_ showTimer: Bool) async {
        for activity in Activity<StudySessionAttributes>.activities {
            let current = activity.content.state
            guard current.showTimer != showTimer else { continue }
            let updatedState = StudySessionProgressState(
                currentStep: current.currentStep,
                totalSteps: current.totalSteps,
                endDate: current.endDate,
                isPaused: current.isPaused,
                statusCaption: current.statusCaption,
                worldSpaceThemeID: current.worldSpaceThemeID,
                showTimer: showTimer
            )
            let updatedContent = ActivityContent(state: updatedState, staleDate: current.endDate.addingTimeInterval(300))
            nonisolated(unsafe) let target = activity
            await target.update(updatedContent)
        }
    }

    public nonisolated func endAllLiveActivities() async {
        for activity in Activity<StudySessionAttributes>.activities {
            let finalContent = ActivityContent(state: activity.content.state, staleDate: nil)
            nonisolated(unsafe) let target = activity
            await target.end(finalContent, dismissalPolicy: .immediate)
        }
    }
    #else
    @discardableResult
    public nonisolated func startOrUpdateLiveActivity(for session: FloatingStudyCapsuleSession) async -> Bool {
        _ = session
        return false
    }

    public nonisolated func endLiveActivity(
        sessionID: String,
        finalState: StudySessionProgressState? = nil
    ) async {
        _ = sessionID
        _ = finalState
    }

    public nonisolated func endLiveActivities(sessionIDPrefix: String) async {
        _ = sessionIDPrefix
    }

    public nonisolated func syncLiveActivityTimerVisibility(_ showTimer: Bool) async {
        _ = showTimer
    }

    public nonisolated func endAllLiveActivities() async {}
    #endif

    public nonisolated func endLiveActivities() async {
        await endAllLiveActivities()
    }
}
