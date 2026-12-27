import Foundation
import Observation
import OSLog

/// Hoisted root application state owned above `horizontalSizeClass` so resizing
/// iPad Pro 10.5 Split View or rotating iPhone 17 never drops active navigation or progress.
@MainActor
@Observable
public final class AppStateStore {
    private static let logger = Logger(subsystem: "com.michaelshu.agentstudy", category: "AppStatePersistence")

    public var selectedTab: PrimaryTab = .today
    public var activePillar: PillarID = PillarID.learningOrder.first ?? .reactLoopLangGraph
    public var tabPaths: [PrimaryTab: [AppDestination]] = [:]
    public var selectedPracticeSegment: PracticeHubSegment = .flashcardReview
    public var isCommandPalettePresented = false

    public private(set) var streakDays: Int = 0
    public private(set) var freezeShields: Int = 1
    public private(set) var completedChapterIDs: Set<String> = []
    public private(set) var unlockedCardNumbers: Set<Int> = []
    public private(set) var favoriteCardNumbers: Set<Int> = []
    public private(set) var masteredCardNumbers: Set<Int> = []
    public private(set) var lastStudiedChapterID: String?
    public private(set) var lastStudyDayKey: String?
    public internal(set) var fsrsCardStates: [String: FSRSCardState] = [:]
    public internal(set) var dailyReviewLedger: DailyReviewLedger?
    public private(set) var weekendShieldSnooze = false
    public private(set) var careerSelfAuditIDs: Set<String> = []
    public internal(set) var learnerProfile: LearnerProfile = .default
    public internal(set) var skillMasteryStates: [String: SkillMasteryState] = [:]
    public internal(set) var attemptRecords: [LearningAttemptRecord] = []
    public internal(set) var skippedUnitPillars: Set<PillarID> = []
    public internal(set) var unitExamScores: [PillarID: Int] = [:]
    public private(set) var pendingPracticeLabID: String?
    public private(set) var untimedFaultDrillMode: Bool = false

    public private(set) var persistenceSaveError: String?
    public private(set) var hasPendingUnsavedChanges: Bool = false
    public private(set) var isRetryingPersistence: Bool = false
    public private(set) var lastPersistedAt: Date?

    public private(set) var manifest: CurriculumManifest?
    public private(set) var flashcards: [FlashcardItem] = []
    public private(set) var vaultCards: [VaultCardCatalogEntry] = []
    public private(set) var isLoadingCurriculum = false
    public private(set) var curriculumLoadMessage: String?

    internal let dataService: any CurriculumDataServing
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

    public func requestPracticeLab(_ labRawValue: String, pillar: PillarID) {
        selectedPracticeSegment = .interactiveLabs
        pendingPracticeLabID = labRawValue
        selectPillar(pillar)
        setPath([], for: .practiceLab)
        selectTab(.practiceLab)
    }

    @discardableResult
    public func consumePendingPracticeLabID() -> String? {
        let requested = pendingPracticeLabID
        pendingPracticeLabID = nil
        return requested
    }

    public func setUntimedFaultDrillMode(_ enabled: Bool) {
        guard untimedFaultDrillMode != enabled else { return }
        untimedFaultDrillMode = enabled
    }

    public func completeLesson(_ lesson: MicroLesson, completedAt: Date = .now, calendar: Calendar = .current) async {
        await completeLesson(chapterID: lesson.id, vaultCardNumber: lesson.vaultCard.number, completedAt: completedAt, calendar: calendar)
    }

    public func completeLesson(_ chapter: ChapterIndexEntry, completedAt: Date = .now, calendar: Calendar = .current) async {
        await completeLesson(chapterID: chapter.id, vaultCardNumber: chapter.vaultCardNumber, completedAt: completedAt, calendar: calendar)
    }

    public func completeLesson(
        chapterID: String,
        vaultCardNumber: Int,
        completedAt: Date = .now,
        calendar: Calendar = .current
    ) async {
        let isNewCompletion = completedChapterIDs.insert(chapterID).inserted
        if vaultCardNumber > 0 { unlockedCardNumbers.insert(vaultCardNumber) }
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
        if !favoriteCardNumbers.insert(cardNumber).inserted { favoriteCardNumbers.remove(cardNumber) }
        await persistAndSync(now: .now, forceWidgetReload: false)
    }

    public func toggleMastery(cardNumber: Int) async {
        if !masteredCardNumbers.insert(cardNumber).inserted { masteredCardNumbers.remove(cardNumber) }
        await persistAndSync(now: .now, forceWidgetReload: true)
    }

