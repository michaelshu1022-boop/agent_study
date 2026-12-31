import Foundation

/// Four-tier career readiness ladder for Junior-to-Mid Agent Engineers (`L0` -> `L3`).
public enum CareerReadinessLevel: String, CaseIterable, Codable, Hashable, Comparable, Sendable {
    case l0Explorer = "l0_explorer"
    case l1JuniorBuilder = "l1_junior_builder"
    case l2ProductionEngineer = "l2_production_engineer"
    case l3SystemArchitect = "l3_system_architect"

    public var rank: Int {
        switch self { case .l0Explorer: 0; case .l1JuniorBuilder: 1; case .l2ProductionEngineer: 2; case .l3SystemArchitect: 3 }
    }

    public static func < (lhs: CareerReadinessLevel, rhs: CareerReadinessLevel) -> Bool { lhs.rank < rhs.rank }

    public var code: String {
        switch self { case .l0Explorer: "L0"; case .l1JuniorBuilder: "L1"; case .l2ProductionEngineer: "L2"; case .l3SystemArchitect: "L3" }
    }

    public var chineseTitle: String {
        switch self {
        case .l0Explorer: "入门学习期"
        case .l1JuniorBuilder: "初级开发工程师"
        case .l2ProductionEngineer: "中级生产工程师"
        case .l3SystemArchitect: "系统架构负责人"
        }
    }

    public var roleSummary: String {
        switch self {
        case .l0Explorer: "正在熟悉大模型 API、工作流拆解与工具调用基础，尚未建立外部反馈反思与评测体系。"
        case .l1JuniorBuilder: "能够手写有界工具循环、规范的 MCP 服务（2026 无状态 / stdio）与基础 2×2 评测集，达到初级开发标准。"
        case .l2ProductionEngineer: "可独立落地外部反馈反思、Trace 误差归因、组件级 F1 调优与持久化审批流，达到中级工程交付标准。"
        case .l3SystemArchitect: "7 个单元能力均衡达标，具备 CodeAct 规划、多智能体拓扑治理与五支柱 Agent Harness 安全架构设计能力。"
        }
    }

    public var nextMilestoneHint: String {
        switch self {
        case .l0Explorer: "优先完成工作流拆解、反思模式与工具调用课程，综合评分达到 25% 即可晋升 L1。"
        case .l1JuniorBuilder: "补齐各单元短板（最低单项 >= 20%）且综合评分达 55%，即可达到 L2 交付标准。"
        case .l2ProductionEngineer: "7 个单元推进至最低单项 >= 55% 且综合评分达 85%，达到 L3 架构师标准。"
        case .l3SystemArchitect: "各项核心能力均已达标，建议结合面试练习与间隔复习保持工程敏锐度。"
        }
    }
}

/// Normalized mastery axis for one of the 7 Plan A curriculum units on the competency radar.
public struct CareerAxisScore: Codable, Hashable, Identifiable, Sendable {
    public let pillar: PillarID
    public let normalizedScore: Double
    public let completedLessons: Int
    public let totalLessons: Int
    public let masteredCards: Int
    public var id: String { pillar.rawValue }
    public var percentage: Int { Int((normalizedScore * 100.0).rounded()) }

    public init(pillar: PillarID, normalizedScore: Double, completedLessons: Int, totalLessons: Int, masteredCards: Int) {
        self.pillar = pillar; self.normalizedScore = min(1.0, max(0.0, normalizedScore))
        self.completedLessons = max(0, completedLessons); self.totalLessons = max(1, totalLessons)
        self.masteredCards = max(0, masteredCards)
    }
}

/// Complete 7-axis competency radar evaluation and readiness tier verdict.
public struct CareerReadinessReport: Codable, Hashable, Sendable {
    public let axes: [CareerAxisScore]
    public let overallScore: Double
    public let level: CareerReadinessLevel
    public let weakestPillar: PillarID
    public let strongestPillar: PillarID
    public var overallPercentage: Int { Int((overallScore * 100.0).rounded()) }

    public init(
        axes: [CareerAxisScore], overallScore: Double, level: CareerReadinessLevel,
        weakestPillar: PillarID, strongestPillar: PillarID
    ) {
        self.axes = axes; self.overallScore = min(1.0, max(0.0, overallScore))
        self.level = level; self.weakestPillar = weakestPillar; self.strongestPillar = strongestPillar
    }
}

