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
                    "在提示词里反复强调「请只输出 JSON，不要加任何说明」",
                    "开启 JSON Schema strict 模式约束输出格式，并在解析层校验必填字段与截断状态",
                    "把 Temperature 调高到 1.2，让模型多生成几份候选文本再人工挑选"
                ],
                correctIndex: 1, conceptHint: "生产系统不依赖自然语言口头约定，而是用严格 JSON Schema 与解析校验保证确定性。"
            ),
            DiagnosticQuestion(
                id: "quick-02-agentic-workflows", pillar: .agenticWorkflows,
                prompt: "把复杂研究报告从「单次提示直写」升级为 Agentic 工作流时，最核心的拆解原则是什么？",
                options: [
                    "把所有背景资料一次性塞进单条提示词，要求模型一口气写完且不修改",
                    "按人类办事步骤拆解为大纲、并行检索、初稿与修订等可插拔步骤，并选择最低够用的自主度",
                    "无论流程是否固定，一律采用全互联多智能体群聊自由发挥"
                ],
                correctIndex: 1, conceptHint: "观察人类工作流拆解离散步骤，并对固定流程保持低自主度，是 Agentic 工作流高效落地的关键。"
            ),
            DiagnosticQuestion(
                id: "quick-03-reflection-pattern", pillar: .reflectionPattern,
                prompt: "在 SQL 生成与图表绘制任务中使用 Reflection 反思模式时，怎样做才能让输出质量提升最大？",
                options: [
                    "把代码执行结果（如 SQL 跑出的负数销售额、报错堆栈或渲染图表）作为外部反馈喂回给模型修订",
                    "不执行代码，只让同一个模型把刚才写好的源码重读一遍再改写",
                    "不做客观检验，直接让模型给自己打 1–5 分挑出最高分版本"
                ],
                correctIndex: 0, conceptHint: "纯自我反思很快见顶；把真实执行结果、报错堆栈或视觉渲染图作为外部反馈喂回模型，才能触发实质修复。"
            )
        ]
    }

    /// Full 5-question placement set spanning Units 1–5 (`llmFoundations` through `evalsErrorAnalysis`).
    public static let questions: [DiagnosticQuestion] = [
        DiagnosticQuestion(
            id: "diag-01-llm-foundations", pillar: .llmFoundations,
            prompt: "决定一个业务需求是否应该引入高自主 Agent 时，最符合第一性原理的判断方式是什么？",
            options: [
                "只要涉及文本处理就优先上多智能体，架构越复杂越先进",
                "规则清晰、路径固定的任务优先用普通代码或低自主工作流，仅在步骤动态不确定时再放开自主度",
                "把所有校验逻辑都写进系统提示词，尽量减少确定性代码"
            ],
            correctIndex: 1, conceptHint: "把「Agentic」视为自主度光谱：确定性脚本与低自主工作流更可控、成本更低。"
        ),
        DiagnosticQuestion(
            id: "diag-02-agentic-workflows", pillar: .agenticWorkflows,
            prompt: "把多步研究报告助手（规划 → 并行检索 → 写作 → 落库）从教学 Demo 升到生产环境时，必须修补哪两类隐患？",
            options: [
                "关闭并行检索改为串行，并在启动时继续保留数据库 drop_all() 保持干净",
                "用强类型结构化路由替代脆弱的子串匹配，改用数据库迁移持久化并对报告 HTML 做 XSS 消毒",
                "把全部搜索词、检索和写作合并回单次提示，避免拆分步骤"
            ],
            correctIndex: 1, conceptHint: "多步工作流既要保留并行检索与模块化优势，也要落地结构化路由、持久化迁移与输出消毒。"
        ),
        DiagnosticQuestion(
            id: "diag-03-reflection-pattern", pillar: .reflectionPattern,
            prompt: "数据库用 qty_delta < 0 表示售出，V1 生成的 SQL 跑出总销售额 -190,571.46。为什么纯看源码的自我反思经常漏掉它？",
            options: [
                "因为模型无法识别 SQL 语法关键字",
                "因为 SQL 语法本身无误，只有把实际执行的 DataFrame 结果作为外部反馈喂回模型，它才会一眼识别负数异常并用 ABS() 修正",
                "因为反思提示词没有要求模型用 1–5 分打分"
            ],
            correctIndex: 1, conceptHint: "引入执行结果、报错或渲染图等外部真实信号，并用二元 Yes/No 清单验证 V2 > V1，才是反思模式的核心杠杆。"
        ),
        DiagnosticQuestion(
            id: "diag-04-tool-use-mcp", pillar: .toolUseMcp,
            prompt: "为 Agent 接入邮件删发工具、代码执行工具与 MCP 服务时，哪项工程边界是必须守住的？",
            options: [
                "让模型直接执行宿主脚本，关闭删除确认，并把 MCP stdio 调试日志打印到 stdout",
                "模型只发起调用请求而由业务代码执行；写/删工具加人工审批（HITL），生成代码放隔离沙盒，MCP 日志严格输出至 stderr",
                "为每个数学运算单独写死几十个工具，并完全放弃 max_turns 步数上限"
            ],
            correctIndex: 1, conceptHint: "大模型从不自行执行函数：高危工具需要 HITL 门禁，代码执行必须进沙盒防误删，MCP 以 M+N 标准化接入。"
        ),
        DiagnosticQuestion(
            id: "diag-05-evals-error-analysis", pillar: .evalsErrorAnalysis,
            prompt: "研究报告助手初版效果不理想，查看失败 Trace 后发现 45% 故障出在搜索引擎返回了无关博客、仅 5% 出在搜索词生成。下一步最合理的做法是什么？",
            options: [
                "立刻反复微调写作和搜索词 Prompt，直到整体体验变好",
                "遵守公平归因原则，先把搜索组件单独拎出来做组件级 Precision/Recall/F1 调优，再跑端到端验证",
                "跳过质量定位，直接先压低 LLM Token 成本"
            ],
            correctIndex: 1, conceptHint: "先快速做出 V1，再通过 Trace 误差归因表锁定最大瓶颈，按「质量 → 延迟 → 成本」顺序做组件级精调。"
        )
    ]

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
            for pillar in testedPrefix where (scoreByPillar[pillar] ?? 0.0) >= 1.0 {
                skipped.insert(pillar)
            }
            if track == .engineer && correctCount >= totalCount {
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