    public func recordFSRSReview(
        cardID: String,
        rating: FSRSReviewRating,
        vaultCardNumber: Int? = nil,
        reviewedAt: Date = .now,
        calendar: Calendar = .current
    ) async {
        fsrsCardStates[cardID] = FSRSCardState.evolved(cardID: cardID, current: fsrsCardStates[cardID], rating: rating, now: reviewedAt)
        var ledger = DailyReviewLedger.active(from: dailyReviewLedger, dayKey: Self.dayKey(for: reviewedAt, calendar: calendar))
        if rating != .again10m { ledger.completedFlashcardIDs.insert(cardID) }
        dailyReviewLedger = ledger

        if let vaultCardNumber, vaultCardNumber > 0 {
            if rating == .again10m {
                masteredCardNumbers.remove(vaultCardNumber)
            } else {
                unlockedCardNumbers.insert(vaultCardNumber)
                if rating == .easy14d { masteredCardNumbers.insert(vaultCardNumber) }
            }
        }
        if let card = reviewableFlashcards.first(where: { $0.id == cardID }) {
            let chapter = manifest?.worlds.first(where: { $0.id == card.pillar })?.chapters.first(where: { $0.code == card.chapterCode })
            let objectiveID = chapter.map { LearningObjectiveCatalogBuilder.objectiveID(forChapterID: $0.id) } ?? "obj-\(card.id)"
            applyLearningAttempt(LearningAttemptRecord(
                id: "flashcard-\(cardID)-\(UUID().uuidString)", timestamp: reviewedAt,
                pillar: card.pillar, chapterID: chapter?.id, objectiveID: objectiveID,
                source: .flashcardReview, isCorrect: rating != .again10m,
                matchedCount: rating == .again10m ? 0 : 1, expectedCount: 1,
                mistakeTag: rating == .again10m ? "fsrs-again" : nil
            ))
        }
        advanceStreak(completedAt: reviewedAt, calendar: calendar)
        await persistAndSync(now: reviewedAt, forceWidgetReload: true)
    }

    public func recordFaultDrillCompletion(completedAt: Date = .now, calendar: Calendar = .current) async {
        var ledger = DailyReviewLedger.active(from: dailyReviewLedger, dayKey: Self.dayKey(for: completedAt, calendar: calendar))
        ledger.completedDrillCount += 1
        dailyReviewLedger = ledger
        advanceStreak(completedAt: completedAt, calendar: calendar)
        await persistAndSync(now: completedAt, forceWidgetReload: true)
    }

    public func setWeekendShieldSnooze(_ enabled: Bool) async {
        guard weekendShieldSnooze != enabled else { return }
        weekendShieldSnooze = enabled
        await persistAndSync(now: .now, forceWidgetReload: false)
    }

    public func toggleCareerSelfAudit(_ itemID: String) async {
        if !careerSelfAuditIDs.insert(itemID).inserted { careerSelfAuditIDs.remove(itemID) }
        await persistAndSync(now: .now, forceWidgetReload: false)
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

    @discardableResult
    public func handleDeepLink(_ url: URL) -> Bool {
        guard let link = AppDeepLink.parse(url) else { return false }
        switch link {
        case .today:
            setPath([], for: .today); selectTab(.today)
        case .profile:
            setPath([], for: .profile); selectTab(.profile)
        case .resumeNextLesson:
            selectTab(.pathMap)
            if let next = resolveNextUncompletedChapterEntry() {
                selectPillar(next.pillar); push(.microLesson(next), on: .pathMap)
            }
        case .microLesson(let chapterID):
            selectTab(.pathMap)
            if let chapter = manifest?.worlds.flatMap(\.chapters).first(where: { $0.id == chapterID || $0.code == chapterID }) {
                selectPillar(chapter.pillar)
                if isPillarUnlocked(chapter.pillar) { push(.microLesson(chapter), on: .pathMap) }
                else { setPath([], for: .pathMap) }
            }
        case .reviewDesk, .quickReviewDrill:
            openFlashcardReview()
        case .craftVault:
            setPath([], for: .craftVault); selectTab(.craftVault)
        case .vaultCard(let number):
            selectTab(.craftVault); push(.vaultCardDetail(number), on: .craftVault)
        case .practiceLab(let labID):
            requestPracticeLab(labID, pillar: activePillar)
        case .customizationStudio:
            push(.customizationStudio, on: selectedTab)
        case .careerArena:
            push(.careerArena, on: selectedTab)
        case .commandPalette:
            openCommandPalette()
        }
        return true
    }

    public func makeWidgetSnapshot(now: Date = .now) -> WidgetStudySnapshot {
        let nextChapter = resolveNextUncompletedChapter()
        let savedPreference = SharedWidgetSnapshotStore.load().studioPreference
        return WidgetStudySnapshot(
            updatedAt: now, activePillar: activePillar, streakDays: streakDays, freezeShields: freezeShields,
            completedChapters: completedChapterIDs.count, totalChapters: manifest?.totalChapters ?? 63,
            dueReviewCount: resolvedWidgetDueCount(now: now), activeFlashcardIndex: 0, isFlashcardFlipped: false,
            nextChapterCode: nextChapter.code, nextChapterTitle: nextChapter.title,
            totalFlashcards: max(1, flashcards.count), studioPreference: savedPreference
        )
    }

    public func retryPendingPersistence() async {
        guard !isRetryingPersistence else { return }
        isRetryingPersistence = true
        defer { isRetryingPersistence = false }
        await persistAndSync(now: .now, forceWidgetReload: true)
    }

    public func dismissPersistenceErrorBanner() {
        persistenceSaveError = nil
    }

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        FSRSShieldOutcome.formatDayKey(for: date, calendar: calendar)
    }

