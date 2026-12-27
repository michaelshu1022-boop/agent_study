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
        await persistAndSync(now: now, forceWidgetReload: true)
    }

    public func skipOnboardingDiagnostic() async {
        let now = Date.now
        learnerProfile.hasSkippedOnboardingDiagnostic = true
        learnerProfile.updatedAt = now
        await persistAndSync(now: now, forceWidgetReload: false)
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

    public func openFlashcardReview() {
        selectedPracticeSegment = .flashcardReview
        setPath([], for: .practiceLab)
        selectTab(.practiceLab)
    }

    public func openChapterFromToday(_ chapter: ChapterIndexEntry) {
        selectPillar(chapter.pillar)
        setPath([.microLesson(chapter)], for: .pathMap)
        selectTab(.pathMap)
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
}
