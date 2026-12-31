import Foundation

/// Single quick-diagnostic multiple-choice item used for skippable onboarding calibration.
public struct DiagnosticQuestion: Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let conceptHint: String

    public init(id: String, pillar: PillarID, prompt: String, options: [String], correctIndex: Int, conceptHint: String) {
        self.id = id
        self.pillar = pillar
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.conceptHint = conceptHint
    }
}

/// Self-selected starting background shown on the first-launch Panda placement welcome screen.
public enum OnboardingExperienceTrack: String, CaseIterable, Identifiable, Sendable {
    case beginner, builder, engineer

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .beginner: "零基础 / 刚接触大模型"
        case .builder: "会调用 API，想做 Agent"
        case .engineer: "有项目经验，追求生产级"
        }
    }

    public var subtitle: String {
        switch self {
        case .beginner: "从 Token、结构化输出与 API 基础稳步起步"
        case .builder: "跳过第 1 单元，直入吴恩达 Module 1 工作流与反思主线"
        case .engineer: "直入工具调用、MCP 沙盒与 2×2 评测误差分析"
        }
    }

    public var symbolName: String {
        switch self {
        case .beginner: "sparkles"
        case .builder: "terminal.fill"
        case .engineer: "square.stack.3d.up.fill"
        }
    }

    public var defaultExperienceLevel: LearnerExperienceLevel {
        switch self {
        case .beginner: .beginner
        case .builder: .developer
        case .engineer: .agentBuilder
        }
    }
}

/// Graded result of the optional placement diagnostic.
public struct DiagnosticOutcome: Hashable, Sendable {
    public let correctCount: Int
    public let totalCount: Int
    public let level: LearnerExperienceLevel
    public let recommendedPillar: PillarID
    public let suggestedSkippedPillars: Set<PillarID>
    public let scoreByPillar: [PillarID: Double]
    public let summary: String

    public init(
        correctCount: Int, totalCount: Int, level: LearnerExperienceLevel, recommendedPillar: PillarID,
        suggestedSkippedPillars: Set<PillarID>, scoreByPillar: [PillarID: Double], summary: String
    ) {
        self.correctCount = max(0, correctCount)
        self.totalCount = max(0, totalCount)
        self.level = level
        self.recommendedPillar = recommendedPillar
        self.suggestedSkippedPillars = suggestedSkippedPillars
        self.scoreByPillar = scoreByPillar
        self.summary = summary
    }
}

/// Pure, stateless placement diagnostic dynamically aligned with the 7-unit Plan A `PillarID.learningOrder`.
public enum PlacementDiagnosticEngine: Sendable {
    /// Crisp 3-question placement set mapped across Units 1–3 (`llmFoundations`, `agenticWorkflows`, `reflectionPattern`).
    public static var quickQuestions: [DiagnosticQuestion] {
        [
            DiagnosticQuestion(
                id: "quick-01-llm-foundations", pillar: .llmFoundations,
                prompt: "让大模型输出可供后端程序直接解析的结构化结果时，最稳妥的工程做法是什么？",
                options: [
                    "启用 JSON Schema strict 模式约束格式，并在解析层核验必填字段与截断状态",
                    "将 Temperature 设为 0 并启用通用 JSON 对象模式，由后端按字段名宽松容错解析",
                    "在系统提示词附带多组 JSON 示例，再通过正则剥离说明文字并在报错时重试"
                ],
                correctIndex: 0, conceptHint: "生产系统不依赖自然语言口头约定，而是用严格 JSON Schema 与解析校验保证确定性。"
            ),
            DiagnosticQuestion(
                id: "quick-02-agentic-workflows", pillar: .agenticWorkflows,
                prompt: "把复杂研究报告从「单次提示直写」升级为 Agentic 工作流时，最核心的拆解原则是什么？",
                options: [
                    "把全量参考资料装入长上下文窗口并开启深度思考，在单轮对话内按分段模板一次成稿",
                    "交给高自主度规划 Agent 自行决定检索次数与章节结构，由模型实时动态调整任务路径",
                    "按人工办事流程拆为大纲、并行检索、初稿与修订等可插拔步骤，并选用够用的最低自主度"
                ],
                correctIndex: 2, conceptHint: "观察人类工作流拆解离散步骤，并对固定流程保持低自主度，是 Agentic 工作流高效落地的关键。"
            ),
            DiagnosticQuestion(
                id: "quick-03-reflection-pattern", pillar: .reflectionPattern,
                prompt: "在 SQL 生成与图表绘制任务中使用 Reflection 反思模式时，怎样做才能让输出质量提升最大？",
                options: [
                    "换用更强推理模型复核生成的 SQL 与绘图源码，结合静态规范清单做多轮自我改写",
                    "把真实执行产物（SQL 统计结果、报错堆栈或渲染图表）作为外部反馈回传模型修订",
                    "并行采样多份候选脚本，再由裁判模型按可读性与逻辑完整度打 1–5 分择优输出"
                ],
                correctIndex: 1, conceptHint: "纯自我反思很快见顶；把真实执行结果、报错堆栈或视觉渲染图作为外部反馈喂回模型，才能触发实质修复。"
            )
        ]
    }

