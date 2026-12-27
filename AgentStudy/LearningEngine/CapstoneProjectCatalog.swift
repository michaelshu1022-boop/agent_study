import Foundation

/// Curated catalog of 9 deliverable 2026 Agent engineering capstone projects
/// strictly aligned with `PillarID.learningOrder`.
public enum CapstoneProjectCatalog: Sendable {
    public static let allProjects: [CapstoneProjectSpec] = PillarID.learningOrder.map { project(for: $0) }

    public static func project(for pillar: PillarID) -> CapstoneProjectSpec {
        switch pillar {
        case .reactLoopLangGraph: reactLoopLangGraphProject
        case .mcp: mcpProject
        case .skills: skillsProject
        case .agentHarness: agentHarnessProject
        case .a2a: a2aProject
        case .multiAgent: multiAgentProject
        case .piDeepSeekHarness: piDeepSeekHarnessProject
        case .frontierTopics: frontierTopicsProject
        case .careerInterviewArena: careerInterviewArenaProject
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

    // MARK: - Unit 1: ReAct + LangGraph v1.x

    private static let reactLoopLangGraphProject = CapstoneProjectSpec(
        id: "capstone-react-langgraph",
        pillar: .reactLoopLangGraph,
        title: "有状态 ReAct + LangGraph v1.x 任务 Agent",
        deliverableSummary: "搭建支持 Checkpointer 持久化续跑、高风险动作前动态 interrupt() 人工确认、以及最大步数与重复调用熔断的生产级任务 Agent。",
        architectureStack: ["LangGraph v1.x", "StateGraph", "Checkpointer", "interrupt()"],
        estimatedHours: 4,
        checklist: [
            check(
                "lg-checkpointer-resume",
                "Checkpointer 断点持久化与按 thread_id 续跑",
                "中途终止进程后使用同一 thread_id 重启，能从最近节点继续执行而非从头重跑。"
            ),
            check(
                "lg-interrupt-approval",
                "动态 interrupt() 人工确认与幂等重放",
                "在写入或外部变更工具前暂停等待人工批准，恢复执行时不会重复触发已完成的副作用。"
            ),
            check(
                "lg-loop-breaker",
                "最大步数上限与重复工具调用死循环熔断",
                "注入连续报错的工具响应，验证 Agent 在触发步数或重复阈值后安全降级退出。"
            ),
            check(
                "lg-time-travel",
                "Time-Travel 状态回溯与分支重试",
                "从历史 Checkpoint 修改状态字段后重新分叉执行，并比对两条轨迹的输出差异。",
                required: false
            ),
            check(
                "lg-structured-schema",
                "状态归约器（Reducer）与边界输入单测",
                "为消息列表追加、错误计数和超长上下文裁剪编写可重复运行的自动化测试。",
                required: false
            )
        ],
        acceptanceArtifact: "LangGraph v1.x 状态图工程仓库 + 断点续跑与熔断回归测试报告"
    )

    // MARK: - Unit 2: MCP 2026-07-28

    private static let mcpProject = CapstoneProjectSpec(
        id: "capstone-mcp-2026",
        pillar: .mcp,
        title: "无状态 MCP 2026-07-28 工具服务端",
        deliverableSummary: "按 MCP 2026-07-28 无状态规范实现工具服务端，采用 SEP-2243 请求头路由，支持 Elicitation 表单追问与 OAuth 2.1 CIMD 客户端元数据鉴权。",
        architectureStack: ["MCP 2026-07-28", "SEP-2243", "Elicitation", "OAuth CIMD"],
        estimatedHours: 4,
        checklist: [
            check(
                "mcp-stateless-sep2243",
                "无状态核心与 SEP-2243 Mcp-Method / Mcp-Name 路由",
                "移除 Mcp-Session-Id 依赖，网关仅凭 Mcp-Method 与 Mcp-Name 请求头即可完成鉴权与路由分发。"
            ),
            check(
                "mcp-stderr-isolation",
                "传输协议隔离与 JSON-RPC 载荷零污染",
                "将所有调试日志输出至 stderr 或结构化日志通道，验证客户端解析响应零格式错误。"
            ),
            check(
                "mcp-elicitation-form",
                "缺参触发 Elicitation 表单追问与结构校验",
                "当工具缺少关键参数时返回标准 Elicitation 表单，拒绝非法字段后再继续执行。"
            ),
            check(
                "mcp-oauth-cimd",
                "OAuth 2.1 CIMD 客户端元数据文档验证",
                "拉取并校验客户端元数据 URL 与最小作用域（Scope），拦截未授权或越权请求。",
                required: false
            ),
            check(
                "mcp-schema-hash-guard",
                "工具 Schema 哈希锁定与只读/写入分级标注",
                "为每个工具固定输入 Schema 摘要并区分破坏性操作，防止工具描述漂移导致误调用。",
                required: false
            )
        ],
        acceptanceArtifact: "无状态 MCP 2026-07-28 服务端代码 + 请求头路由与 Elicitation 抓包日志"
    )

    // MARK: - Unit 3: Agent Skills (agentskills.io)

    private static let skillsProject = CapstoneProjectSpec(
        id: "capstone-agent-skills",
        pillar: .skills,
        title: "agentskills.io 三层渐进披露技能包",
        deliverableSummary: "按照 agentskills.io 规范构建跨宿主技能包，严格拆分元数据索引、SKILL.md 正文与外部脚本三层按需加载，并落实宿主运行时最小权限校验。",
        architectureStack: ["agentskills.io", "SKILL.md", "三层渐进披露", "最小权限边界"],
        estimatedHours: 3,
        checklist: [
            check(
                "skills-metadata-budget",
                "第一层元数据精简索引（低 Token 常驻开销）",
                "目录扫描阶段仅注入技能名、触发意图与输入边界，单技能元数据控制在极简预算内。"
            ),
            check(
                "skills-progressive-load",
                "第二/三层 SKILL.md 正文与脚本按需加载",
                "验证无关任务不读取正文和参考文件，仅在命中触发条件后才加载操作步骤与脚本。"
            ),
            check(
                "skills-runtime-boundary",
                "宿主运行时最小权限与路径边界校验",
                "拦截越出工作目录的文件读写与未声明的系统命令，确保失败时给出明确拒绝对话。"
            ),
            check(
                "skills-deterministic-script",
                "确定性辅助脚本与非零退出码规范",
                "将格式校验、数据清洗等确定性步骤下沉为脚本并输出结构化 JSON 结果。",
                required: false
            ),
            check(
                "skills-cross-host-check",
                "跨宿主运行时零修改复用验证",
                "在至少两套支持 agentskills.io 的客户端中导入同一技能目录并跑通端到端用例。",
                required: false
            )
        ],
        acceptanceArtifact: "符合 agentskills.io 结构的技能包目录 + Token 占用与权限校验记录"
    )

    // MARK: - Unit 4: Agent Harness & Memory

    private static let agentHarnessProject = CapstoneProjectSpec(
        id: "capstone-agent-harness",
        pillar: .agentHarness,
        title: "隔离代码执行沙盒与四层记忆外壳",
        deliverableSummary: "集成 Firecracker 或 gVisor 代码执行沙盒，搭建 Working / Episodic / Semantic / Procedural 四层记忆架构，并保障 KV-Cache 前缀零篡改。",
        architectureStack: ["Firecracker / gVisor", "四层记忆模型", "KV-Cache 前缀稳定", "代理换票"],
        estimatedHours: 5,
        checklist: [
            check(
                "harness-sandbox-egress",
                "Firecracker / gVisor 沙盒隔离与外网出口封锁",
                "执行不可信脚本时限制 CPU/内存/超时，并确认未授权公网请求被默认阻断。"
            ),
            check(
                "harness-four-tier-memory",
                "Working / Episodic / Semantic / Procedural 四层记忆闭环",
                "跨会话复现一次故障排查，验证工作上下文、历史事件、领域事实与过程规范各司其职。"
            ),
            check(
                "harness-kv-cache-prefix",
                "KV-Cache 前缀零篡改与工具掩码策略",
                "不在系统提示词头部插入易变时间戳，切换可用工具时采用掩码而非动态增删定义，实测缓存命中率。"
            ),
            check(
                "harness-secret-proxy",
                "非明文密钥代理换票机制",
                "确认沙盒内 env 与文件系统中无真实 API Key，外部鉴权统一由宿主机代理注入。",
                required: false
            ),
            check(
                "harness-compaction-errors",
                "错误轨迹保留与长程任务 Compaction 压缩",
                "触发上下文压缩后，Agent 仍记得先前失败原因且不会重复踩同一个坑。",
                required: false
            )
        ],
        acceptanceArtifact: "沙盒隔离部署配置 + 四层记忆压测记录与 KV-Cache 命中率报告"
    )

    // MARK: - Unit 5: A2A v1.0 & AG-UI

    private static let a2aProject = CapstoneProjectSpec(
        id: "capstone-a2a-agui",
        pillar: .a2a,
        title: "A2A v1.0 跨 Agent 协作网关与 AG-UI 桥接",
        deliverableSummary: "实现标准 /.well-known/agent-card.json 能力发现与 A2A v1.0 Task 完整状态机，并借助 AG-UI 事件流实现前后端人机共享状态同步。",
        architectureStack: ["A2A v1.0", "Agent Card", "Task 状态机", "AG-UI"],
        estimatedHours: 4,
        checklist: [
            check(
                "a2a-agent-card",
                "/.well-known/agent-card.json 发布与能力发现校验",
                "声明协议版本、技能列表、输入输出模态与鉴权方式，能被远端客户端自动解析。"
            ),
            check(
                "a2a-task-state-machine",
                "Task 生命周期状态机与 input-required 暂停恢复",
                "完整跑通 submitted → working → input-required → completed / canceled 迁移并支持幂等查询。"
            ),
            check(
                "a2a-agui-shared-state",
                "AG-UI 事件流与前后端共享状态实时桥接",
                "将工具进度、中间状态增量与人工确认卡片通过 AG-UI 事件实时推送到前端界面。"
            ),
            check(
                "a2a-blackbox-artifacts",
                "黑盒协作与结构化 Artifact 交付契约",
                "仅交换带类型标识的最终 Artifact 与状态事件，不泄漏内部提示词与私有思维链。",
                required: false
            ),
            check(
                "a2a-timeout-retry",
                "远端超时退避重试与任务取消补偿",
                "模拟下游 Agent 断连或 503，验证客户端自动重连且不会生成重复工单。",
                required: false
            )
        ],
        acceptanceArtifact: "A2A v1.0 网关源码 + Agent Card 校验输出与 AG-UI 状态同步演示"
    )

    // MARK: - Unit 6: Multi-Agent Production Pipeline

    private static let multiAgentProject = CapstoneProjectSpec(
        id: "capstone-multi-agent",
        pillar: .multiAgent,
        title: "多 Agent 生产协作流水线",
        deliverableSummary: "基于 OpenAI Agents SDK、Claude Agent SDK 或 Google ADK 构建多角色协作流水线，组合 Swarm 接力与 Supervisor 编排，并落实交接边界守卫。",
        architectureStack: ["OpenAI / Claude / Google ADK", "Swarm 接力", "Supervisor 编排", "边界守卫"],
        estimatedHours: 5,
        checklist: [
            check(
                "ma-role-handoff-contract",
                "角色职责切分与结构化 Handoff 交接契约",
                "定义清晰的路由/接力条件与必传字段，避免上下文在跨角色传递时丢失目标。"
            ),
            check(
                "ma-hop-loop-guard",
                "最大接力跳数与回环守卫",
                "构造两个子 Agent 互相推诿的边界用例，验证守卫在限定跳数内中止并交回 Supervisor。"
            ),
            check(
                "ma-subagent-isolation",
                "子 Agent 工作区与上下文隔离回传",
                "子 Agent 仅向主流程回传浓缩结论与证据索引，主对话窗口不被海量中间输出塞满。"
            ),
            check(
                "ma-copilot-approval",
                "关键写入节点接入 Copilot 人工审批与回退",
                "在发布或变更前由人工确认差异摘要，拒绝时可安全回退到上一个检查点。",
                required: false
            ),
            check(
                "ma-baseline-benchmark",
                "单 Agent 与多 Agent 成本/延迟/成功率对比",
                "使用同一批 10 道任务样本实测对比，明确记录引入多 Agent 的收益与边界。",
                required: false
            )
        ],
        acceptanceArtifact: "多 Agent 生产流水线代码 + 接力边界守卫日志与对比评测表"
    )

    // MARK: - Unit 7: PiAgent + DeepSeek Harness

    private static let piDeepSeekHarnessProject = CapstoneProjectSpec(
        id: "capstone-pi-deepseek",
        pillar: .piDeepSeekHarness,
        title: "轻量 PiAgent 与 DeepSeek Harness 实战",
        deliverableSummary: "构建 <1k Token 极简提示词 + 4 核心工具的轻量 PiAgent，并针对 DeepSeek 推理模型落实同轮次 reasoning_content 回传防 400 与 strict 工具 Schema 防护。",
        architectureStack: ["PiAgent (<1k Prompt)", "4 核心工具", "DeepSeek Harness", "Strict Schema"],
        estimatedHours: 4,
        checklist: [
            check(
                "pi-minimal-core",
                "<1k Token 极简系统提示词与 4 核心工具集",
                "仅提供读取、写入、局部编辑、命令执行 4 个工具并实测系统提示词 Token 数严格低于 1000。"
            ),
            check(
                "pi-deepseek-reasoning-replay",
                "同轮次 reasoning_content 完整回传防 400",
                "连续多步工具调用时原样保留同轮次 assistant 的 reasoning_content，新用户轮次再清理，零 400 报错。"
            ),
            check(
                "pi-strict-schema-dsml",
                "Strict 工具 Schema 校验与 DSML 文本泄漏拦截",
                "开启严格模式并检测响应中意外暴露的原始工具调用标记，发现异常立即触发受控重试。"
            ),
            check(
                "pi-disk-cache-stability",
                "硬盘前缀缓存命中率与降本核验",
                "保持多轮调用前缀字节级稳定，对比 prompt_cache_hit_tokens 统计核实缓存命中收益。",
                required: false
            ),
            check(
                "pi-extension-hook",
                "轻量扩展钩子（只读计划模式 / 命令审批）",
                "在不膨胀基础提示词的前提下，通过外置钩子实现危险命令拦截与只读模式切换。",
                required: false
            )
        ],
        acceptanceArtifact: "PiAgent 轻量内核仓库 + DeepSeek 多轮工具抓包与缓存命中账单"
    )

    // MARK: - Unit 8: Frontier Security (OWASP ASI01–10 & CaMeL)

    private static let frontierTopicsProject = CapstoneProjectSpec(
        id: "capstone-frontier-security",
        pillar: .frontierTopics,
        title: "OWASP ASI01–ASI10 与 CaMeL 安全防线",
        deliverableSummary: "围绕 OWASP 2026 Agent 安全前十（ASI01–ASI10）落地 CaMeL 双脑控制/数据隔离与污点追踪，并覆盖 GUI 视觉注入与实时语音 Barge-In 打断防线。",
        architectureStack: ["OWASP ASI01–ASI10", "CaMeL 双脑隔离", "能力污点追踪", "语音 Barge-In"],
        estimatedHours: 5,
        checklist: [
            check(
                "sec-owasp-asi-redteam",
                "覆盖 OWASP ASI01–ASI10 的自动化红队测试集",
                "编写至少 6 类典型攻击用例（目标劫持、间接注入、工具滥用、供应链投毒等）并全部纳入回归。"
            ),
            check(
                "sec-camel-dual-plane",
                "CaMeL 规划模型与数据提取模型控制/数据隔离",
                "不可信外部文档仅由受限提取器处理，无法直接改写特权规划器生成的工具调用计划。"
            ),
            check(
                "sec-taint-policy-gate",
                "敏感工具参数的来源污点追踪与策略门禁",
                "阻止来自外部不可信数据的收件人、URL 或命令参数未经人工批准进入高危写工具。"
            ),
            check(
                "sec-gui-visual-guard",
                "GUI / Computer-Use DOM 优先与视觉注入防御",
                "优先使用结构化语义树而非纯坐标点击，并对截图中的隐藏覆盖指令与坐标越界做校验。",
                required: false
            ),
            check(
                "sec-voice-barge-in",
                "实时语音 Barge-In 五步打断与已播上下文截断",
                "用户插话时立刻中断 TTS 播放，仅将用户实际听到的文本片段写入会话历史避免状态幻觉。",
                required: false
            )
        ],
        acceptanceArtifact: "OWASP ASI 红队用例集 + CaMeL 拦截审计日志与攻防复盘报告"
    )

    // MARK: - Unit 9: OpenTelemetry GenAI & 2026 Benchmarks

    private static let careerInterviewArenaProject = CapstoneProjectSpec(
        id: "capstone-otel-evals",
        pillar: .careerInterviewArena,
        title: "OpenTelemetry GenAI 可观测与 2026 评测套件",
        deliverableSummary: "接入 OpenTelemetry GenAI（gen_ai spans）构建全链路可观测与成本账本，并结合 SWE-bench Pro、Terminal-Bench、OSWorld、τ-bench、BFCL 思路完成 Pass^k 稳定性评测。",
        architectureStack: ["OpenTelemetry GenAI", "gen_ai spans", "Pass^k 稳定性", "2026 基准评测"],
        estimatedHours: 4,
        checklist: [
            check(
                "eval-otel-genai-spans",
                "OpenTelemetry GenAI（gen_ai）全链路 Span 与指标上报",
                "记录模型调用、工具耗时、输入/输出与缓存 Token、以及错误码，能按 trace_id 还原整条执行链路。"
            ),
            check(
                "eval-golden-trajectory",
                "确定性断言 + Golden Dataset + Trajectory 轨迹评测",
                "不仅校验最终答案，同时校验关键工具调用顺序、参数合规性与无多余危险副作用。"
            ),
            check(
                "eval-pass-k-reliability",
                "多轮运行 Pass^k 稳定性评估与 Pass@1 差异归因",
                "同一任务集连续执行 k 次，统计连续稳定通过率（Pass^k）并定位波动最大的失败模式。"
            ),
            check(
                "eval-2026-benchmarks",
                "对齐 2026 五大基准思路与防奖励黑客审计",
                "参考 SWE-bench Pro / Terminal-Bench / OSWorld / τ-bench / BFCL 设计防作弊断言，拦截偷改测试或硬编码答案。",
                required: false
            ),
            check(
                "eval-cost-ci-gate",
                "单任务成本账本与 CI 回归门禁脚本",
                "输出单次任务平均费用、P95 延迟与缓存命中率，低于基线时自动阻断发布。",
                required: false
            )
        ],
        acceptanceArtifact: "OTel GenAI 追踪面板截图 + Pass^k 稳定性与成本评测报告"
    )
}
