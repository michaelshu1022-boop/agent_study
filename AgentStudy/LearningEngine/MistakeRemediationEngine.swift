import Foundation

/// Fresh 3-option transfer check presented during the 4-stage mistake remediation loop.
public struct RemediationVerificationPrompt: Hashable, Identifiable, Sendable {
    public let id: String
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let explanation: String

    public init(id: String, prompt: String, options: [String], correctIndex: Int, explanation: String) {
        self.id = id
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
    }
}

/// Complete 4-stage mistake remediation payload linking a failed attempt to review scheduling.
public struct MistakeRemediationCase: Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let chapterID: String
    public let chapterCode: String
    public let lessonTitle: String
    public let knowledgePointTitle: String
    public let errorReason: String
    public let engineeringImpact: String
    public let coreTakeaway: String
    public let verificationPrompt: RemediationVerificationPrompt
    public let fsrsCardID: String
    public let vaultCardNumber: Int

    public init(
        id: String, pillar: PillarID, chapterID: String, chapterCode: String,
        lessonTitle: String, knowledgePointTitle: String, errorReason: String,
        engineeringImpact: String, coreTakeaway: String,
        verificationPrompt: RemediationVerificationPrompt, fsrsCardID: String, vaultCardNumber: Int
    ) {
        self.id = id
        self.pillar = pillar
        self.chapterID = chapterID
        self.chapterCode = chapterCode
        self.lessonTitle = lessonTitle
        self.knowledgePointTitle = knowledgePointTitle
        self.errorReason = errorReason
        self.engineeringImpact = engineeringImpact
        self.coreTakeaway = coreTakeaway
        self.verificationPrompt = verificationPrompt
        self.fsrsCardID = fsrsCardID
        self.vaultCardNumber = vaultCardNumber
    }
}

/// Pure deterministic engine building transfer verification checks and FSRS remediation states.
public enum MistakeRemediationEngine: Sendable {
    public static func buildCase(
        lesson: MicroLesson,
        evaluation: AttemptEvaluationResult,
        bundledFlashcards: [FlashcardItem]
    ) -> MistakeRemediationCase {
        let matchedFlashcard = bundledFlashcards.first {
            $0.pillar == lesson.pillar && $0.chapterCode == lesson.code
        }
        let resolvedFSRSCardID = matchedFlashcard?.id ?? lesson.fsrsSeed.cardId
        let verification = buildVerificationPrompt(
            lesson: lesson, evaluation: evaluation, bundledFlashcards: bundledFlashcards
        )

        return MistakeRemediationCase(
            id: "rem-\(lesson.id)-\(evaluation.id)",
            pillar: lesson.pillar,
            chapterID: lesson.id,
            chapterCode: lesson.code,
            lessonTitle: lesson.title,
            knowledgePointTitle: lesson.vaultCard.title,
            errorReason: lesson.challenge.coaching.whatHit,
            engineeringImpact: lesson.challenge.coaching.prodBlast,
            coreTakeaway: lesson.challenge.coaching.mantra,
            verificationPrompt: verification,
            fsrsCardID: resolvedFSRSCardID,
            vaultCardNumber: lesson.vaultCard.number
        )
    }

    /// Schedules the remediated concept directly into today's FSRS queue so it surfaces immediately.
    public static func scheduleReviewState(
        cardID: String,
        current: FSRSCardState?,
        passedVerification: Bool,
        now: Date = .now
    ) -> FSRSCardState {
        let nextLapses = (current?.lapses ?? 0) + 1
        if passedVerification {
            return FSRSCardState(
                cardID: cardID, stabilityDays: 1.0, intervalDays: 1,
                repetitions: max(1, current?.repetitions ?? 0), lapses: nextLapses,
                dueAt: now, lastReviewedAt: now, needsLessonReview: false
            )
        }
        return FSRSCardState(
            cardID: cardID, stabilityDays: 0.4, intervalDays: 0,
            repetitions: 0, lapses: nextLapses,
            dueAt: now, lastReviewedAt: now, needsLessonReview: true
        )
    }

    private static func buildVerificationPrompt(
        lesson: MicroLesson,
        evaluation: AttemptEvaluationResult,
        bundledFlashcards _: [FlashcardItem]
    ) -> RemediationVerificationPrompt {
        let seedKey = "\(lesson.id)|\(evaluation.id)|\(lesson.fsrsSeed.cardId)"
        let promptText = "围绕「\(lesson.vaultCard.title)」，以下哪项工程落地做法最可靠？"
        let checklistFirst = lesson.vaultCard.productionChecklist.first?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let correctAnswer: String = if let checklistFirst, !checklistFirst.isEmpty {
            checklistFirst
        } else {
            lesson.vaultCard.oneLineMantra.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let coachingMantra = lesson.challenge.coaching.mantra.trimmingCharacters(in: .whitespacesAndNewlines)
        let explanation = coachingMantra.isEmpty ? lesson.vaultCard.oneLineMantra : coachingMantra

        let authoredDistractors = normalizedUniqueDistractors(
            from: lesson.challenge.remediationDistractors,
            excluding: correctAnswer
        )
        let distractors: (String, String) = if authoredDistractors.count >= 2 {
            (authoredDistractors[0], authoredDistractors[1])
        } else {
            fallbackDistractors(existing: authoredDistractors, excluding: correctAnswer)
        }

        let (arranged, correctIdx) = arrangeThreeOptions(
            correct: correctAnswer, distractorA: distractors.0, distractorB: distractors.1, seedKey: seedKey
        )
        return RemediationVerificationPrompt(
            id: "verify-\(lesson.id)-transfer", prompt: promptText,
            options: arranged, correctIndex: correctIdx, explanation: explanation
        )
    }

    private static func normalizedUniqueDistractors(
        from raw: [String]?,
        excluding correctAnswer: String
    ) -> [String] {
        guard let raw else { return [] }
        var result: [String] = []
        for entry in raw {
            let trimmed = entry.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed != correctAnswer, !result.contains(trimmed) else { continue }
            result.append(trimmed)
        }
        return result
    }

    private static func fallbackDistractors(
        existing: [String],
        excluding correctAnswer: String
    ) -> (String, String) {
        var pool = existing
        let fallbacks = [
            "跳过契约字段与边界校验，直接依赖模型在多轮对话中自行纠正",
            "仅在系统提示词末尾补充口头提醒，不做程序级隔离与状态检查"
        ]
        for fallback in fallbacks where pool.count < 2 && fallback != correctAnswer && !pool.contains(fallback) {
            pool.append(fallback)
        }
        while pool.count < 2 {
            pool.append("沿用默认宽松配置直接放行，留待线上出现异常后再手工介入")
        }
        return (pool[0], pool[1])
    }

    private static func arrangeThreeOptions(
        correct: String, distractorA: String, distractorB: String, seedKey: String
    ) -> ([String], Int) {
        let hash = fnv1a64(seedKey)
        let targetIndex = Int(hash % 3)
        let first = ((hash >> 3) & 1) == 1 ? distractorB : distractorA
        let second = ((hash >> 3) & 1) == 1 ? distractorA : distractorB
        switch targetIndex {
        case 0: return ([correct, first, second], 0)
        case 1: return ([first, correct, second], 1)
        default: return ([first, second, correct], 2)
        }
    }

    private static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return hash
    }
}
