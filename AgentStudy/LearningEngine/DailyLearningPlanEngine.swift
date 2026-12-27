import Foundation

/// Immutable snapshot of learner progress and curriculum state fed into LearningEngine planners.
public struct DailyLearningPlanInput: Sendable {
    public let manifest: CurriculumManifest?
    public let flashcards: [FlashcardItem]
    public let profile: LearnerProfile
    public let activePillar: PillarID
    public let completedChapterIDs: Set<String>
    public let masteredCardNumbers: Set<Int>
    public let masteryStates: [String: SkillMasteryState]
    public let fsrsCardStates: [String: FSRSCardState]
    public let dailyReviewLedger: DailyReviewLedger?
    public let attemptRecords: [LearningAttemptRecord]
    public let skippedUnitPillars: Set<PillarID>
    public let unitExamScores: [PillarID: Int]
    public let now: Date
    public let calendar: Calendar

    public init(
        manifest: CurriculumManifest?, flashcards: [FlashcardItem], profile: LearnerProfile,
        activePillar: PillarID, completedChapterIDs: Set<String>, masteredCardNumbers: Set<Int>,
        masteryStates: [String: SkillMasteryState], fsrsCardStates: [String: FSRSCardState],
        dailyReviewLedger: DailyReviewLedger?, attemptRecords: [LearningAttemptRecord],
        skippedUnitPillars: Set<PillarID> = [], unitExamScores: [PillarID: Int] = [:],
        now: Date = .now, calendar: Calendar = .current
    ) {
        self.manifest = manifest; self.flashcards = flashcards; self.profile = profile
        self.activePillar = activePillar; self.completedChapterIDs = completedChapterIDs
        self.masteredCardNumbers = masteredCardNumbers; self.masteryStates = masteryStates
        self.fsrsCardStates = fsrsCardStates; self.dailyReviewLedger = dailyReviewLedger
        self.attemptRecords = attemptRecords; self.skippedUnitPillars = skippedUnitPillars
        self.unitExamScores = unitExamScores; self.now = now; self.calendar = calendar
    }
}

/// Action category for a single planned item on the Today screen.
public enum DailyTaskKind: String, CaseIterable, Codable, Hashable, Sendable {
    case continueLesson, dueReview, weakPointRemediation, unitMilestoneExam, placementDiagnostic
}

/// Actionable daily task rendered as the hero CTA or one of at most two secondary rows.
public struct DailyPlanTask: Hashable, Identifiable, Sendable {
    public let id: String
    public let kind: DailyTaskKind
    public let pillar: PillarID
    public let chapterID: String?
    public let chapterCode: String?
    public let title: String
    public let subtitle: String
    public let badgeLabel: String
    public let estimatedMinutes: Int
    public let isCompleted: Bool
    public let priorityScore: Double

    public init(
        id: String, kind: DailyTaskKind, pillar: PillarID, chapterID: String? = nil,
        chapterCode: String? = nil, title: String, subtitle: String, badgeLabel: String,
        estimatedMinutes: Int, isCompleted: Bool = false, priorityScore: Double
    ) {
        self.id = id; self.kind = kind; self.pillar = pillar; self.chapterID = chapterID
        self.chapterCode = chapterCode; self.title = title; self.subtitle = subtitle
        self.badgeLabel = badgeLabel; self.estimatedMinutes = max(1, estimatedMinutes)
        self.isCompleted = isCompleted; self.priorityScore = priorityScore
    }
}

/// Single-focus daily study plan consumed by the Duolingo-minimal Today screen.
public struct DailyLearningPlan: Hashable, Sendable {
    public let dayKey: String
    public let pace: DailyPaceOption
    public let isGoalPaused: Bool
    public let primaryTask: DailyPlanTask?
    public let secondaryTasks: [DailyPlanTask]
    public let completedMinutesToday: Int
    public let targetMinutes: Int
    public let dueReviewCount: Int
    public let weakObjectiveCount: Int

    public var completionFraction: Double {
        targetMinutes > 0 ? min(1.0, max(0.0, Double(completedMinutesToday) / Double(targetMinutes))) : 0
    }
    public var isDailyTargetMet: Bool { !isGoalPaused && targetMinutes > 0 && completedMinutesToday >= targetMinutes }

