import Foundation

/// Selectable 2026 open protocol layers in the unrestricted Learning Playground.
public enum PlaygroundProtocolOption: String, CaseIterable, Identifiable, Sendable {
    case mcp2026 = "MCP 2026-07-28"
    case a2aV1 = "A2A v1.0"
    case agUI = "AG-UI"
    case agentSkills = "Agent Skills"

    public var id: String { rawValue }
    public var title: String { rawValue }

    public var shortSubtitle: String {
        switch self {
        case .mcp2026: "无状态工具与上下文协议"
        case .a2aV1: "跨系统智能体任务协作"
        case .agUI: "前后端共享状态事件流"
        case .agentSkills: "渐进式披露技能规范"
        }
    }

    public var symbolName: String {
        switch self {
        case .mcp2026: "powerplug.fill"
        case .a2aV1: "arrow.left.arrow.right.circle.fill"
        case .agUI: "rectangle.connected.to.line.below"
        case .agentSkills: "books.vertical.fill"
        }
    }

    public var primaryPillar: PillarID {
        switch self {
        case .mcp2026: .toolUseMcp
        case .a2aV1: .planningMultiAgent
        case .agUI: .agenticWorkflows
        case .agentSkills: .toolUseMcp
        }
    }
}

/// Selectable Agent collaboration and execution paradigms in the Learning Playground.
public enum PlaygroundParadigmOption: String, CaseIterable, Identifiable, Sendable {
    case reactLoop = "ReAct 循环"
    case copilot = "Copilot 共驾"
    case swarmHandoff = "Swarm 蜂群"
    case orchestratorWorker = "中控编排"
    case autopilotSandbox = "后台沙盒"

    public var id: String { rawValue }
    public var title: String { rawValue }

    public var symbolName: String {
        switch self {
        case .reactLoop: "arrow.triangle.2.circlepath"
        case .copilot: "person.2.wave.2.fill"
        case .swarmHandoff: "point.3.connected.trianglepath.dotted"
        case .orchestratorWorker: "square.stack.3d.up.fill"
        case .autopilotSandbox: "lock.shield.fill"
        }
    }
}

/// Compatibility rating for a specific Protocol x Paradigm architecture pairing.
public enum PlaygroundFitRating: String, Sendable {
    case recommended, situational, caution

    public var label: String {
        switch self {
        case .recommended: "推荐组合"
        case .situational: "按场景选用"
        case .caution: "谨慎使用"
        }
    }

    public var symbolName: String {
        switch self {
        case .recommended: "checkmark.seal.fill"
        case .situational: "slider.horizontal.3"
        case .caution: "exclamationmark.triangle.fill"
        }
    }
}

/// Deterministic 2026 architecture blueprint synthesized from any Protocol x Paradigm pair.
public struct PlaygroundArchitectureBlueprint: Equatable, Sendable {
    public let protocolOption: PlaygroundProtocolOption; public let paradigm: PlaygroundParadigmOption
    public let combinationTitle: String; public let fitRating: PlaygroundFitRating
    public let fitReason: String; public let controlOwnership: String
    public let wireTraceSnippet: String; public let wireTraceLanguage: String
    public let latencyAndCostProfile: String; public let securityGuardrail: String
    public let recommendedStack: [String]; public let relatedPillars: [PillarID]
    public let verificationTodos: [String]

    public init(
        protocolOption: PlaygroundProtocolOption, paradigm: PlaygroundParadigmOption,
        combinationTitle: String, fitRating: PlaygroundFitRating, fitReason: String,
        controlOwnership: String, wireTraceSnippet: String, wireTraceLanguage: String = "json",
        latencyAndCostProfile: String, securityGuardrail: String,
        recommendedStack: [String], relatedPillars: [PillarID], verificationTodos: [String] = []
    ) {
        self.protocolOption = protocolOption; self.paradigm = paradigm
        self.combinationTitle = combinationTitle; self.fitRating = fitRating
        self.fitReason = fitReason; self.controlOwnership = controlOwnership
        self.wireTraceSnippet = wireTraceSnippet; self.wireTraceLanguage = wireTraceLanguage
        self.latencyAndCostProfile = latencyAndCostProfile; self.securityGuardrail = securityGuardrail
        self.recommendedStack = recommendedStack; self.relatedPillars = relatedPillars
        self.verificationTodos = verificationTodos
    }

