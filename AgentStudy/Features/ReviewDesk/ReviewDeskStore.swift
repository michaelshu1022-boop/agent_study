import Foundation
import Observation

/// Observable state coordinator for Focused Flashcard Review (`闪卡复习`).
/// Enforces the daily review target (`5` flashcards + `1` troubleshooting drill), supports
/// optional bonus practice rounds, and coordinates 3D card flips, FSRS rating commits, and settings.
@MainActor
@Observable
public final class ReviewDeskStore {
    public enum DeskMode: String, CaseIterable, Hashable, Identifiable, Sendable {
        case todayReview
        case extendedPractice

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .todayReview: "今日复习"
            case .extendedPractice: "扩展练习"
            }
        }
    }

    public var selectedMode: DeskMode = .todayReview
    public private(set) var dailyQueue: [FlashcardItem] = []
    public private(set) var extraQueue: [FlashcardItem] = []
    public private(set) var isExtraPracticeRound = false
    public private(set) var isCardFlipped = false
    public var isSettingsSheetPresented = false
    public var untimedAccessibilityMode = false
    public private(set) var todayCompletedFlashcards = 0
    public private(set) var todayCompletedDrills = 0
    public private(set) var totalDueCount = 0
    public private(set) var adaptiveDailyCap = DailyReviewLedger.maxDailyFlashcards
    public private(set) var lastFeedbackMessage: String?
    public private(set) var hasLoadedInitialDeck = false
    public private(set) var isSubmittingRating = false
    public private(set) var flipTriggerCount = 0
    public private(set) var ratingTriggerCount = 0

    @ObservationIgnored private var recentExtraCardIDs: Set<String> = []
    private let scheduler: FSRSSchedulerService

    public init(scheduler: FSRSSchedulerService = FSRSSchedulerService()) {
        self.scheduler = scheduler
    }

    public var currentCard: FlashcardItem? {
        isExtraPracticeRound ? extraQueue.first : dailyQueue.first
    }

    public var dailyFlashcardQuota: Int {
        adaptiveDailyCap
    }

    public var dailyDrillQuota: Int {
        DailyReviewLedger.maxDailyDrills
    }

    public var displayedCompletedFlashcards: Int {
        min(dailyFlashcardQuota, todayCompletedFlashcards)
    }

    public var displayedCompletedDrills: Int {
        min(dailyDrillQuota, todayCompletedDrills)
    }

    public var isFlashcardQuotaComplete: Bool {
        todayCompletedFlashcards >= dailyFlashcardQuota
    }

    public var isDailyGoalComplete: Bool {
        isFlashcardQuotaComplete && todayCompletedDrills >= dailyDrillQuota
    }

    public var extraRoundRemainingCount: Int {
        extraQueue.count
    }

    public func selectMode(_ mode: DeskMode) {
        guard selectedMode != mode else { return }
        selectedMode = mode
    }

    public func refresh(
        from appState: AppStateStore,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let previousCardID = currentCard?.id
        let todayKey = FSRSSchedulerService.dayKey(for: now, calendar: calendar)
        let activeLedger = DailyReviewLedger.active(from: appState.dailyReviewLedger, dayKey: todayKey)

        let deck = appState.reviewableFlashcards
        untimedAccessibilityMode = appState.untimedFaultDrillMode
        todayCompletedFlashcards = activeLedger.completedFlashcardIDs.count
        todayCompletedDrills = activeLedger.completedDrillCount
        let dueCount = scheduler.dueCount(
            cards: deck,
            states: appState.fsrsCardStates,
            now: now
        )
        totalDueCount = dueCount
        let resolvedCap = FSRSSchedulerService.adaptiveDailyCap(
            baseCap: appState.dailyReviewCap,
            dailyPaceMinutes: appState.learnerProfile.dailyPace.rawValue,
            overdueCount: dueCount
        )
        adaptiveDailyCap = resolvedCap
        dailyQueue = scheduler.buildDailyQueue(
            cards: deck,
            states: appState.fsrsCardStates,
            ledger: appState.dailyReviewLedger,
            now: now,
            calendar: calendar,
            dailyCapOverride: resolvedCap
        )

        if !dailyQueue.isEmpty && !isExtraPracticeRound {
            extraQueue = []
        }

        if currentCard?.id != previousCardID || currentCard == nil {
            isCardFlipped = false
        }
        hasLoadedInitialDeck = true
    }

    public func startExtraPracticeRound(using appState: AppStateStore) {
        let allCards = appState.reviewableFlashcards
        guard !allCards.isEmpty else { return }

        let states = appState.fsrsCardStates
        let sorted = allCards.sorted { lhs, rhs in
            let lState = states[lhs.id]
            let rState = states[rhs.id]
            let lNeeds = (lState?.needsLessonReview ?? false) || (lState?.lapses ?? 0) > 0
            let rNeeds = (rState?.needsLessonReview ?? false) || (rState?.lapses ?? 0) > 0
            if lNeeds != rNeeds { return lNeeds }
            let lLast = lState?.lastReviewedAt ?? .distantPast
            let rLast = rState?.lastReviewedAt ?? .distantPast
            if lLast != rLast { return lLast < rLast }
            return lhs.id < rhs.id
        }

        var batch = Array(sorted.filter { !recentExtraCardIDs.contains($0.id) }.prefix(dailyFlashcardQuota))
        if batch.isEmpty {
            recentExtraCardIDs.removeAll()
            batch = Array(sorted.prefix(dailyFlashcardQuota))
        }
        recentExtraCardIDs.formUnion(batch.map(\.id))

        extraQueue = batch
        isExtraPracticeRound = !batch.isEmpty
        isCardFlipped = false
        lastFeedbackMessage = nil
        selectedMode = .todayReview
    }

    /// Launches a dedicated weak-points extra practice round prioritizing lapsed/remediation FSRS cards
    /// and low-mastery objectives, bypassing any exhausted daily review quota (`X-P1-6`).
    public func startWeakPointsPracticeRound(using appState: AppStateStore) {
        let allCards = appState.reviewableFlashcards
        guard !allCards.isEmpty else { return }

        let states = appState.fsrsCardStates
        let masteryStates = appState.skillMasteryStates
        let chaptersByKey: [String: String] = (appState.manifest?.worlds ?? [])
            .flatMap(\.chapters)
            .reduce(into: [:]) { acc, chapter in
                acc["\(chapter.pillar.rawValue)|\(chapter.code)"] = chapter.id
            }

        func weaknessProfile(for card: FlashcardItem) -> (isWeak: Bool, needsRemediation: Bool, missWeight: Int, mastery: Double, lastReviewed: Date) {
            let fsrs = states[card.id]
            let chapterID = chaptersByKey["\(card.pillar.rawValue)|\(card.chapterCode)"]
            let skill = chapterID.flatMap { masteryStates[LearningObjectiveCatalogBuilder.objectiveID(forChapterID: $0)] }
            let needsRem = (skill?.needsRemediation ?? false) || (fsrs?.needsLessonReview ?? false)
            let missWeight = (skill?.consecutiveMisses ?? 0) + (fsrs?.consecutiveMisses ?? 0) + (fsrs?.lapses ?? 0)
            let mastery = skill?.masteryScore ?? 1.0
            let isWeak = needsRem || missWeight > 0 || ((skill?.attemptCount ?? 0) > 0 && mastery < 0.70)
            return (isWeak, needsRem, missWeight, mastery, fsrs?.lastReviewedAt ?? .distantPast)
        }

        let sorted = allCards.sorted { lhs, rhs in
            let l = weaknessProfile(for: lhs)
            let r = weaknessProfile(for: rhs)
            if l.isWeak != r.isWeak { return l.isWeak }
            if l.needsRemediation != r.needsRemediation { return l.needsRemediation }
            if l.missWeight != r.missWeight { return l.missWeight > r.missWeight }
            if l.mastery != r.mastery { return l.mastery < r.mastery }
            if l.lastReviewed != r.lastReviewed { return l.lastReviewed < r.lastReviewed }
            return lhs.id < rhs.id
        }

        let weakOnly = sorted.filter { weaknessProfile(for: $0).isWeak }
        let targetPool = weakOnly.isEmpty ? sorted : weakOnly
        let batch = Array(targetPool.prefix(max(1, dailyFlashcardQuota)))

        extraQueue = batch
        isExtraPracticeRound = !batch.isEmpty
        isCardFlipped = false
        lastFeedbackMessage = weakOnly.isEmpty
            ? "已为你开启重点闪卡巩固，不受今日配额限制。"
            : "已优先抽取 \(batch.count) 张薄弱知识点闪卡进行巩固。"
        selectedMode = .todayReview
    }

    public func toggleFlip() {
        guard currentCard != nil else { return }
        isCardFlipped.toggle()
        flipTriggerCount += 1
        lastFeedbackMessage = nil
    }

    public func revealBackFace() {
        guard currentCard != nil, !isCardFlipped else { return }
        isCardFlipped = true
        flipTriggerCount += 1
        lastFeedbackMessage = nil
    }

    public func submitRating(
        _ rating: FSRSReviewRating,
        using appState: AppStateStore,
        now: Date = .now,
        calendar: Calendar = .current
    ) async {
        guard !isSubmittingRating, let card = currentCard else { return }
        isSubmittingRating = true
        defer { isSubmittingRating = false }
        let linked = linkedChapter(for: card, in: appState.manifest)

        await appState.recordFSRSReview(
            cardID: card.id,
            rating: rating,
            vaultCardNumber: linked?.vaultCardNumber,
            reviewedAt: now,
            calendar: calendar
        )

        let updatedInterval = appState.fsrsCardStates[card.id]?.intervalDays ?? 0
        switch rating {
        case .again10m:
            lastFeedbackMessage = "已安排 10 分钟后重练，稍后可复习第 \(card.chapterCode) 课巩固。"
        case .good3d:
            lastFeedbackMessage = "已设为 \(max(1, updatedInterval)) 天后复习，记忆间隔稳步拉长。"
        case .easy14d:
            lastFeedbackMessage = "已设为 \(max(1, updatedInterval)) 天后复习，该知识点掌握牢固。"
        }

        if isExtraPracticeRound {
            extraQueue.removeAll { $0.id == card.id }
            if extraQueue.isEmpty {
                isExtraPracticeRound = false
            }
        }

        isCardFlipped = false
        ratingTriggerCount += 1
        refresh(from: appState, now: now, calendar: calendar)
    }

    public func openSettings() {
        guard !isSettingsSheetPresented else { return }
        isSettingsSheetPresented = true
    }

    public func dismissSettings() {
        guard isSettingsSheetPresented else { return }
        isSettingsSheetPresented = false
    }

    public func setUntimedAccessibilityMode(_ enabled: Bool) {
        guard untimedAccessibilityMode != enabled else { return }
        untimedAccessibilityMode = enabled
    }

    public func linkedChapter(
        for card: FlashcardItem,
        in manifest: CurriculumManifest?
    ) -> ChapterIndexEntry? {
        manifest?.worlds
            .first(where: { $0.id == card.pillar })?
            .chapters
            .first(where: { $0.code == card.chapterCode })
    }
}