    /// Full 5-question placement set spanning Units 1–5 (`llmFoundations` through `evalsErrorAnalysis`).
    public static let questions: [DiagnosticQuestion] = [
        DiagnosticQuestion(
            id: "diag-01-llm-foundations", pillar: .llmFoundations,
            prompt: "决定一个业务需求是否应该引入高自主 Agent 时，最符合第一性原理的判断方式是什么？",
            options: [
                "优先构建统一的通用规划 Agent 承载各类需求，后续通过增删工具清单来兼容不同业务",
                "先按最高自主度搭建原型验证能力上限，上线后再逐步用系统提示词收紧模型的行动边界",
                "规则清晰、路径固定的任务先用确定性代码或低自主工作流，仅在步骤不确定时放开自主度"
            ],
            correctIndex: 2, conceptHint: "把「Agentic」视为自主度光谱：确定性脚本与低自主工作流更可控、成本更低。"
        ),
        DiagnosticQuestion(
            id: "diag-02-agentic-workflows", pillar: .agenticWorkflows,
            prompt: "把多步研究报告助手（规划 → 并行检索 → 写作 → 落库）从教学 Demo 升到生产环境时，必须修补哪两类隐患？",
            options: [
                "用结构化路由替代子串匹配，改用迁移持久化并对输出 HTML 做 XSS 消毒",
                "将并行检索改为串行限流执行，并把中间报告结果缓存在进程内存中以降低数据库写入压力",
                "为写作环节叠加多轮自我反思模板，并统一切换为超长上下文旗舰模型以避免内容被截断"
            ],
            correctIndex: 0, conceptHint: "多步工作流既要保留并行检索与模块化优势，也要落地结构化路由、持久化迁移与输出消毒。"
        ),
        DiagnosticQuestion(
            id: "diag-03-reflection-pattern", pillar: .reflectionPattern,
            prompt: "数据库用 qty_delta < 0 表示售出，V1 生成的 SQL 跑出总销售额 -190,571.46。为什么纯看源码的自我反思经常漏掉它？",
            options: [
                "单轮反思的上下文窗口难以覆盖多表字段定义，必须提高采样温度生成多组备选 SQL 对比",
                "SQL 语法合法，必须把执行产出的负数结果喂回模型，才会用 ABS() 修正",
                "模型缺少针对财务业务口径的 1–5 分打分模板，仅凭自然语言审阅难以评估聚合公式优劣"
            ],
            correctIndex: 1, conceptHint: "引入执行结果、报错或渲染图等外部真实信号，并用二元 Yes/No 清单验证 V2 > V1，才是反思模式的核心杠杆。"
        ),
        DiagnosticQuestion(
            id: "diag-04-tool-use-mcp", pillar: .toolUseMcp,
            prompt: "为 Agent 接入邮件删发工具、代码执行工具与 MCP 服务时，哪项工程边界是必须守住的？",
            options: [
                "由宿主代码统一执行工具调用，高危写操作仅记录审计日志放行，MCP 调试日志共用 stdout",
                "将高危操作交给独立子 Agent 二次确认，生成代码在宿主虚拟环境直接运行并放宽步数上限",
                "业务代码负责执行；写删工具加人工审批（HITL），代码进隔离沙盒，MCP 日志走 stderr"
            ],
            correctIndex: 2, conceptHint: "大模型从不自行执行函数：高危工具需要 HITL 门禁，代码执行必须进沙盒；MCP 以 M+N 统一暴露 Tools、Resources 与 Prompts，远程采用 2026-07-28 无状态核心，本地 stdio 日志必走 stderr。"
        ),
        DiagnosticQuestion(
            id: "diag-05-evals-error-analysis", pillar: .evalsErrorAnalysis,
            prompt: "研究报告助手初版效果不理想，查看失败 Trace 后发现 45% 故障出在搜索引擎返回了无关博客、仅 5% 出在搜索词生成。下一步最合理的做法是什么？",
            options: [
                "按归因占比先将搜索组件单独做 Precision/Recall 调优，再复验",
                "优先重写搜索词与写作 Prompt，依靠更强推理模型在总结阶段自动剔除无关网页链接",
                "先对检索结果直接做关键词截断并换用低成本模型，再补齐端到端人工抽检质量评测集"
            ],
            correctIndex: 0, conceptHint: "先快速做出 V1，再通过 Trace 误差归因表锁定最大瓶颈，按「质量 → 延迟 → 成本」顺序做组件级精调。"
        )
    ]