/// Actionable readiness item displayed in the Career Arena self-audit sheet.
public struct CareerSelfAuditItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let detail: String

    public init(id: String, title: String, detail: String) {
        self.id = id; self.title = title; self.detail = detail
    }
}

/// Pure deterministic evaluator computing the 7-axis radar and anti-gaming L0-L3 level.
public enum CareerReadinessEngine: Sendable {
    public static let selfAuditItems: [CareerSelfAuditItem] = [
        CareerSelfAuditItem(id: "audit-bounded-loop", title: "25 分钟内独立手写有界工具循环", detail: "包含 max_turns 步数上限、异常转 role:tool 回灌、输出截断与重复调用熔断。"),
        CareerSelfAuditItem(id: "audit-mcp-stderr", title: "合规 MCP 服务（2026 无状态 / stdio）与高危 HITL", detail: "分清 Tools/Resources/Prompts，远程用 2026-07-28 无状态核心与 SEP-2243 校验，本地 stdio 日志走 stderr，写删工具加人工审批并进沙盒。"),
        CareerSelfAuditItem(id: "audit-kv-cache", title: "保护 KV-Cache 前缀并降低单次任务成本", detail: "移除提示词头部的动态时间戳，持续监控 prompt_cache_hit_tokens 指标。"),
        CareerSelfAuditItem(id: "audit-hitl-resume", title: "实现无重放副作用的持久化人工审批流", detail: "单节点仅调用一次 interrupt()，写库操作独立成节点并携带幂等键。"),
        CareerSelfAuditItem(id: "audit-paradigm-fit", title: "准确区分低/中/高自主度与多智能体通信拓扑", detail: "按可控性需求选择线性流水线、层级主管、CodeAct 或去中心化接力。"),
        CareerSelfAuditItem(id: "audit-golden-ci", title: "搭建 2×2 评测集、Trace 误差归因表与组件级 F1", detail: "用二元 Yes/No Rubric 与组件 Precision/Recall/F1 替代主观体验验收。"),
        CareerSelfAuditItem(id: "audit-star-postmortem", title: "整理至少 2 个带 Trace 数据的故障分析案例", detail: "按 Baseline、异常现象、Trace 证据与指标变化完整陈述。")
    ]

    public static func evaluate(
        completedByPillar: [PillarID: Int], masteredByPillar: [PillarID: Int],
        totalLessonsPerPillar: Int = 8, selfAuditCompletedCount: Int = 0, selfAuditTotalCount: Int = 7
    ) -> CareerReadinessReport {
        let safeTotal = max(1, totalLessonsPerPillar)
        let axes: [CareerAxisScore] = PillarID.learningOrder.map { pillar in
            let completed = max(0, completedByPillar[pillar] ?? 0)
            let mastered = max(0, masteredByPillar[pillar] ?? 0)
            let score = min(1.0, max(0.0, min(1.0, Double(completed) / Double(safeTotal)) * 0.70 + min(1.0, Double(mastered) / Double(safeTotal)) * 0.30))
            return CareerAxisScore(
                pillar: pillar, normalizedScore: score, completedLessons: min(completed, safeTotal),
                totalLessons: safeTotal, masteredCards: min(mastered, safeTotal)
            )
        }
        let averageAxis = axes.reduce(0.0) { $0 + $1.normalizedScore } / Double(max(1, axes.count))
        let safeAuditTotal = max(1, selfAuditTotalCount)
        let auditRatio = Double(min(safeAuditTotal, max(0, selfAuditCompletedCount))) / Double(safeAuditTotal)
        let overall = min(1.0, max(0.0, averageAxis * 0.90 + auditRatio * 0.10))

        var weakest = axes[0]
        var strongest = axes[0]
        for axis in axes.dropFirst() {
            if axis.normalizedScore < weakest.normalizedScore { weakest = axis }
            if axis.normalizedScore > strongest.normalizedScore { strongest = axis }
        }
        let minAxis = weakest.normalizedScore
        let level: CareerReadinessLevel = if overall >= 0.85, minAxis >= 0.55 {
            .l3SystemArchitect
        } else if overall >= 0.55, minAxis >= 0.20 {
            .l2ProductionEngineer
        } else if overall >= 0.25 {
            .l1JuniorBuilder
        } else {
            .l0Explorer
        }
        return CareerReadinessReport(
            axes: axes, overallScore: overall, level: level,
            weakestPillar: weakest.pillar, strongestPillar: strongest.pillar
        )
    }
}