    private func makeProgressSnapshot(updatedAt: Date) -> StudyProgressSnapshot {
        StudyProgressSnapshot(
            completedChapterIDs: completedChapterIDs, unlockedCardNumbers: unlockedCardNumbers,
            favoriteCardNumbers: favoriteCardNumbers, masteredCardNumbers: masteredCardNumbers,
            streakDays: streakDays, freezeShields: freezeShields, activePillar: activePillar,
            lastStudiedChapterID: lastStudiedChapterID, lastStudyDayKey: lastStudyDayKey,
            updatedAt: updatedAt, fsrsCardStates: fsrsCardStates, dailyReviewLedger: dailyReviewLedger,
            weekendShieldSnooze: weekendShieldSnooze, careerSelfAuditIDs: careerSelfAuditIDs,
            learnerProfile: learnerProfile, skillMasteryStates: skillMasteryStates,
            attemptRecords: attemptRecords, skippedUnitPillars: skippedUnitPillars, unitExamScores: unitExamScores
        )
    }

    private func applyProgressSnapshot(_ snapshot: StudyProgressSnapshot) {
        completedChapterIDs = snapshot.completedChapterIDs
        unlockedCardNumbers = snapshot.unlockedCardNumbers
        favoriteCardNumbers = snapshot.favoriteCardNumbers
        masteredCardNumbers = snapshot.masteredCardNumbers
        streakDays = snapshot.streakDays
        freezeShields = snapshot.freezeShields
        let isUntouchedInitial = snapshot.activePillar == .mcp
            && snapshot.completedChapterIDs.isEmpty && snapshot.lastStudiedChapterID == nil
            && snapshot.attemptRecords.isEmpty && snapshot.fsrsCardStates.isEmpty
            && snapshot.skippedUnitPillars.isEmpty && snapshot.unitExamScores.isEmpty
            && !snapshot.learnerProfile.hasCompletedOnboardingDiagnostic
            && snapshot.learnerProfile.preferredFocusPillar == nil
        activePillar = isUntouchedInitial ? (PillarID.learningOrder.first ?? .reactLoopLangGraph) : snapshot.activePillar
        lastStudiedChapterID = snapshot.lastStudiedChapterID
        lastStudyDayKey = snapshot.lastStudyDayKey
        fsrsCardStates = snapshot.fsrsCardStates
        dailyReviewLedger = snapshot.dailyReviewLedger
        weekendShieldSnooze = snapshot.weekendShieldSnooze
        careerSelfAuditIDs = snapshot.careerSelfAuditIDs
        learnerProfile = snapshot.learnerProfile
        skillMasteryStates = snapshot.skillMasteryStates
        attemptRecords = Array(snapshot.attemptRecords.suffix(Self.maxAttemptRecordCount))
        skippedUnitPillars = snapshot.skippedUnitPillars
        unitExamScores = snapshot.unitExamScores
    }