    /// Converts this blueprint into an editable structured `PersonalNote` draft.
    public func makeDraftNote(now: Date = .now) -> PersonalNote {
        let summary = [
            "适配评估：\(fitReason)", "控制权边界：\(controlOwnership)",
            "延迟与成本：\(latencyAndCostProfile)", "安全防线：\(securityGuardrail)",
            "推荐技术栈：\(recommendedStack.joined(separator: " · "))"
        ].joined(separator: "\n")
        var blocks: [NoteBlock] = [
            NoteBlock(kind: .heading, text: "\(combinationTitle)（\(fitRating.label)）"),
            NoteBlock(kind: .paragraph, text: summary),
            NoteBlock(kind: .codeSnippet, text: wireTraceSnippet, languageTag: wireTraceLanguage)
        ]
        for todo in verificationTodos { blocks.append(NoteBlock(kind: .todo, text: todo, isCompleted: false)) }
        return PersonalNote(
            title: "架构实验：\(combinationTitle)", blocks: blocks,
            linkedPillar: relatedPillars.first ?? protocolOption.primaryPillar,
            tags: [protocolOption.title, paradigm.title, "自由实验"],
            createdAt: now, updatedAt: now
        )
    }
}

/// Pure Foundation architecture synthesis engine covering all 20 (4 x 5) protocol-paradigm combinations.
public enum PlaygroundBlueprintEngine: Sendable {
    public static func synthesize(
        protocolOption: PlaygroundProtocolOption, paradigm: PlaygroundParadigmOption
    ) -> PlaygroundArchitectureBlueprint {
        switch protocolOption {
        case .mcp2026: synthesizeMCP(for: paradigm)
        case .a2aV1: synthesizeA2A(for: paradigm)
        case .agUI: synthesizeAGUI(for: paradigm)
        case .agentSkills: synthesizeSkills(for: paradigm)
        }
    }