/// Six boolean architectural constraints fed into the 5-dimensional framework & paradigm decision engine.
public struct FrameworkDecisionInput: Codable, Hashable, Sendable {
    public var requiresHumanCoDriving: Bool
    public var requiresDurableApprovalResume: Bool
    public var requiresDecentralizedHandoff: Bool
    public var prefersMinimalTokenFootprint: Bool
    public var usesReasoningModelTools: Bool
    public var isDeterministicWorkflow: Bool

    public init(
        requiresHumanCoDriving: Bool = false, requiresDurableApprovalResume: Bool = false,
        requiresDecentralizedHandoff: Bool = false, prefersMinimalTokenFootprint: Bool = false,
        usesReasoningModelTools: Bool = false, isDeterministicWorkflow: Bool = false
    ) {
        self.requiresHumanCoDriving = requiresHumanCoDriving; self.requiresDurableApprovalResume = requiresDurableApprovalResume
        self.requiresDecentralizedHandoff = requiresDecentralizedHandoff; self.prefersMinimalTokenFootprint = prefersMinimalTokenFootprint
        self.usesReasoningModelTools = usesReasoningModelTools; self.isDeterministicWorkflow = isDeterministicWorkflow
    }
}

/// Concrete architecture stack and paradigm recommendation returned by `FrameworkDecisionEngine`.
public struct FrameworkRecommendation: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let primaryStack: String
    public let paradigmTag: String
    public let whyChoose: String
    public let tradeoffWarning: String
    public let linkedChapterCode: String
    public let linkedVaultCardNumber: Int

    public init(
        id: String, primaryStack: String, paradigmTag: String, whyChoose: String,
        tradeoffWarning: String, linkedChapterCode: String, linkedVaultCardNumber: Int
    ) {
        self.id = id; self.primaryStack = primaryStack; self.paradigmTag = paradigmTag
        self.whyChoose = whyChoose; self.tradeoffWarning = tradeoffWarning
        self.linkedChapterCode = linkedChapterCode; self.linkedVaultCardNumber = linkedVaultCardNumber
    }
}

