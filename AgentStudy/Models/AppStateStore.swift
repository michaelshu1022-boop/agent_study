import Foundation
import Observation

/// Hoisted root application state owned above `horizontalSizeClass` so resizing
/// iPad Pro 10.5 Split View or rotating iPhone 17 never drops active navigation or progress.
@MainActor
@Observable
public final class AppStateStore {
    public var selectedTab: PrimaryTab = .pathMap
    public var activePillar: PillarID = .mcp
    public var tabPaths: [PrimaryTab: [AppDestination]] = [:]
    public var isCommandPalettePresented = false

    public private(set) var streakDays: Int = 0
    public private(set) var freezeShields: Int = 1
    public private(set) var completedChapterIDs: Set<String> = []
    public private(set) var unlockedCardNumbers: Set<Int> = []
    public private(set) var favoriteCardNumbers: Set<Int> = []
    public private(set) var masteredCardNumbers: Set<Int> = []
    public private(set) var lastStudiedChapterID: String?
    public private(set) var lastStudyDayKey: String?

    public private(set) var manifest: CurriculumManifest?
    public private(set) var flashcards: [FlashcardItem] = []
    public private(set) var vaultCards: [VaultCardCatalogEntry] = []
    public private(set) var isLoadingCurriculum = false
    public private(set) var curriculumLoadMessage: String?

    private let dataService: any CurriculumDataServing
    private let progressService: (any ProgressPersistenceServing)?
    private let snapshotBridge: (any WidgetSnapshotPublishing)?
    @ObservationIgnored private var hasLoadedPersistedProgress = false
    @ObservationIgnored private var activeLoadTask: Task<Void, Never>?

    public init(
        dataService: any CurriculumDataServing,
        progressService: (any ProgressPersistenceServing)? = nil,
        snapshotBridge: (any WidgetSnapshotPublishing)? = nil
    ) {
        self.dataService = dataService
        self.progressService = progressService
        self.snapshotBridge = snapshotBridge
    }

    public var activeWorldSummary: WorldSummary? {
        manifest?.worlds.first { $0.id == activePillar }
    }

    public var currentProgressSnapshot: StudyProgressSnapshot {
        makeProgressSnapshot(updatedAt: .now)
    }

    public subscript(pathFor tab: PrimaryTab) -> [AppDestination] {
        get { tabPaths[tab] ?? [] }
        set { setPath(newValue, for: tab) }
    }