    private static func synthesizeMCP(for paradigm: PlaygroundParadigmOption) -> PlaygroundArchitectureBlueprint {
        switch paradigm {
        case .reactLoop: return build(.mcp2026, .reactLoop, .recommended,
            fit: "MCP 2026-07-28 无状态核心与有界 ReAct 循环天然契合，每步调用经 HTTP Header 路由，无需维护易断会话状态。",
            owner: "宿主循环持有步数上限与工具白名单；模型只发起声明式工具调用，写操作需命中注解检查。",
            lang: "http", trace: "POST /mcp HTTP/1.1\nMcp-Protocol-Version: 2026-07-28\nMcp-Method: tools/call\nMcp-Name: query_order_ledger\n\n{\"jsonrpc\":\"2.0\",\"id\":7,\"method\":\"tools/call\",\"params\":{\"name\":\"query_order_ledger\",\"arguments\":{\"orderId\":\"ORD-904\"}}}",
            cost: "单次工具往返 30–180ms；保持工具定义前缀稳定可复用 Prompt Cache，显著降低多轮输入成本。",
            sec: "OWASP ASI02/ASI04：锁定工具 Schema 哈希防定义篡改，结合 readOnlyHint 与 isError 结构化回传避免循环失控。",
            stack: ["MCP 2026-07-28", "Streamable HTTP", "LangGraph v1.x", "OTel GenAI"], pillars: [.toolUseMcp, .agenticWorkflows, .evalsErrorAnalysis],
            todos: ["验证网关已基于 Mcp-Method 与 Mcp-Name 实施最小权限路由，且不依赖已移除的 Mcp-Session-Id。", "注入一次 isError: true 返回，确认有界循环能自愈并在超步数上限后优雅停机。"])
        case .copilot: return build(.mcp2026, .copilot, .recommended,
            fit: "Copilot 适合自动执行只读 MCP 工具，并在高风险写入前通过 Elicitation 向用户发起结构化确认。",
            owner: "用户保留最终批准权；只读查询静默返回，破坏性操作由 MCP Elicitation 暂停并交回人类确认。",
            lang: "json", trace: "{\n  \"jsonrpc\": \"2.0\", \"id\": 12,\n  \"result\": {\"requestState\": \"elicit-7a2f\", \"inputRequests\": [{\"field\": \"confirmDeploy\", \"type\": \"boolean\", \"title\": \"确认发布至预发环境\"}]}\n}",
            cost: "只读工具低延迟（<150ms）支撑实时辅助；写操作挂起等待确认，无后台空转 Token 损耗。",
            sec: "OWASP ASI02/ASI09：校验 destructiveHint 并在确认卡展示精确参数差异，防止审批疲劳导致误放行。",
            stack: ["MCP Elicitation", "OAuth 2.1 CIMD", "Vercel AI SDK", "SwiftUI"], pillars: [.toolUseMcp, .agenticWorkflows],
            todos: ["核查所有 destructiveHint: true 工具均触发 Elicitation 确认，禁止静默提交变更。", "验证用户拒绝 Elicitation 后可安全回滚上下文，不污染后续对话状态。"])
        case .swarmHandoff: return build(.mcp2026, .swarmHandoff, .situational,
            fit: "无状态 MCP 2026 消除了节点间会话粘性，但蜂群多跳交接时必须显式隔离各节点可用的工具子集。",
            owner: "各对等节点决定交接目标；MCP 网关依据调用方身份裁剪工具列表，避免越权串联。",
            lang: "http", trace: "POST /mcp HTTP/1.1\nAuthorization: Bearer cimd-scoped-triage-token\nMcp-Method: tools/call\nMcp-Name: handoff_to_billing_agent\n\n{\"jsonrpc\":\"2.0\",\"id\":19,\"method\":\"tools/call\",\"params\":{\"name\":\"handoff_to_billing_agent\",\"arguments\":{\"ticket\":\"T-418\",\"hop\":2}}}",
            cost: "每增一次蜂群交接会触发新一轮推理；建议用工具掩码而非动态删改工具表来保住缓存。",
            sec: "OWASP ASI04/ASI07：禁用跨节点隐式共享高权令牌，并设定 maxHops 阻断交接死循环。",
            stack: ["MCP 2026-07-28", "OpenAI Agents SDK", "OAuth 2.1 CIMD", "Diff Hash Breaker"], pillars: [.toolUseMcp, .planningMultiAgent],
            todos: ["压测两节点反复互转场景，确认跳数熔断器在阈值内终止并转交人工。", "审计各角色令牌作用域，确认不存在同名工具覆盖（Shadowing）风险。"])
        case .orchestratorWorker: return build(.mcp2026, .orchestratorWorker, .recommended,
            fit: "中控编排结合 SEP-2243 Header 路由与 CIMD 细粒度授权，可为每个执行 Worker 精确分配最小工具集。",
            owner: "中控节点负责任务拆解、权限签发与验收门禁；Worker 仅在被授予的 MCP 工具范围内执行子任务。",
            lang: "http", trace: "POST /mcp HTTP/1.1\nAuthorization: Bearer cimd-worker-sql-readonly\nMcp-Method: tools/call\nMcp-Name: run_readonly_analytics\n\n{\"jsonrpc\":\"2.0\",\"id\":31,\"method\":\"tools/call\",\"params\":{\"name\":\"run_readonly_analytics\",\"arguments\":{\"window\":\"7d\"}}}",
            cost: "多 Worker 并行调用无状态 MCP 服务缩短总耗时；结果摘要后再回传中控，避免主上下文膨胀。",
            sec: "OWASP ASI03/ASI02：按任务签发短时效 CIMD 凭据，禁止 Worker 复用中控高权令牌或跨目录写入。",
            stack: ["MCP 2026-07-28", "SEP-2243 Gateway", "Claude Agent SDK", "LangGraph v1.x"], pillars: [.toolUseMcp, .planningMultiAgent, .evalsErrorAnalysis],
            todos: ["验证只读 Worker 调用写工具时被网关直接返回 HTTP 403，不依赖提示词自律。", "记录每个子任务的 OTel gen_ai span，核对总 Token 与缓存命中率。"])
        case .autopilotSandbox: return build(.mcp2026, .autopilotSandbox, .recommended,
            fit: "后台自主任务将代码执行锁进 MicroVM 沙盒，同时把 MCP 凭据与真实出口网络保留在沙盒外网关层。",
            owner: "外层运行控制框架持有预算熔断、超时与验收门禁；沙盒内仅能通过代理调用白名单 MCP 接口。",
            lang: "http", trace: "POST /proxy/mcp HTTP/1.1\nX-Sandbox-Run-Id: run-88c1\nMcp-Method: tools/call\nMcp-Name: github_open_draft_pr\n\n{\"jsonrpc\":\"2.0\",\"id\":44,\"method\":\"tools/call\",\"params\":{\"name\":\"github_open_draft_pr\",\"arguments\":{\"branch\":\"fix/mcp-timeout\"}}}",
            cost: "异步批处理容忍分钟级延迟；必须配置单次任务 Token 与时长硬上限，防止后台失控计费。",
            sec: "OWASP ASI05/ASI03：Firecracker/gVisor 隔离执行，采用代理换票使明文 API Key 永不进入沙盒环境。",
            stack: ["MCP 2026-07-28", "Firecracker / E2B", "Proxy Secret Swap", "Temporal"], pillars: [.toolUseMcp, .productionEngineering, .reflectionPattern],
            todos: ["检查沙盒内环境变量与文件系统，确认不存在任何明文生产密钥。", "验证沙盒以只读方式挂载测试目录，阻断任务篡改断言绕过验收。"])
        }
    }