/// Deterministic decision tree mapping engineering constraints to production stacks and Agent paradigms.
public enum FrameworkDecisionEngine: Sendable {
    public static func recommend(for input: FrameworkDecisionInput) -> FrameworkRecommendation {
        if input.isDeterministicWorkflow {
            return FrameworkRecommendation(
                id: "router-workflow", primaryStack: "低自主度工作流 / Router Pipeline", paradigmTag: "低自主 · 确定性流水线",
                whyChoose: "控制流固定且分支可枚举时，直接用宿主代码做任务拆解与路由编排，延迟最低且不会发生循环漂移。",
                tradeoffWarning: "如果业务频繁出现未预期的异常场景，硬编码分支难以自适应探索，应切换为半自主工具调用或规划架构。",
                linkedChapterCode: "2.2", linkedVaultCardNumber: 10)
        }
        if input.requiresHumanCoDriving {
            return FrameworkRecommendation(
                id: "copilot-codriving", primaryStack: "Copilot（人机协同 + HITL 确认）", paradigmTag: "Copilot · 人机协同",
                whyChoose: "用户与 Agent 共享实时编辑状态与上下文，提供低延迟建议，对写/删/付等破坏性动作保留人工最终确认权。",
                tradeoffWarning: "不要把长耗时后台批处理放进同步协同界面；共享状态必须携带版本号，防止覆盖用户刚做的修改。",
                linkedChapterCode: "4.5", linkedVaultCardNumber: 29)
        }
        if input.requiresDurableApprovalResume {
            return FrameworkRecommendation(
                id: "langgraph-supervisor", primaryStack: "LangGraph v1.x (Supervisor / StateGraph)", paradigmTag: "层级主管 · 持久化状态图",
                whyChoose: "通过显式 StateGraph 搭配 Checkpointer 检查点与 interrupt() 挂起恢复，适合跨天人工审批与状态回溯审计。",
                tradeoffWarning: "务必在顶层设置 recursion_limit，并将扣款、发邮件等外部副作用移出 interrupt() 所在节点，避免恢复重放导致重复执行。",
                linkedChapterCode: "7.3", linkedVaultCardNumber: 51)
        }
        if input.requiresDecentralizedHandoff {
            return FrameworkRecommendation(
                id: "swarm-handoff", primaryStack: "Swarm（去中心化 Handoff）", paradigmTag: "Swarm · 去中心化接力",
                whyChoose: "多个专业角色按上下文触发轻量 Peer Handoff，省去中心调度器单点瓶颈，适合开放式工单分流与动态协作。",
                tradeoffWarning: "必须限制最大跳数 max_hops 并用 Structured Outputs 传递结构化摘要载荷，防止 A->B->A 循环交接或复合失效率放大。",
                linkedChapterCode: "6.7", linkedVaultCardNumber: 47)
        }
        if input.usesReasoningModelTools {
            return FrameworkRecommendation(
                id: "deepseek-harness", primaryStack: "五支柱 Agent Harness + 推理模型适配层", paradigmTag: "Agent Harness · 推理链与护栏",
                whyChoose: "围绕循环边界、沙盒工具、验收门禁、状态持久化与故障恢复五大支柱搭建 Harness，并在同回合续传 reasoning_content 与前缀缓存以稳态降本。",
                tradeoffWarning: "同一用户回合连续调工具遗漏 reasoning_content 会触发 HTTP 400；出口需清洗 DSML 标签，并配齐步数上限与独立验收门禁。",
                linkedChapterCode: "7.6", linkedVaultCardNumber: 54)
        }
        if input.prefersMinimalTokenFootprint {
            return FrameworkRecommendation(
                id: "pi-raw-loop", primaryStack: "aisuite / 轻量原生工具循环", paradigmTag: "轻量内核 · Raw Loop / aisuite",
                whyChoose: "用极简系统提示词、清晰 Docstring 函数工具与 max_turns 步数上限直接掌控循环，减少黑盒抽象开销并方便按需扩展。",
                tradeoffWarning: "需要自行实现步数/费用熔断、路径归属校验与输出截断，不要将未隔离的原生循环直接暴露给多租户。",
                linkedChapterCode: "4.3", linkedVaultCardNumber: 27)
        }
        return FrameworkRecommendation(
            id: "autopilot-orchestrator", primaryStack: "层级主管 / CodeAct + 五支柱 Agent Harness", paradigmTag: "Autopilot · 后台异步编排",
            whyChoose: "适合异步长程交付任务，采用主控规划、子任务隔离执行与外部反馈反思，依托 Agent Harness 五大支柱与 2×2 评测门禁稳步交付。",
            tradeoffWarning: "后台自主运行不能依赖人工紧盯：必须配齐有界循环、沙盒隔离、只读测试验收门禁、检查点续跑与可审计的 OTel Trace 熔断。",
            linkedChapterCode: "7.5", linkedVaultCardNumber: 53)
    }
}

/// Single rubric verification point inside a SCORE / STAR interview scenario.
public struct ScoreStarCheckItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let dimensionTag: String
    public let prompt: String
    public init(id: String, dimensionTag: String, prompt: String) { self.id = id; self.dimensionTag = dimensionTag; self.prompt = prompt }
}

/// Interview practice scenario contrasting weak answers against structured senior-engineer answers.
public struct ScoreStarScenario: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let interviewQuestion: String
    public let paradigmFocus: String
    public let weakAnswer: String
    public let strongAnswer: String
    public let rubricChecks: [ScoreStarCheckItem]
    public var requiredCheckIDs: Set<String> { Set(rubricChecks.map(\.id)) }

    public init(
        id: String, title: String, interviewQuestion: String, paradigmFocus: String,
        weakAnswer: String, strongAnswer: String, rubricChecks: [ScoreStarCheckItem]
    ) {
        self.id = id; self.title = title; self.interviewQuestion = interviewQuestion; self.paradigmFocus = paradigmFocus
        self.weakAnswer = weakAnswer; self.strongAnswer = strongAnswer; self.rubricChecks = rubricChecks
    }
}

/// Deterministic rubric evaluation result for a learner's self-checked SCORE / STAR answer.
public struct ScoreStarAuditResult: Codable, Hashable, Sendable {
    public let completionRatio: Double
    public let isStrongHireSignal: Bool
    public let missingPrompts: [String]
    public let summary: String

