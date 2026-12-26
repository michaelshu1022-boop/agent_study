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
        case .l0Explorer: "调包探索期"
        case .l1JuniorBuilder: "初级构建者"
        case .l2ProductionEngineer: "中级生产工程师"
        case .l3SystemArchitect: "系统架构负责人"
        }
    }

    public var roleSummary: String {
        switch self {
        case .l0Explorer: "刚摸清协议与工具轮廓，尚未建立有界护栏与自动化评测防线。"
        case .l1JuniorBuilder: "能手写有界工具循环、干净 stdio MCP 与基础黄金评测集，达标初级入行线。"
        case .l2ProductionEngineer: "可独立交付缓存保卫、持久化审批、可观测账本与 CI 回归体系，达标核心毕业线。"
        case .l3SystemArchitect: "九大支柱均衡过线，具备多智能体编排、跨组织 A2A 治理与安全隔离架构力。"
        }
    }

    public var nextMilestoneHint: String {
        switch self {
        case .l0Explorer: "优先打通有界循环与核心协议微课，综合就绪度达到 25% 即可迈入 L1。"
        case .l1JuniorBuilder: "补齐所有支柱短板（最低轴 >= 20%）且综合分达 55%，即可跨过 L2 交付线。"
        case .l2ProductionEngineer: "九大支柱全线推进至最低轴 >= 55% 且综合分达 85%，冲刺 L3 架构负责人。"
        case .l3SystemArchitect: "全支柱已达架构标尺，建议持续结合 SCORE/STAR 复盘与手账间隔巩固保持敏锐度。"
        }
    }
}

/// Normalized mastery axis for one of the 9 curriculum worlds on the competency radar.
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

/// Complete 9-axis competency radar evaluation and readiness tier verdict.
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

/// Pure deterministic evaluator computing the 9-axis radar and anti-gaming L0-L3 level.
public enum CareerReadinessEngine: Sendable {
    public static let selfAuditItems: [CareerSelfAuditItem] = [
        CareerSelfAuditItem(id: "audit-bounded-loop", title: "25 分钟脱离框架手写有界工具循环", detail: "配齐 max_steps、异常转 role:tool、输出截断与 3 次同参熔断。"),
        CareerSelfAuditItem(id: "audit-mcp-stderr", title: "零污染 stdio MCP Server 与防投毒校验", detail: "日志严格输出至 stderr，对外部工具返回实施不可信隔离。"),
        CareerSelfAuditItem(id: "audit-kv-cache", title: "守护 KV-Cache 前缀并压降单工单成本", detail: "剥离头部动态时间戳，监控 prompt_cache_hit_tokens 账本。"),
        CareerSelfAuditItem(id: "audit-hitl-resume", title: "实现无重放副作用的持久化人工审批流", detail: "单节点仅 interrupt() 一次，写库操作独立落点并带幂等键。"),
        CareerSelfAuditItem(id: "audit-paradigm-fit", title: "清晰划清五大 Agent 范式选型边界", detail: "区分 Router / Copilot / Autopilot / Orchestrator-Worker / Swarm。"),
        CareerSelfAuditItem(id: "audit-golden-ci", title: "搭建 50+ 条黄金评测集与确定性断言 CI", detail: "用 Pass^k 与改版前后量化指标取代主观体感验收。"),
        CareerSelfAuditItem(id: "audit-star-postmortem", title: "沉淀至少 2 个带 Trace 实证的踩坑复盘", detail: "按 Baseline -> Surprise -> Trace -> Metric Delta 完整作答。")
    ]