    public init(
        dayKey: String, pace: DailyPaceOption, isGoalPaused: Bool,
        primaryTask: DailyPlanTask?, secondaryTasks: [DailyPlanTask],
        completedMinutesToday: Int, targetMinutes: Int, dueReviewCount: Int, weakObjectiveCount: Int
    ) {
        self.dayKey = dayKey; self.pace = pace; self.isGoalPaused = isGoalPaused
        self.primaryTask = primaryTask; self.secondaryTasks = Array(secondaryTasks.prefix(2))
        self.completedMinutesToday = max(0, completedMinutesToday)
        self.targetMinutes = max(1, targetMinutes)
        self.dueReviewCount = max(0, dueReviewCount)
        self.weakObjectiveCount = max(0, weakObjectiveCount)
    }
}

/// Deterministic, stateless daily study planner producing 1 primary CTA + at most 2 secondary tasks.
public struct DailyLearningPlanEngine: Sendable {
    public init() {}

    public func buildPlan(from input: DailyLearningPlanInput) -> DailyLearningPlan {
        let dayKey = FSRSShieldOutcome.formatDayKey(for: input.now, calendar: input.calendar)
        let chaptersByID = Dictionary(
            uniqueKeysWithValues: (input.manifest?.worlds ?? []).flatMap(\.chapters).map { ($0.id, $0) }
        )
        let dueReviewCount = computeDueReviewCount(input: input, dayKey: dayKey)
        let weakStates = sortedWeakStates(from: input)
        let completedMinutes = computeCompletedMinutesToday(input: input, dayKey: dayKey, chaptersByID: chaptersByID)
        let nextLesson = selectNextChapter(from: input)

        let focusPillar = resolveFocusPillar(from: input, nextLesson: nextLesson)
        let reviewTask = makeDueReviewTask(dueReviewCount: dueReviewCount, pillar: focusPillar)
        let weakTask = makeWeakPointTask(
            weakest: weakStates.first, chaptersByID: chaptersByID,
            fallbackPillar: focusPillar
        )

        let primaryTask: DailyPlanTask?
        let secondaryTasks: [DailyPlanTask]
        let pausedCopy = "已暂停每日目标 · 随时按自己节奏学"

        if let chapter = nextLesson {
            primaryTask = makeContinueLessonTask(
                chapter: chapter, hasStarted: !input.completedChapterIDs.isEmpty, isPaused: input.profile.isGoalPaused
            )
            secondaryTasks = [reviewTask, weakTask]
        } else if dueReviewCount > 0 {
            primaryTask = DailyPlanTask(
                id: "primary-\(reviewTask.id)", kind: .dueReview, pillar: reviewTask.pillar,
                title: "完成今日闪卡复习（\(dueReviewCount) 张）",
                subtitle: input.profile.isGoalPaused ? pausedCopy : "全部微课已完成，用间隔复习保持熟练度",
                badgeLabel: input.profile.isGoalPaused ? "自由复习" : "今日核心",
                estimatedMinutes: reviewTask.estimatedMinutes, isCompleted: false, priorityScore: 100
            )
            secondaryTasks = [weakTask]
        } else if let weakest = weakStates.first {
            primaryTask = makeWeakPointTask(weakest: weakest, chaptersByID: chaptersByID, fallbackPillar: focusPillar)
            secondaryTasks = [reviewTask]
        } else {
            primaryTask = DailyPlanTask(
                id: "primary-all-clear-\(dayKey)", kind: .dueReview, pillar: focusPillar,
                title: "今日主线任务已全部完成",
                subtitle: input.profile.isGoalPaused ? pausedCopy : "可进入练习巩固闪卡，或在笔记中整理要点",
                badgeLabel: "已达成", estimatedMinutes: 3, isCompleted: true, priorityScore: 60
            )
            secondaryTasks = [reviewTask, weakTask]
        }

        return DailyLearningPlan(
            dayKey: dayKey, pace: input.profile.dailyPace, isGoalPaused: input.profile.isGoalPaused,
            primaryTask: primaryTask, secondaryTasks: Array(secondaryTasks.prefix(2)),
            completedMinutesToday: completedMinutes, targetMinutes: input.profile.dailyPace.rawValue,
            dueReviewCount: dueReviewCount, weakObjectiveCount: weakStates.count
        )
    }