    public init(completionRatio: Double, isStrongHireSignal: Bool, missingPrompts: [String], summary: String) {
        self.completionRatio = min(1.0, max(0.0, completionRatio)); self.isStrongHireSignal = isStrongHireSignal
        self.missingPrompts = missingPrompts; self.summary = summary
    }
}

/// Built-in SCORE / STAR interview scenarios and deterministic rubric evaluator.
public enum ScoreStarRubricEvaluator: Sendable {
    public static let scenarios: [ScoreStarScenario] = [
        ScoreStarScenario(
            id: "scenario-copilot-autopilot", title: "Copilot 与 Autopilot 产品边界",
            interviewQuestion: "设计代码重构助手时，什么场景适合做成 Copilot 人机协同，什么场景适合切到后台 Autopilot？",
            paradigmFocus: "Copilot vs Autopilot · 控制权与延迟",
            weakAnswer: "全部做成后台全自动 Autopilot 最省事，用户输入一句话直接自动修改代码并合并主干。",
            strongAnswer: "先按操作可逆性与验收确定性划定边界：需求尚不明确或需要实时共同编辑时选择 Copilot，通过状态版本号共享上下文并由人工最终确认；只有具备只读测试目录、沙箱隔离与自动化 CI 验收的批量迁移任务才交给后台 Autopilot。",
            rubricChecks: [
                ScoreStarCheckItem(id: "ca-scope", dimensionTag: "S · Scope", prompt: "按操作可逆性、延迟预算与人工确认频率划分人机协同与后台托管边界"),
                ScoreStarCheckItem(id: "ca-state", dimensionTag: "C · Compose", prompt: "说明 Copilot 共享编辑态版本号与防覆盖冲突机制"),
                ScoreStarCheckItem(id: "ca-guard", dimensionTag: "R · Resilience", prompt: "为 Autopilot 配齐沙箱、预算上限与自动化 CI 硬验收门禁"),
                ScoreStarCheckItem(id: "ca-eval", dimensionTag: "E · Economics", prompt: "对比人工采纳率、单次返工率与端到端任务成本指标")
            ]
        ),
        ScoreStarScenario(
            id: "scenario-swarm-supervisor", title: "Swarm 接力与 LangGraph Supervisor 权衡",
            interviewQuestion: "多智能体客服与运维编排场景中，你会选去中心化 Swarm Handoff 还是 LangGraph Supervisor 状态图？",
            paradigmFocus: "Swarm vs Orchestrator-Worker · 防环与审计",
            weakAnswer: "Swarm 看起来更灵活智能，让各个 Agent 自由互相转交就行，不需要写固定调度逻辑。",
            strongAnswer: "强调动态客服分流与轻量专家接力时可选 Swarm，但必须限制 max_hops、加入循环检测并传递结构化 Handoff 摘要以防上下文丢失；若涉及跨天审批、确定性合规流程或审计回滚，应选择 LangGraph Supervisor 搭配 PostgresSaver。",
            rubricChecks: [
                ScoreStarCheckItem(id: "ss-boundary", dimensionTag: "S · Scope", prompt: "对比动态开放分流（Swarm）与确定性审计流程（Supervisor）的适用范围"),
                ScoreStarCheckItem(id: "ss-handoff", dimensionTag: "C · Compose", prompt: "给出 Swarm 强制结构化摘要载荷避免交接丢上下文的方案"),
                ScoreStarCheckItem(id: "ss-loop", dimensionTag: "R · Resilience", prompt: "设置 max_hops 与跳链环路熔断阻止 A->B->A 循环交接"),
                ScoreStarCheckItem(id: "ss-audit", dimensionTag: "O · Observe", prompt: "用统一 trace_id 串联跨角色跳数、延迟与单任务成本记录")
            ]
        ),
        ScoreStarScenario(
            id: "scenario-kv-cache-cost", title: "KV-Cache 失效导致 10 倍成本异常分析",
            interviewQuestion: "请分享一次 Agent 线上成本异常飙升的排查经历，你是如何定位并验证修复效果的？",
            paradigmFocus: "STAR 案例分析 · KV-Cache 前缀稳定",
            weakAnswer: "上线后发现账单太贵，我就换了一个便宜的模型，自己试跑了几次感觉省钱了。",
            strongAnswer: "发版后单任务成本从 $0.02 涨到 $0.19：查看 9 字段 OTel Span 发现 prompt_cache_hit_tokens 跌至 0%，根因是系统提示词首行拼接了动态 datetime.now()，且中途增删了 tools[]。将动态时间移至末尾用户消息并改用工具掩码后，缓存命中率恢复至 86%，60 条黄金集 CI 零回归。",
            rubricChecks: [
                ScoreStarCheckItem(id: "kv-baseline", dimensionTag: "STAR · Baseline", prompt: "给出异常前后的单任务成本基线与预期预算上限"),
                ScoreStarCheckItem(id: "kv-trace", dimensionTag: "O · Observe", prompt: "列出 prompt_cache_hit_tokens 归零的 Span 定位证据"),
                ScoreStarCheckItem(id: "kv-fix", dimensionTag: "R · Resilience", prompt: "说明静态前缀固定、动态时间尾置与工具掩码替代动态增删的方案"),
                ScoreStarCheckItem(id: "kv-delta", dimensionTag: "E · Economics", prompt: "展示缓存命中率提升、单任务降本比例与 60 条黄金集无回归证明")
            ]
        ),
        ScoreStarScenario(
            id: "scenario-interrupt-duplicate", title: "LangGraph interrupt() 重复扣款故障分析",
            interviewQuestion: "审批流接入 LangGraph interrupt() 后，人工点一次同意却扣款两次，该如何根治？",
            paradigmFocus: "STAR 案例分析 · 幂等与无重放副作用",
            weakAnswer: "可能是前端按钮连点了两次，加个防抖把按钮置灰应该就不会重复扣款。",
            strongAnswer: "Trace 定位了真实原因：扣款接口写在了 interrupt() 同一节点之前，Command(resume=...) 恢复时节点从头重放导致二次扣款。完整修复包括三步：将副作用迁移至独立执行节点、单节点仅调用一次 interrupt() 并由条件边回环、为支付请求绑定业务幂等键并补齐进程重启恢复单测。",
            rubricChecks: [
                ScoreStarCheckItem(id: "id-root", dimensionTag: "O · Observe", prompt: "准确说明 interrupt() 恢复会从节点开头重放执行这一底层机制"),
                ScoreStarCheckItem(id: "id-split", dimensionTag: "C · Compose", prompt: "将审批暂停与真实写库/扣款拆分为独立节点且禁止 while True: interrupt()"),
                ScoreStarCheckItem(id: "id-idem", dimensionTag: "R · Resilience", prompt: "在外部副作用接口补充确定性业务幂等键实现双重保障"),
                ScoreStarCheckItem(id: "id-test", dimensionTag: "E · Economics", prompt: "补齐进程重启恢复与重复 resume 零二次扣款的自动化回归单测")
            ]
        )
    ]

