import Foundation

/// Stage 2 canonical aliases preserving full Swift 6 source parity with `CoachingFeedback`
/// and `AttemptEvaluationResult` across `InteractiveLabs` and `Tests`.
public typealias ChallengeCoaching = CoachingFeedback
public typealias PracticeEvaluationResult = AttemptEvaluationResult

/// Five mainstream Agent collaboration & control paradigms contrasted along control ownership,
/// context handoff mechanism, primary failure mode, and production guardrails.
public enum AgentParadigmKind: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case routerWorkflow = "router-workflow"
    case copilot = "copilot"
    case autopilot = "autopilot"
    case orchestratorWorker = "orchestrator-worker"
    case swarm = "swarm"

    public var id: String { rawValue }
    public var chineseTitle: String { metadata.chineseTitle }
    public var shortTag: String { metadata.shortTag }
    public var controlOwnerLabel: String { metadata.controlOwnerLabel }
    public var contextTransferMode: String { metadata.contextTransferMode }
    public var bestForSummary: String { metadata.bestForSummary }
    public var primaryFailureMode: String { metadata.primaryFailureMode }
    public var guardrails: [String] { metadata.guardrails }
    public var sfSymbol: String { metadata.sfSymbol }

    private struct Metadata: Sendable {
        let chineseTitle: String
        let shortTag: String
        let controlOwnerLabel: String
        let contextTransferMode: String
        let bestForSummary: String
        let primaryFailureMode: String
        let guardrails: [String]
        let sfSymbol: String
    }

    private var metadata: Metadata {
        switch self {
        case .routerWorkflow:
            Metadata(
                chineseTitle: "路由流水线",
                shortTag: "Router",
                controlOwnerLabel: "确定性规则与分类器分流",
                contextTransferMode: "Deterministic Route",
                bestForSummary: "意图边界清晰、低成本且要求严格 SLA 的高频分流与标准作业流水线。",
                primaryFailureMode: "分类阈值漂移导致复杂长尾请求落入错误分支，缺乏兜底回退。",
                guardrails: [
                    "所有路由分支必须声明明确 JSON Schema 与默认兜底队列",
                    "低置信度请求自动降级至人工或高阶规划节点",
                    "按分支独立监控命中率、延迟与误路由告警"
                ],
                sfSymbol: "arrow.triangle.branch"
            )
        case .copilot:
            Metadata(
                chineseTitle: "副驾驶协同",
                shortTag: "Copilot",
                controlOwnerLabel: "由人类全程主导与确认",
                contextTransferMode: "Shared State",
                bestForSummary: "IDE 编码重构、文档合写等需要毫秒级交互与人类逐次确认的高频协作场景。",
                primaryFailureMode: "人类改完共享工作区后未作废旧建议，产生过时补丁冲突或越权覆盖。",
                guardrails: [
                    "共享文档每次编辑递增版本号，自动作废未采纳的旧行内建议",
                    "所有写入操作必须以 Diff 预览呈现，待人类显式确认后落盘",
                    "严禁在交互会话中悄悄切换为后台静默覆盖文件"
                ],
                sfSymbol: "person.2.fill"
            )
        case .autopilot:
            Metadata(
                chineseTitle: "后台自动执行",
                shortTag: "Autopilot",
                controlOwnerLabel: "后台代理自主推进，人类审合并",
                contextTransferMode: "Autonomous Queue",
                bestForSummary: "夜间批量依赖升级、自动化回归修复等可异步验收、容忍分钟级交付的批处理任务。",
                primaryFailureMode: "缺乏独立沙箱分支与预算熔断，导致静默改坏生产文件或过度消耗 Token。",
                guardrails: [
                    "强制运行在隔离 Worktree 或独立 PR 分支，禁止直写主干工作区",
                    "配置步数上限、Token 预算限制与只读测试集校验门禁",
                    "交付结果附带可复现测试回执，最终合并权留给人类评审"
                ],
                sfSymbol: "bolt.horizontal.circle.fill"
            )
        case .orchestratorWorker:
            Metadata(
                chineseTitle: "中控编排",
                shortTag: "Orchestrator",
                controlOwnerLabel: "中央编排器统筹，专员按契约执行",
                contextTransferMode: "Central Dispatch",
                bestForSummary: "高合规多仓库构建、跨模块拆分与独立审查等需要强秩序与统一审计的复杂工程。",
                primaryFailureMode: "中控单点上下文迅速膨胀，或把原始全量日志回灌造成注意力下降。",
                guardrails: [
                    "编排器只发派带文件边界与验收标准的窄契约，不直接编写业务代码",
                    "专员回传结构化摘要与只读证据路径，防止中控上下文膨胀",
                    "引入独立审核角色核对 Diff 与盲测结果后再统一合流"
                ],
                sfSymbol: "person.3.sequence.fill"
            )
        case .swarm:
            Metadata(
                chineseTitle: "去中心化接力",
                shortTag: "Swarm",
                controlOwnerLabel: "专员按需接力移交控制权",
                contextTransferMode: "Handoff",
                bestForSummary: "售前咨询转账单核查再转工单排障等动态切换专长、边界随对话演化的多专员协作。",
                primaryFailureMode: "两位专员互相转交触发循环死锁，或交接时丢失已核验上下文让用户反复复述。",
                guardrails: [
                    "强制配置 maxHops 跳数上限与已访问节点环路检测，及时中断循环转交",
                    "每次 Handoff 必须携带结构化摘要载荷（用户意图、已核验事实、禁重问清单）",
                    "触发熔断后确定性转交人工坐席并保留完整交接轨迹"
                ],
                sfSymbol: "arrow.triangle.2.circlepath.circle.fill"
            )
        }
    }
}