    private func selectNextChapter(from input: DailyLearningPlanInput) -> ChapterIndexEntry? {
        guard let manifest = input.manifest else { return nil }
        let worldsByPillar = Dictionary(uniqueKeysWithValues: manifest.worlds.map { ($0.id, $0) })
        let recommendationEngine = LearningRecommendationEngine()
        var order: [PillarID] = []
        if let pref = input.profile.preferredFocusPillar,
           recommendationEngine.isPillarUnlocked(pref, input: input),
           !input.skippedUnitPillars.contains(pref) {
            order.append(pref)
        }
        if shouldPrioritizeActivePillar(input: input, worldsByPillar: worldsByPillar),
           recommendationEngine.isPillarUnlocked(input.activePillar, input: input),
           !order.contains(input.activePillar), !input.skippedUnitPillars.contains(input.activePillar) {
            order.append(input.activePillar)
        }
        for pillar in PillarID.learningOrder where !order.contains(pillar) && recommendationEngine.isPillarUnlocked(pillar, input: input) && !input.skippedUnitPillars.contains(pillar) {
            order.append(pillar)
        }
        for pillar in PillarID.learningOrder where !order.contains(pillar) && recommendationEngine.isPillarUnlocked(pillar, input: input) {
            order.append(pillar)
        }
        for pillar in order {
            if let ch = worldsByPillar[pillar]?.chapters.first(where: { !input.completedChapterIDs.contains($0.id) }) { return ch }
        }
        return nil
    }

    private func shouldPrioritizeActivePillar(input: DailyLearningPlanInput, worldsByPillar: [PillarID: WorldSummary]) -> Bool {
        let activeChapters = worldsByPillar[input.activePillar]?.chapters ?? []
        if activeChapters.contains(where: { input.completedChapterIDs.contains($0.id) }) { return true }
        return input.activePillar != .llmFoundations || !input.completedChapterIDs.isEmpty || input.profile.hasCompletedOnboardingDiagnostic
    }

    private func resolveFocusPillar(from input: DailyLearningPlanInput, nextLesson: ChapterIndexEntry?) -> PillarID {
        if let nextLesson { return nextLesson.pillar }
        let recommendationEngine = LearningRecommendationEngine()
        if let pref = input.profile.preferredFocusPillar,
           recommendationEngine.isPillarUnlocked(pref, input: input),
           !input.skippedUnitPillars.contains(pref) {
            return pref
        }
        if recommendationEngine.isPillarUnlocked(input.activePillar, input: input),
           !input.skippedUnitPillars.contains(input.activePillar),
           (!input.completedChapterIDs.isEmpty || input.activePillar != .llmFoundations) {
            return input.activePillar
        }
        if let firstUnlocked = PillarID.learningOrder.first(where: {
            recommendationEngine.isPillarUnlocked($0, input: input) && !input.skippedUnitPillars.contains($0)
        }) {
            return firstUnlocked
        }
        return PillarID.learningOrder.first ?? input.activePillar
    }

    private func computeDueReviewCount(input: DailyLearningPlanInput, dayKey: String) -> Int {
        let activeLedger = (input.dailyReviewLedger?.dayKey == dayKey) ? input.dailyReviewLedger : nil
        let completedToday = activeLedger?.completedFlashcardIDs ?? []
        let bundledIDs = Set(input.flashcards.map(\.id))
        var scheduledDue = 0
        var unreviewedCount = 0

        for card in input.flashcards where !completedToday.contains(card.id) {
            if let state = input.fsrsCardStates[card.id] {
                if state.isDue(at: input.now) { scheduledDue += 1 }
            } else { unreviewedCount += 1 }
        }
        for (cardID, state) in input.fsrsCardStates where !bundledIDs.contains(cardID) && !completedToday.contains(cardID) {
            if state.isDue(at: input.now) && (state.needsLessonReview || state.lapses > 0) { scheduledDue += 1 }
        }
        let remainingQuota = max(0, input.profile.dailyPace.dailyReviewTarget - completedToday.count)
        return scheduledDue > 0 ? scheduledDue : min(unreviewedCount, remainingQuota)
    }

    private func sortedWeakStates(from input: DailyLearningPlanInput) -> [SkillMasteryState] {
        let recommendationEngine = LearningRecommendationEngine()
        return input.masteryStates.values
            .filter {
                recommendationEngine.isPillarUnlocked($0.pillar, input: input)
                    && ($0.needsRemediation || $0.consecutiveMisses > 0 || ($0.attemptCount > 0 && $0.masteryScore < 0.70))
            }
            .sorted { lhs, rhs in
                if lhs.needsRemediation != rhs.needsRemediation { return lhs.needsRemediation }
                if lhs.consecutiveMisses != rhs.consecutiveMisses { return lhs.consecutiveMisses > rhs.consecutiveMisses }
                if lhs.masteryScore != rhs.masteryScore { return lhs.masteryScore < rhs.masteryScore }
                if lhs.pillar.learningOrderIndex != rhs.pillar.learningOrderIndex { return lhs.pillar.learningOrderIndex < rhs.pillar.learningOrderIndex }
                return lhs.objectiveID < rhs.objectiveID
            }
    }

