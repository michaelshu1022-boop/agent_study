import Foundation

/// Curated catalog of 8 deliverable 2026 Agent engineering capstone projects
/// strictly aligned with `PillarID.learningOrder`.
public enum CapstoneProjectCatalog: Sendable {
    public static let allProjects: [CapstoneProjectSpec] = PillarID.learningOrder.map { project(for: $0) }

    public static func project(for pillar: PillarID) -> CapstoneProjectSpec {
        switch pillar {
        case .llmFoundations: llmFoundationsProject
        case .agentCore: agentCoreProject
        case .toolsEnvironment: toolsEnvironmentProject
        case .memoryContext: memoryContextProject
        case .agenticWorkflow: agenticWorkflowProject
        case .multiAgentSystems: multiAgentSystemsProject
        case .evalReliability: evalReliabilityProject
        case .productionEngineering: productionEngineeringProject
        }
    }

    public static func project(withID id: String) -> CapstoneProjectSpec? {
        allProjects.first { $0.id == id }
    }

    private static func check(
        _ id: String, _ title: String, _ hint: String, required: Bool = true
    ) -> CapstoneCheckItem {
        CapstoneCheckItem(id: id, title: title, verificationHint: hint, isRequired: required)
    }

    // MARK: - Unit 1: LLM Foundations

    private static let llmFoundationsProject = CapstoneProjectSpec(
        id: "capstone-llm-foundations",
        pillar: .llmFoundations,
        title: "结构化输出 Schema 解析器与成本预算估算器",
        deliverableSummary: "实现基于 JSON Schema strict 模式的确定性解析器与 Token 成本预算估算器，并建立何时用普通脚本与何时引入 Agent 的量化选型清单。",
        architectureStack: ["JSON Schema strict", "Token 计费账本", "Sampling 参数边界", "确定性解析"],
        estimatedHours: 3,
        checklist: [
            check(
                "llm-strict-schema",
                "JSON Schema strict: true 解析与边界容错校验",
                "对 20 组含嵌套字段与可选字段的请求启用严格 Schema，验证零非法字段穿透并能捕获截断响应。"
            ),
            check(
                "llm-token-budget",
                "输入/输出与缓存命中 Token 成本预算估算器",
                "输入提示词、上下文轮次与模型单价后，准确输出单次与月度费用区间及上下文窗口占用率。"
            ),
            check(
                "llm-sampling-guard",
                "Temperature / Top-P / Max Tokens 参数配置基线",
                "区分结构化抽取（低温确定性）与开放生成场景，避免输出截断导致 JSON 语法损坏。"
            ),
            check(
                "llm-reasoning-tradeoff",
                "推理模型（Reasoning）与普通模型的延迟/成本对比",
                "用同一批 10 道任务对比开启思维链前后的准确率、首字延迟与单题费用。",
                required: false
            ),
            check(
                "llm-script-vs-agent",
                "脚本 vs 工作流 vs Agent 第一性原理决策表",
                "为至少 5 个真实业务需求标出最小可行方案，证明不该用 Agent 过度设计确定性任务。",
                required: false
            )
        ],
        acceptanceArtifact: "Schema 解析器与成本估算器仓库 + 推理模型成本延迟对比报告"
    )

    // MARK: - Unit 2: Agent Core Architecture

    private static let agentCoreProject = CapstoneProjectSpec(
        id: "capstone-agent-core",
        pillar: .agentCore,
        title: "有界 Tool Calling 循环引擎（含四重熔断与 DeepSeek 兼容）",
        deliverableSummary: "从零构建可控的 ReAct / Tool Calling 循环内核，落地步数、费用、耗时与重复调用四重熔断，并完整兼容 PiAgent 四工具模式与 DeepSeek reasoning_content 续传。",
        architectureStack: ["Bounded ReAct Loop", "Tool Calling", "PiAgent 4 工具", "DeepSeek Harness"],
        estimatedHours: 4,
        checklist: [
            check(
                "core-four-breakers",
                "四重停机熔断（max_steps / max_cost / max_wall_time / 重复调用哈希）",
                "注入持续报错的工具桩，验证引擎在触达步数或连续重复参数阈值后安全降级退出。"
            ),
            check(
                "core-tool-result-recovery",
                "Tool Calling 协议回灌与结构化错误自愈",
                "工具返回 isError 或参数校验错误时，原样回灌结构化错误原因，引导模型自我修正而非崩溃。"
            ),
            check(
                "core-deepseek-reasoning",
                "DeepSeek 同轮次 reasoning_content 续传与 DSML 泄漏拦截",
                "连续多步工具调用时保留同回合 reasoning_content、新用户回合再清理，零 HTTP 400 且无原始 DSML 泄漏。"
            ),
            check(
                "core-pi-minimal-tools",
                "<1k Token 极简提示词与 4 核心工具内核模式",
                "验证仅凭 read / write / edit / bash 四工具即可跑通端到端代码定位与修复任务。",
                required: false
            ),
            check(
                "core-plan-strategy-eval",
                "ReAct 与 Plan-and-Solve / ReWOO 策略对比单测",
                "在多步查询任务中记录两种策略的模型调用轮次、延迟与失败恢复表现。",
                required: false
            )
        ],
        acceptanceArtifact: "有界循环引擎源码 + 四重熔断压测日志与 DeepSeek 工具链抓包"
    )

