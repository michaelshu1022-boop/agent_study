import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Synchronizes lightweight study snapshots (`<= 16 KB`) from the main app to the
/// shared App Group container and requests throttled WidgetKit timeline reloads.
public actor AppGroupSnapshotBridge {
    private var lastReloadDate: Date = .distantPast
    private let minimumReloadInterval: TimeInterval

    public init(minimumReloadInterval: TimeInterval = 5) {
        self.minimumReloadInterval = minimumReloadInterval
    }

    @discardableResult
    public func publish(_ snapshot: WidgetStudySnapshot, forceReload: Bool = false) -> Bool {
        let saved = SharedWidgetSnapshotStore.save(snapshot)
        guard saved else { return false }

        let now = Date()
        if forceReload || now.timeIntervalSince(lastReloadDate) >= minimumReloadInterval {
            lastReloadDate = now
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        }
        return true
    }
}
