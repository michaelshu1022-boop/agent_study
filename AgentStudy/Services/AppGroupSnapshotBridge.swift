import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Synchronizes lightweight study snapshots (`<= 16 KB`) from the main app to the
/// shared App Group container and requests throttled WidgetKit timeline reloads.
public actor AppGroupSnapshotBridge: WidgetSnapshotPublishing {
    private var lastReloadDate: Date = .distantPast
    private let minimumReloadInterval: TimeInterval

    public init(minimumReloadInterval: TimeInterval = 5) {
        self.minimumReloadInterval = minimumReloadInterval
    }

    @discardableResult
    public func publish(_ snapshot: WidgetStudySnapshot, forceReload: Bool) -> Bool {
        let saved = SharedWidgetSnapshotStore.save(snapshot)
        guard saved else { return false }

        let now = Date.now
        if forceReload || now.timeIntervalSince(lastReloadDate) >= minimumReloadInterval {
            lastReloadDate = now
            #if canImport(WidgetKit)
            WidgetCenter.shared.reloadAllTimelines()
            #endif
        }
        return true
    }

    public static func makeSnapshot(
        from progress: StudyProgressSnapshot,
        manifest: CurriculumManifest?,
        flashcards: [FlashcardItem],
        now: Date = .now
    ) -> WidgetStudySnapshot {
        let nextChapter = resolveNextChapter(for: progress, manifest: manifest)
        let dueReviewCount = progress.unlockedCardNumbers
            .subtracting(progress.masteredCardNumbers)
            .count
        let existing = SharedWidgetSnapshotStore.load()

        return WidgetStudySnapshot(
            updatedAt: now,
            activePillar: progress.activePillar,
            streakDays: progress.streakDays,
            freezeShields: progress.freezeShields,
            completedChapters: progress.completedChapterIDs.count,
            totalChapters: manifest?.totalChapters ?? 56,
            dueReviewCount: dueReviewCount,
            activeFlashcardIndex: 0,
            isFlashcardFlipped: false,
            nextChapterCode: nextChapter.code,
            nextChapterTitle: nextChapter.title,
            totalFlashcards: max(0, flashcards.count),
            studioPreference: existing.studioPreference,
            lastStudyDayKey: progress.lastStudyDayKey,
            lastShieldConsumedDayKey: progress.lastShieldConsumedDayKey,
            previousStreakBeforeBreak: progress.previousStreakBeforeBreak,
            weekendShieldSnooze: progress.weekendShieldSnooze,
            previewMoodOverride: existing.previewMoodOverride
        )
    }

    private static func resolveNextChapter(
        for progress: StudyProgressSnapshot,
        manifest: CurriculumManifest?
    ) -> (code: String, title: String) {
        guard let manifest else {
            return ("1.1", "大模型推理本质：Token、分词与计费成本")
        }
        if let activeWorld = manifest.worlds.first(where: { $0.id == progress.activePillar }),
           let nextInActive = activeWorld.chapters.first(where: { !progress.completedChapterIDs.contains($0.id) }) {
            return (nextInActive.code, nextInActive.title)
        }
        for world in manifest.worlds {
            if let nextChapter = world.chapters.first(where: { !progress.completedChapterIDs.contains($0.id) }) {
                return (nextChapter.code, nextChapter.title)
            }
        }
        return ("\(manifest.totalChapters)/\(manifest.totalChapters)", "全部 8 个单元已完成")
    }
}
