import Foundation

/// Actionable recommendation categories spanning P7–P10 learning workflows.
public enum LearningRecommendationKind: String, Codable, Hashable, Sendable {
    case nextLesson, weakSkillRemediation, dueFlashcardBurst
    case skipUnitChallenge, unitMasteryExam, practiceLabDrill, capstoneProject
}

/// Ranked next-step recommendation with natural-language rationale and confidence score.
public struct LearningRecommendation: Hashable, Identifiable, Sendable {
    public let id: String
    public let kind: LearningRecommendationKind
    public let pillar: PillarID
    public let chapterID: String?
    public let title: String
    public let reason: String
    public let estimatedMinutes: Int
    public let confidence: Double

    public init(
        id: String, kind: LearningRecommendationKind, pillar: PillarID,
        chapterID: String? = nil, title: String, reason: String,
        estimatedMinutes: Int, confidence: Double
    ) {
        self.id = id; self.kind = kind; self.pillar = pillar; self.chapterID = chapterID
        self.title = title; self.reason = reason
        self.estimatedMinutes = max(1, estimatedMinutes)
        self.confidence = confidence.isFinite ? min(1.0, max(0.0, confidence)) : 0.5
    }
}

/// Aggregated mastery summary for one of the 7 curriculum units.
public struct PillarMasterySummary: Hashable, Identifiable, Sendable {
    public let pillar: PillarID
    public let completedLessons: Int
    public let totalLessons: Int
    public let averageMasteryScore: Double
    public let accuracyRate: Double
    public let weakChapterIDs: [String]
    public let isSkipped: Bool
    public let examPassed: Bool

    public var id: PillarID { pillar }
    public var completionFraction: Double {
        totalLessons > 0 ? min(1.0, max(0.0, Double(completedLessons) / Double(totalLessons))) : 0
    }
    public var masteryPercentage: Int {
        Int((min(1.0, max(0.0, averageMasteryScore)) * 100).rounded())
    }

    public init(
        pillar: PillarID, completedLessons: Int, totalLessons: Int,
        averageMasteryScore: Double, accuracyRate: Double, weakChapterIDs: [String],
        isSkipped: Bool = false, examPassed: Bool = false
    ) {
        self.pillar = pillar; self.completedLessons = max(0, completedLessons); self.totalLessons = max(0, totalLessons)
        self.averageMasteryScore = averageMasteryScore.isFinite ? min(1.0, max(0.0, averageMasteryScore)) : 0.0
        self.accuracyRate = accuracyRate.isFinite ? min(1.0, max(0.0, accuracyRate)) : 0.0
        self.weakChapterIDs = weakChapterIDs; self.isSkipped = isSkipped; self.examPassed = examPassed
    }
}

/// Stateless recommendation and mastery aggregation engine backing Today, PathMap, and Profile.
public struct LearningRecommendationEngine: Sendable {
    private static let examPassThreshold = 70

    public init() {}

