import Foundation

/// Assessment mode for unit-level skip placement and comprehensive mastery exams.
public enum UnitExamMode: String, Codable, Hashable, Sendable {
    case skipPlacement
    case unitMastery

    public var title: String {
        switch self {
        case .skipPlacement: "跳级测验"
        case .unitMastery: "单元综合测验"
        }
    }

    public var subtitle: String {
        switch self {
        case .skipPlacement: "答对率达 80% 即可跳过本单元，直接进入后续学习内容"
        case .unitMastery: "覆盖本单元核心章节与综合应用，答对率达 70% 即为通过"
        }
    }

    public var passingPercentage: Int {
        switch self {
        case .skipPlacement: 80
        case .unitMastery: 70
        }
    }
}

/// Single deterministic multiple-choice question inside a unit exam.
public struct UnitExamQuestion: Identifiable, Hashable, Sendable {
    public let id: String
    public let chapterID: String
    public let chapterCode: String
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let explanation: String
    public let knowledgePointTitle: String

    public init(
        id: String, chapterID: String, chapterCode: String, prompt: String,
        options: [String], correctIndex: Int, explanation: String, knowledgePointTitle: String
    ) {
        self.id = id; self.chapterID = chapterID; self.chapterCode = chapterCode
        self.prompt = prompt; self.options = options; self.correctIndex = correctIndex
        self.explanation = explanation; self.knowledgePointTitle = knowledgePointTitle
    }
}

/// Immutable specification for a unit skip-placement or comprehensive mastery exam.
public struct UnitExamSpec: Identifiable, Hashable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let mode: UnitExamMode
    public let title: String
    public let subtitle: String
    public let passingPercentage: Int
    public let questions: [UnitExamQuestion]

    public init(
        id: String, pillar: PillarID, mode: UnitExamMode, title: String,
        subtitle: String, passingPercentage: Int, questions: [UnitExamQuestion]
    ) {
        self.id = id; self.pillar = pillar; self.mode = mode; self.title = title
        self.subtitle = subtitle; self.passingPercentage = passingPercentage; self.questions = questions
    }
}

/// Graded result of a completed unit skip-placement or mastery exam.
public struct UnitExamOutcome: Hashable, Sendable {
    public let pillar: PillarID
    public let mode: UnitExamMode
    public let correctCount: Int
    public let totalCount: Int
    public let scorePercentage: Int
    public let passed: Bool
    public let missedChapterIDs: [String]
    public let summary: String

    public init(
        pillar: PillarID, mode: UnitExamMode, correctCount: Int, totalCount: Int,
        scorePercentage: Int, passed: Bool, missedChapterIDs: [String], summary: String
    ) {
        self.pillar = pillar; self.mode = mode
        self.correctCount = max(0, correctCount); self.totalCount = max(0, totalCount)
        self.scorePercentage = min(100, max(0, scorePercentage))
        self.passed = passed; self.missedChapterIDs = missedChapterIDs; self.summary = summary
    }
}

/// Pure, deterministic builder and evaluator for unit skip-placement and unit mastery exams.
public enum UnitMasteryExamEngine: Sendable {
    private static let maxChapterQuestions = 7
    private static let maxSynthesisQuestions = 3

    public static func buildExam(
        for pillar: PillarID,
        mode: UnitExamMode,
        worldDocument: WorldCurriculumDocument,
        flashcards: [FlashcardItem]
    ) -> UnitExamSpec {
        let lessons = Array(worldDocument.lessons.prefix(maxChapterQuestions))
        var questions: [UnitExamQuestion] = []
        questions.reserveCapacity(mode == .skipPlacement ? maxChapterQuestions : maxChapterQuestions + maxSynthesisQuestions)

        for lesson in lessons {
            questions.append(buildChapterQuestion(
                pillar: pillar, mode: mode, lesson: lesson,
                allLessons: worldDocument.lessons, flashcards: flashcards
            ))
        }

        if mode == .unitMastery {
            questions.append(contentsOf: buildSynthesisQuestions(
                pillar: pillar, lessons: worldDocument.lessons, flashcards: flashcards
            ))
        }

        return UnitExamSpec(
            id: "exam-\(pillar.rawValue)-\(mode.rawValue)",
            pillar: pillar, mode: mode,
            title: "\(pillar.shortTitle) · \(mode.title)",
            subtitle: mode.subtitle,
            passingPercentage: mode.passingPercentage,
            questions: questions
        )
    }