    /// Returns a deterministic shuffled display order for a diagnostic question's options.
    public static func shuffledOptions(for question: DiagnosticQuestion) -> [String] {
        let seed = LessonExerciseRandomizer.sessionSeed(lessonID: question.id, attemptCount: 1)
        return LessonExerciseRandomizer.seededShuffle(question.options, seed: seed)
    }

    /// Grades either the 3-question `quickQuestions` set or the full 5-question `questions` set.
    public static func evaluate(answers: [String: Int]) -> DiagnosticOutcome {
        let quickIDs = Set(quickQuestions.map(\.id))
        let isQuick = !answers.isEmpty && answers.keys.allSatisfy { quickIDs.contains($0) }
        let active = isQuick ? quickQuestions : questions
        var correctCount = 0
        var scoreByPillar: [PillarID: Double] = [:]

        for question in active {
            let isCorrect = answers[question.id] == question.correctIndex
            if isCorrect { correctCount += 1 }
            scoreByPillar[question.pillar] = isCorrect ? 1.0 : 0.0
        }

        let level: LearnerExperienceLevel = if isQuick {
            correctCount >= 3 ? .agentBuilder : (correctCount >= 1 && (scoreByPillar[.llmFoundations] ?? 0.0) >= 1.0 ? .developer : .beginner)
        } else {
            correctCount >= 4 ? .agentBuilder : (correctCount >= 1 && (scoreByPillar[.llmFoundations] ?? 0.0) >= 1.0 ? .developer : .beginner)
        }
        return buildOutcome(correctCount: correctCount, totalCount: active.count, level: level, scoreByPillar: scoreByPillar)
    }

    /// Combines the learner's self-selected experience track with their 3 quick-placement answers.
    public static func evaluateQuickPlacement(track: OnboardingExperienceTrack, answers: [String: String]) -> DiagnosticOutcome {
        let active = quickQuestions
        var correctCount = 0
        var scoreByPillar: [PillarID: Double] = [:]

        for question in active {
            let raw = answers[question.id]
            let matchesText = question.options.indices.contains(question.correctIndex) && raw == question.options[question.correctIndex]
            let matchesIndex = raw.flatMap(Int.init) == question.correctIndex
            let isCorrect = matchesText || matchesIndex
            if isCorrect { correctCount += 1 }
            scoreByPillar[question.pillar] = isCorrect ? 1.0 : 0.0
        }

        let level: LearnerExperienceLevel = switch correctCount {
        case 3...: track == .beginner ? .developer : .agentBuilder
        case 2: track == .engineer ? .agentBuilder : .developer
        case 1: track == .beginner ? .beginner : .developer
        default: track == .builder ? .developer : .beginner
        }
        let outcome = buildOutcome(
            correctCount: correctCount, totalCount: active.count, level: level,
            scoreByPillar: scoreByPillar, track: track
        )
        return outcome
    }