    public func recommendNextActions(from input: DailyLearningPlanInput, limit: Int = 3) -> [LearningRecommendation] {
        guard limit > 0 else { return [] }
        let worldsByPillar = Dictionary(uniqueKeysWithValues: (input.manifest?.worlds ?? []).map { ($0.id, $0) })
        let chaptersByID = Dictionary(uniqueKeysWithValues: (input.manifest?.worlds ?? []).flatMap(\.chapters).map { ($0.id, $0) })
        var candidates: [LearningRecommendation] = []

        let nextLesson = findNextRecommendedChapter(input: input, worldsByPillar: worldsByPillar)
        let focusPillar = nextLesson?.pillar ?? resolvedDefaultPillar(input: input, worldsByPillar: worldsByPillar)

        if let next = nextLesson {
            candidates.append(LearningRecommendation(
                id: "rec-next-\(next.id)", kind: .nextLesson, pillar: next.pillar, chapterID: next.id,
                title: "继续 \(next.code) \(next.title)",
                reason: "沿「\(next.pillar.learningUnitLabel) · \(next.pillar.shortTitle)」循序推进，保持连贯理解。",
                estimatedMinutes: next.estimatedMinutes, confidence: 0.94
            ))
        }
        if let weak = weakestObjectives(from: input, limit: 1).first, weak.needsRemediation || weak.masteryScore < 0.70 {
            let chapter = weak.chapterID.flatMap { chaptersByID[$0] }
            let name = chapter.map { "\($0.code) \($0.title)" } ?? weak.pillar.shortTitle
            let reason = weak.needsRemediation
                ? "近期在该知识点答错，趁印象清晰完成一次巩固效果最好。"
                : "当前掌握度 \(Int((weak.masteryScore * 100).rounded()))%，建议再练一次。"
            candidates.append(LearningRecommendation(
                id: "rec-weak-\(weak.objectiveID)", kind: .weakSkillRemediation, pillar: weak.pillar,
                chapterID: weak.chapterID, title: "巩固薄弱点：\(name)", reason: reason,
                estimatedMinutes: chapter?.estimatedMinutes ?? 3, confidence: weak.needsRemediation ? 0.91 : 0.83
            ))
        }
        let overdue = countOverdueFlashcards(input: input)
        if overdue > 0 {
            candidates.append(LearningRecommendation(
                id: "rec-due-flashcards", kind: .dueFlashcardBurst, pillar: focusPillar,
                title: "完成 \(overdue) 张到期闪卡复习",
                reason: "卡片已到达间隔复习时间点，花几分钟回忆能显著稳固记忆。",
                estimatedMinutes: max(2, min(8, (overdue + 1) / 2)), confidence: 0.88
            ))
        }
        let summaries = summarizePillarMastery(from: input)
        if let examReady = summaries.first(where: {
            isPillarUnlocked($0.pillar, input: input) && !$0.examPassed && !$0.isSkipped
                && ($0.completedLessons >= 5 || ($0.totalLessons > 0 && $0.completedLessons >= $0.totalLessons))
        }) {
            candidates.append(LearningRecommendation(
                id: "rec-exam-\(examReady.pillar.rawValue)", kind: .unitMasteryExam, pillar: examReady.pillar,
                title: "挑战「\(examReady.pillar.shortTitle)」单元测验",
                reason: "该单元已完成 \(examReady.completedLessons)/\(examReady.totalLessons) 课，通过测验即可检验掌握度并解锁下一单元。",
                estimatedMinutes: 5, confidence: 0.86
            ))
        }
        if let skipRec = makeSkipUnitRecommendation(input: input, worldsByPillar: worldsByPillar) {
            candidates.append(skipRec)
        }
        let focusDone = (worldsByPillar[focusPillar]?.chapters ?? []).filter { input.completedChapterIDs.contains($0.id) }.count
        if focusDone >= 2 {
            candidates.append(LearningRecommendation(
                id: "rec-lab-\(focusPillar.rawValue)", kind: .practiceLabDrill, pillar: focusPillar,
                title: "进入「\(focusPillar.shortTitle)」互动实验",
                reason: "结合刚学完的课程动手演练，把协议规则转化为实际排查能力。",
                estimatedMinutes: 4, confidence: 0.76
            ))
        }
        candidates.sort { $0.confidence != $1.confidence ? $0.confidence > $1.confidence : $0.id < $1.id }
        return Array(candidates.prefix(limit))
    }