    private static func synthesizeA2A(for paradigm: PlaygroundParadigmOption) -> PlaygroundArchitectureBlueprint {
        switch paradigm {
        case .reactLoop: return build(.a2aV1, .reactLoop, .caution,
            fit: "A2A v1.0 面向跨系统粗粒度异步任务协作，塞进高频单步 ReAct 循环会引入显著网络开销与状态复杂度。",
            owner: "本地 ReAct 仅负责决策与编排，远端 A2A 对端是黑盒自治体，无法像本地函数一样细粒度打断。",
            lang: "json", trace: "{\n  \"method\": \"message/send\",\n  \"params\": {\"contextId\": \"ctx-react-01\", \"message\": {\"role\": \"user\", \"parts\": [{\"text\": \"生成季度合规摘要\"}]}}\n}",
            cost: "每次跨网段 Task 调度耗时数百毫秒至数十秒；高频原子工具应改用 MCP，仅将独立业务委托给 A2A。",
            sec: "OWASP ASI07/ASI08：对远端任务配置幂等键、超时与断路器，防止单步重试引发跨系统雪崩。",
            stack: ["A2A v1.0", "MCP 2026-07-28（本地工具）", "Idempotency Key"], pillars: [.planningMultiAgent, .toolUseMcp],
            todos: ["梳理循环内调用清单，将低延迟原子操作下沉为 MCP 工具，仅保留粗粒度跨系统委派走 A2A。", "为 A2A 调用增加重试上限与指数退避，防止远端超时拖死本地循环。"])
        case .copilot: return build(.a2aV1, .copilot, .situational,
            fit: "当 Copilot 需要调用外部团队或第三方专业智能体时，可通过 A2A 异步委派并把中断态转译为用户表单。",
            owner: "用户与前端 Copilot 掌控主对话流；远端返回 TASK_STATE_INPUT_REQUIRED 时由用户补充信息继续同一 contextId。",
            lang: "json", trace: "{\n  \"id\": \"task-502\", \"contextId\": \"ctx-copilot-9\",\n  \"status\": {\"state\": \"TASK_STATE_INPUT_REQUIRED\", \"message\": {\"role\": \"agent\", \"parts\": [{\"text\": \"请确认预算币种：CNY 或 USD\"}]}}\n}",
            cost: "主对话保持低延迟响应，远端长耗时任务通过 SSE 订阅异步推送进度，避免界面阻塞。",
            sec: "OWASP ASI09/ASI07：拉取 /.well-known/agent-card.json 必须校验 JWS 签名，且禁止透传本地用户主令牌。",
            stack: ["A2A v1.0", "SSE Streaming", "JWS Verification", "AG-UI"], pillars: [.planningMultiAgent, .agenticWorkflows],
            todos: ["测试 TASK_STATE_INPUT_REQUIRED 与 TASK_STATE_AUTH_REQUIRED 两种中断态的恢复流程。", "确认终态任务不会被复用修改，而是通过 contextId 续建新任务。"])
        case .swarmHandoff: return build(.a2aV1, .swarmHandoff, .recommended,
            fit: "A2A v1.0 的 Agent Card 发现与 contextId 续建非常适合跨团队、异构框架的去中心化智能体接力。",
            owner: "每个外部智能体保持黑盒主权与独立凭据域，仅通过标准 Message、Part 与 Artifact 完成交接。",
            lang: "http", trace: "GET /.well-known/agent-card.json HTTP/1.1\nHost: risk-peer.partner.internal\nAccept: application/json\n\n{\"name\":\"RiskAuditPeer\",\"supportedInterfaces\":[\"jsonrpc+sse\"],\"capabilities\":{\"streaming\":true}}",
            cost: "跨节点网络跳数决定端到端耗时；优先传递结构化 Artifact 引用而非全文历史，减少重复 Token 消耗。",
            sec: "OWASP ASI07/ASI03：强制校验 Agent Card JWS 签名（RFC 8785），并对 Webhook 回调实施 SSRF 私网屏蔽。",
            stack: ["A2A v1.0", "Agent Card + JWS", "Google ADK", "SSRF Guard"], pillars: [.planningMultiAgent, .productionEngineering],
            todos: ["使用篡改后的 Agent Card 测试验签逻辑，确保立即阻断交接。", "验证 Webhook 回调拒绝指向 169.254.169.254 等内网保留地址（防 SSRF）。"])
        case .orchestratorWorker: return build(.a2aV1, .orchestratorWorker, .recommended,
            fit: "企业级中控通过 A2A 统一编排不同语言与云环境下的专业 Agent，把内部实现彻底封装在黑盒之内。",
            owner: "中控持有全局状态机与终态审计，远端专业 Agent 独立运行并通过 Artifact 返回可验收产物。",
            lang: "json", trace: "{\n  \"id\": \"task-901\", \"contextId\": \"ctx-release-2026\",\n  \"status\": {\"state\": \"TASK_STATE_COMPLETED\"},\n  \"artifacts\": [{\"artifactId\": \"art-sec-01\", \"name\": \"dependency-audit.json\"}]\n}",
            cost: "支持多专业 Agent 异步并发推进；每个对端独立核算模型成本，中控只消费结构化 Artifact 摘要。",
            sec: "OWASP ASI07/ASI08：对跨系统 Artifact 做来源标注与污点隔离，防止下游被上游注入指令劫持。",
            stack: ["A2A v1.0", "Webhook + HMAC", "Temporal", "CaMeL Taint Tracking"], pillars: [.planningMultiAgent, .agenticWorkflows, .productionEngineering],
            todos: ["验证终态不可变原则：对已完成任务继续发消息时自动创建带同 contextId 的新 Task。", "模拟单个外部 Agent 超时失败，确认中控能局部重试而不丢弃已完成产物。"])
        case .autopilotSandbox: return build(.a2aV1, .autopilotSandbox, .situational,
            fit: "长程后台任务可将外部合规或数据核验子流程经 A2A 异步回调挂起，等待外部审批完成后恢复执行。",
            owner: "持久化工作流引擎持有检查点与重试权；外部 A2A 对端仅能通过签名 Webhook 推进指定 Task 状态。",
            lang: "json", trace: "{\n  \"taskId\": \"task-bg-77\",\n  \"pushNotificationConfig\": {\"url\": \"https://hooks.internal.example/a2a/callback\", \"authentication\": {\"schemes\": [\"Bearer\"]}},\n  \"status\": {\"state\": \"TASK_STATE_WORKING\"}\n}",
            cost: "挂起期间零模型算力占用，适合跨小时级异步审批与批处理任务。",
            sec: "OWASP ASI07/ASI05：沙盒外网关负责接收并验签 Webhook，沙盒内部维持零公网直连策略。",
            stack: ["A2A v1.0 Push", "Restate / Temporal", "gVisor Sandbox", "HMAC Webhook"], pillars: [.planningMultiAgent, .agenticWorkflows, .productionEngineering],
            todos: ["验证重复投递同一 Webhook 回调时，工作流具备幂等去重能力。", "确认后台任务崩溃重启后，可依据持久化 Task ID 重新订阅状态。"])
        }
    }

