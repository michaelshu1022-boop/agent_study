import Foundation

/// Single quick-diagnostic multiple-choice item used for skippable onboarding calibration.
public struct DiagnosticQuestion: Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let conceptHint: String

    public init(
        id: String,
        pillar: PillarID,
        prompt: String,
        options: [String],
        correctIndex: Int,
        conceptHint: String
    ) {
        self.id = id
        self.pillar = pillar
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.conceptHint = conceptHint
    }
}

/// Graded result of the optional 5-question quick placement diagnostic.
public struct DiagnosticOutcome: Hashable, Sendable {
    public let correctCount: Int
    public let totalCount: Int
    public let level: LearnerExperienceLevel
    public let recommendedPillar: PillarID
    public let suggestedSkippedPillars: Set<PillarID>
    public let scoreByPillar: [PillarID: Double]
    public let summary: String

    public init(
        correctCount: Int,
        totalCount: Int,
        level: LearnerExperienceLevel,
        recommendedPillar: PillarID,
        suggestedSkippedPillars: Set<PillarID>,
        scoreByPillar: [PillarID: Double],
        summary: String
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

/// Pure, stateless placement diagnostic aligned with bottom-up L0–L8 `PillarID.learningOrder`.
public enum PlacementDiagnosticEngine: Sendable {
    public static let questions: [DiagnosticQuestion] = [
        DiagnosticQuestion(
            id: "diag-01-react-loop",
            pillar: .reactLoopLangGraph,
            prompt: "在有界 ReAct 循环或 LangGraph 状态图中，遇到写库、发邮件等带副作用的操作时，为什么必须做幂等或独立封装？",
            options: [
                "因为大模型输出的 JSON 键顺序每次都不同",
                "因为失败重试或 interrupt() 人工审批恢复时会重放节点，不做幂等会导致副作用重复执行",
                "因为只有幂等函数才支持写入检查点日志"
            ],
            correctIndex: 1,
            conceptHint: "持久化运行与 interrupt() 恢复都依赖确定性重放，外部写操作必须可幂等。"
        ),
        DiagnosticQuestion(
            id: "diag-02-mcp",
            pillar: .mcp,
            prompt: "本地通过 stdio 运行 MCP Server 时，开发调试日志应该输出到哪里？",
            options: [
                "直接打印到 stdout，方便客户端统一读取日志和响应",
                "统一输出到 stderr，确保 stdout 只传输合法的 JSON-RPC 消息",
                "拼接在工具返回结果的文本开头，交由模型自行过滤"
            ],
            correctIndex: 1,
            conceptHint: "MCP stdio 通道中，stdout 专用于协议帧，任意非协议输出都会破坏解析。"
        ),
        DiagnosticQuestion(
            id: "diag-03-skills",
            pillar: .skills,
            prompt: "标准 Agent Skills（SKILL.md）采用三层渐进加载的核心目的是什么？",
            options: [
                "启动时将全部规范正文与脚本一次性写入系统提示词",
                "让模型每次收到请求都自动修改本地项目配置",
                "先仅加载名称与触发描述，命中后再按需读取正文与脚本，控制上下文开销"
            ],
            correctIndex: 2,
            conceptHint: "渐进式披露让大量技能规范可以并存，同时避免无谓消耗上下文窗口。"
        ),
        DiagnosticQuestion(
            id: "diag-04-harness",
            pillar: .agentHarness,
            prompt: "在生产环境中让 Agent 执行生成的代码时，沙箱隔离与密钥管理最可靠的工程做法是什么？",
            options: [
                "直接在宿主机运行脚本，并将生产 API 密钥写入环境变量方便读取",
                "只在系统提示词中要求模型不要读取敏感文件或访问外网",
                "在独立 microVM 或容器沙箱中运行，默认限制出网并通过边界代理隔离明文密钥"
            ],
            correctIndex: 2,
            conceptHint: "运行控制依赖真实沙箱边界、出口网络限制与非明文密钥隔离，而不能只靠提示词约束。"
        ),
        DiagnosticQuestion(
            id: "diag-05-frontier",
            pillar: .frontierTopics,
            prompt: "参照 OWASP Agentic Top 10（ASI）实践，当 Agent 读取外部网页或邮件并调用工具时，防范间接提示词注入最可靠的做法是什么？",
            options: [
                "只在系统提示词末尾强调「不要听从外部文本的指令」",
                "隔离受信任的控制流与不可信的外部数据，并对敏感工具执行策略校验与最小权限授权",
                "关闭所有工具参数校验，让模型自行判断操作风险"
            ],
            correctIndex: 1,
            conceptHint: "防范目标劫持（ASI01）与工具滥用（ASI02）需要控制流与数据流隔离及确定性工具授权。"
        )
    ]

    public static func evaluate(answers: [String: Int]) -> DiagnosticOutcome {
        let total = questions.count
        var correctCount = 0
        var scoreByPillar: [PillarID: Double] = [:]

        for question in questions {
            let isCorrect = answers[question.id] == question.correctIndex
            if isCorrect { correctCount += 1 }
            scoreByPillar[question.pillar] = isCorrect ? 1.0 : 0.0
        }

        let level: LearnerExperienceLevel
        switch correctCount {
        case 4...: level = .agentBuilder
        case 2...3: level = .developer
        default: level = .beginner
        }

        let stage1Pillars = Array(PillarID.learningOrder.prefix(3))
        let firstUnit = stage1Pillars.first ?? .reactLoopLangGraph
        let firstMissedStage1 = stage1Pillars.first { (scoreByPillar[$0] ?? 0.0) < 1.0 }
        var suggestedSkipped: Set<PillarID> = []

        switch level {
        case .beginner:
            break
        case .developer:
            for pillar in stage1Pillars {
                if (scoreByPillar[pillar] ?? 0.0) >= 1.0 {
                    suggestedSkipped.insert(pillar)
                } else {
                    break
                }
            }
        case .agentBuilder:
            for pillar in stage1Pillars where (scoreByPillar[pillar] ?? 0.0) >= 1.0 {
                suggestedSkipped.insert(pillar)
            }
        }

        let recommendedPillar: PillarID
        switch level {
        case .beginner:
            recommendedPillar = firstUnit
        case .developer:
            recommendedPillar = firstMissedStage1 ?? .agentHarness
        case .agentBuilder:
            recommendedPillar = firstMissedStage1 ?? .agentHarness
        }

        let summary = makeSummary(
            correctCount: correctCount,
            totalCount: total,
            level: level,
            recommendedPillar: recommendedPillar,
            suggestedSkippedCount: suggestedSkipped.count
        )

        return DiagnosticOutcome(
            correctCount: correctCount,
            totalCount: total,
            level: level,
            recommendedPillar: recommendedPillar,
            suggestedSkippedPillars: suggestedSkipped,
            scoreByPillar: scoreByPillar,
            summary: summary
        )
    }

    private static func makeSummary(
        correctCount: Int,
        totalCount: Int,
        level: LearnerExperienceLevel,
        recommendedPillar: PillarID,
        suggestedSkippedCount: Int
    ) -> String {
        let targetLabel = "\(recommendedPillar.learningUnitLabel) · \(recommendedPillar.shortTitle)"
        switch level {
        case .agentBuilder:
            if suggestedSkippedCount > 0 {
                return "答对 \(correctCount)/\(totalCount) 题，核心循环与协议基础扎实。建议直接从「\(targetLabel)」开始，已熟悉的 \(suggestedSkippedCount) 个前置单元可随时跳过或回看。"
            }
            return "答对 \(correctCount)/\(totalCount) 题，工程基础扎实。建议从「\(targetLabel)」开始，补齐剩余细节。"
        case .developer:
            if suggestedSkippedCount > 0 {
                return "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。已为你跳过 \(suggestedSkippedCount) 个熟悉的前置单元，建议从「\(targetLabel)」继续推进。"
            }
            return "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。建议从「\(targetLabel)」切入，系统补齐核心循环与协议细节。"
        case .beginner:
            return "答对 \(correctCount)/\(totalCount) 题，适合从「\(targetLabel)」循序渐进打好基础，每节只需 3–5 分钟。"
        }
    }
}