    public static func evaluate(
        completedByPillar: [PillarID: Int], masteredByPillar: [PillarID: Int],
        totalLessonsPerPillar: Int = 7, selfAuditCompletedCount: Int = 0, selfAuditTotalCount: Int = 7
    ) -> CareerReadinessReport {
        let safeTotal = max(1, totalLessonsPerPillar)
        let axes: [CareerAxisScore] = PillarID.allCases.map { pillar in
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
                id: "router-workflow", primaryStack: "Router / Workflow Pipeline", paradigmTag: "Router · 确定性流水线",
                whyChoose: "控制流固定且分支可枚举时，由宿主代码直连意图路由与确定性流水线，延迟最低且零循环漂移。",
                tradeoffWarning: "若上游需求频繁出现未预见异常堆栈，硬编码分支会失去自适应探索能力，需及时退回受控循环。",
                linkedChapterCode: "7.2", linkedVaultCardNumber: 44)
        }
        if input.requiresHumanCoDriving {
            return FrameworkRecommendation(
                id: "copilot-codriving", primaryStack: "Copilot (人机共驾)", paradigmTag: "Copilot · 人机共驾",
                whyChoose: "用户与 Agent 共享实时编辑态与光标上下文，提供低延迟行内建议并由人类握紧最终确认方向盘。",
                tradeoffWarning: "严禁把长耗时后台批处理硬塞进同步共驾界面；共享状态必须带版本号防止覆盖人类刚做的修改。",
                linkedChapterCode: "5.1", linkedVaultCardNumber: 29)
        }
        if input.requiresDurableApprovalResume {
            return FrameworkRecommendation(
                id: "langgraph-supervisor", primaryStack: "LangGraph v1.x (Supervisor / StateGraph)", paradigmTag: "Orchestrator-Worker · 持久化状态图",
                whyChoose: "显式 StateGraph 配 PostgresSaver 检查点与 interrupt() 挂起恢复，天然胜任跨天人工审批与时光倒流审计。",
                tradeoffWarning: "务必显式设置顶层 recursion_limit，且把扣款/发邮件等副作用挪出 interrupt() 所在节点防止重放翻车。",
                linkedChapterCode: "7.6", linkedVaultCardNumber: 48)
        }
        if input.requiresDecentralizedHandoff {
            return FrameworkRecommendation(
                id: "swarm-handoff", primaryStack: "Swarm (蜂群 Handoff)", paradigmTag: "Swarm · 去中心化接力",
                whyChoose: "多专家角色按上下文触发轻量 Peer Handoff，免去中心调度器单点瓶颈，适合开放式分诊与灵活接力。",
                tradeoffWarning: "必须硬锁最大跳数 max_hops 与结构化摘要交接载荷，否则极易陷入 A->B->A 乒乓死循环或丢上下文。",
                linkedChapterCode: "5.2", linkedVaultCardNumber: 30)
        }
        if input.usesReasoningModelTools {
            return FrameworkRecommendation(
                id: "deepseek-harness", primaryStack: "DeepSeek Harness", paradigmTag: "推理外骨骼 · DeepSeek 适配器",
                whyChoose: "深度推理多步工具调用配合全轮次 reasoning_content 续传、硬盘前缀缓存与 defer_loading 可大幅砍低账单。",
                tradeoffWarning: "同轮工具调用缺漏 reasoning_content 会触发 HTTP 400，自部署长文本还须内置全角 DSML 容错修复解析器。",
                linkedChapterCode: "8.5", linkedVaultCardNumber: 54)
        }
        if input.prefersMinimalTokenFootprint {
            return FrameworkRecommendation(
                id: "pi-raw-loop", primaryStack: "PiAgent / Raw Loop", paradigmTag: "极简循环 · Pi / Raw Loop",
                whyChoose: "以 <1,000 Token 极简提示词与 4 把核心工具直接掌控循环，零黑盒抽象税且方便进程内热扩展。",
                tradeoffWarning: "自行维护四道停机契约、os.path.realpath 路径门禁与输出字节截断，切忌把裸循环直接暴露给多租户。",
                linkedChapterCode: "8.1", linkedVaultCardNumber: 50)
        }
        return FrameworkRecommendation(
            id: "autopilot-orchestrator", primaryStack: "Autopilot / Orchestrator-Worker", paradigmTag: "Autopilot · 后台自主编排",
            whyChoose: "面向异步长程交付任务，采用总指挥禁写 + 正交 Worker 隔离施工，并以确定性验收门禁把守最终产出。",
            tradeoffWarning: "后台自主执行绝不能依赖人工紧盯：必须配齐沙箱隔离、预算熔断器、只读测试目录与事后可审计 Trace。",
            linkedChapterCode: "9.2", linkedVaultCardNumber: 58)
    }
}

