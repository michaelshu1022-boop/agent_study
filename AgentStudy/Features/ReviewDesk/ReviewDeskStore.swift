import Foundation
import Observation

/// Observable state coordinator for the FSRS Flashcard Review Desk (`闪卡复盘台`).
/// Enforces the daily anti-backlog quota (`5` flashcards + `1` fault drill) and
/// coordinates 3D card flips, FSRS rating commits, and settings sheet presentation.
@MainActor
@Observable
public final class ReviewDeskStore {
    public private(set) var dailyQueue: [FlashcardItem] = []
    public private(set) var isCardFlipped = false
    public var isSettingsSheetPresented = false
    public var untimedAccessibilityMode = false
    public private(set) var todayCompletedFlashcards = 0
    public private(set) var todayCompletedDrills = 0
    public private(set) var totalDueCount = 0
    public private(set) var lastFeedbackMessage: String?
    public private(set) var hasLoadedInitialDeck = false
    public private(set) var isSubmittingRating = false
    public private(set) var flipTriggerCount = 0
    public private(set) var ratingTriggerCount = 0

    private let scheduler: FSRSSchedulerService

    public init(scheduler: FSRSSchedulerService = FSRSSchedulerService()) {
        self.scheduler = scheduler
    }

    public var currentCard: FlashcardItem? {
        dailyQueue.first
    }

    public var dailyFlashcardQuota: Int {
        DailyReviewLedger.maxDailyFlashcards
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

    public func refresh(
        from appState: AppStateStore,
        now: Date = .now,
        calendar: Calendar = .current
    ) {
        let previousCardID = currentCard?.id
        let todayKey = FSRSSchedulerService.dayKey(for: now, calendar: calendar)
        let activeLedger = DailyReviewLedger.active(from: appState.dailyReviewLedger, dayKey: todayKey)

        untimedAccessibilityMode = appState.untimedFaultDrillMode
        todayCompletedFlashcards = activeLedger.completedFlashcardIDs.count
        todayCompletedDrills = activeLedger.completedDrillCount
        totalDueCount = scheduler.dueCount(
            cards: appState.flashcards,
            states: appState.fsrsCardStates,
            now: now
        )
        dailyQueue = scheduler.buildDailyQueue(
            cards: appState.flashcards,
            states: appState.fsrsCardStates,
            ledger: appState.dailyReviewLedger,
            now: now,
            calendar: calendar
        )

        if dailyQueue.first?.id != previousCardID || dailyQueue.isEmpty {
            isCardFlipped = false
        }
        hasLoadedInitialDeck = true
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
            lastFeedbackMessage = "已排入 10 分钟后重练，稍后可回看第 \(card.chapterCode) 节微课巩固。"
        case .good3d:
            lastFeedbackMessage = "已安排 \(max(1, updatedInterval)) 天后巩固，记忆曲线稳步拉长。"
        case .easy14d:
            lastFeedbackMessage = "已跃升 \(max(14, updatedInterval)) 天长间隔，核心要点更牢固。"
        }

        isCardFlipped = false
        ratingTriggerCount += 1
        refresh(from: appState, now: now, calendar: calendar)

        if let nextCard = dailyQueue.first {
            appState.selectPillar(nextCard.pillar)
        }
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