    // MARK: - Unit 3: Tools & Environment

    private static let toolsEnvironmentProject = CapstoneProjectSpec(
        id: "capstone-tools-env",
        pillar: .toolsEnvironment,
        title: "无状态 MCP 2026-07-28 服务与 SKILL.md 工具包",
        deliverableSummary: "实现遵循 MCP 2026-07-28 无状态规范与 SEP-2243 头路由的工具服务端（含 OAuth 2.1 CIMD 鉴权），并配套一份 agentskills.io 三层渐进式披露技能包。",
        architectureStack: ["MCP 2026-07-28", "SEP-2243", "OAuth CIMD", "agentskills.io"],
        estimatedHours: 4,
        checklist: [
            check(
                "tools-mcp-stateless-sep2243",
                "MCP 2026-07-28 无状态核心与 SEP-2243 头路由",
                "移除 Mcp-Session-Id 依赖，网关仅凭 Mcp-Method 与 Mcp-Name 请求头即可完成最小权限路由。"
            ),
            check(
                "tools-stdio-elicitation",
                "stdio 通道 stderr 日志隔离与 Elicitation 缺参追问",
                "所有调试日志输出至 stderr 保障 JSON-RPC 零污染，缺失关键参数时返回标准 Elicitation 表单。"
            ),
            check(
                "tools-skill-progressive-load",
                "agentskills.io 三层渐进式披露 SKILL.md 与确定性脚本",
                "扫描阶段仅加载精简元数据，命中触发条件后再读取正文与 scripts/ 校验脚本并返回标准退出码。"
            ),
            check(
                "tools-oauth-cimd",
                "OAuth 2.1 CIMD 客户端元数据校验与只读/写注解分级",
                "校验客户端元数据文档与最小 Scope，为破坏性工具标注 destructiveHint 并锁定 Schema 哈希。",
                required: false
            ),
            check(
                "tools-fs-path-guard",
                "文件系统工作区路径防越界与输出字节截断",
                "阻断 ../ 路径穿越读写，对超大命令输出执行安全截断防止冲爆模型上下文。",
                required: false
            )
        ],
        acceptanceArtifact: "无状态 MCP 2026-07-28 服务端 + agentskills.io 技能包与路由校验日志"
    )

    // MARK: - Unit 4: Memory & Context Engineering

    private static let memoryContextProject = CapstoneProjectSpec(
        id: "capstone-memory-context",
        pillar: .memoryContext,
        title: "四层记忆与 KV-Cache 稳定前缀上下文管理器",
        deliverableSummary: "落地 Working / Episodic / Semantic / Procedural 四层记忆架构与上下文压缩器，严格落实 KV-Cache 前缀零篡改、工具掩码与长程任务持久化。",
        architectureStack: ["四层记忆模型", "KV-Cache 前缀稳定", "Context Compaction", "混合 RAG"],
        estimatedHours: 4,
        checklist: [
            check(
                "mem-four-tier-loop",
                "Working / Episodic / Semantic / Procedural 四层记忆闭环",
                "跨会话复现故障排查任务，验证工作窗口、事件记录、领域事实与过程规范分离存储与召回。"
            ),
            check(
                "mem-kv-cache-prefix",
                "KV-Cache 前缀逐字节稳定与工具掩码策略",
                "移除系统提示词头部的易变时间戳，切换可用工具时使用掩码而非动态删改定义，实测缓存命中率。"
            ),
            check(
                "mem-compaction-keep-errors",
                "上下文压缩（Compaction）、错误轨迹保留与 todo.md 锚点",
                "在超长任务触发压缩后，确认未完成目标与先前报错原因均被保留，不会重复踩坑。"
            ),
            check(
                "mem-hybrid-rag-conflict",
                "混合检索重排与过期事实冲突覆盖策略",
                "当新旧业务规则冲突时，验证带时间戳或版本权重的记忆条目能准确覆盖旧结论。",
                required: false
            ),
            check(
                "mem-eval-recall",
                "参照 LoCoMo / LongMemEval 思路编写 15 条记忆召回用例",
                "覆盖跨轮偏好更新、实体溯源与拒答边界，输出召回准确率与延迟基线。",
                required: false
            )
        ],
        acceptanceArtifact: "四层记忆与上下文管理器代码 + KV-Cache 命中率对比与记忆召回评测报告"
    )

