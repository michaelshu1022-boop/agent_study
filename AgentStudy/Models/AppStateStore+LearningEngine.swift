import Foundation

/// LearningEngine integration layer hoisted as a sibling extension so `AppStateStore.swift`
/// stays compact while exposing deterministic daily planning, recommendations, diagnostics,
/// attempt mastery evolution, and closed-loop mistake remediation.
extension AppStateStore {
    internal static let maxAttemptRecordCount = 300

    /// All bundled review flashcards plus dynamically materialized remediation cards
    /// for any non-bundled `fsrs-*` lesson card currently tracked in `fsrsCardStates`.
    public var reviewableFlashcards: [FlashcardItem] {
        let bundledIDs = Set(flashcards.map(\.id))
        let extraCardIDs = fsrsCardStates.keys
            .filter { !bundledIDs.contains($0) }
            .sorted()

        guard !extraCardIDs.isEmpty else { return flashcards }

        let vaultByChapterID = Dictionary(
            uniqueKeysWithValues: vaultCards.map { ($0.chapterID, $0) }
        )
        let chapterByID = Dictionary(
            uniqueKeysWithValues: (manifest?.worlds ?? []).flatMap(\.chapters).map { ($0.id, $0) }
        )

        var combined = flashcards
        combined.reserveCapacity(flashcards.count + extraCardIDs.count)

        for cardID in extraCardIDs {
            if let synthesized = synthesizeRemediationCard(
                for: cardID,
                vaultByChapterID: vaultByChapterID,
                chapterByID: chapterByID
            ) {
                combined.append(synthesized)
            }
        }
        return combined
    }

    public var dailyLearningPlanInput: DailyLearningPlanInput {
        DailyLearningPlanInput(
            manifest: manifest,
            flashcards: reviewableFlashcards,
            profile: learnerProfile,
            activePillar: activePillar,
            completedChapterIDs: completedChapterIDs,
            masteredCardNumbers: masteredCardNumbers,
            masteryStates: skillMasteryStates,
            fsrsCardStates: fsrsCardStates,
            dailyReviewLedger: dailyReviewLedger,
            attemptRecords: attemptRecords,
            skippedUnitPillars: skippedUnitPillars,
            unitExamScores: unitExamScores,
            now: .now,
            calendar: .current
        )
    }

    public var dailyLearningPlan: DailyLearningPlan {
        DailyLearningPlanEngine().buildPlan(from: dailyLearningPlanInput)
    }

    public var learningRecommendations: [LearningRecommendation] {
        LearningRecommendationEngine().recommendNextActions(from: dailyLearningPlanInput)
    }

    public var pillarMasterySummaries: [PillarMasterySummary] {
        LearningRecommendationEngine().summarizePillarMastery(from: dailyLearningPlanInput)
    }

    public func updateDailyPace(_ pace: DailyPaceOption) async {
        guard learnerProfile.dailyPace != pace else { return }
        let now = Date.now
        learnerProfile.dailyPace = pace
        learnerProfile.updatedAt = now
        await persistAndSync(now: now, forceWidgetReload: true)
    }

    public func setGoalPaused(_ paused: Bool) async {
        guard learnerProfile.isGoalPaused != paused else { return }
        let now = Date.now
        if !paused && learnerProfile.pausedSince != nil {
            bridgePausedStreakOnResume(resumedAt: now)
        }
        learnerProfile.isGoalPaused = paused
        learnerProfile.pausedSince = paused ? now : nil
        learnerProfile.updatedAt = now
        await persistAndSync(now: now, forceWidgetReload: true)
    }

    public func applyDiagnosticOutcome(_ outcome: DiagnosticOutcome) async {
        let now = Date.now
        learnerProfile.experienceLevel = outcome.level
        learnerProfile.hasCompletedOnboardingDiagnostic = true
        learnerProfile.hasSkippedOnboardingDiagnostic = false
        learnerProfile.diagnosticCompletedAt = now
        learnerProfile.diagnosticScoreByPillar = outcome.scoreByPillar
        learnerProfile.preferredFocusPillar = outcome.recommendedPillar
        learnerProfile.updatedAt = now
        skippedUnitPillars.formUnion(outcome.suggestedSkippedPillars)
        selectPillar(outcome.recommendedPillar)
        setPath([], for: .pathMap)
        selectTab(.pathMap)
        await persistAndSync(now: now, forceWidgetReload: true)
        consumePendingDeepLinkIfReady()
    }

    public func skipOnboardingDiagnostic() async {
        let now = Date.now
        learnerProfile.hasSkippedOnboardingDiagnostic = true
        learnerProfile.updatedAt = now
        setPath([], for: .pathMap)
        selectTab(.pathMap)
        await persistAndSync(now: now, forceWidgetReload: false)
        consumePendingDeepLinkIfReady()
    }