    private func computeCompletedMinutesToday(
        input: DailyLearningPlanInput, dayKey: String, chaptersByID: [String: ChapterIndexEntry]
    ) -> Int {
        let activeLedger = (input.dailyReviewLedger?.dayKey == dayKey) ? input.dailyReviewLedger : nil
        var minutes = (activeLedger?.completedFlashcardIDs.count ?? 0) + (activeLedger?.completedDrillCount ?? 0) * 3
        var creditedChapters: Set<String> = []
        for record in input.attemptRecords where FSRSShieldOutcome.formatDayKey(for: record.timestamp, calendar: input.calendar) == dayKey {
            switch record.source {
            case .lessonChallenge, .unitExam:
                if let cid = record.chapterID, creditedChapters.insert(cid).inserted {
                    minutes += chaptersByID[cid]?.estimatedMinutes ?? 4
                } else if record.chapterID == nil { minutes += 3 }
            case .interactiveLab: minutes += 3
            case .quickCheck, .remediationCheck, .placementDiagnostic: minutes += 1
            case .flashcardReview: break
            }
        }
        return minutes
    }

    private func makeContinueLessonTask(chapter: ChapterIndexEntry, hasStarted: Bool, isPaused: Bool) -> DailyPlanTask {
        DailyPlanTask(
            id: "lesson-\(chapter.id)", kind: .continueLesson, pillar: chapter.pillar,
            chapterID: chapter.id, chapterCode: chapter.code,
            title: "\(hasStarted ? "继续学习" : "开始学习")：\(chapter.code) \(chapter.title)",
            subtitle: isPaused ? "已暂停每日目标 · 随时按自己节奏学" : "\(chapter.pillar.shortTitle) · 约 \(chapter.estimatedMinutes) 分钟",
            badgeLabel: isPaused ? "自由节奏" : "\(chapter.pillar.learningUnitLabel) · 今日核心",
            estimatedMinutes: chapter.estimatedMinutes, isCompleted: false, priorityScore: 100
        )
    }

    private func makeDueReviewTask(dueReviewCount: Int, pillar: PillarID) -> DailyPlanTask {
        guard dueReviewCount > 0 else {
            return DailyPlanTask(
                id: "due-review-complete", kind: .dueReview, pillar: pillar,
                title: "今日闪卡已完成", subtitle: "保持轻松节奏，随时可继续加练",
                badgeLabel: "已完成", estimatedMinutes: 2, isCompleted: true, priorityScore: 40
            )
        }
        return DailyPlanTask(
            id: "due-review-\(dueReviewCount)", kind: .dueReview, pillar: pillar,
            title: "到期复习 · \(dueReviewCount) 张闪卡", subtitle: "按间隔复习巩固关键概念与避坑要点",
            badgeLabel: "复习", estimatedMinutes: max(2, (dueReviewCount + 1) / 2), isCompleted: false, priorityScore: 85
        )
    }

    private func makeWeakPointTask(
        weakest: SkillMasteryState?, chaptersByID: [String: ChapterIndexEntry], fallbackPillar: PillarID
    ) -> DailyPlanTask {
        guard let weakest else {
            return DailyPlanTask(
                id: "weak-lab-\(fallbackPillar.rawValue)", kind: .weakPointRemediation, pillar: fallbackPillar,
                title: "动手巩固 · \(fallbackPillar.shortTitle)", subtitle: "当前无错题积压，可通过互动实验加深理解",
                badgeLabel: "推荐", estimatedMinutes: 4, isCompleted: false, priorityScore: 55
            )
        }
        let chapter = weakest.chapterID.flatMap { chaptersByID[$0] }
        let targetName = chapter.map { "\($0.code) \($0.title)" } ?? weakest.pillar.shortTitle
        let percent = Int((weakest.masteryScore * 100).rounded())
        return DailyPlanTask(
            id: "weak-\(weakest.objectiveID)", kind: .weakPointRemediation, pillar: weakest.pillar,
            chapterID: weakest.chapterID, chapterCode: chapter?.code,
            title: "薄弱点巩固 · \(targetName)", subtitle: "当前掌握度 \(percent)% · 建议完成一次针对性复习",
            badgeLabel: weakest.needsRemediation ? "待补救" : "巩固",
            estimatedMinutes: chapter?.estimatedMinutes ?? 3, isCompleted: false,
            priorityScore: weakest.needsRemediation ? 90 : 75
        )
    }
}