/// Real-world engineering scenario challenging learners to pick the right Agent paradigm.
public struct AgentParadigmScenario: Codable, Hashable, Identifiable, Sendable {
    public let id: String, title: String, missionBrief: String
    public let latencyConstraint: String, humanSteerRequirement: String
    public let recommendedParadigm: AgentParadigmKind
    public let rationale: String, antiPatternWarning: String
    public let coaching: ChallengeCoaching

    public init(
        id: String, title: String, missionBrief: String,
        latencyConstraint: String, humanSteerRequirement: String,
        recommendedParadigm: AgentParadigmKind, rationale: String,
        antiPatternWarning: String, coaching: ChallengeCoaching
    ) {
        self.id = id; self.title = title; self.missionBrief = missionBrief
        self.latencyConstraint = latencyConstraint; self.humanSteerRequirement = humanSteerRequirement
        self.recommendedParadigm = recommendedParadigm; self.rationale = rationale
        self.antiPatternWarning = antiPatternWarning; self.coaching = coaching
    }

    /// Non-spoiler pre-submit reasoning heuristic guiding paradigm trade-off analysis.
    public var guidingHint: String {
        switch id {
        case "paradigm-copilot-ide":
            return "先判断人机是否共享同一实时编辑缓冲、对延迟的要求有多高，以及每次改动由谁主导确认；提交后可查看完整选型解析。"
        case "paradigm-autopilot-deps":
            return "关注任务是否允许异步长时间推进、能否通过自动化测试客观验收，以及人类介入发生在哪个阶段；提交后可查看完整选型解析。"
        case "paradigm-swarm-support":
            return "观察用户诉求是否在对话中跨领域动态演变，思考专长切换更适合静态路由、中央统筹还是按需接力；提交后可查看完整选型解析。"
        case "paradigm-orchestrator-release":
            return "重点权衡跨仓库权限边界、多阶段依赖秩序与合流前的独立审计要求；提交后可查看完整选型解析。"
        case "paradigm-router-triage":
            return "先看意图集合是否固定、延迟上限是否严苛，再判断是否有必要引入重型多轮推理；提交后可查看完整选型解析。"
        default:
            return "从响应延迟、人工控制权归属与上下文交接方式三个维度权衡各范式边界；提交后可查看完整选型解析。"
        }
    }
}

