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
    private let snapshotBridge: any WidgetSnapshotPublishing
    private static let logger = Logger(subsystem: "com.michaelshu.agentstudy", category: "StudioSync")

    public init(snapshotBridge: any WidgetSnapshotPublishing = AppGroupSnapshotBridge()) {
        self.snapshotBridge = snapshotBridge
    }

    @discardableResult
    public func syncSnapshot(_ snapshot: WidgetStudySnapshot, forceReload: Bool = true) async -> Bool {
        let encodedBytes = Self.encodedSnapshotByteCount(for: snapshot)
        guard encodedBytes <= WidgetStudySnapshot.Budget.maxSnapshotBytes else {
            Self.logger.error("Snapshot byte budget exceeded: \(encodedBytes, privacy: .public) bytes")
            return false
        }
        return await snapshotBridge.publish(snapshot, forceReload: forceReload)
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

    public nonisolated func endAllLiveActivities() async {}
    #endif

    public nonisolated func endLiveActivities() async {
        await endAllLiveActivities()
    }
}