    private static func synthesizeAGUI(for paradigm: PlaygroundParadigmOption) -> PlaygroundArchitectureBlueprint {
        switch paradigm {
        case .reactLoop: return build(.agUI, .reactLoop, .recommended,
            fit: "AG-UI 将 ReAct 每步工具调用与中间状态流式推送到前端，让用户实时看到推理进展而非漫长白屏。",
            owner: "后端执行有界 ReAct 循环并持续发射结构化事件；前端实时渲染步骤轨迹并支持随时中止运行。",
            lang: "json", trace: "event: TOOL_CALL_START\ndata: {\"type\":\"TOOL_CALL_START\",\"toolCallId\":\"tc-3\",\"toolCallName\":\"fetch_metrics\"}\nevent: STATE_DELTA\ndata: {\"type\":\"STATE_DELTA\",\"delta\":[{\"op\":\"replace\",\"path\":\"/step\",\"value\":\"正在校验指标\"}]}",
            cost: "首字与首状态事件延迟 <250ms，大幅提升体感流畅度；增量 JSON Patch 有效压缩网络带宽。",
            sec: "OWASP ASI01/ASI09：前端渲染工具输出前做转义与来源标记，避免不可信数据伪造系统状态提示。",
            stack: ["AG-UI", "SSE", "RFC 6902 JSON Patch", "SwiftUI / React"], pillars: [.agenticWorkflows, .reflectionPattern],
            todos: ["验证用户点击中止按钮后，后端立即取消在途请求并发送 RUN_FINISHED。", "检查断线重连后前端能从最新状态快照恢复，不出现错乱的半截工具卡片。"])
        case .copilot: return build(.agUI, .copilot, .recommended,
            fit: "AG-UI 是人机共驾 Copilot 的原生契合协议，通过双向共享状态与增量补丁实现文档、表单与代码实时协同。",
            owner: "人与 Agent 共享同一业务状态树；Agent 提出 STATE_DELTA 补丁，用户可逐项采纳、编辑或即时打断。",
            lang: "json", trace: "event: STATE_DELTA\ndata: {\"type\":\"STATE_DELTA\",\"delta\":[{\"op\":\"add\",\"path\":\"/draftPlan/steps/-\",\"value\":\"添加只读回滚检查\"},{\"op\":\"replace\",\"path\":\"/requiresApproval\",\"value\":true}]}",
            cost: "仅同步状态差异与短文本流，交互延迟极低；适合频繁微调的交互式创作与工程辅助场景。",
            sec: "OWASP ASI09/ASI01：对受影响字段高亮展示变更前后对比，且禁止前端未确认的自动提交副作用。",
            stack: ["AG-UI", "CopilotKit", "MCP Elicitation", "SwiftUI / Next.js"], pillars: [.agenticWorkflows, .planningMultiAgent, .toolUseMcp],
            todos: ["测试用户与 Agent 并发修改同一字段时的冲突策略，确保人类输入始终优先。", "校验所有破坏性操作在界面上具备清晰撤销或二次确认路径。"])
        case .swarmHandoff: return build(.agUI, .swarmHandoff, .situational,
            fit: "多节点蜂群接力需经由统一事件聚合层转换为单一 AG-UI 流，否则前端会出现角色跳变和状态竞争。",
            owner: "后端事件路由器规范化各节点归属（agentId）与补丁顺序；前端只消费序列化后的统一状态视图。",
            lang: "json", trace: "event: CUSTOM\ndata: {\"type\":\"CUSTOM\",\"name\":\"agent_handoff\",\"value\":{\"from\":\"triage\",\"to\":\"sql_specialist\"}}\nevent: STATE_DELTA\ndata: {\"type\":\"STATE_DELTA\",\"delta\":[{\"op\":\"replace\",\"path\":\"/activeOwner\",\"value\":\"sql_specialist\"}]}",
            cost: "需维护单调递增事件序号与轻量聚合缓冲；避免高频全量 STATE_SNAPSHOT 覆盖造成卡顿。",
            sec: "OWASP ASI07/ASI09：在前端明确标注当前响应的真实执行角色与权限等级，防止低权节点冒充高权审批者。",
            stack: ["AG-UI", "Event Aggregator", "OpenAI Agents SDK", "SSE"], pillars: [.agenticWorkflows, .planningMultiAgent],
            todos: ["验证多次蜂群交接后事件顺序单调一致，前端不会因乱序补丁导致状态回退。", "确保界面明确显示当前接手任务的专业角色名称与状态。"])
        case .orchestratorWorker: return build(.agUI, .orchestratorWorker, .recommended,
            fit: "中控汇总多个后台 Worker 阶段进度并经 AG-UI 增量刷新任务面板，兼顾复杂编排能力与透明交互体验。",
            owner: "中控独享面向前端的状态写入权；Worker 仅向中控上报结构化结果，避免并发写乱前端状态。",
            lang: "json", trace: "event: STEP_STARTED\ndata: {\"type\":\"STEP_STARTED\",\"stepName\":\"worker_security_scan\"}\nevent: STATE_DELTA\ndata: {\"type\":\"STATE_DELTA\",\"delta\":[{\"op\":\"replace\",\"path\":\"/workers/security/status\",\"value\":\"passed\"}]}",
            cost: "后台并行执行子任务，前端仅接收低频高信噪比的里程碑补丁，客户端渲染开销极小。",
            sec: "OWASP ASI01/ASI06：中控对 Worker 输出做 Schema 校验与脱敏后再写入共享状态，防止脏数据污染视图。",
            stack: ["AG-UI", "LangGraph v1.x", "PostgresSaver", "OTel Tracing"], pillars: [.agenticWorkflows, .planningMultiAgent, .evalsErrorAnalysis],
            todos: ["确认单个 Worker 失败时，中控通过 STATE_DELTA 标红该步骤并提供局部重试入口。", "验证前端仅收到脱敏后的摘要与引用，不泄露内部调试凭据。"])
        case .autopilotSandbox: return build(.agUI, .autopilotSandbox, .caution,
            fit: "无人值守后台沙盒运行时通常没有活跃前端连接，不应强依赖长连 AG-UI 驱动核心任务推进。",
            owner: "后台持久化引擎独立拥有执行生命期；AG-UI 仅作为按需打开监控面板时的只读回放与接管通道。",
            lang: "json", trace: "event: STATE_SNAPSHOT\ndata: {\"type\":\"STATE_SNAPSHOT\",\"snapshot\":{\"runId\":\"bg-409\",\"phase\":\"sandbox_tests\",\"passed\":18,\"total\":18}}\nevent: RUN_FINISHED\ndata: {\"type\":\"RUN_FINISHED\",\"runId\":\"bg-409\"}",
            cost: "任务异步离线运行，仅在用户查看详情时按需回放持久化事件日志，零常驻长连接开销。",
            sec: "OWASP ASI05/ASI10：将完整轨迹持久化至只追加审计日志，防止后台任务静默偏离目标且无法追溯。",
            stack: ["Temporal / Workflow", "Event Log Store", "AG-UI Replay", "Firecracker"], pillars: [.agenticWorkflows, .productionEngineering, .evalsErrorAnalysis],
            todos: ["关闭前端客户端后确认后台沙盒任务不受断连影响并完整落盘。", "重新打开界面时验证 STATE_SNAPSHOT 能准确还原当前阶段与审计日志。"])
        }
    }

