import Foundation
import Observation
import OSLog

/// Hoisted root application state owned above `horizontalSizeClass` so resizing
/// iPad Pro 10.5 Split View or rotating iPhone 17 never drops active navigation or progress.
@MainActor
@Observable
public final class AppStateStore {
    private static let logger = Logger(subsystem: "com.michaelshu.agentstudy", category: "AppStatePersistence")

    public var selectedTab: PrimaryTab = .pathMap
    public var activePillar: PillarID = PillarID.learningOrder.first ?? .llmFoundations
    public var tabPaths: [PrimaryTab: [AppDestination]] = [:]
    public var selectedPracticeSegment: PracticeHubSegment = .flashcardReview
    public var isImmersivePracticeActive: Bool = false
    public var isCommandPalettePresented = false

    public private(set) var streakDays: Int = 0
    public private(set) var freezeShields: Int = 1
    public private(set) var completedChapterIDs: Set<String> = []
    public private(set) var unlockedCardNumbers: Set<Int> = []
    public private(set) var favoriteCardNumbers: Set<Int> = []
    public private(set) var masteredCardNumbers: Set<Int> = []
    public private(set) var lastStudiedChapterID: String?
    public private(set) var lastStudyDayKey: String?
    public private(set) var lastShieldConsumedDayKey: String?
    public private(set) var previousStreakBeforeBreak: Int = 0
    public internal(set) var fsrsCardStates: [String: FSRSCardState] = [:]
    public internal(set) var dailyReviewLedger: DailyReviewLedger?
    public private(set) var weekendShieldSnooze = false
    public private(set) var careerSelfAuditIDs: Set<String> = []
    public internal(set) var learnerProfile: LearnerProfile = .default
    public internal(set) var skillMasteryStates: [String: SkillMasteryState] = [:]
    public internal(set) var attemptRecords: [LearningAttemptRecord] = []
    public internal(set) var skippedUnitPillars: Set<PillarID> = []
    public internal(set) var unitExamScores: [PillarID: Int] = [:]
    public var completedCapstoneChecks: [String: Set<String>] = [:]
    public private(set) var pendingPracticeLabID: String?
    public private(set) var untimedFaultDrillMode: Bool = false

    public var personalNotes: [PersonalNote] = []
    public var noteCollections: [NoteCollection] = []
    public var savedCardCollections: [Int: Set<UUID>] = [:]

    public internal(set) var persistenceSaveError: String?
    public internal(set) var hasPendingUnsavedChanges: Bool = false
    public private(set) var isRetryingPersistence: Bool = false
    public internal(set) var lastPersistedAt: Date?
    internal var hasPendingUnsavedProgress: Bool = false
    internal var hasPendingUnsavedNotes: Bool = false

    public private(set) var manifest: CurriculumManifest?
    public private(set) var flashcards: [FlashcardItem] = []
    public private(set) var vaultCards: [VaultCardCatalogEntry] = []
    public private(set) var isLoadingCurriculum = false
    public private(set) var curriculumLoadMessage: String?
    public private(set) var hasLoadedInitialProgress = false

    internal let dataService: any CurriculumDataServing
    private let progressService: (any ProgressPersistenceServing)?
    private let snapshotBridge: (any WidgetSnapshotPublishing)?
    internal let personalNotesService: any PersonalNotesPersisting
    @ObservationIgnored private var hasLoadedPersistedProgress = false
    @ObservationIgnored private var activeLoadTask: Task<Void, Never>?

    public init(
        dataService: any CurriculumDataServing,
        progressService: (any ProgressPersistenceServing)? = nil,
        snapshotBridge: (any WidgetSnapshotPublishing)? = nil,
        personalNotesService: any PersonalNotesPersisting = PersonalNotesPersistenceService()
    ) {
        self.dataService = dataService
        self.progressService = progressService
        self.snapshotBridge = snapshotBridge
        self.personalNotesService = personalNotesService
    }

    public var activeWorldSummary: WorldSummary? {
        manifest?.worlds.first { $0.id == activePillar }
    }

    public var shouldPresentFirstLaunchOnboarding: Bool {
        hasLoadedInitialProgress
            && learnerProfile.shouldOfferQuickDiagnostic
            && completedChapterIDs.isEmpty
            && attemptRecords.isEmpty
            && fsrsCardStates.isEmpty
            && streakDays == 0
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
            do {
                if let notesSnapshot = try personalNotesService.loadSnapshot() {
                    personalNotes = notesSnapshot.notes
                    noteCollections = notesSnapshot.collections
                    savedCardCollections = notesSnapshot.savedCardCollections
                }
            } catch {
                Self.logger.error("读取本地个人笔记失败：\(error.localizedDescription, privacy: .public)")
            }
            hasLoadedPersistedProgress = true
            hasLoadedInitialProgress = true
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
        if isImmersivePracticeActive { isImmersivePracticeActive = false }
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

    public func retryPendingPersistence() async {
        guard !isRetryingPersistence else { return }
        isRetryingPersistence = true
        defer { isRetryingPersistence = false }
        if hasPendingUnsavedProgress || !hasPendingUnsavedNotes {
            await persistAndSync(now: .now, forceWidgetReload: true)
        }
        if hasPendingUnsavedNotes {
            await persistPersonalNotes(now: .now)
        }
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
            lastShieldConsumedDayKey: lastShieldConsumedDayKey, previousStreakBeforeBreak: previousStreakBeforeBreak,
            updatedAt: updatedAt, fsrsCardStates: fsrsCardStates, dailyReviewLedger: dailyReviewLedger,
            weekendShieldSnooze: weekendShieldSnooze, careerSelfAuditIDs: careerSelfAuditIDs,
            learnerProfile: learnerProfile, skillMasteryStates: skillMasteryStates,
            attemptRecords: attemptRecords, skippedUnitPillars: skippedUnitPillars,
            unitExamScores: unitExamScores, completedCapstoneChecks: completedCapstoneChecks
        )
    }