    public static func evaluate(
        spec: UnitExamSpec,
        answers: [String: Int]
    ) -> UnitExamOutcome {
        let totalCount = spec.questions.count
        var correctCount = 0
        var missedChapterIDs: [String] = []
        var seenMissed: Set<String> = []

        for question in spec.questions {
            if answers[question.id] == question.correctIndex {
                correctCount += 1
            } else if seenMissed.insert(question.chapterID).inserted {
                missedChapterIDs.append(question.chapterID)
            }
        }

        let scorePercentage = totalCount > 0 ? Int((Double(correctCount) / Double(totalCount) * 100.0).rounded()) : 0
        let passed = totalCount > 0 && scorePercentage >= spec.passingPercentage
        let summary = buildSummary(
            mode: spec.mode, correctCount: correctCount, totalCount: totalCount,
            passingPercentage: spec.passingPercentage, passed: passed, missedCount: missedChapterIDs.count
        )

        return UnitExamOutcome(
            pillar: spec.pillar, mode: spec.mode, correctCount: correctCount, totalCount: totalCount,
            scorePercentage: scorePercentage, passed: passed, missedChapterIDs: missedChapterIDs, summary: summary
        )
    }

    private static func buildChapterQuestion(
        pillar: PillarID, mode: UnitExamMode, lesson: MicroLesson,
        allLessons: [MicroLesson], flashcards: [FlashcardItem]
    ) -> UnitExamQuestion {
        let quickCheck = lesson.quickCheck
        let questionID = "exam-\(pillar.rawValue)-\(mode.rawValue)-qc-\(lesson.id)"
        let seedKey = "\(questionID)|\(lesson.code)"

        if quickCheck.options.count >= 2, quickCheck.correctIndex >= 0, quickCheck.correctIndex < quickCheck.options.count {
            let (shuffled, correctIdx) = shuffleOptions(quickCheck.options, correctIndex: quickCheck.correctIndex, seedKey: seedKey)
            return UnitExamQuestion(
                id: questionID, chapterID: lesson.id, chapterCode: lesson.code,
                prompt: quickCheck.prompt, options: shuffled, correctIndex: correctIdx,
                explanation: quickCheck.explanation, knowledgePointTitle: lesson.vaultCard.title
            )
        }

        return buildLessonSynthesisQuestion(
            pillar: pillar, lesson: lesson, allLessons: allLessons, flashcards: flashcards, questionID: questionID
        )
    }

    private static func buildSynthesisQuestions(
        pillar: PillarID, lessons: [MicroLesson], flashcards: [FlashcardItem]
    ) -> [UnitExamQuestion] {
        let unitFlashcards = flashcards.filter { $0.pillar == pillar }
        let lessonsByCode = Dictionary(uniqueKeysWithValues: lessons.map { ($0.code, $0) })
        var results: [UnitExamQuestion] = []
        var coveredCodes: Set<String> = []

        for card in unitFlashcards.prefix(maxSynthesisQuestions) {
            let matched = lessonsByCode[card.chapterCode]
            let chapterID = matched?.id ?? lessons.first?.id ?? "ch-0\(pillar.worldNumber)-01"
            let knowledgeTitle = matched?.vaultCard.title ?? (card.protocolHint.isEmpty ? pillar.shortTitle : card.protocolHint)
            let correctAnswer = cleaned(card.takeaway)
            let questionID = "exam-\(pillar.rawValue)-syn-fc-\(card.id)"
            let seedKey = "\(questionID)|\(card.chapterCode)"
            let distractors = selectDistractors(
                excluding: correctAnswer, pillar: pillar, excludedChapterCode: card.chapterCode,
                lessons: lessons, flashcards: flashcards, seedKey: seedKey
            )
            let (options, correctIndex) = shuffleOptions([correctAnswer] + distractors, correctIndex: 0, seedKey: seedKey)
            let explanation = card.protocolHint.isEmpty ? correctAnswer : "\(correctAnswer)（要点：\(card.protocolHint)）"

            results.append(UnitExamQuestion(
                id: questionID, chapterID: chapterID, chapterCode: card.chapterCode,
                prompt: cleaned(card.prompt), options: options, correctIndex: correctIndex,
                explanation: explanation, knowledgePointTitle: knowledgeTitle
            ))
            coveredCodes.insert(card.chapterCode)
        }

        if results.count < maxSynthesisQuestions {
            let uncovered = lessons.filter { !coveredCodes.contains($0.code) }
            let candidates = uncovered.isEmpty ? lessons : uncovered
            for lesson in candidates.prefix(maxSynthesisQuestions - results.count) {
                let questionID = "exam-\(pillar.rawValue)-syn-lesson-\(lesson.id)"
                results.append(buildLessonSynthesisQuestion(
                    pillar: pillar, lesson: lesson, allLessons: lessons, flashcards: flashcards, questionID: questionID
                ))
            }
        }
        return results
    }