    public static func evaluate(selectedCheckIDs: Set<String>, requiredCheckIDs: Set<String>) -> ScoreStarAuditResult {
        guard !requiredCheckIDs.isEmpty else {
            return ScoreStarAuditResult(completionRatio: 1.0, isStrongHireSignal: true, missingPrompts: [], summary: "当前核对项为空，默认通过自检。")
        }
        var promptByID: [String: String] = [:]
        for scenario in scenarios { for item in scenario.rubricChecks { promptByID[item.id] = item.prompt } }
        let matchedCount = requiredCheckIDs.intersection(selectedCheckIDs).count
        let ratio = min(1.0, max(0.0, Double(matchedCount) / Double(requiredCheckIDs.count)))
        let missingPrompts = requiredCheckIDs.subtracting(selectedCheckIDs).sorted().map { promptByID[$0] ?? $0 }
        let isStrongHire = ratio >= 0.75
        let summary = missingPrompts.isEmpty
            ? "回答非常完整：边界划分、架构权衡、容错机制与量化指标均已覆盖。"
            : (isStrongHire
                ? "已达到优秀面试回答标准（\(matchedCount)/\(requiredCheckIDs.count)），补齐剩余 \(missingPrompts.count) 项会更完整。"
                : "当前覆盖 \(matchedCount)/\(requiredCheckIDs.count) 项，还缺少关键工程细节，建议先补齐后再作答。")
        return ScoreStarAuditResult(completionRatio: ratio, isStrongHireSignal: isStrongHire, missingPrompts: missingPrompts, summary: summary)
    }
}