/// Deterministic audit output returned by `AgentParadigmEngine.simulateSwarmHandoff`.
public struct SwarmHandoffAudit: Hashable, Sendable {
    public let executedHops: Int, loopDetected: Bool, contextPreserved: Bool, terminatedReason: String

    public init(executedHops: Int, loopDetected: Bool, contextPreserved: Bool, terminatedReason: String) {
        self.executedHops = executedHops; self.loopDetected = loopDetected
        self.contextPreserved = contextPreserved; self.terminatedReason = terminatedReason
    }
}

/// Deterministic turn audit contrasting Copilot shared-state invalidation vs. Autopilot queue isolation.
public struct CopilotTurnAudit: Hashable, Sendable {
    public let humanRetainedControl: Bool, suggestionInvalidatedOnEdit: Bool
    public let sharedStateVersion: Int, summary: String

    public init(humanRetainedControl: Bool, suggestionInvalidatedOnEdit: Bool, sharedStateVersion: Int, summary: String) {
        self.humanRetainedControl = humanRetainedControl
        self.suggestionInvalidatedOnEdit = suggestionInvalidatedOnEdit
        self.sharedStateVersion = sharedStateVersion; self.summary = summary
    }
}

/// Pure, deterministic `Sendable` engine powering the Agent Paradigm Lab and unit tests.
public enum AgentParadigmEngine: Sendable {
    public static let scenarios: [AgentParadigmScenario] = [
        AgentParadigmScenario(
            id: "paradigm-copilot-ide",
            title: "IDE 行内重构辅助",
            missionBrief: "工程师正在核心支付模块中编写并发改造，希望 AI 根据光标周边代码实时提供行内 Diff 建议；一旦工程师继续输入，旧建议必须立即作废。",
            latencyConstraint: "低延迟 < 400ms",
            humanSteerRequirement: "人类逐次确认",
            recommendedParadigm: .copilot,
            rationale: "高实时交互且共享同一编辑器缓冲区，适合由 Copilot 维护 Shared State 版本号，人一改代码立刻作废旧建议。",
            antiPatternWarning: "若错用 Autopilot 后台直改工作区，会和开发者手写改动互相覆盖，破坏本地源码状态。",
            coaching: ChallengeCoaching(
                whatHit: "忽略了“共享编辑态 + 低延迟响应 + 人类逐次确认”三大副驾驶特征，选错了控制权边界。",
                prodBlast: "上线后后台代理与开发者同时写入同一文件，导致未保存改动被静默覆盖，破坏研发信任。",
                mantra: "人机共写同一屏优先选 Copilot：由人类主导确认，状态变更即作废旧建议。"
            )
        ),
        AgentParadigmScenario(
            id: "paradigm-autopilot-deps",
            title: "夜间批量依赖升级",
            missionBrief: "凌晨 2 点需要给 18 个微服务仓库升级安全补丁、运行全量单元测试并提交带测试回执的 PR，工程师次日早上统一 Review 合并。",
            latencyConstraint: "异步批处理 30 分钟",
            humanSteerRequirement: "合并前人工评审",
            recommendedParadigm: .autopilot,
            rationale: "任务可完全异步、验收标准由自动化单测保障，交给 Autopilot 在隔离分支队列自主推进、次日统一验收效率最高。",
            antiPatternWarning: "若强行做成 Copilot，等于夜间需要工程师逐行交互确认，完全丧失异步批处理价值。",
            coaching: ChallengeCoaching(
                whatHit: "把适合异步隔离执行的过夜批处理任务错配成了同步交互或多专员对话模式。",
                prodBlast: "要么无人值守卡在等待人类确认，要么缺乏独立分支与预算护栏污染主干分支。",
                mantra: "异步批处理、测试可自动验收、通过 PR 合并，适合带沙箱隔离的 Autopilot。"
            )
        ),
        AgentParadigmScenario(
            id: "paradigm-swarm-support",
            title: "多专员动态接力客服",
            missionBrief: "用户先咨询发票开具，聊到一半发现扣款重复，又追问接口 Webhook 报错；需要让账务、退款、技术排障专员按对话走向直接转交接力。",
            latencyConstraint: "对话级 1–2s 响应",
            humanSteerRequirement: "熔断后转人工兜底",
            recommendedParadigm: .swarm,
            rationale: "专长切换完全取决于实时对话分支，Swarm 通过显式 Handoff 工具把控制权与结构化摘要直接交给下一位专员，省去中控往返开销。",
            antiPatternWarning: "Swarm 必须配置 maxHops 跳数上限、环路检测与结构化摘要交接，否则容易陷入循环转单且丢失上下文。",
            coaching: ChallengeCoaching(
                whatHit: "没有识别出动态对话专长接力场景，选择了静态路由或过重的中央编排。",
                prodBlast: "若用静态路由，跨议题追问难以衔接；若用无护栏 Swarm，两位专员会循环转交影响用户体验。",
                mantra: "对话分支动态切换选 Swarm Handoff，但必须严格配置最大跳数与交接摘要。"
            )
        ),
        AgentParadigmScenario(
            id: "paradigm-orchestrator-release",
            title: "高合规多仓库发布审计",
            missionBrief: "一次金融核心升级需拆分接口契约、客户端改造、安全审计与独立测试四个阶段，严格限定每个角色的可写目录并产出可追溯签字报告。",
            latencyConstraint: "分钟级强审计流",
            humanSteerRequirement: "阶段门禁与最终放行",
            recommendedParadigm: .orchestratorWorker,
            rationale: "强合规与多模块并行依赖清晰的分工契约，Orchestrator-Worker 能严格限定目录所有权并在合流前执行独立审计。",
            antiPatternWarning: "若放任去中心化 Swarm 自由转交，多仓库依赖顺序和权限边界会失控，难以通过合规审计。",
            coaching: ChallengeCoaching(
                whatHit: "低估了跨仓库权限隔离与强审计秩序要求，没有采用中央编排统一调度与收口。",
                prodBlast: "多专员并发改写同一契约文件会引发合并冲突，且缺少独立审校导致缺陷流入发布包。",
                mantra: "强秩序、硬边界、多路并行与独立审计，应优先选择 Orchestrator-Worker。"
            )
        ),
        AgentParadigmScenario(
            id: "paradigm-router-triage",
            title: "三路工单确定性分流",
            missionBrief: "日均 50 万条用户工单进入网关，只需在 150ms 内按明确规则分流到“查物流 API / 退换货表单 / 人工风控”三条固定处理链。",
            latencyConstraint: "严格 SLA < 150ms",
            humanSteerRequirement: "低置信度转人工",
            recommendedParadigm: .routerWorkflow,
            rationale: "意图集合固定且高度结构化，Router 流水线用轻量分类器 + 确定性分支即可达成极低成本与稳定延迟。",
            antiPatternWarning: "用多智能体蜂群或中控去做三路固定分流属于过度设计，延迟和调用成本都会显著飙升。",
            coaching: ChallengeCoaching(
                whatHit: "把固定三路分流问题过度设计成了复杂多智能体协作，引入了不必要的不确定性与高延迟。",
                prodBlast: "高峰期网关延迟超标，Token 成本成倍增长，简单查询请求被迫走多轮推理。",
                mantra: "能用确定性 Router 流水线稳定解决的场景，不要过度引入重型多智能体。"
            )
        )
    ]