    public func recordLearningAttempt(_ attempt: LearningAttemptRecord) async {
        applyLearningAttempt(attempt)
        await persistAndSync(now: attempt.timestamp, forceWidgetReload: false)
    }

    public func enqueueMistakeRemediation(
        for remediationCase: MistakeRemediationCase,
        passedVerification: Bool,
        now: Date = .now
    ) async {
        fsrsCardStates[remediationCase.fsrsCardID] = MistakeRemediationEngine.scheduleReviewState(
            cardID: remediationCase.fsrsCardID,
            current: fsrsCardStates[remediationCase.fsrsCardID],
            passedVerification: passedVerification,
            now: now
        )

        let todayKey = Self.dayKey(for: now)
        if var ledger = dailyReviewLedger, ledger.dayKey == todayKey {
            ledger.completedFlashcardIDs.remove(remediationCase.fsrsCardID)
            dailyReviewLedger = ledger
        }

        let objectiveID = LearningObjectiveCatalogBuilder.objectiveID(forChapterID: remediationCase.chapterID)
        let alreadyRecorded = attemptRecords.last.map {
            $0.objectiveID == objectiveID
                && $0.source == .remediationCheck
                && abs($0.timestamp.timeIntervalSince(now)) < 5
        } ?? false

        if !alreadyRecorded {
            let remediationAttempt = LearningAttemptRecord(
                id: "remediation-\(remediationCase.id)-\(UUID().uuidString)",
                timestamp: now,
                pillar: remediationCase.pillar,
                chapterID: remediationCase.chapterID,
                objectiveID: objectiveID,
                source: .remediationCheck,
                isCorrect: passedVerification,
                matchedCount: passedVerification ? 1 : 0,
                expectedCount: 1,
                mistakeTag: passedVerification ? nil : "remediation-retry"
            )
            applyLearningAttempt(remediationAttempt)
        }

        await persistAndSync(now: now, forceWidgetReload: true)
    }

    public var dailyReviewCap: Int {
        DailyReviewLedger.maxDailyFlashcards
    }

    public func effectiveDailyReviewCap(overdueCount: Int) -> Int {
        FSRSSchedulerService.adaptiveDailyCap(
            baseCap: dailyReviewCap,
            dailyPaceMinutes: learnerProfile.dailyPace.rawValue,
            overdueCount: overdueCount
        )
    }

    public func isPillarUnlocked(_ pillar: PillarID) -> Bool {
        LearningRecommendationEngine().isPillarUnlocked(pillar, input: dailyLearningPlanInput)
    }

    public func loadWorldDocument(for pillar: PillarID) async throws -> WorldCurriculumDocument {
        try await dataService.loadWorld(pillar)
    }

    public func recordUnitExamOutcome(_ outcome: UnitExamOutcome, now: Date = .now) async {
        let clampedScore = min(100, max(0, outcome.scorePercentage))
        if outcome.mode == .unitMastery || outcome.passed {
            unitExamScores[outcome.pillar] = max(unitExamScores[outcome.pillar] ?? 0, clampedScore)
        }

        let unitChapters = manifest?.worlds.first(where: { $0.id == outcome.pillar })?.chapters ?? []
        let missedChapterSet = Set(outcome.missedChapterIDs)

        if !unitChapters.isEmpty && outcome.totalCount > 0 {
            for chapter in unitChapters {
                let isMissed = missedChapterSet.contains(chapter.id)
                let objectiveID = LearningObjectiveCatalogBuilder.objectiveID(forChapterID: chapter.id)
                let chapterAttempt = LearningAttemptRecord(
                    id: "exam-\(outcome.pillar.rawValue)-\(chapter.id)-\(UUID().uuidString)",
                    timestamp: now, pillar: outcome.pillar, chapterID: chapter.id, objectiveID: objectiveID,
                    source: .unitExam, isCorrect: !isMissed,
                    matchedCount: isMissed ? 0 : 1, expectedCount: 1,
                    mistakeTag: isMissed ? "unit-exam-missed" : nil
                )
                skillMasteryStates[objectiveID] = SkillMasteryState.evolved(
                    current: skillMasteryStates[objectiveID], attempt: chapterAttempt
                )
            }
        }

        let summaryAttempt = LearningAttemptRecord(
            id: "unit-exam-\(outcome.pillar.rawValue)-\(outcome.mode.rawValue)-\(UUID().uuidString)",
            timestamp: now, pillar: outcome.pillar, chapterID: nil,
            objectiveID: "obj-unit-\(outcome.pillar.rawValue)", source: .unitExam,
            isCorrect: outcome.passed, matchedCount: outcome.correctCount,
            expectedCount: max(1, outcome.totalCount),
            mistakeTag: outcome.passed ? nil : "unit-exam-below-threshold"
        )
        attemptRecords.append(summaryAttempt)
        if attemptRecords.count > Self.maxAttemptRecordCount {
            attemptRecords.removeFirst(attemptRecords.count - Self.maxAttemptRecordCount)
        }

        if outcome.mode == .skipPlacement && outcome.passed {
            skippedUnitPillars.insert(outcome.pillar)
            if activePillar == outcome.pillar,
               let nextPillar = nextUnlockedPillar(after: outcome.pillar) {
                selectPillar(nextPillar)
            }
        }
        if outcome.passed { advanceStreak(completedAt: now, calendar: .current) }
        await persistAndSync(now: now, forceWidgetReload: true)
    }