/// Single rubric verification point inside a SCORE / STAR interview scenario.
public struct ScoreStarCheckItem: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let dimensionTag: String
    public let prompt: String
    public init(id: String, dimensionTag: String, prompt: String) { self.id = id; self.dimensionTag = dimensionTag; self.prompt = prompt }
}

/// Interview debrief scenario contrasting weak wrapper answers against Strong Hire engineering answers.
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

/// Built-in SCORE / STAR interview scenarios and deterministic Strong Hire evaluator.
public enum ScoreStarRubricEvaluator: Sendable {
    public static let scenarios: [ScoreStarScenario] = [
        ScoreStarScenario(
            id: "scenario-copilot-autopilot", title: "Copilot 与 Autopilot 产品边界",
            interviewQuestion: "设计一款代码重构助手时，何时应该做成 Copilot 人机共驾，何时才敢切到后台 Autopilot？",
            paradigmFocus: "Copilot vs Autopilot · 控制权与延迟",
            weakAnswer: "全都做成后台全自动 Autopilot 最省事，用户提一句话直接自动改代码并合并主干就行。",
            strongAnswer: "先按可逆性与验证确定性切分 Scope：需求模糊或需实时共同编辑时选 Copilot，带状态版本号共享上下文、人类握最终确认；只有具备只读测试目录、沙箱隔离与自动化 CI 硬门禁的批量迁移才交后台 Autopilot。",
            rubricChecks: [
                ScoreStarCheckItem(id: "ca-scope", dimensionTag: "S · Scope", prompt: "按操作可逆性、延迟预算与人类确认频率划分共驾与托管边界"),
                ScoreStarCheckItem(id: "ca-state", dimensionTag: "C · Compose", prompt: "说明 Copilot 共享编辑态版本号与防覆盖冲突机制"),
                ScoreStarCheckItem(id: "ca-guard", dimensionTag: "R · Resilience", prompt: "为 Autopilot 配齐沙箱、预算上限与自动化 CI 硬验收门禁"),
                ScoreStarCheckItem(id: "ca-eval", dimensionTag: "E · Economics", prompt: "对比人工采纳率、单次返工率与端到端工单成本指标")
            ]
        ),
        ScoreStarScenario(
            id: "scenario-swarm-supervisor", title: "Swarm 蜂群与 LangGraph Supervisor 权衡",
            interviewQuestion: "多智能体客服与运维编排场景，你会选去中心化 Swarm Handoff 还是 LangGraph Supervisor 状态图？",
            paradigmFocus: "Swarm vs Orchestrator-Worker · 防环与审计",
            weakAnswer: "Swarm 看起来更酷更智能，让各个 Agent 自由互相转交就行，不用写固定调度逻辑。",
            strongAnswer: "若强调动态客服分诊与轻量专家接力可选 Swarm，但必锁 max_hops、循环检测与结构化 Handoff 摘要防止上下文丢失；一旦涉及跨天审批、确定性合规顺序或审计回滚，果断上 LangGraph Supervisor + PostgresSaver。",
            rubricChecks: [
                ScoreStarCheckItem(id: "ss-boundary", dimensionTag: "S · Scope", prompt: "对比动态开放分诊（Swarm）与确定性审计流程（Supervisor）的适用面"),
                ScoreStarCheckItem(id: "ss-handoff", dimensionTag: "C · Compose", prompt: "给出 Swarm 强制结构化摘要载荷避免交接丢上下文的方案"),
                ScoreStarCheckItem(id: "ss-loop", dimensionTag: "R · Resilience", prompt: "设置 max_hops 与跳链环路熔断阻止 A->B->A 乒乓死循环"),
                ScoreStarCheckItem(id: "ss-audit", dimensionTag: "O · Observe", prompt: "用统一 trace_id 串联跨角色跳数、延迟与单单成本账本")
            ]
        ),
        ScoreStarScenario(
            id: "scenario-kv-cache-cost", title: "KV-Cache 击穿导致 10 倍成本事故复盘",
            interviewQuestion: "讲一次你遇到的 Agent 线上成本飙升事故，你是怎么定位并验证修复有效的？",
            paradigmFocus: "STAR Post-Mortem · KV-Cache 前缀保卫",
            weakAnswer: "上线后发现账单太贵了，我就换了个便宜点的模型，自己跑了几句感觉省钱多了。",
            strongAnswer: "发版后单工单成本从 $0.02 飙到 $0.19：拉出 9 字段 OTel Span 发现 prompt_cache_hit_tokens 跌到 0%，根因是 System 首行拼了动态 datetime.now() 且中途删改 tools[]。移至尾部用户帧并改用掩码后缓存命中率回升至 86%，60 条黄金集 CI 零回归。",
            rubricChecks: [
                ScoreStarCheckItem(id: "kv-baseline", dimensionTag: "STAR · Baseline", prompt: "给出事故前后的单工单成本基线与预期预算红线"),
                ScoreStarCheckItem(id: "kv-trace", dimensionTag: "O · Observe", prompt: "亮出 prompt_cache_hit_tokens 归零的 Span 定位证据"),
                ScoreStarCheckItem(id: "kv-fix", dimensionTag: "R · Resilience", prompt: "说明静态前缀冻结、动态时间尾置与工具掩码替代删改的修法"),
                ScoreStarCheckItem(id: "kv-delta", dimensionTag: "E · Economics", prompt: "展示缓存命中率跃升、单单降本倍数与 60 条黄金集无倒退证明")
            ]
        ),
        ScoreStarScenario(
            id: "scenario-interrupt-duplicate", title: "LangGraph interrupt() 重复扣款事故复盘",
            interviewQuestion: "审批流接入 LangGraph interrupt() 后出现人工点一次同意却扣款两次，怎么根治？",
            paradigmFocus: "STAR Post-Mortem · 无重放副作用与幂等",
            weakAnswer: "可能是前端按钮连点了两次，加个防抖把按钮置灰应该就不会重复扣款了。",
            strongAnswer: "Trace 还原了真相：开发把扣款 API 写在了 interrupt() 同一节点之前，Command(resume=...) 恢复时节点从头重放触发二次扣款。修复三板斧：将副作用迁至独立 execute 节点、单节点仅 interrupt() 一次并靠条件边回环、为支付请求强制挂业务幂等键并补齐 kill -9 恢复单测。",
            rubricChecks: [
                ScoreStarCheckItem(id: "id-root", dimensionTag: "O · Observe", prompt: "精准点出 interrupt() 恢复会从节点开头重放执行这一底层机制"),
                ScoreStarCheckItem(id: "id-split", dimensionTag: "C · Compose", prompt: "将审批暂停与真实写库/扣款拆分为独立节点且禁止 while True: interrupt()"),
                ScoreStarCheckItem(id: "id-idem", dimensionTag: "R · Resilience", prompt: "在外部副作用接口补充确定性业务幂等键实现双重兜底"),
                ScoreStarCheckItem(id: "id-test", dimensionTag: "E · Economics", prompt: "补齐杀进程恢复与重复 resume 零二次扣款的自动化回归单测")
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
            ? "Strong Hire 满格信号：边界、架构权衡、容错与量化证据全部齐备。"
            : (isStrongHire
                ? "已达 Strong Hire 录用线（\(matchedCount)/\(requiredCheckIDs.count)），补齐剩余 \(missingPrompts.count) 项即可满格封神。"
                : "当前覆盖 \(matchedCount)/\(requiredCheckIDs.count) 项，仍偏弱信号；请先补全缺失的工程硬指标再作答。")
        return ScoreStarAuditResult(completionRatio: ratio, isStrongHireSignal: isStrongHire, missingPrompts: missingPrompts, summary: summary)
    }
}