    public static func evaluateSelection(
        scenario: AgentParadigmScenario,
        chosen: AgentParadigmKind
    ) -> PracticeEvaluationResult {
        let isPassed = chosen == scenario.recommendedParadigm
        let deterministicID = "eval-paradigm-\(scenario.id)-\(chosen.rawValue)-\(isPassed ? "pass" : "fail")"

        return PracticeEvaluationResult(
            id: deterministicID,
            isPassed: isPassed,
            archetype: .protocolRoutingStepper,
            headline: isPassed
                ? "回答正确 · \(chosen.chineseTitle)（\(chosen.shortTag)）"
                : "范式不够匹配 · 推荐 \(scenario.recommendedParadigm.chineseTitle)",
            summary: isPassed ? scenario.rationale : scenario.antiPatternWarning,
            coaching: scenario.coaching,
            matchedCount: isPassed ? 1 : 0,
            expectedCount: 1,
            selectedItemIDs: [chosen.rawValue],
            correctItemIDs: [scenario.recommendedParadigm.rawValue]
        )
    }

    public static func simulateSwarmHandoff(
        route: [String],
        maxHops: Int,
        preserveSummaryPayload: Bool
    ) -> SwarmHandoffAudit {
        let hopLimit = max(1, maxHops)
        guard !route.isEmpty else {
            return SwarmHandoffAudit(
                executedHops: 0,
                loopDetected: false,
                contextPreserved: preserveSummaryPayload,
                terminatedReason: "交接路径为空，Swarm 保持待命。"
            )
        }

        var visited: Set<String> = []
        var executedHops = 0

        for agent in route {
            let normalized = agent.trimmingCharacters(in: .whitespacesAndNewlines)
            if visited.contains(normalized) {
                let contextNote = preserveSummaryPayload
                    ? "已保留结构化交接摘要并转交人工兜底。"
                    : "且未携带交接摘要，用户上下文已丢失。"
                return SwarmHandoffAudit(
                    executedHops: executedHops,
                    loopDetected: true,
                    contextPreserved: preserveSummaryPayload,
                    terminatedReason: "检测到专员「\(normalized)」循环转交，在第 \(executedHops) 跳立即熔断；\(contextNote)"
                )
            }
            if executedHops >= hopLimit {
                let contextNote = preserveSummaryPayload
                    ? "已保留完整摘要快照并安全降级。"
                    : "但交接摘要缺失，后续处理需重新向用户核实信息。"
                return SwarmHandoffAudit(
                    executedHops: executedHops,
                    loopDetected: true,
                    contextPreserved: preserveSummaryPayload,
                    terminatedReason: "跳数达到 maxHops=\(hopLimit) 上限并触发熔断；\(contextNote)"
                )
            }
            visited.insert(normalized)
            executedHops += 1
        }

        let summaryNote = preserveSummaryPayload
            ? "已完成 \(executedHops) 跳平滑交接，结构化上下文摘要完整无损。"
            : "虽完成 \(executedHops) 跳交接，但未透传结构化摘要，下一位专员缺少前序信息会导致用户重复描述。"
        return SwarmHandoffAudit(
            executedHops: executedHops,
            loopDetected: false,
            contextPreserved: preserveSummaryPayload,
            terminatedReason: summaryNote
        )
    }