    private static func buildLessonSynthesisQuestion(
        pillar: PillarID, lesson: MicroLesson, allLessons: [MicroLesson],
        flashcards: [FlashcardItem], questionID: String
    ) -> UnitExamQuestion {
        let seedKey = "\(questionID)|\(lesson.fsrsSeed.cardId)"
        let seedPrompt = cleaned(lesson.fsrsSeed.frontPrompt)
        let prompt = seedPrompt.isEmpty ? "围绕「\(lesson.vaultCard.title)」，以下哪项工程实践表述最准确？" : seedPrompt
        let seedAnswer = cleaned(lesson.fsrsSeed.backAnswer)
        let correctAnswer = seedAnswer.isEmpty ? cleaned(lesson.vaultCard.oneLineMantra) : seedAnswer
        let distractors = selectDistractors(
            excluding: correctAnswer, pillar: pillar, excludedChapterCode: lesson.code,
            lessons: allLessons, flashcards: flashcards, seedKey: seedKey
        )
        let (options, correctIndex) = shuffleOptions([correctAnswer] + distractors, correctIndex: 0, seedKey: seedKey)
        let mantra = cleaned(lesson.vaultCard.oneLineMantra)

        return UnitExamQuestion(
            id: questionID, chapterID: lesson.id, chapterCode: lesson.code,
            prompt: prompt, options: options, correctIndex: correctIndex,
            explanation: mantra.isEmpty ? correctAnswer : mantra, knowledgePointTitle: lesson.vaultCard.title
        )
    }

    private static func selectDistractors(
        excluding correctAnswer: String, pillar: PillarID, excludedChapterCode: String,
        lessons: [MicroLesson], flashcards: [FlashcardItem], seedKey: String
    ) -> [String] {
        var pool: [String] = []
        var seen: Set<String> = [correctAnswer]
        func appendCandidate(_ raw: String) {
            let candidate = cleaned(raw)
            guard !candidate.isEmpty, seen.insert(candidate).inserted else { return }
            pool.append(candidate)
        }

        for card in flashcards where card.pillar == pillar && card.chapterCode != excludedChapterCode {
            appendCandidate(card.takeaway)
        }
        for lesson in lessons where lesson.code != excludedChapterCode {
            appendCandidate(lesson.vaultCard.oneLineMantra)
            appendCandidate(lesson.fsrsSeed.backAnswer)
        }
        for card in flashcards where card.pillar != pillar {
            appendCandidate(card.takeaway)
        }
        if pool.count < 2 {
            appendCandidate("跳过协议校验与权限边界控制，直接由模型自行判断并执行操作")
            appendCandidate("仅靠延长系统提示词做口头约束，不做程序级状态检查与隔离")
        }

        guard pool.count > 2 else { return Array(pool.prefix(2)) }
        let start = Int(fnv1a64(seedKey) % UInt64(pool.count))
        return [pool[start], pool[(start + 1) % pool.count]]
    }

    private static func shuffleOptions(_ options: [String], correctIndex: Int, seedKey: String) -> ([String], Int) {
        guard !options.isEmpty else { return ([], 0) }
        let safeCorrect = min(max(0, correctIndex), options.count - 1)
        var pairs = options.enumerated().map { (text: $0.element, isCorrect: $0.offset == safeCorrect) }
        var state = fnv1a64(seedKey)

        if pairs.count > 1 {
            for index in stride(from: pairs.count - 1, through: 1, by: -1) {
                state = mix64(state)
                let swapIndex = Int(state % UInt64(index + 1))
                if swapIndex != index { pairs.swapAt(index, swapIndex) }
            }
        }
        return (pairs.map(\.text), pairs.firstIndex(where: \.isCorrect) ?? 0)
    }

    private static func buildSummary(
        mode: UnitExamMode, correctCount: Int, totalCount: Int,
        passingPercentage: Int, passed: Bool, missedCount: Int
    ) -> String {
        guard totalCount > 0 else { return "当前单元暂无可用测验题目。" }
        switch mode {
        case .skipPlacement:
            if passed {
                return "答对 \(correctCount)/\(totalCount) 题，已达到跳级标准，本单元将标记为已掌握并解锁后续内容。"
            }
            return "答对 \(correctCount)/\(totalCount) 题，暂未达到 \(passingPercentage)% 跳级线，建议先学习薄弱章节后再挑战。"
        case .unitMastery:
            if passed {
                if missedCount == 0 { return "全部 \(totalCount) 题答对，本单元核心知识点已扎实掌握。" }
                return "答对 \(correctCount)/\(totalCount) 题，已通过单元综合测验，可顺手回顾错题章节查漏补缺。"
            }
            return "答对 \(correctCount)/\(totalCount) 题，暂未达到 \(passingPercentage)% 通过线，建议复习错题对应章节后重新测验。"
        }
    }

    private static func cleaned(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func fnv1a64(_ text: String) -> UInt64 {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1_099_511_628_211
        }
        return hash
    }

    private static func mix64(_ value: UInt64) -> UInt64 {
        var z = value &+ 0x9E37_79B9_7F4A_7C15
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
