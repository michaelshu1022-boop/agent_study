import Foundation

/// Deep-link routing, cold-start replay queue, and focused practice workspace
/// handoff helpers extracted from `AppStateStore.swift` to keep state files modular.
extension AppStateStore {
    @discardableResult
    public func handleDeepLink(_ url: URL) -> Bool {
        guard let link = AppDeepLink.parse(url) else { return false }

        guard hasLoadedInitialProgress,
              manifest != nil,
              !shouldPresentFirstLaunchOnboarding else {
            pendingDeepLinkURL = url
            return true
        }

        if link != .commandPalette {
            isCommandPalettePresented = false
        }

        switch link {
        case .profile:
            setPath([], for: .profile)
            selectTab(.profile)
        case .resumeNextLesson:
            selectTab(.pathMap)
            if let next = resolveNextUncompletedChapterEntry() {
                selectPillar(next.pillar)
                push(.microLesson(next), on: .pathMap)
            }
        case .microLesson(let chapterID):
            selectTab(.pathMap)
            if let chapter = manifest?.worlds.flatMap(\.chapters).first(where: { $0.id == chapterID || $0.code == chapterID }) {
                selectPillar(chapter.pillar)
                if isPillarUnlocked(chapter.pillar) {
                    push(.microLesson(chapter), on: .pathMap)
                } else {
                    setPath([], for: .pathMap)
                }
            }
        case .reviewDesk, .quickReviewDrill:
            openFlashcardReview()
        case .craftVault:
            setPath([], for: .craftVault)
            selectTab(.craftVault)
        case .vaultCard(let number):
            if isCardAccessibleInNotes(number) {
                selectTab(.craftVault)
                push(.vaultCardDetail(number), on: .craftVault)
            } else if let chapter = manifest?.worlds.flatMap(\.chapters).first(where: { $0.vaultCardNumber == number }) {
                openChapterRespectingLock(chapter)
            } else {
                setPath([], for: .craftVault)
                selectTab(.craftVault)
            }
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

    public func consumePendingDeepLinkIfReady() {
        guard hasLoadedInitialProgress,
              manifest != nil,
              !shouldPresentFirstLaunchOnboarding,
              let url = pendingDeepLinkURL else {
            return
        }
        pendingDeepLinkURL = nil
        _ = handleDeepLink(url)
    }

    public func requestPracticeLab(_ labRawValue: String, pillar: PillarID) {
        _ = pillar
        isCommandPalettePresented = false
        pendingPracticeWorkspaceSegment = nil
        selectedPracticeSegment = .interactiveLabs
        pendingPracticeLabID = labRawValue
        setPath([], for: .practiceLab)
        selectTab(.practiceLab)
    }

    @discardableResult
    public func consumePendingPracticeLabID() -> String? {
        let requested = pendingPracticeLabID
        pendingPracticeLabID = nil
        return requested
    }

    @discardableResult
    public func consumePendingPracticeWorkspaceSegment() -> PracticeHubSegment? {
        let requested = pendingPracticeWorkspaceSegment
        pendingPracticeWorkspaceSegment = nil
        return requested
    }

    @discardableResult
    public func consumePendingReviewStartsWeakDrill() -> Bool {
        let shouldStart = pendingReviewStartsWeakDrill
        pendingReviewStartsWeakDrill = false
        return shouldStart
    }

    /// Records completion of one of the 9 interactive labs into `completedLabIDs`, `LearningEngine`
    /// mastery states (`obj-lab-<id>`), daily drill ledger, streak, and WidgetKit snapshot (`X-P1-1`).
    public func recordInteractiveLabCompletion(
        labID: String,
        pillar: PillarID,
        completedAt: Date = .now,
        calendar: Calendar = .current
    ) async {
        let cleanID = labID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanID.isEmpty else {
            await recordFaultDrillCompletion(completedAt: completedAt, calendar: calendar)
            return
        }

        completedLabIDs.insert(cleanID)
        applyLearningAttempt(
            LearningAttemptRecord(
                id: "lab-\(cleanID)-\(UUID().uuidString)",
                timestamp: completedAt,
                pillar: pillar,
                chapterID: nil,
                objectiveID: "obj-lab-\(cleanID)",
                source: .interactiveLab,
                isCorrect: true,
                matchedCount: 1,
                expectedCount: 1,
                mistakeTag: nil
            )
        )

        var ledger = DailyReviewLedger.active(
            from: dailyReviewLedger,
            dayKey: Self.dayKey(for: completedAt, calendar: calendar)
        )
        ledger.completedDrillCount += 1
        dailyReviewLedger = ledger
        currentCalendarDayKey = Self.dayKey(for: completedAt, calendar: calendar)

        advanceStreak(completedAt: completedAt, calendar: calendar)
        await persistAndSync(now: completedAt, forceWidgetReload: true)
    }

    /// Resets all learning progress (completed lessons, streaks, FSRS states, exams, labs, capstones)
    /// while strictly preserving user-authored personal notes, collections, and checklist progress (`X-P1-8`).
    public func resetAllLearningProgress(
        now: Date = .now,
        calendar: Calendar = .current
    ) async {
        var resetProfile = LearnerProfile.default
        resetProfile.dailyPace = learnerProfile.dailyPace
        resetProfile.hasSkippedOnboardingDiagnostic = true
        resetProfile.updatedAt = now

        completedChapterIDs = []
        unlockedCardNumbers = []
        favoriteCardNumbers = []
        masteredCardNumbers = []
        streakDays = 0
        freezeShields = 1
        activePillar = PillarID.learningOrder.first ?? .llmFoundations
        lastStudiedChapterID = nil
        lastStudyDayKey = nil
        lastShieldConsumedDayKey = nil
        previousStreakBeforeBreak = 0
        fsrsCardStates = [:]
        dailyReviewLedger = nil
        weekendShieldSnooze = false
        careerSelfAuditIDs = []
        learnerProfile = resetProfile
        skillMasteryStates = [:]
        attemptRecords = []
        skippedUnitPillars = []
        unitExamScores = [:]
        completedCapstoneChecks = [:]
        completedLabIDs = []
        currentCalendarDayKey = Self.dayKey(for: now, calendar: calendar)
        tabPaths = [:]
        isImmersivePracticeActive = false
        pendingPracticeLabID = nil
        pendingPracticeWorkspaceSegment = nil
        pendingReviewStartsWeakDrill = false

        await persistAndSync(now: now, forceWidgetReload: true)
    }

    /// Refreshes calendar-day state, clears stale daily ledgers, evaluates multi-day streak breaks,
    /// publishes an updated App Group widget snapshot, and consumes any queued Control/Widget deep link (`X-P1-9`).
    public func handleSceneDidBecomeActive(
        now: Date = .now,
        calendar: Calendar = .current
    ) async {
        if !hasLoadedInitialProgress {
            await loadInitialDataIfNeeded()
        }

        let todayKey = Self.dayKey(for: now, calendar: calendar)
        let hadStaleLedger = dailyReviewLedger != nil && dailyReviewLedger?.dayKey != todayKey
        let didRollOverDay = todayKey != currentCalendarDayKey || hadStaleLedger
        currentCalendarDayKey = todayKey

        var didMutateProgress = false
        if hadStaleLedger {
            dailyReviewLedger = nil
            didMutateProgress = true
        }

        if streakDays > 0 && !learnerProfile.isGoalPaused && learnerProfile.pausedSince == nil {
            let missedDays = PandaStreakMood.missedDays(from: lastStudyDayKey, at: now, calendar: calendar)
            if missedDays >= 2 {
                let outcome = FSRSShieldOutcome.evaluate(
                    streakDays: streakDays,
                    lastStudyDayKey: lastStudyDayKey,
                    freezeShields: freezeShields,
                    weekendSnoozeEnabled: weekendShieldSnooze,
                    now: now,
                    calendar: calendar
                )
                if !outcome.preservedStreak {
                    previousStreakBeforeBreak = max(previousStreakBeforeBreak, streakDays)
                    streakDays = 0
                    didMutateProgress = true
                }
            }
        }

        if didMutateProgress {
            await persistAndSync(now: now, forceWidgetReload: true)
        } else if let snapshotBridge {
            _ = await snapshotBridge.publish(makeWidgetSnapshot(now: now), forceReload: didRollOverDay)
        }

        if let pendingURL = SharedWidgetSnapshotStore.consumePendingDeepLink() {
            _ = handleDeepLink(pendingURL)
        }
        consumePendingDeepLinkIfReady()
    }
}