    public func summarizePillarMastery(from input: DailyLearningPlanInput) -> [PillarMasterySummary] {
        let worldsByPillar = Dictionary(uniqueKeysWithValues: (input.manifest?.worlds ?? []).map { ($0.id, $0) })
        return PillarID.learningOrder.map { pillar in
            let chapters = worldsByPillar[pillar]?.chapters ?? []
            let totalLessons = chapters.isEmpty ? 8 : chapters.count
            let completedCount = chapters.filter { input.completedChapterIDs.contains($0.id) }.count
            let isSkipped = input.skippedUnitPillars.contains(pillar)
            let examScore = input.unitExamScores[pillar] ?? 0
            let examPassed = examScore >= Self.examPassThreshold
            let diagScore = input.profile.diagnosticScoreByPillar[pillar]

            var scores: [Double] = []
            var weakPairs: [(String, Double)] = []
            for chapter in chapters {
                let objID = LearningObjectiveCatalogBuilder.objectiveID(forChapterID: chapter.id)
                let done = input.completedChapterIDs.contains(chapter.id)
                let cardDone = input.masteredCardNumbers.contains(chapter.vaultCardNumber)
                if let state = input.masteryStates[objID] {
                    scores.append(min(1.0, (done ? max(state.masteryScore, 0.72) : state.masteryScore) + (cardDone ? 0.08 : 0)))
                    if state.needsRemediation || state.consecutiveMisses > 0 || (state.attemptCount > 0 && state.masteryScore < 0.65) {
                        weakPairs.append((chapter.id, state.masteryScore))
                    }
                } else if done {
                    scores.append(cardDone ? 0.90 : 0.78)
                } else if examPassed || isSkipped {
                    scores.append(0.75)
                } else {
                    scores.append(min(0.55, (diagScore ?? 0) * 0.45))
                }
            }
            let labStates = input.masteryStates.values.filter {
                $0.pillar == pillar && $0.objectiveID.hasPrefix("obj-lab-") && $0.attemptCount > 0
            }
            for labState in labStates {
                scores.append(min(1.0, max(0.75, labState.masteryScore)))
            }
            let rawAvg = !scores.isEmpty
                ? scores.reduce(0, +) / Double(scores.count)
                : (examPassed ? Double(examScore) / 100.0 : (isSkipped ? 0.75 : (diagScore ?? 0) * 0.45))
            let finalMastery = examPassed ? max(Double(examScore) / 100.0, rawAvg) : rawAvg

            let attempts = input.attemptRecords.filter { $0.pillar == pillar }
            let accuracy: Double
            if !attempts.isEmpty {
                accuracy = Double(attempts.filter(\.isCorrect).count) / Double(attempts.count)
            } else {
                let states = input.masteryStates.values.filter { $0.pillar == pillar && $0.attemptCount > 0 }
                let totalA = states.reduce(0) { $0 + $1.attemptCount }
                accuracy = totalA > 0 ? Double(states.reduce(0) { $0 + $1.correctCount }) / Double(totalA) : 0
            }
            let weakIDs = weakPairs.sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 < $1.0 }.map(\.0)
            return PillarMasterySummary(
                pillar: pillar, completedLessons: completedCount, totalLessons: totalLessons,
                averageMasteryScore: finalMastery, accuracyRate: accuracy, weakChapterIDs: weakIDs,
                isSkipped: isSkipped, examPassed: examPassed
            )
        }
    }

    public func weakestObjectives(from input: DailyLearningPlanInput, limit: Int = 5) -> [SkillMasteryState] {
        guard limit > 0 else { return [] }
        let sorted = input.masteryStates.values
            .filter { isPillarUnlocked($0.pillar, input: input) && ($0.needsRemediation || $0.attemptCount > 0) }
            .sorted { lhs, rhs in
                if lhs.needsRemediation != rhs.needsRemediation { return lhs.needsRemediation }
                if lhs.consecutiveMisses != rhs.consecutiveMisses { return lhs.consecutiveMisses > rhs.consecutiveMisses }
                if lhs.masteryScore != rhs.masteryScore { return lhs.masteryScore < rhs.masteryScore }
                if lhs.pillar.learningOrderIndex != rhs.pillar.learningOrderIndex { return lhs.pillar.learningOrderIndex < rhs.pillar.learningOrderIndex }
                return lhs.objectiveID < rhs.objectiveID
            }
        return Array(sorted.prefix(limit))
    }

    /// Bottom-up P8 Fog-of-War unlock contract along `PillarID.learningOrder`:
    /// Index 0 (`.llmFoundations`) is always unlocked; any unit with >= 1 completed chapter, skipped, or exam >= 70
    /// is always unlocked; otherwise unlocks when predecessor `learningOrder[idx - 1]` is mastered.
    public func isPillarUnlocked(_ pillar: PillarID, input: DailyLearningPlanInput) -> Bool {
        let idx = pillar.learningOrderIndex
        if idx == 0 || input.skippedUnitPillars.contains(pillar) || (input.unitExamScores[pillar] ?? 0) >= Self.examPassThreshold { return true }
        let worldsByPillar = Dictionary(uniqueKeysWithValues: (input.manifest?.worlds ?? []).map { ($0.id, $0) })
        if (worldsByPillar[pillar]?.chapters ?? []).contains(where: { input.completedChapterIDs.contains($0.id) }) { return true }
        guard idx > 0, idx < PillarID.learningOrder.count else { return true }
        let prev = PillarID.learningOrder[idx - 1]
        if input.skippedUnitPillars.contains(prev) || (input.unitExamScores[prev] ?? 0) >= Self.examPassThreshold { return true }
        let prevChapters = worldsByPillar[prev]?.chapters ?? []
        return !prevChapters.isEmpty && prevChapters.allSatisfy { input.completedChapterIDs.contains($0.id) }
    }

    private func makeSkipUnitRecommendation(input: DailyLearningPlanInput, worldsByPillar: [PillarID: WorldSummary]) -> LearningRecommendation? {
        let strongAccuracy = input.attemptRecords.count >= 4
            && Double(input.attemptRecords.filter(\.isCorrect).count) / Double(input.attemptRecords.count) >= 0.85
        for pillar in PillarID.learningOrder {
            let done = (worldsByPillar[pillar]?.chapters ?? []).filter { input.completedChapterIDs.contains($0.id) }.count
            let cleared = input.skippedUnitPillars.contains(pillar) || (input.unitExamScores[pillar] ?? 0) >= Self.examPassThreshold
            guard done == 0 && !cleared else { continue }
            if (input.profile.diagnosticScoreByPillar[pillar] ?? 0) >= 0.8 {
                return LearningRecommendation(
                    id: "rec-skip-\(pillar.rawValue)", kind: .skipUnitChallenge, pillar: pillar,
                    title: "跳过已熟悉单元：\(pillar.shortTitle)",
                    reason: "诊断显示你对这部分基础较稳，可直接通过跳级测验解锁后续内容。",
                    estimatedMinutes: 4, confidence: 0.82
                )
            }
            if strongAccuracy && !isPillarUnlocked(pillar, input: input) {
                return LearningRecommendation(
                    id: "rec-skip-\(pillar.rawValue)", kind: .skipUnitChallenge, pillar: pillar,
                    title: "跳级解锁：\(pillar.shortTitle)",
                    reason: "近期答题准确率较高，如已熟悉该主题，可通过跳级测验直接开启。",
                    estimatedMinutes: 4, confidence: 0.79
                )
            }
        }
        return nil
    }

    private func findNextRecommendedChapter(input: DailyLearningPlanInput, worldsByPillar: [PillarID: WorldSummary]) -> ChapterIndexEntry? {
        var order: [PillarID] = []
        if let preferred = input.profile.preferredFocusPillar { order.append(preferred) }
        if shouldUseActivePillar(input: input, worldsByPillar: worldsByPillar), !order.contains(input.activePillar) {
            order.append(input.activePillar)
        }
        for pillar in PillarID.learningOrder where !order.contains(pillar) { order.append(pillar) }
        for pillar in order where isPillarUnlocked(pillar, input: input) && !input.skippedUnitPillars.contains(pillar) {
            if let ch = worldsByPillar[pillar]?.chapters.first(where: { !input.completedChapterIDs.contains($0.id) }) { return ch }
        }
        return nil
    }

    private func resolvedDefaultPillar(input: DailyLearningPlanInput, worldsByPillar: [PillarID: WorldSummary]) -> PillarID {
        if let preferred = input.profile.preferredFocusPillar { return preferred }
        return shouldUseActivePillar(input: input, worldsByPillar: worldsByPillar)
            ? input.activePillar
            : (PillarID.learningOrder.first ?? input.activePillar)
    }

    private func shouldUseActivePillar(input: DailyLearningPlanInput, worldsByPillar: [PillarID: WorldSummary]) -> Bool {
        let activeDone = (worldsByPillar[input.activePillar]?.chapters ?? []).contains { input.completedChapterIDs.contains($0.id) }
        return activeDone || input.activePillar != .llmFoundations || !input.completedChapterIDs.isEmpty
    }

    private func countOverdueFlashcards(input: DailyLearningPlanInput) -> Int {
        let dayKey = FSRSShieldOutcome.formatDayKey(for: input.now, calendar: input.calendar)
        let doneToday = (input.dailyReviewLedger?.dayKey == dayKey) ? (input.dailyReviewLedger?.completedFlashcardIDs ?? []) : []
        return input.fsrsCardStates.reduce(0) { total, pair in
            total + (!doneToday.contains(pair.key) && pair.value.isDue(at: input.now) ? 1 : 0)
        }
    }
}