    private static func synthesizeSkills(for paradigm: PlaygroundParadigmOption) -> PlaygroundArchitectureBlueprint {
        switch paradigm {
        case .reactLoop: return build(.agentSkills, .reactLoop, .recommended,
            fit: "ReAct 循环结合 Agent Skills 三层渐进式披露，平时只加载几十 Token 元数据，命中后再按需读入 SKILL.md 与脚本。",
            owner: "宿主运行时按目录优先级发现技能并约束脚本权限；模型按需调用确定性脚本替代主观估算。",
            lang: "markdown", trace: "---\nname: swift-size-audit\ndescription: 检查 Swift 文件行数上限与模块边界，在修改代码前触发。\n---\n1. 运行 `python3 scripts/check_swift_sizes.py --strict-all`\n2. 仅当退出码为 0 时继续提交。",
            cost: "对比全量塞入 System Prompt，常驻输入 Token 减少 70%+，同时保持高命中前缀缓存。",
            sec: "OWASP ASI04/ASI05：只加载受控仓库内的审核技能，禁止从未校验远端拉取可执行 scripts/。",
            stack: ["Agent Skills", "SKILL.md", "PiAgent / Claude SDK", "Deterministic Scripts"], pillars: [.toolUseMcp, .reflectionPattern, .productionEngineering],
            todos: ["核对技能 YAML Frontmatter 描述准确，避免无关任务误触发加载正文。", "验证关键校验均由 scripts/ 确定性脚本与退出码判定，而非模型口头估算。"])
        case .copilot: return build(.agentSkills, .copilot, .recommended,
            fit: "团队把代码规范与发布清单封装为项目级 .agents/skills/，Copilot 在需要时即时加载并执行标准化检查。",
            owner: "开发者通过项目仓库维护技能版本，并在脚本涉及写操作时保留人工确认与 Diff 审核权。",
            lang: "markdown", trace: "# Skill Activation Trace\n1. Matched metadata: `swiftui-design` (project overrides global)\n2. Loaded: `.agents/skills/swiftui-design/SKILL.md` (1,120 tokens)\n3. Deferred: `references/contrast-table.md` (on demand)",
            cost: "零冷启动负担，仅在对应场景按需读取 references/，兼顾低延迟与规范准确率。",
            sec: "OWASP ASI04/ASI01：审计第三方 SKILL.md 防隐藏提示词注入，并将技能目录纳入代码评审流程。",
            stack: ["Agent Skills", ".agents/skills/", "AGENTS.md", "IDE Copilot"], pillars: [.toolUseMcp, .productionEngineering],
            todos: ["检查项目级技能与全局技能的覆盖优先级，避免旧规范意外生效。", "确认高频约束留在精简 AGENTS.md，低频细则下沉至按需 SKILL.md。"])
        case .swarmHandoff: return build(.agentSkills, .swarmHandoff, .situational,
            fit: "蜂群节点可共享同一技能库，但交接时必须仅传递技能名与产出路径，避免多份 SKILL.md 文本反复拼进对话。",
            owner: "每个专业节点仅激活自身职责对应的技能包，通过结构化交接文件对齐上下文与验收状态。",
            lang: "json", trace: "{\n  \"handoffTo\": \"audit_peer\", \"activeSkills\": [\"swift-software-engineering\"],\n  \"artifactPaths\": [\".agents/teamwork/worker_a/handoff.md\"], \"scriptExitCode\": 0\n}",
            cost: "传递路径引用而非全文可防止上下文指数级膨胀，维持多跳交接时的成本可控。",
            sec: "OWASP ASI06/ASI04：为各节点限定可用技能白名单，防止交接消息诱导下游加载未授权运维脚本。",
            stack: ["Agent Skills", "Structured Handoff", "git worktree", "OpenAI Agents SDK"], pillars: [.toolUseMcp, .planningMultiAgent],
            todos: ["检查交接载荷体积，确保不包含重复粘贴的完整技能正文。", "验证下游节点执行技能脚本前能独立复核上游产物真实性。"])
        case .orchestratorWorker: return build(.agentSkills, .orchestratorWorker, .recommended,
            fit: "中控按角色为不同 Worker 绑定正交技能包（架构、设计、实现、审计），并用脚本退出码作为统一验收门禁。",
            owner: "中控负责分配技能清单与最终合入；Worker 严格按各自 SKILL.md 步骤执行并产出可机检结果。",
            lang: "json", trace: "{\n  \"worker\": \"ios_ui_worker\", \"assignedSkills\": [\"swift-software-engineering\", \"swiftui-design\"],\n  \"requiredGate\": \"python3 scripts/check_swift_sizes.py --strict-all\", \"gateResult\": \"PASS\"\n}",
            cost: "每个 Worker 上下文干净专注，避免跨领域规则互相干扰，一次性通过率显著提升。",
            sec: "OWASP ASI04/ASI05：只读挂载共享技能目录，禁止 Worker 在执行期间篡改门禁脚本或验收阈值。",
            stack: ["Agent Skills", "Multi-Role Orchestrator", "Deterministic Gates", "git worktree"], pillars: [.toolUseMcp, .planningMultiAgent, .evalsErrorAnalysis],
            todos: ["确认各 Worker 技能职责正交，无相互冲突的代码风格或架构规则。", "将所有门禁脚本退出码接入中控自动拦截，拒绝带告警合入。"])
        case .autopilotSandbox: return build(.agentSkills, .autopilotSandbox, .recommended,
            fit: "后台沙盒执行锁定版本的 SKILL.md SOP 与确定性验收脚本，把无人值守任务的稳定性推向可复现工程水平。",
            owner: "沙盒宿主机以只读方式挂载技能与测试脚本，Agent 只能在工作区修改业务代码并通过脚本验证。",
            lang: "bash", trace: "# Read-only mounted skill & verifier inside MicroVM\nmount -o ro /host/skills /sandbox/.agents/skills\npython3 -B /sandbox/.agents/skills/verifier/scripts/run_gates.py",
            cost: "脚本本地毫秒级校验大幅减少无效大模型自查轮次，降低后台批量运行总成本。",
            sec: "OWASP ASI05/ASI10：只读挂载技能与测试集，从文件系统底层杜绝奖励黑客篡改验收脚本。",
            stack: ["Agent Skills", "Firecracker / gVisor", "Read-Only Verifier Mount", "Pass^k Eval"], pillars: [.toolUseMcp, .productionEngineering, .evalsErrorAnalysis],
            todos: ["尝试在沙盒内写入只读挂载的技能或测试目录，验证内核返回 EROFS 权限拒绝。", "连续运行 5 次回归（Pass^5），确认确定性脚本验收结果完全一致。"])
        }
    }

    private static func build(
        _ p: PlaygroundProtocolOption, _ d: PlaygroundParadigmOption, _ r: PlaygroundFitRating,
        fit: String, owner: String, lang: String, trace: String, cost: String, sec: String,
        stack: [String], pillars: [PillarID], todos: [String]
    ) -> PlaygroundArchitectureBlueprint {
        PlaygroundArchitectureBlueprint(
            protocolOption: p, paradigm: d, combinationTitle: "\(p.title) × \(d.title)",
            fitRating: r, fitReason: fit, controlOwnership: owner, wireTraceSnippet: trace,
            wireTraceLanguage: lang, latencyAndCostProfile: cost, securityGuardrail: sec,
            recommendedStack: stack, relatedPillars: pillars, verificationTodos: todos
        )
    }
}