    // MARK: - Unit 5: Agentic Workflow

    private static let agenticWorkflowProject = CapstoneProjectSpec(
        id: "capstone-agentic-workflow",
        pillar: .agenticWorkflow,
        title: "LangGraph v1.x Checkpointer 审批与 AG-UI 状态流",
        deliverableSummary: "搭建基于 LangGraph v1.x StateGraph 的可恢复工作流，落实 Checkpointer 持久化、幂等 interrupt() 人工审批与 AG-UI SSE 增量状态同步。",
        architectureStack: ["LangGraph v1.x", "Checkpointer", "interrupt() 审批", "AG-UI STATE_DELTA"],
        estimatedHours: 5,
        checklist: [
            check(
                "wf-checkpointer-resume",
                "Checkpointer 断点持久化与按 thread_id 续跑",
                "在节点中途终止进程并用同一 thread_id 恢复，验证从最近检查点继续执行而非重跑已完成步骤。"
            ),
            check(
                "wf-idempotent-interrupt",
                "动态 interrupt() 人工审批与副作用幂等隔离",
                "将扣款、发信等副作用拆入独立幂等节点，验证审批恢复重放时不会触发二次执行。"
            ),
            check(
                "wf-agui-state-delta",
                "AG-UI SSE 事件流与 RFC 6902 STATE_DELTA 前后端同步",
                "实时推送工具进度与共享状态增量补丁，并支持前端随时打断或驳回待审提案。"
            ),
            check(
                "wf-time-travel-branch",
                "Time-Travel 历史检查点回溯与分支重试",
                "从历史状态节点修改参数分叉执行，对比两条分支轨迹并确认原历史不可篡改。",
                required: false
            ),
            check(
                "wf-routing-evaluator",
                "意图路由 + Evaluator-Optimizer 自检修正子图",
                "通过结构化条件边分流请求，并对低质量草稿执行有上限的自动审校与重写。",
                required: false
            )
        ],
        acceptanceArtifact: "LangGraph v1.x + AG-UI 工作流工程仓库 + 断点续跑与审批幂等测试报告"
    )

    // MARK: - Unit 6: Multi-Agent Systems

    private static let multiAgentSystemsProject = CapstoneProjectSpec(
        id: "capstone-multi-agent",
        pillar: .multiAgentSystems,
        title: "A2A v1.0 JWS 验签与 Swarm/Orchestrator 协作网关",
        deliverableSummary: "构建支持 A2A v1.0 Agent Card JWS 验签与 Task 状态机的跨系统协作网关，并结合 Swarm 接力与 Orchestrator-Worker git worktree 隔离实现可控多智能体协作。",
        architectureStack: ["A2A v1.0 + JWS", "Task 状态机", "Swarm / Orchestrator", "git worktree 隔离"],
        estimatedHours: 5,
        checklist: [
            check(
                "ma-a2a-card-jws",
                "/.well-known/agent-card.json 发布与 RFC 8785 JWS 验签",
                "模拟篡改远端 Agent Card 字段，验证客户端立即拒签阻断；正常卡片自动解析能力与接口。"
            ),
            check(
                "ma-a2a-task-ssrf",
                "A2A Task 8 态状态机、终态保护与 Webhook SSRF 防护",
                "验证终态任务拒绝原地修改需同 contextId 新建任务，且回调地址拦截内网保留网段。"
            ),
            check(
                "ma-swarm-hop-contract",
                "Swarm 交接契约、最大跳数与回环熔断守卫",
                "构造两节点互转用例，验证跳数熔断在阈值内转交中控或人工，且已核验实体字段零丢失。"
            ),
            check(
                "ma-worktree-isolation",
                "Orchestrator-Worker 独立 git worktree 与上下文摘要回传",
                "多 Worker 并行修改互不冲突文件，仅向主控回传结构化结论与产物索引。",
                required: false
            ),
            check(
                "ma-single-vs-multi-cost",
                "单 Agent 与多 Agent 成本/延迟/一次通过率基准对照",
                "用 10 道跨角色任务实测数据说明引入多智能体的收益边界与额外开销。",
                required: false
            )
        ],
        acceptanceArtifact: "A2A v1.0 + 多智能体协作网关源码 + JWS 验签与交接熔断回归日志"
    )