    public static func simulateCopilotTurn(
        humanEditedSharedState: Bool,
        initialStateVersion: Int,
        isAutopilotMode: Bool
    ) -> CopilotTurnAudit {
        let baseVersion = max(0, initialStateVersion)
        let nextVersion = humanEditedSharedState ? baseVersion + 1 : baseVersion

        if isAutopilotMode {
            let summary = humanEditedSharedState
                ? "Autopilot 在后台独立队列按既定快照继续推进，不因工作区版本升至 v\(nextVersion) 而阻塞，合并前须经人工 PR 评审。"
                : "Autopilot 在后台隔离工作区自主推进批处理任务（v\(nextVersion)），完成测试验证后再提交人类评审。"
            return CopilotTurnAudit(
                humanRetainedControl: false,
                suggestionInvalidatedOnEdit: false,
                sharedStateVersion: nextVersion,
                summary: summary
            )
        }

        let summary = humanEditedSharedState
            ? "Copilot 捕获到人类编辑，共享状态升至 v\(nextVersion)，立即作废过时行内建议，控制权始终由人类掌握。"
            : "共享状态保持 v\(nextVersion)，Copilot 仅展示非侵入式行内建议，等待人类确认采纳。"
        return CopilotTurnAudit(
            humanRetainedControl: true,
            suggestionInvalidatedOnEdit: humanEditedSharedState,
            sharedStateVersion: nextVersion,
            summary: summary
        )
    }
}
