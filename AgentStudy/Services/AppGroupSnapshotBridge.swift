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

        return WidgetStudySnapshot(
            updatedAt: now,
            activePillar: progress.activePillar,
            streakDays: progress.streakDays,
            freezeShields: progress.freezeShields,
            completedChapters: progress.completedChapterIDs.count,
            totalChapters: manifest?.totalChapters ?? 63,
            dueReviewCount: dueReviewCount,
            activeFlashcardIndex: 0,
            isFlashcardFlipped: false,
            nextChapterCode: nextChapter.code,
            nextChapterTitle: nextChapter.title,
            totalFlashcards: max(1, flashcards.count)
        )
    }

    private static func resolveNextChapter(
        for progress: StudyProgressSnapshot,
        manifest: CurriculumManifest?
    ) -> (code: String, title: String) {
        guard let manifest else {
            return ("1.1", "Host、Client 与 Server 架构")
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
        return ("\(manifest.totalChapters)/\(manifest.totalChapters)", "全部 9 个单元已完成")
    }
}