    public func loadInitialDataIfNeeded() async {
        if let activeLoadTask {
            await activeLoadTask.value
            return
        }

        let needsProgress = !hasLoadedPersistedProgress
        let needsCurriculum = manifest == nil || flashcards.isEmpty || vaultCards.isEmpty
        guard needsProgress || needsCurriculum else { return }

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer { self.activeLoadTask = nil }
            await self.performInitialLoad()
        }
        activeLoadTask = task
        await task.value
    }

    private func performInitialLoad() async {
        if !hasLoadedPersistedProgress {
            if let progressService {
                applyProgressSnapshot(await progressService.loadProgress())
            }
            hasLoadedPersistedProgress = true
        }

        let needsCurriculum = manifest == nil || flashcards.isEmpty || vaultCards.isEmpty
        guard needsCurriculum else { return }

        isLoadingCurriculum = true
        defer { isLoadingCurriculum = false }

        do {
            if manifest == nil {
                manifest = try await dataService.loadManifest()
            }
            if flashcards.isEmpty {
                flashcards = try await dataService.loadFlashcards()
            }
            if vaultCards.isEmpty,
               let loadedVaultCards = try? await dataService.loadAllVaultCards() {
                vaultCards = loadedVaultCards
            }
            curriculumLoadMessage = nil
        } catch {
            curriculumLoadMessage = "本地课程目录加载失败，请确认 Resources/Curriculum 已正确加入应用包。"
        }

        if let snapshotBridge {
            await snapshotBridge.publish(makeWidgetSnapshot(), forceReload: false)
        }
    }

    public func loadLesson(for chapter: ChapterIndexEntry) async throws -> MicroLesson {
        try await dataService.loadLesson(pillar: chapter.pillar, chapterID: chapter.id)
    }

    public func selectTab(_ tab: PrimaryTab) {
        guard selectedTab != tab else { return }
        selectedTab = tab
    }

    public func selectPillar(_ pillar: PillarID) {
        guard activePillar != pillar else { return }
        activePillar = pillar
    }

    public func openCommandPalette() {
        guard !isCommandPalettePresented else { return }
        isCommandPalettePresented = true
    }

    public func search(query: String) async -> [CommandSearchResult] {
        await dataService.search(query: query)
    }

    public func path(for tab: PrimaryTab) -> [AppDestination] {
        tabPaths[tab] ?? []
    }

    public func setPath(_ path: [AppDestination], for tab: PrimaryTab) {
        guard (tabPaths[tab] ?? []) != path else { return }
        tabPaths[tab] = path
    }

    public func push(_ destination: AppDestination, on tab: PrimaryTab) {
        var current = tabPaths[tab] ?? []
        guard current.last != destination else { return }
        current.append(destination)
        tabPaths[tab] = current
    }

    public func completeLesson(
        _ lesson: MicroLesson,
        completedAt: Date = .now,
        calendar: Calendar = .current
    ) async {
        await completeLesson(
            chapterID: lesson.id,
            vaultCardNumber: lesson.vaultCard.number,
            completedAt: completedAt,
            calendar: calendar
        )
    }

    public func completeLesson(
        _ chapter: ChapterIndexEntry,
        completedAt: Date = .now,
        calendar: Calendar = .current
    ) async {
        await completeLesson(
            chapterID: chapter.id,
            vaultCardNumber: chapter.vaultCardNumber,
            completedAt: completedAt,
            calendar: calendar
        )
    }

    public func completeLesson(
        chapterID: String,
        vaultCardNumber: Int,
        completedAt: Date = .now,
        calendar: Calendar = .current
    ) async {
        let isNewCompletion = completedChapterIDs.insert(chapterID).inserted
        if vaultCardNumber > 0 {
            unlockedCardNumbers.insert(vaultCardNumber)
        }
        lastStudiedChapterID = chapterID

        advanceStreak(completedAt: completedAt, calendar: calendar)

        if isNewCompletion,
           completedChapterIDs.count.isMultiple(of: 3),
           freezeShields < StudyProgressSnapshot.maxFreezeShields {
            freezeShields = min(StudyProgressSnapshot.maxFreezeShields, freezeShields + 1)
        }

        await persistAndSync(now: completedAt, forceWidgetReload: true)
    }

    public func toggleFavorite(cardNumber: Int) async {
        if favoriteCardNumbers.contains(cardNumber) {
            favoriteCardNumbers.remove(cardNumber)
        } else {
            favoriteCardNumbers.insert(cardNumber)
        }
        await persistAndSync(now: .now, forceWidgetReload: false)
    }

    public func toggleMastery(cardNumber: Int) async {
        if masteredCardNumbers.contains(cardNumber) {
            masteredCardNumbers.remove(cardNumber)
        } else {
            masteredCardNumbers.insert(cardNumber)
        }
        await persistAndSync(now: .now, forceWidgetReload: true)
    }

    public func completedCount(for pillar: PillarID) -> Int {
        guard let world = manifest?.worlds.first(where: { $0.id == pillar }) else { return 0 }
        return world.chapters.reduce(0) { $0 + (completedChapterIDs.contains($1.id) ? 1 : 0) }
    }

    public func isChapterCompleted(_ id: String) -> Bool { completedChapterIDs.contains(id) }
    public func isCardUnlocked(_ number: Int) -> Bool { unlockedCardNumbers.contains(number) }
    public func isCardFavorited(_ number: Int) -> Bool { favoriteCardNumbers.contains(number) }
    public func isCardMastered(_ number: Int) -> Bool { masteredCardNumbers.contains(number) }

    public func masteryLevel(for cardNumber: Int) -> CardMasteryLevel {
        if masteredCardNumbers.contains(cardNumber) { .mastered }
        else if unlockedCardNumbers.contains(cardNumber) { .learning }
        else { .unseen }
    }

    public func makeWidgetSnapshot(now: Date = .now) -> WidgetStudySnapshot {
        let nextChapter = resolveNextUncompletedChapter()
        let dueCount = unlockedCardNumbers.subtracting(masteredCardNumbers).count
        return WidgetStudySnapshot(
            updatedAt: now,
            activePillar: activePillar,
            streakDays: streakDays,
            freezeShields: freezeShields,
            completedChapters: completedChapterIDs.count,
            totalChapters: manifest?.totalChapters ?? 63,
            dueReviewCount: dueCount,
            activeFlashcardIndex: 0,
            isFlashcardFlipped: false,
            nextChapterCode: nextChapter.code,
            nextChapterTitle: nextChapter.title,
            totalFlashcards: max(1, flashcards.count)
        )
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let y = zeroPad(parts.year ?? 1970, width: 4)
        let m = zeroPad(parts.month ?? 1, width: 2)
        let d = zeroPad(parts.day ?? 1, width: 2)
        return "\(y)-\(m)-\(d)"
    }

    private func makeProgressSnapshot(updatedAt: Date) -> StudyProgressSnapshot {
        StudyProgressSnapshot(
            completedChapterIDs: completedChapterIDs,
            unlockedCardNumbers: unlockedCardNumbers,
            favoriteCardNumbers: favoriteCardNumbers,
            masteredCardNumbers: masteredCardNumbers,
            streakDays: streakDays,
            freezeShields: freezeShields,
            activePillar: activePillar,
            lastStudiedChapterID: lastStudiedChapterID,
            lastStudyDayKey: lastStudyDayKey,
            updatedAt: updatedAt
        )
    }

    private func applyProgressSnapshot(_ snapshot: StudyProgressSnapshot) {
        completedChapterIDs = snapshot.completedChapterIDs
        unlockedCardNumbers = snapshot.unlockedCardNumbers
        favoriteCardNumbers = snapshot.favoriteCardNumbers
        masteredCardNumbers = snapshot.masteredCardNumbers
        streakDays = snapshot.streakDays
        freezeShields = snapshot.freezeShields
        activePillar = snapshot.activePillar
        lastStudiedChapterID = snapshot.lastStudiedChapterID
        lastStudyDayKey = snapshot.lastStudyDayKey
    }

    private func advanceStreak(completedAt: Date, calendar: Calendar) {
        let todayStart = calendar.startOfDay(for: completedAt)
        let todayKey = Self.dayKey(for: todayStart, calendar: calendar)

        guard let previousKey = lastStudyDayKey else {
            streakDays = max(1, streakDays)
            lastStudyDayKey = todayKey
            return
        }
        if previousKey == todayKey || previousKey > todayKey {
            streakDays = max(1, streakDays)
            return
        }

        let yesterdayKey = calendar.date(byAdding: .day, value: -1, to: todayStart)
            .map { Self.dayKey(for: $0, calendar: calendar) }
        let twoDaysAgoKey = calendar.date(byAdding: .day, value: -2, to: todayStart)
            .map { Self.dayKey(for: $0, calendar: calendar) }

        if previousKey == yesterdayKey {
            streakDays = max(1, streakDays) + 1
        } else if previousKey == twoDaysAgoKey, freezeShields > 0 {
            freezeShields -= 1
            streakDays = max(1, streakDays) + 1
        } else {
            streakDays = 1
        }
        lastStudyDayKey = todayKey
    }

    private func persistAndSync(now: Date, forceWidgetReload: Bool) async {
        if let progressService {
            try? await progressService.saveProgress(makeProgressSnapshot(updatedAt: now))
        }
        if let snapshotBridge {
            await snapshotBridge.publish(makeWidgetSnapshot(now: now), forceReload: forceWidgetReload)
        }
    }

    private func resolveNextUncompletedChapter() -> (code: String, title: String) {
        guard let manifest else { return ("1.1", "大管家、接线员与外挂车间") }
        if let activeWorld = manifest.worlds.first(where: { $0.id == activePillar }),
           let nextInWorld = activeWorld.chapters.first(where: { !completedChapterIDs.contains($0.id) }) {
            return (nextInWorld.code, nextInWorld.title)
        }
        for world in manifest.worlds {
            if let nextChapter = world.chapters.first(where: { !completedChapterIDs.contains($0.id) }) {
                return (nextChapter.code, nextChapter.title)
            }
        }
        return ("\(manifest.totalChapters)/\(manifest.totalChapters)", "全部九大世界已通关")
    }

    private static func zeroPad(_ value: Int, width: Int) -> String {
        let raw = "\(max(0, value))"
        guard raw.count < width else { return raw }
        return String(repeating: "0", count: width - raw.count) + raw
    }
}
