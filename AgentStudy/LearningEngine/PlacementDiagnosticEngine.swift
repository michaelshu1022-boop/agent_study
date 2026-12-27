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

/// Pure, stateless placement diagnostic covering MCP, Skills, A2A, Harness, and Agent Security.
public enum PlacementDiagnosticEngine: Sendable {
    public static let questions: [DiagnosticQuestion] = [
        DiagnosticQuestion(
            id: "diag-01-mcp",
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
            id: "diag-02-skills",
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
            id: "diag-03-a2a",
            pillar: .a2a,
            prompt: "在 A2A 多智能体协作中，当一个 Task 已进入 completed 终态后，如果要围绕同一会话继续追问，规范做法是什么？",
            options: [
                "携带原有 contextId 发起新 Task，保持已结束任务记录不可变",
                "把原 Task 状态从 completed 改回 working 继续追加步骤",
                "跳过 Agent Card 直接调用对方内部私有函数"
            ],
            correctIndex: 0,
            conceptHint: "A2A 遵循终态不可变原则，多轮延续通过共享 contextId 创建新任务实现。"
        ),
        DiagnosticQuestion(
            id: "diag-04-harness",
            pillar: .agentHarness,
            prompt: "在有界循环或 LangGraph 状态图中，遇到写库、发邮件等带副作用的操作时，为什么必须做幂等或独立封装？",
            options: [
                "因为大模型输出的 JSON 键顺序每次都不同",
                "因为失败重试或人工审批恢复时会重放节点，不做幂等会导致副作用重复执行",
                "因为只有幂等函数才支持输出结构化日志"
            ],
            correctIndex: 1,
            conceptHint: "持久化运行与 interrupt() 恢复都依赖确定性重放，外部写操作必须可幂等。"
        ),
        DiagnosticQuestion(
            id: "diag-05-security",
            pillar: .frontierTopics,
            prompt: "当 Agent 读取外部网页或邮件内容并调用工具时，防范「间接提示词注入」最可靠的工程做法是什么？",
            options: [
                "只在系统提示词末尾强调「不要听从外部文本的指令」",
                "直接禁用所有工具参数校验，让模型自由判断安全性",
                "隔离受信任的控制流与不可信的外部数据流，并对敏感工具执行策略校验与最小权限控制"
            ],
            correctIndex: 2,
            conceptHint: "纯提示词约束容易被绕过，生产防护需要数据与控制流隔离及工具边界授权。"
        )
    ]

    public static func evaluate(answers: [String: Int]) -> DiagnosticOutcome {
        let total = questions.count
        var correctCount = 0
        var scoreByPillar: [PillarID: Double] = [:]

        for question in questions {
            let selected = answers[question.id]
            let isCorrect = selected == question.correctIndex
            if isCorrect {
                correctCount += 1
            }
            scoreByPillar[question.pillar] = isCorrect ? 1.0 : 0.0
        }

        let level: LearnerExperienceLevel
        switch correctCount {
        case 4...:
            level = .agentBuilder
        case 2...3:
            level = .developer
        default:
            level = .beginner
        }

        let stage1Pillars: [PillarID] = [.mcp, .skills, .a2a]
        let firstMissedStage1 = stage1Pillars.first { (scoreByPillar[$0] ?? 0.0) < 1.0 }
        var suggestedSkipped: Set<PillarID> = []

        if correctCount >= 2 {
            for pillar in stage1Pillars where (scoreByPillar[pillar] ?? 0.0) >= 1.0 {
                suggestedSkipped.insert(pillar)
            }
        }
        if correctCount == total, (scoreByPillar[.agentHarness] ?? 0.0) >= 1.0 {
            suggestedSkipped.insert(.agentHarness)
        }

        let recommendedPillar: PillarID
        switch level {
        case .beginner:
            recommendedPillar = .mcp
        case .developer:
            if firstMissedStage1 == nil {
                recommendedPillar = .agentHarness
            } else if (scoreByPillar[.mcp] ?? 0.0) >= 1.0, let missed = firstMissedStage1 {
                recommendedPillar = missed
            } else {
                recommendedPillar = .mcp
            }
        case .agentBuilder:
            if firstMissedStage1 == nil {
                if (scoreByPillar[.agentHarness] ?? 0.0) < 1.0 {
                    recommendedPillar = .agentHarness
                } else {
                    recommendedPillar = .reactLoopLangGraph
                }
            } else if let missed = firstMissedStage1 {
                recommendedPillar = missed
            } else {
                recommendedPillar = .reactLoopLangGraph
            }
        }

        let summary = makeSummary(
            correctCount: correctCount,
            totalCount: total,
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
        recommendedPillar: PillarID,
        suggestedSkippedCount: Int
    ) -> String {
        if correctCount >= 4 {
            return "答对 \(correctCount)/\(totalCount) 题，核心协议与工程基础很扎实。建议从「\(recommendedPillar.worldCode) · \(recommendedPillar.shortTitle)」开始，已熟悉的 \(suggestedSkippedCount) 个基础单元可随时跳过或复习。"
        }
        if correctCount >= 2 {
            return "答对 \(correctCount)/\(totalCount) 题，已具备不错的工程直觉。建议从「\(recommendedPillar.worldCode) · \(recommendedPillar.shortTitle)」切入，补齐关键协议细节。"
        }
        return "答对 \(correctCount)/\(totalCount) 题，很适合从「第 1 单元 · MCP 工具协议」循序渐进打好基础，每节只需 3–5 分钟。"
    }
}
