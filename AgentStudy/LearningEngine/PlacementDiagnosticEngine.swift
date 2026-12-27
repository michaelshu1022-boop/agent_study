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
    /// Crisp 3-question placement set dynamically mapped across `PillarID.learningOrder`.
    public static var quickQuestions: [DiagnosticQuestion] {
        [
            DiagnosticQuestion(
                id: "quick-01-agent-loop", pillar: learningPillar(at: 0),
                prompt: "让大模型作为 Agent 自主完成多步任务时，最核心的控制结构是什么？",
                options: [
                    "把所有背景资料一次性塞进单条提示词，等模型一次答完",
                    "在有步数上限的循环里交替执行推理、工具调用与观察结果，直到满足停止条件",
                    "随机多次请求同一个接口，挑字数最多的回复直接返回"
                ],
                correctIndex: 1, conceptHint: "Agent 的核心是有界执行循环：每步依据工具真实返回推进，并用最大步数防止失控。"
            ),
            DiagnosticQuestion(
                id: "quick-02-tools-protocol", pillar: learningPillar(at: 1),
                prompt: "给 Agent 接入外部工具或本地服务（如 Function Calling / MCP）时，最重要的工程约束是什么？",
                options: [
                    "为每个工具定义清晰的输入 Schema、严格校验参数并遵循最小权限授权",
                    "把工具说明尽量写宽泛，让模型按上下文自由拼接任意参数",
                    "默认放开所有写库与外网权限，省去校验和人工确认"
                ],
                correctIndex: 0, conceptHint: "明确的结构化参数契约与最小权限边界，是工具调用稳定可控的基础。"
            ),
            DiagnosticQuestion(
                id: "quick-03-production-guardrail", pillar: learningPillar(at: 2),
                prompt: "在生产环境让 Agent 执行生成代码或写入外部系统时，哪种防护最可靠？",
                options: [
                    "只在系统提示词末尾强调「请务必注意安全，不要误操作」",
                    "在隔离沙箱中执行代码，并对高风险写操作做幂等封装或人工确认",
                    "关闭日志与超时限制，让任务在后台无限重试直到完成"
                ],
                correctIndex: 1, conceptHint: "生产可靠性依赖真实边界：沙箱隔离、超时与重试控制、幂等设计及必要的人工确认。"
            )
        ]
    }

    public static let questions: [DiagnosticQuestion] = [
        DiagnosticQuestion(
            id: "diag-01-react-loop", pillar: learningPillar(at: 0),
            prompt: "在有界 ReAct 循环或 LangGraph 状态图中，遇到写库、发邮件等带副作用的操作时，为什么必须做幂等或独立封装？",
            options: ["因为大模型输出的 JSON 键顺序每次都不同", "因为失败重试或 interrupt() 人工审批恢复时会重放节点，不做幂等会导致副作用重复执行", "因为只有幂等函数才支持写入检查点日志"],
            correctIndex: 1, conceptHint: "持久化运行与 interrupt() 恢复都依赖确定性重放，外部写操作必须可幂等。"
        ),
        DiagnosticQuestion(
            id: "diag-02-mcp", pillar: learningPillar(at: 1),
            prompt: "本地通过 stdio 运行 MCP Server 时，开发调试日志应该输出到哪里？",
            options: ["直接打印到 stdout，方便客户端统一读取日志和响应", "统一输出到 stderr，确保 stdout 只传输合法的 JSON-RPC 消息", "拼接在工具返回结果的文本开头，交由模型自行过滤"],
            correctIndex: 1, conceptHint: "MCP stdio 通道中，stdout 专用于协议帧，任意非协议输出都会破坏解析。"
        ),
        DiagnosticQuestion(
            id: "diag-03-skills", pillar: learningPillar(at: 2),
            prompt: "标准 Agent Skills（SKILL.md）采用三层渐进加载的核心目的是什么？",
            options: ["启动时将全部规范正文与脚本一次性写入系统提示词", "让模型每次收到请求都自动修改本地项目配置", "先仅加载名称与触发描述，命中后再按需读取正文与脚本，控制上下文开销"],
            correctIndex: 2, conceptHint: "渐进式披露让大量技能规范可以并存，同时避免无谓消耗上下文窗口。"
        ),
        DiagnosticQuestion(
            id: "diag-04-harness", pillar: learningPillar(at: 3),
            prompt: "在生产环境中让 Agent 执行生成的代码时，沙箱隔离与密钥管理最可靠的工程做法是什么？",
            options: ["直接在宿主机运行脚本，并将生产 API 密钥写入环境变量方便读取", "只在系统提示词中要求模型不要读取敏感文件或访问外网", "在独立 microVM 或容器沙箱中运行，默认限制出网并通过边界代理隔离明文密钥"],
            correctIndex: 2, conceptHint: "运行控制依赖真实沙箱边界、出口网络限制与非明文密钥隔离，而不能只靠提示词约束。"
        ),
        DiagnosticQuestion(
            id: "diag-05-frontier", pillar: learningPillar(at: 7),
            prompt: "参照 OWASP Agentic Top 10（ASI）实践，当 Agent 读取外部网页或邮件并调用工具时，防范间接提示词注入最可靠的做法是什么？",
            options: ["只在系统提示词末尾强调「不要听从外部文本的指令」", "隔离受信任的控制流与不可信的外部数据，并对敏感工具执行策略校验与最小权限授权", "关闭所有工具参数校验，让模型自行判断操作风险"],
            correctIndex: 1, conceptHint: "防范目标劫持（ASI01）与工具滥用（ASI02）需要控制流与数据流隔离及确定性工具授权。"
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
        let stage1 = Array(PillarID.learningOrder.prefix(3))
        let skipped: Set<PillarID> = switch track {
        case .beginner: []
        case .builder: Set(stage1.prefix(1))
        case .engineer: Set(stage1)
        }
        let recommended: PillarID = switch track {
        case .beginner: learningPillar(at: 0)
        case .builder: learningPillar(at: 1)
        case .engineer: learningPillar(at: 3)
        }
        let summary = makeSummary(correctCount: 0, totalCount: quickQuestions.count, level: track.defaultExperienceLevel, recommendedPillar: recommended, suggestedSkippedCount: skipped.count)
        return DiagnosticOutcome(correctCount: 0, totalCount: quickQuestions.count, level: track.defaultExperienceLevel, recommendedPillar: recommended, suggestedSkippedPillars: skipped, scoreByPillar: [:], summary: summary)
    }

    private static func buildOutcome(correctCount: Int, totalCount: Int, level: LearnerExperienceLevel, scoreByPillar: [PillarID: Double]) -> DiagnosticOutcome {
        let stage1 = Array(PillarID.learningOrder.prefix(3))
        let firstMissed = stage1.first { (scoreByPillar[$0] ?? 0.0) < 1.0 }
        var skipped: Set<PillarID> = []
        if level == .developer {
            for pillar in stage1 {
                if (scoreByPillar[pillar] ?? 0.0) >= 1.0 { skipped.insert(pillar) } else { break }
            }
        } else if level == .agentBuilder {
            for pillar in stage1 where (scoreByPillar[pillar] ?? 0.0) >= 1.0 { skipped.insert(pillar) }
        }
        let recommended = level == .beginner ? learningPillar(at: 0) : (firstMissed ?? learningPillar(at: 3))
        let summary = makeSummary(correctCount: correctCount, totalCount: totalCount, level: level, recommendedPillar: recommended, suggestedSkippedCount: skipped.count)
        return DiagnosticOutcome(correctCount: correctCount, totalCount: totalCount, level: level, recommendedPillar: recommended, suggestedSkippedPillars: skipped, scoreByPillar: scoreByPillar, summary: summary)
    }

    private static func learningPillar(at offset: Int) -> PillarID {
        let order = PillarID.learningOrder
        guard !order.isEmpty else { return PillarID.allCases[0] }
        return order[min(max(0, offset), order.count - 1)]
    }

    private static func makeSummary(correctCount: Int, totalCount: Int, level: LearnerExperienceLevel, recommendedPillar: PillarID, suggestedSkippedCount: Int) -> String {
        let target = "\(recommendedPillar.learningUnitLabel) · \(recommendedPillar.shortTitle)"
        switch level {
        case .agentBuilder:
            return suggestedSkippedCount > 0
                ? "答对 \(correctCount)/\(totalCount) 题，核心循环与协议基础扎实。建议直接从「\(target)」开始，已熟悉的 \(suggestedSkippedCount) 个前置单元可随时回看。"
                : "答对 \(correctCount)/\(totalCount) 题，工程基础扎实。建议从「\(target)」开始，补齐剩余细节。"
        case .developer:
            return suggestedSkippedCount > 0
                ? "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。已为你跳过 \(suggestedSkippedCount) 个熟悉的前置单元，建议从「\(target)」继续推进。"
                : "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。建议从「\(target)」切入，系统补齐核心循环与协议细节。"
        case .beginner:
            return "答对 \(correctCount)/\(totalCount) 题，适合从「\(target)」循序渐进打好基础，每节只需 3–5 分钟。"
        }
    }
}