    private func applyProgressSnapshot(_ snapshot: StudyProgressSnapshot) {
        completedChapterIDs = snapshot.completedChapterIDs
        unlockedCardNumbers = snapshot.unlockedCardNumbers
        favoriteCardNumbers = snapshot.favoriteCardNumbers
        masteredCardNumbers = snapshot.masteredCardNumbers
        streakDays = snapshot.streakDays
        freezeShields = snapshot.freezeShields
        let isUntouchedInitial = (snapshot.activePillar == .llmFoundations || snapshot.activePillar == .toolUseMcp)
            && snapshot.completedChapterIDs.isEmpty && snapshot.unlockedCardNumbers.isEmpty
            && snapshot.lastStudiedChapterID == nil && snapshot.attemptRecords.isEmpty
            && snapshot.fsrsCardStates.isEmpty && snapshot.skippedUnitPillars.isEmpty
            && snapshot.unitExamScores.isEmpty && snapshot.completedCapstoneChecks.isEmpty
            && snapshot.learnerProfile.diagnosticScoreByPillar.isEmpty
            && !snapshot.learnerProfile.hasCompletedOnboardingDiagnostic
            && snapshot.learnerProfile.preferredFocusPillar == nil
        activePillar = isUntouchedInitial ? (PillarID.learningOrder.first ?? .llmFoundations) : snapshot.activePillar
        lastStudiedChapterID = snapshot.lastStudiedChapterID
        lastStudyDayKey = snapshot.lastStudyDayKey
        lastShieldConsumedDayKey = snapshot.lastShieldConsumedDayKey
        previousStreakBeforeBreak = snapshot.previousStreakBeforeBreak
        fsrsCardStates = snapshot.fsrsCardStates
        dailyReviewLedger = snapshot.dailyReviewLedger
        weekendShieldSnooze = snapshot.weekendShieldSnooze
        careerSelfAuditIDs = snapshot.careerSelfAuditIDs
        learnerProfile = snapshot.learnerProfile
        skillMasteryStates = snapshot.skillMasteryStates
        attemptRecords = Array(snapshot.attemptRecords.suffix(Self.maxAttemptRecordCount))
        skippedUnitPillars = snapshot.skippedUnitPillars
        unitExamScores = snapshot.unitExamScores
        completedCapstoneChecks = snapshot.completedCapstoneChecks
    }

    internal func advanceStreak(completedAt: Date, calendar: Calendar) {
        let todayKey = Self.dayKey(for: completedAt, calendar: calendar)
        let priorStreak = streakDays
        let dayGap = PandaStreakMood.missedDays(from: lastStudyDayKey, at: completedAt, calendar: calendar)
        let outcome = FSRSShieldOutcome.evaluate(
            streakDays: streakDays, lastStudyDayKey: lastStudyDayKey,
            freezeShields: freezeShields, weekendSnoozeEnabled: weekendShieldSnooze,
            now: completedAt, calendar: calendar
        )
        let pauseProtectsStreak = learnerProfile.isGoalPaused || learnerProfile.pausedSince != nil
        if pauseProtectsStreak && (!outcome.preservedStreak || outcome.consumedShields > 0) {
            streakDays = max(streakDays, 1)
        } else {
            if outcome.consumedShields > 0,
               let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: completedAt)) {
                lastShieldConsumedDayKey = PandaStreakMood.dayKey(for: yesterday, calendar: calendar)
            } else if !outcome.preservedStreak && priorStreak > 0 {
                previousStreakBeforeBreak = priorStreak
            } else if outcome.preservedStreak && dayGap > 0 {
                previousStreakBeforeBreak = 0
            }
            streakDays = outcome.updatedStreakDays
            freezeShields = outcome.remainingShields
        }
        if lastStudyDayKey == nil || (lastStudyDayKey ?? "") < todayKey { lastStudyDayKey = todayKey }
        if !learnerProfile.isGoalPaused && learnerProfile.pausedSince != nil { learnerProfile.pausedSince = nil }
    }

    internal func bridgePausedStreakOnResume(resumedAt: Date, calendar: Calendar = .current) {
        guard streakDays > 0, let previousKey = lastStudyDayKey,
              let yesterday = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: resumedAt)) else { return }
        let yesterdayKey = Self.dayKey(for: yesterday, calendar: calendar)
        if previousKey < yesterdayKey { lastStudyDayKey = yesterdayKey }
    }

    internal func persistAndSync(now: Date, forceWidgetReload: Bool) async {
        if let progressService {
            do {
                try await progressService.saveProgress(makeProgressSnapshot(updatedAt: now))
                hasPendingUnsavedProgress = false
                hasPendingUnsavedChanges = hasPendingUnsavedNotes
                lastPersistedAt = now
                if !hasPendingUnsavedNotes {
                    persistenceSaveError = nil
                }
            } catch {
                Self.logger.error("保存本地学习进度失败：\(error.localizedDescription, privacy: .public)")
                hasPendingUnsavedProgress = true
                hasPendingUnsavedChanges = true
                persistenceSaveError = "学习进度保存失败，请检查设备存储空间后重试。"
            }
        }
        if let snapshotBridge {
            let published = await snapshotBridge.publish(makeWidgetSnapshot(now: now), forceReload: forceWidgetReload)
            if !published {
                Self.logger.warning("桌面小组件快照同步未成功，将在下次学习后重试。")
            }
        }
    }
}
