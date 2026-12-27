import AppIntents
import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Interactive iOS 17.0+ Widget intent cycling through all 10 Panda streak preview moods
/// directly on the Home Screen without opening the main app.
public struct CycleStreakPreviewMoodIntent: AppIntent {
    public static let title: LocalizedStringResource = "切换熊猫连胜表情"
    public static let description = IntentDescription("循环预览 10 种熊猫连胜桌面表情，随时体验不同状态。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let nextMood: PandaStreakMood
        if let override = current.previewMoodOverride {
            nextMood = override.nextMood
        } else {
            nextMood = PandaStreakMood.resolve(from: current, at: .now).nextMood
        }
        let updated = current.updatingPreviewMood(nextMood)
        SharedWidgetSnapshotStore.save(updated)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: "PandaStreakWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "QuickFocusLockScreenWidget")
        #endif
        return .result()
    }
}

/// Interactive iOS 17.0+ Widget intent clearing manual mood preview override so widgets
/// automatically reflect real learning streak state again.
public struct ResetStreakAutoMoodIntent: AppIntent {
    public static let title: LocalizedStringResource = "恢复自动连胜表情"
    public static let description = IntentDescription("恢复根据真实学习连胜天数自动切换熊猫表情。")

    public init() {}

    public func perform() async throws -> some IntentResult {
        let current = SharedWidgetSnapshotStore.load()
        let updated = current.updatingPreviewMood(nil)
        SharedWidgetSnapshotStore.save(updated)
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadTimelines(ofKind: "PandaStreakWidget")
        WidgetCenter.shared.reloadTimelines(ofKind: "QuickFocusLockScreenWidget")
        #endif
        return .result()
    }
}