    /// Direct placement recommendation derived solely from a selected background track.
    public static func outcomeForBackground(_ track: OnboardingExperienceTrack) -> DiagnosticOutcome {
        let skipped: Set<PillarID> = switch track {
        case .beginner: []
        case .builder: [.llmFoundations]
        case .engineer: [.llmFoundations, .agenticWorkflows, .reflectionPattern]
        }
        let recommended: PillarID = switch track {
        case .beginner: .llmFoundations
        case .builder: .agenticWorkflows
        case .engineer: .toolUseMcp
        }
        let summary = makeSummary(
            correctCount: 0, totalCount: quickQuestions.count,
            level: track.defaultExperienceLevel, recommendedPillar: recommended,
            suggestedSkippedCount: skipped.count
        )
        return DiagnosticOutcome(
            correctCount: 0, totalCount: quickQuestions.count,
            level: track.defaultExperienceLevel, recommendedPillar: recommended,
            suggestedSkippedPillars: skipped, scoreByPillar: [:], summary: summary
        )
    }

    private static func buildOutcome(
        correctCount: Int,
        totalCount: Int,
        level: LearnerExperienceLevel,
        scoreByPillar: [PillarID: Double],
        track: OnboardingExperienceTrack? = nil
    ) -> DiagnosticOutcome {
        let foundationCount = totalCount <= 3 ? 3 : 4
        let testedPrefix = Array(PillarID.learningOrder.prefix(foundationCount))
        let firstMissed = testedPrefix.first { (scoreByPillar[$0] ?? 0.0) < 1.0 }
        var skipped: Set<PillarID> = []

        if level == .developer {
            for pillar in testedPrefix {
                if (scoreByPillar[pillar] ?? 0.0) >= 1.0 { skipped.insert(pillar) } else { break }
            }
            // Learners with existing LLM/API basics who selected `.builder` can start directly at Unit 2.
            if skipped.isEmpty && track == .builder {
                skipped.insert(.llmFoundations)
            }
        } else if level == .agentBuilder {
            for pillar in testedPrefix {
                if (scoreByPillar[pillar] ?? 0.0) >= 1.0 {
                    skipped.insert(pillar)
                } else {
                    break
                }
            }
            if firstMissed == nil && track == .engineer && correctCount >= totalCount {
                skipped.insert(.toolUseMcp)
            }
        }

        let nextAfterPrefix: PillarID = if totalCount <= 3 {
            (track == .engineer && correctCount >= 3) ? .evalsErrorAnalysis : .toolUseMcp
        } else {
            .evalsErrorAnalysis
        }
        let recommended: PillarID = if level == .beginner {
            .llmFoundations
        } else if let missed = firstMissed {
            (missed == .llmFoundations && skipped.contains(.llmFoundations)) ? .agenticWorkflows : missed
        } else {
            nextAfterPrefix
        }

        let summary = makeSummary(
            correctCount: correctCount, totalCount: totalCount, level: level,
            recommendedPillar: recommended, suggestedSkippedCount: skipped.count
        )
        return DiagnosticOutcome(
            correctCount: correctCount, totalCount: totalCount, level: level,
            recommendedPillar: recommended, suggestedSkippedPillars: skipped,
            scoreByPillar: scoreByPillar, summary: summary
        )
    }

    private static func makeSummary(correctCount: Int, totalCount: Int, level: LearnerExperienceLevel, recommendedPillar: PillarID, suggestedSkippedCount: Int) -> String {
        let target = "\(recommendedPillar.learningUnitLabel) · \(recommendedPillar.shortTitle)"
        switch level {
        case .agentBuilder:
            return suggestedSkippedCount > 0
                ? "答对 \(correctCount)/\(totalCount) 题，工作流与反思基础扎实。建议直入「\(target)」，已跳过的 \(suggestedSkippedCount) 个前置单元可随时回看。"
                : "答对 \(correctCount)/\(totalCount) 题，工程基础扎实。建议从「\(target)」开始，补齐剩余细节。"
        case .developer:
            return suggestedSkippedCount > 0
                ? "答对 \(correctCount)/\(totalCount) 题，已具备 LLM 与 API 基础。已为你跳过 \(suggestedSkippedCount) 个前置单元，直入「\(target)」开启实战主线。"
                : "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。建议从「\(target)」切入，系统掌握核心工作流与工具细节。"
        case .beginner:
            return "答对 \(correctCount)/\(totalCount) 题，适合从「\(target)」循序渐进打好基础，每节只需 3–5 分钟。"
        }
    }
}