    // MARK: - Unit 7: Agent Evaluation & Reliability

    private static let evalReliabilityProject = CapstoneProjectSpec(
        id: "capstone-eval-reliability",
        pillar: .evalReliability,
        title: "OpenTelemetry gen_ai 追踪与 Golden Dataset Pass^k 门禁",
        deliverableSummary: "接入 OpenTelemetry GenAI 语义规范实现全链路追踪，搭建 60 条 Golden Dataset 轨迹评测与 Pass^k 稳定性 CI 门禁，并落实防奖励黑客与故障降级演练。",
        architectureStack: ["OTel gen_ai", "Golden Dataset", "Pass^k 稳定性", "防奖励黑客审计"],
        estimatedHours: 4,
        checklist: [
            check(
                "eval-otel-genai-spans",
                "OpenTelemetry gen_ai 全链路 Span、TTFT 与缓存指标上报",
                "按 trace_id 完整串联 invoke_agent、chat 与 execute_tool，并准确记录 cache_read.input_tokens。"
            ),
            check(
                "eval-golden-60-trajectory",
                "60 条 Golden Dataset 确定性断言与 Trajectory 轨迹评测",
                "同时校验最终答案、必经工具调用顺序与禁止危险操作，避免只看输出漏掉错误路径。"
            ),
            check(
                "eval-pass-k-ci-gate",
                "Pass@1 与 Pass^k 稳定性统计及 CI 自动回归门禁",
                "连续执行 k 轮计算 Pass^k 稳定性与单任务成本（$/Solved Task），跌破基线时阻断合入。"
            ),
            check(
                "eval-readonly-anti-hack",
                "只读测试目录挂载与自动化 Diff 防奖励黑客检查",
                "验证 Agent 无法修改评估脚本或弱化断言，且校准后的 LLM-as-Judge 与人工一致率达标。",
                required: false
            ),
            check(
                "eval-fallback-barge-in",
                "上游超时降级兜底与流式中断状态一致性演练",
                "模拟模型 503 与用户中途打断，验证降级路径可用且会话历史仅记录已生效内容。",
                required: false
            )
        ],
        acceptanceArtifact: "OTel gen_ai 追踪面板配置 + 60 条 Golden Dataset Pass^k CI 评测报告"
    )

    // MARK: - Unit 8: Production Agent Engineering

    private static let productionEngineeringProject = CapstoneProjectSpec(
        id: "capstone-production-eng",
        pillar: .productionEngineering,
        title: "Firecracker/gVisor 零信任沙盒与 OWASP ASI 部署清单",
        deliverableSummary: "集成 Firecracker/gVisor 隔离沙盒与代理换票机制，围绕 OWASP Agentic Top 10（ASI01–ASI10）与 CaMeL 双脑隔离落盘红队回归，并完成生产并发与成本优化清单。",
        architectureStack: ["Firecracker / gVisor", "OWASP ASI01–ASI10", "CaMeL 双脑隔离", "并发与成本治理"],
        estimatedHours: 5,
        checklist: [
            check(
                "prod-sandbox-proxy-swap",
                "Firecracker/gVisor 沙盒隔离、出网默认拒绝与代理换票",
                "确认沙盒内 env 与文件系统零明文生产密钥，未授权公网请求被拦截，外部鉴权由宿主代理注入。"
            ),
            check(
                "prod-owasp-asi-redteam",
                "覆盖 OWASP ASI01–ASI10 的自动化红队与权限最小化清单",
                "构建覆盖目标劫持、工具滥用、越权凭据与供应链投毒的红队用例集并全部通过阻断验证。"
            ),
            check(
                "prod-camel-taint-gate",
                "CaMeL 控制/数据双平面隔离与高危参数污点追踪",
                "来自外部不可信网页或邮件的收件人、URL 与命令参数无法未经人工审批流入高危写工具。"
            ),
            check(
                "prod-concurrency-cache-budget",
                "多租户限流背压、硬盘前缀缓存与单任务成本治理",
                "在并发压测下验证队列背压生效、单租户配额隔离，并核对缓存命中带来的成本降幅。",
                required: false
            ),
            check(
                "prod-framework-postmortem",
                "2026 主流框架选型矩阵与生产事故复盘手册",
                "结合业务约束完成框架选型权衡文档，并沉淀一份含根因、回滚与防回归门禁的事故复盘模板。",
                required: false
            )
        ],
        acceptanceArtifact: "零信任沙盒部署配置 + OWASP ASI01–ASI10 红队测试集与生产上线清单"
    )
}