    internal func advanceStreak(completedAt: Date, calendar: Calendar) {
        let todayKey = Self.dayKey(for: completedAt, calendar: calendar)
        let outcome = FSRSShieldOutcome.evaluate(
            streakDays: streakDays, lastStudyDayKey: lastStudyDayKey,
            freezeShields: freezeShields, weekendSnoozeEnabled: weekendShieldSnooze,
            now: completedAt, calendar: calendar
        )
        let pauseProtectsStreak = learnerProfile.isGoalPaused || learnerProfile.pausedSince != nil
        if pauseProtectsStreak && (!outcome.preservedStreak || outcome.consumedShields > 0) {
            streakDays = max(streakDays, 1)
        } else {
            streakDays = outcome.updatedStreakDays
            freezeShields = outcome.remainingShields
        }
        if lastStudyDayKey == nil || (lastStudyDayKey ?? "") < todayKey { lastStudyDayKey = todayKey }
        if !learnerProfile.isGoalPaused && learnerProfile.pausedSince != nil {
            learnerProfile.pausedSince = nil
        }
    }

    internal func bridgePausedStreakOnResume(resumedAt: Date, calendar: Calendar = .current) {
        guard streakDays > 0, let previousKey = lastStudyDayKey,
              let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: resumedAt)) else { return }
        let yesterdayKey = Self.dayKey(for: yesterday, calendar: calendar)
        if previousKey < yesterdayKey { lastStudyDayKey = yesterdayKey }
    }

    private func resolvedWidgetDueCount(now: Date) -> Int {
        guard !fsrsCardStates.isEmpty else {
            return unlockedCardNumbers.subtracting(masteredCardNumbers).count
        }
        let ledger = DailyReviewLedger.active(from: dailyReviewLedger, dayKey: Self.dayKey(for: now))
        let dueEligible = reviewableFlashcards.reduce(0) { count, card in
            guard !ledger.completedFlashcardIDs.contains(card.id) else { return count }
            if let state = fsrsCardStates[card.id] { return count + (state.dueAt <= now ? 1 : 0) }
            return count + 1
        }
        let dailyCap = effectiveDailyReviewCap(overdueCount: dueEligible)
        let remainingQuota = max(0, dailyCap - ledger.completedFlashcardIDs.count)
        return min(remainingQuota, dueEligible)
    }

    internal func persistAndSync(now: Date, forceWidgetReload: Bool) async {
        if let progressService {
            do {
                try await progressService.saveProgress(makeProgressSnapshot(updatedAt: now))
                persistenceSaveError = nil
                hasPendingUnsavedChanges = false
                lastPersistedAt = now
            } catch {
                Self.logger.error("保存本地学习进度失败：\(error.localizedDescription, privacy: .public)")
                persistenceSaveError = "学习进度保存失败，请检查设备存储空间后重试。"
                hasPendingUnsavedChanges = true
            }
        }
        if let snapshotBridge {
            let published = await snapshotBridge.publish(makeWidgetSnapshot(now: now), forceReload: forceWidgetReload)
            if !published {
                Self.logger.warning("桌面小组件快照同步未成功，将在下次学习后重试。")
            }
        }
    }

    private func resolveNextUncompletedChapterEntry() -> ChapterIndexEntry? {
        guard let manifest else { return nil }
        let worldsByPillar = Dictionary(uniqueKeysWithValues: manifest.worlds.map { ($0.id, $0) })
        let engine = LearningRecommendationEngine()
        let planInput = dailyLearningPlanInput
        if engine.isPillarUnlocked(activePillar, input: planInput), !skippedUnitPillars.contains(activePillar),
           let nextInWorld = worldsByPillar[activePillar]?.chapters.first(where: { !completedChapterIDs.contains($0.id) }) {
            return nextInWorld
        }
        for pillar in PillarID.learningOrder where engine.isPillarUnlocked(pillar, input: planInput) && !skippedUnitPillars.contains(pillar) {
            if let next = worldsByPillar[pillar]?.chapters.first(where: { !completedChapterIDs.contains($0.id) }) { return next }
        }
        for pillar in PillarID.learningOrder where engine.isPillarUnlocked(pillar, input: planInput) {
            if let next = worldsByPillar[pillar]?.chapters.first(where: { !completedChapterIDs.contains($0.id) }) { return next }
        }
        return nil
    }

    private func resolveNextUncompletedChapter() -> (code: String, title: String) {
        guard let manifest else { return ("7.1", "ReAct 推理循环与常见失效模式") }
        if let next = resolveNextUncompletedChapterEntry() { return (next.code, next.title) }
        return ("\(manifest.totalChapters)/\(manifest.totalChapters)", "全部 9 个单元已完成")
    }
}
