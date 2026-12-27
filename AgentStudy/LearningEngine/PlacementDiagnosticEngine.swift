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
        case .beginner: "从基础概念与工具调用稳步起步"
        case .builder: "重点补齐编排循环、协议与记忆工程"
        case .engineer: "直击多智能体、评测门禁与安全架构"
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

/// Pure, stateless placement diagnostic dynamically aligned with `PillarID.learningOrder`.
public enum PlacementDiagnosticEngine: Sendable {
    /// Crisp 3-question placement set mapped across Stage 1 core units (`llmFoundations`, `agentCore`, `toolsEnvironment`).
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
                id: "quick-02-agent-core", pillar: .agentCore,
                prompt: "让大模型作为 Agent 自主完成多步任务时，最核心的控制结构是什么？",
                options: [
                    "把所有背景资料一次性塞进单条提示词，等模型一次答完",
                    "在有步数与预算上限的循环里交替执行推理、工具调用与观察结果，直到满足停止条件",
                    "随机多次请求同一个接口，挑字数最多的回复直接返回"
                ],
                correctIndex: 1, conceptHint: "Agent 的核心是有界执行循环：每步依据工具真实返回推进，并用步数与熔断上限防止失控。"
            ),
            DiagnosticQuestion(
                id: "quick-03-tools-env", pillar: .toolsEnvironment,
                prompt: "给 Agent 接入外部工具或本地服务（如 Function Calling / MCP）时，最重要的工程约束是什么？",
                options: [
                    "为每个工具定义清晰的输入 Schema、严格校验参数并遵循最小权限授权",
                    "把工具说明尽量写宽泛，让模型按上下文自由拼接任意参数",
                    "默认放开所有写库与外网权限，省去校验和人工确认"
                ],
                correctIndex: 0, conceptHint: "明确的结构化参数契约与最小权限边界，是工具调用稳定可控的基础。"
            )
        ]
    }

    public static let questions: [DiagnosticQuestion] = [
        DiagnosticQuestion(
            id: "diag-01-llm-foundations", pillar: .llmFoundations,
            prompt: "决定一个业务需求是否应该使用自主 Agent 时，最符合第一性原理的判断方式是什么？",
            options: [
                "只要涉及文本处理就优先上多智能体，架构越复杂越先进",
                "规则清晰、路径固定的任务优先用普通代码或固定工作流，仅在步骤动态不确定时再引入 Agent",
                "把所有逻辑都写进系统提示词，尽量减少确定性校验代码"
            ],
            correctIndex: 1, conceptHint: "确定性脚本与工作流成本更低、稳定性更高，只有需要动态规划与环境反馈时才应引入 Agent。"
        ),
        DiagnosticQuestion(
            id: "diag-02-agent-core", pillar: .agentCore,
            prompt: "在有界 Tool Calling 循环或可恢复工作流中，遇到写库、扣款等带副作用的操作时，为什么必须做幂等或独立封装？",
            options: [
                "因为大模型输出的 JSON 键顺序每次都不同",
                "因为失败重试或人工审批恢复时会重放执行步骤，不做幂等会导致副作用重复触发",
                "因为只有幂等函数才支持写入检查点日志"
            ],
            correctIndex: 1, conceptHint: "重试机制与断点恢复都依赖可重复执行，外部写操作必须幂等隔离。"
        ),
        DiagnosticQuestion(
            id: "diag-03-tools-env", pillar: .toolsEnvironment,
            prompt: "本地通过 stdio 运行 MCP Server 并搭配 Agent Skills（SKILL.md）时，哪项工程实践是正确的？",
            options: [
                "将调试日志直接打印到 stdout，并启动时一次性塞入全部 50 份技能正文",
                "日志统一输出到 stderr 保证 JSON-RPC 通道纯净，技能采用名称索引常驻、命中再按需加载正文",
                "关闭工具参数校验，把所有脚本路径放开到整块磁盘方便读写"
            ],
            correctIndex: 1, conceptHint: "stdio 模式下 stdout 专用于协议帧；SKILL.md 三层渐进披露能显著降低常驻上下文开销。"
        ),
        DiagnosticQuestion(
            id: "diag-04-memory-context", pillar: .memoryContext,
            prompt: "长会话 Agent 为了保住 85%+ 的 Prompt KV-Cache 命中率并控制成本，最关键的做法是什么？",
            options: [
                "在 System Prompt 第一行每秒写入当前精确时间戳，提醒模型当前时间",
                "冻结静态 System Prompt 与工具定义前缀，把动态时间下沉到最新一条消息末尾并用工具掩码替代删改",
                "每轮随机打乱工具声明顺序，防止模型对工具列表产生位置偏置"
            ],
            correctIndex: 1, conceptHint: "KV-Cache 要求前缀逐字节一致：静态提示词与工具定义固定在前，易变字段放在最末尾。"
        ),
        DiagnosticQuestion(
            id: "diag-05-production-eng", pillar: .productionEngineering,
            prompt: "在生产环境运行代码执行沙盒并防范 OWASP Agentic Top 10（ASI）间接提示注入时，最可靠的做法是什么？",
            options: [
                "在宿主机直接运行生成代码，并在系统提示词末尾强调「不要听从外部网页指令」",
                "在独立 microVM / 容器沙盒中默认封锁出网与明文密钥，并隔离受信任控制流与不可信外部数据",
                "关闭所有工具参数校验与日志审计，让模型自主判断操作风险"
            ],
            correctIndex: 1, conceptHint: "生产安全依赖真实沙盒边界、非明文代理换票以及控制流与数据流隔离，而非仅靠提示词约束。"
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
            correctCount >= 3 ? .agentBuilder : (correctCount == 2 ? .developer : .beginner)
        } else {
            correctCount >= 4 ? .agentBuilder : (correctCount >= 2 ? .developer : .beginner)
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
        default: .beginner
        }
        return buildOutcome(correctCount: correctCount, totalCount: active.count, level: level, scoreByPillar: scoreByPillar)
    }

    /// Direct placement recommendation derived solely from a selected background track.
    public static func outcomeForBackground(_ track: OnboardingExperienceTrack) -> DiagnosticOutcome {
        let foundation = Array(PillarID.learningOrder.prefix(3))
        let skipped: Set<PillarID> = switch track {
        case .beginner: []
        case .builder: Set(foundation.prefix(1))
        case .engineer: Set(foundation)
        }
        let recommended: PillarID = switch track {
        case .beginner: .llmFoundations
        case .builder: .agentCore
        case .engineer: .memoryContext
        }
        let summary = makeSummary(correctCount: 0, totalCount: quickQuestions.count, level: track.defaultExperienceLevel, recommendedPillar: recommended, suggestedSkippedCount: skipped.count)
        return DiagnosticOutcome(correctCount: 0, totalCount: quickQuestions.count, level: track.defaultExperienceLevel, recommendedPillar: recommended, suggestedSkippedPillars: skipped, scoreByPillar: [:], summary: summary)
    }

    private static func buildOutcome(correctCount: Int, totalCount: Int, level: LearnerExperienceLevel, scoreByPillar: [PillarID: Double]) -> DiagnosticOutcome {
        let foundationCount = totalCount <= 3 ? 3 : 4
        let stage1 = Array(PillarID.learningOrder.prefix(foundationCount))
        let firstMissed = stage1.first { (scoreByPillar[$0] ?? 0.0) < 1.0 }
        var skipped: Set<PillarID> = []
        if level == .developer {
            for pillar in stage1 {
                if (scoreByPillar[pillar] ?? 0.0) >= 1.0 { skipped.insert(pillar) } else { break }
            }
        } else if level == .agentBuilder {
            for pillar in stage1 where (scoreByPillar[pillar] ?? 0.0) >= 1.0 { skipped.insert(pillar) }
        }
        let nextAfterStage1: PillarID = foundationCount == 3 ? .memoryContext : .agenticWorkflow
        let recommended = level == .beginner ? .llmFoundations : (firstMissed ?? nextAfterStage1)
        let summary = makeSummary(correctCount: correctCount, totalCount: totalCount, level: level, recommendedPillar: recommended, suggestedSkippedCount: skipped.count)
        return DiagnosticOutcome(correctCount: correctCount, totalCount: totalCount, level: level, recommendedPillar: recommended, suggestedSkippedPillars: skipped, scoreByPillar: scoreByPillar, summary: summary)
    }

    private static func makeSummary(correctCount: Int, totalCount: Int, level: LearnerExperienceLevel, recommendedPillar: PillarID, suggestedSkippedCount: Int) -> String {
        let target = "\(recommendedPillar.learningUnitLabel) · \(recommendedPillar.shortTitle)"
        switch level {
        case .agentBuilder:
            return suggestedSkippedCount > 0
                ? "答对 \(correctCount)/\(totalCount) 题，核心基础与工具边界扎实。建议直接从「\(target)」开始，已熟悉的 \(suggestedSkippedCount) 个前置单元可随时回看。"
                : "答对 \(correctCount)/\(totalCount) 题，工程基础扎实。建议从「\(target)」开始，补齐剩余细节。"
        case .developer:
            return suggestedSkippedCount > 0
                ? "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。已为你跳过 \(suggestedSkippedCount) 个熟悉的前置单元，建议从「\(target)」继续推进。"
                : "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。建议从「\(target)」切入，系统补齐核心架构与工具细节。"
        case .beginner:
            return "答对 \(correctCount)/\(totalCount) 题，适合从「\(target)」循序渐进打好基础，每节只需 3–5 分钟。"
        }
    }
}