    public func openFlashcardReview(focusWeakPoints: Bool = false) {
        isCommandPalettePresented = false
        pendingPracticeLabID = nil
        selectedPracticeSegment = .flashcardReview
        pendingPracticeWorkspaceSegment = .flashcardReview
        pendingPracticeWorkspaceRequestID = UUID()
        pendingReviewStartsWeakDrill = focusWeakPoints
        setPath([], for: .practiceLab)
        selectTab(.practiceLab)
    }

    private func nextUnlockedPillar(after pillar: PillarID) -> PillarID? {
        let nextIndex = pillar.learningOrderIndex + 1
        guard nextIndex < PillarID.learningOrder.count else { return nil }
        for index in nextIndex..<PillarID.learningOrder.count {
            let candidate = PillarID.learningOrder[index]
            if isPillarUnlocked(candidate) {
                return candidate
            }
        }
        return nil
    }

    internal func applyLearningAttempt(_ attempt: LearningAttemptRecord) {
        skillMasteryStates[attempt.objectiveID] = SkillMasteryState.evolved(
            current: skillMasteryStates[attempt.objectiveID],
            attempt: attempt
        )
        attemptRecords.append(attempt)
        if attemptRecords.count > Self.maxAttemptRecordCount {
            attemptRecords.removeFirst(attemptRecords.count - Self.maxAttemptRecordCount)
        }
    }

    private func synthesizeRemediationCard(
        for cardID: String,
        vaultByChapterID: [String: VaultCardCatalogEntry],
        chapterByID: [String: ChapterIndexEntry]
    ) -> FlashcardItem? {
        let derivedChapterID = cardID.hasPrefix("fsrs-")
            ? "ch-\(cardID.dropFirst(5))"
            : cardID

        if let entry = vaultByChapterID[derivedChapterID] {
            return FlashcardItem(
                id: cardID,
                pillar: entry.pillar,
                chapterCode: entry.chapterCode,
                prompt: "回顾「\(entry.card.title)」：生产实践中最核心的原则是什么？",
                takeaway: entry.card.oneLineMantra,
                protocolHint: entry.card.plainSummary
            )
        }

        if let chapter = chapterByID[derivedChapterID] {
            return FlashcardItem(
                id: cardID,
                pillar: chapter.pillar,
                chapterCode: chapter.code,
                prompt: "回顾第 \(chapter.code) 课「\(chapter.title)」的关键工程要点",
                takeaway: chapter.vaultCardTitle,
                protocolHint: chapter.pillar.conciseSummary
            )
        }

        return nil
    }

    public func makeWidgetSnapshot(now: Date = .now) -> WidgetStudySnapshot {
        let nextChapter = resolveNextUncompletedChapter()
        let existing = SharedWidgetSnapshotStore.load()
        return WidgetStudySnapshot(
            updatedAt: now, activePillar: activePillar, streakDays: streakDays, freezeShields: freezeShields,
            completedChapters: completedChapterIDs.count, totalChapters: manifest?.totalChapters ?? 56,
            dueReviewCount: resolvedWidgetDueCount(now: now), activeFlashcardIndex: 0, isFlashcardFlipped: false,
            nextChapterCode: nextChapter.code, nextChapterTitle: nextChapter.title,
            totalFlashcards: max(0, flashcards.count), studioPreference: existing.studioPreference,
            lastStudyDayKey: lastStudyDayKey, lastShieldConsumedDayKey: lastShieldConsumedDayKey,
            previousStreakBeforeBreak: previousStreakBeforeBreak, weekendShieldSnooze: weekendShieldSnooze,
            previewMoodOverride: existing.previewMoodOverride
        )
    }

    internal func resolveNextUncompletedChapterEntry() -> ChapterIndexEntry? {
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
        guard let manifest else { return ("1.1", "大模型推理本质：Token、分词与计费成本") }
        if let next = resolveNextUncompletedChapterEntry() { return (next.code, next.title) }
        return ("\(manifest.totalChapters)/\(manifest.totalChapters)", "全部 7 个单元已完成")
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
}
