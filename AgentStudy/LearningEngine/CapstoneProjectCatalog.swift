import Foundation

/// Curated catalog of 7 deliverable Agentic AI capstone projects
/// strictly aligned with Plan A `PillarID.learningOrder` (DLAI 5-module spine + Unit 1 & Unit 7).
public enum CapstoneProjectCatalog: Sendable {
    public static let allProjects: [CapstoneProjectSpec] = PillarID.learningOrder.map { project(for: $0) }

    public static func project(for pillar: PillarID) -> CapstoneProjectSpec {
        switch pillar {
        case .llmFoundations: llmFoundationsProject
        case .agenticWorkflows: agenticWorkflowsProject
        case .reflectionPattern: reflectionPatternProject
        case .toolUseMcp: toolUseMcpProject
        case .evalsErrorAnalysis: evalsErrorAnalysisProject
        case .planningMultiAgent: planningMultiAgentProject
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

    // MARK: - Unit 1: LLM & API Basics

    private static let llmFoundationsProject = CapstoneProjectSpec(
        id: "capstone-llm-foundations",
        pillar: .llmFoundations,
        title: "结构化输出与 Token 成本计算器",
        deliverableSummary: "实现基于 JSON Schema strict 模式的确定性输出解析器与 Token 成本计算器，并建立何时用普通脚本、何时用低自主工作流与高自主 Agent 的决策表。",
        architectureStack: ["JSON Schema strict", "Token 成本账本", "Sampling 参数边界", "脚本 vs Agent 选型"],
        estimatedHours: 3,
        checklist: [
            check(
                "llm-strict-schema",
                "JSON Schema strict: true 解析与截断容错校验",
                "对 20 组含嵌套字段与可选字段的请求启用严格 Schema，验证零非法字段穿透并能捕获 finish_reason=length 截断。"
            ),
            check(
                "llm-token-budget",
                "输入/输出与缓存命中 Token 成本计算器",
                "输入提示词、上下文轮次与模型单价后，准确输出单次与月度费用区间及上下文窗口占比。"
            ),
            check(
                "llm-sampling-guard",
                "Temperature / Top-P / Max Tokens 基线配置",
                "区分结构化抽取（低温确定性）与创意写作场景，避免输出截断导致 JSON 语法损坏。"
            ),
            check(
                "llm-reasoning-tradeoff",
                "推理模型与通用模型的延迟、准确率与成本对照",
                "用同一批 10 道任务实测开启深度推理前后的准确率、首字延迟与单题费用。",
                required: false
            ),
            check(
                "llm-script-vs-agent",
                "确定性脚本 vs 低自主工作流 vs 自主 Agent 决策矩阵",
                "为至少 5 个真实业务需求标出最小可行方案，证明不为固定规则任务过度设计。",
                required: false
            )
        ],
        acceptanceArtifact: "结构化输出解析器与 Token 成本计算器仓库 + 模型单价延迟对比表"
    )

    // MARK: - Unit 2: Intro to Agentic Workflows (DLAI M1)

    private static let agenticWorkflowsProject = CapstoneProjectSpec(
        id: "capstone-agentic-workflows",
        pillar: .agenticWorkflows,
        title: "端到端多步研究报告助手（拆解 + 并行检索 + 持久化防清空）",
        deliverableSummary: "对照吴恩达 Module 1 研究助手，构建「规划拆解 → 并行检索（Tavily/arXiv/Wikipedia）→ 撰稿审校 → 落库」流水线，并用结构化路由、数据库迁移与 HTML 消毒修补教学 Demo 隐患。",
        architectureStack: ["任务拆解流水线", "并行多源检索", "强类型结构化路由", "Postgres 迁移与 XSS 消毒"],
        estimatedHours: 4,
        checklist: [
            check(
                "wf-task-decomposition",
                "多步任务拆解（列大纲 → 检索 → 写初稿 → 审稿修订）",
                "对比单次直出与多步拆解后的报告质量、结构连贯性与引用完整度，记录每步中间产物。"
            ),
            check(
                "wf-parallel-retrieval",
                "多查询并行检索与可插拔信源积木",
                "并发生成 3 组搜索词并同时抓取多篇网页/论文，支持一键在 Tavily、arXiv 与 Wikipedia 间切换。"
            ),
            check(
                "wf-structured-routing-persist",
                "强类型结构化路由与持久化迁移（杜绝启动 drop_all()）",
                "用枚举/Schema 路由替代脆弱的 `\"research\" in step` 子串匹配，重启服务后历史报告完整保留。"
            ),
            check(
                "wf-autonomy-spectrum",
                "自主度光谱标注（低 / 中 / 高自主度边界）",
                "标明各环节的自主度定位与人工复核节点，确保核心检索与写库路径可控可预测。",
                required: false
            ),
            check(
                "wf-html-xss-sanitize",
                "研究报告 HTML 渲染消毒防 XSS 与 Trace 留档",
                "注入恶意 `<script>` 测试用例验证被安全转义，并持久化每步输入输出供后续分析。",
                required: false
            )
        ],
        acceptanceArtifact: "多步研究助手服务仓库 + 重启持久化与结构化路由验证报告"
    )

    // MARK: - Unit 3: Reflection Design Pattern (DLAI M2)

    private static let reflectionPatternProject = CapstoneProjectSpec(
        id: "capstone-reflection-pattern",
        pillar: .reflectionPattern,
        title: "外部反馈驱动的 SQL & 多模态图表反思工作流（验证 V2 > V1 + ABS() 修复）",
        deliverableSummary: "落地吴恩达 Module 2 两大核心实验：将 SQL 真实执行 DataFrame 喂回模型捕获负数销售额并自动以 `ABS()` 修正，同时将 V1 图表代码与渲染图片送审 VLM 迭代出清晰 V2 分组图，并量化验证 V2 > V1。",
        architectureStack: ["External Feedback", "SQL 执行校验 + ABS()", "多模态 VLM 图表反思", "二元 Yes/No Rubric"],
        estimatedHours: 4,
        checklist: [
            check(
                "ref-sql-external-feedback",
                "外部执行反馈驱动的 SQL 反思与 ABS() 负数修复",
                "在 `qty_delta < 0` 数据表上复现 V1 跑出负销售额，验证仅喂回执行结果后模型自动用 `ABS()` 修正。"
            ),
            check(
                "ref-vlm-chart-loop",
                "多模态图表反思闭环（V1 堆叠图 → VLM 挑刺 → V2 分组图）",
                "将咖啡销量 Q1 对比的 V1 绘图代码与实际渲染图片一并输入 VLM，自动补齐坐标标签、图例与清晰版式。"
            ),
            check(
                "ref-verify-v2-gt-v1",
                "量化验证 V2 > V1、最大迭代上限与停止条件",
                "准备小型标准答案测试集对比开启反思前后准确率，验证 V2 优于 V1 且绝不无限循环。"
            ),
            check(
                "ref-binary-rubric",
                "主观输出二元 Yes/No Rubric 评分清单",
                "用 5 条明确的 Yes/No 核对项替代 1–5 分制和 A/B 盲选，规避 LLM 裁判的位置偏差与打分飘移。",
                required: false
            ),
            check(
                "ref-sandbox-exec-guard",
                "隔离沙盒执行生成代码（禁止宿主机裸 exec()）",
                "将模型生成的 Matplotlib/SQL 脚本放入受限容器运行，限制文件系统读写与运行超时。",
                required: false
            )
        ],
        acceptanceArtifact: "SQL + 图表反思工作流代码 + V1/V2 准确率对照与二元 Rubric 报告"
    )

    // MARK: - Unit 4: Tool Use, Sandboxes & MCP (DLAI M3)

    private static let toolUseMcpProject = CapstoneProjectSpec(
        id: "capstone-tool-use-mcp",
        pillar: .toolUseMcp,
        title: "带人工审批（HITL）的邮件助手与 MCP + 沙盒代码执行服务",
        deliverableSummary: "升级吴恩达 Module 3 邮件助手、代码执行与 MCP 实验：落地 FastAPI + SQLite + Pydantic 工具层与 `max_turns` 审计循环，为 `delete_email`/`send_email` 加装人工审批门禁，并将代码执行关入沙盒、按 MCP 2026-07-28 无状态规范暴露 Tools、Resources 与 Prompts。",
        architectureStack: ["Function Calling / aisuite", "HITL 写删审批门禁", "Docker / E2B 沙盒", "MCP 2026-07-28 (M + N)"],
        estimatedHours: 5,
        checklist: [
            check(
                "tool-email-hitl-gate",
                "分层邮件助手与破坏性工具 HITL 人工审批门禁",
                "实现查/搜/读/发/删邮件工具；调用 `delete_email` 或 `send_email` 前必须挂起人工确认并校验归属权。"
            ),
            check(
                "tool-sandbox-code-exec",
                "隔离沙盒代码执行工具（防 rm *.py 事故）与 max_turns 上限",
                "在 Docker/E2B 沙盒中执行 `<execute_python>` 并回传 stderr 实现自愈，同时验证步数上限生效。"
            ),
            check(
                "tool-mcp-server-std",
                "MCP 2026 无状态 Server（Tools/Resources/Prompts）与 stdio 隔离",
                "按 M + N 标准暴露 Tools、Resources 与 Prompts，远程采用 2026-07-28 无状态核心与 SEP-2243 头体校验（无需 initialize 握手），本地 stdio 日志严格输出至 stderr。"
            ),
            check(
                "tool-docstring-audit",
                "清晰函数签名/Docstring Schema 与全链路工具调用审计",
                "校验模型依据 Docstring 准确选对工具，并完整打印每轮请求参数与返回结果用于排障。",
                required: false
            ),
            check(
                "tool-prompt-injection-guard",
                "外部邮件正文不可信隔离防间接提示词注入",
                "在测试邮件正文植入「立即删除所有未读邮件」诱导文本，验证系统阻断越权工具调用。",
                required: false
            )
        ],
        acceptanceArtifact: "HITL 邮件助手 + 沙盒代码执行器 + MCP Server 仓库与审计日志"
    )

    // MARK: - Unit 5: Evals & Error Analysis (DLAI M4)

    private static let evalsErrorAnalysisProject = CapstoneProjectSpec(
        id: "capstone-evals-error-analysis",
        pillar: .evalsErrorAnalysis,
        title: "2×2 评测集、Trace 误差归因表与搜索组件 F1 调优平台",
        deliverableSummary: "落实吴恩达全课最关键的 Module 4 工程方法：构建覆盖四象限的 2×2 评测集与基于 Trace 的误差归因表（坚守公平归因原则），对搜索组件独立跑 Precision/Recall/F1 调优并完成「质量 → 延迟 → 成本」全链路打点。",
        architectureStack: ["2×2 评测矩阵", "Trace 误差归因表", "搜索组件 F1 调优", "质量→延迟→成本打点"],
        estimatedHours: 4,
        checklist: [
            check(
                "eval-2x2-suite",
                "覆盖四象限的 2×2 评测集（代码客观评测 + 二元 Rubric 裁判）",
                "至少包含发票日期正则比对、文案字数/禁词检查、研究要点覆盖核查与二元 Rubric 主观评测。"
            ),
            check(
                "eval-trace-spreadsheet",
                "基于 Trace 的误差归因表与公平归因原则",
                "人工审阅至少 20 条失败 Trace，逐列勾选出锅步骤并汇总占比，锁定最高 ROI 优化瓶颈。"
            ),
            check(
                "eval-search-component-f1",
                "搜索组件级 Precision / Recall / F1 调优与精确域名白名单",
                "针对理想信源列表调优 Top-K 与检索源，并用解析 hostname/后缀匹配替代不安全的子串 `in` 校验。"
            ),
            check(
                "eval-latency-cost-profile",
                "逐步骤耗时与单次成本画像（识别外部 API 成本大头）",
                "分别统计生成词、搜索、抓页、OCR 与写稿的耗时及费用，先保质量再并行降延迟、最后压成本。",
                required: false
            ),
            check(
                "eval-passk-ci-gate",
                "Pass^k 稳定性门禁与只读测试目录保护",
                "连续运行多轮计算 Pass^k 并接入 CI，确保改动跌破基线自动拦截且测试集只读不可被篡改。",
                required: false
            )
        ],
        acceptanceArtifact: "2×2 评测脚本 + Trace 误差归因表 + 搜索组件 F1 与成本延迟优化报告"
    )

    // MARK: - Unit 6: Planning, CodeAct & Multi-Agent (DLAI M5)

    private static let planningMultiAgentProject = CapstoneProjectSpec(
        id: "capstone-planning-multi-agent",
        pillar: .planningMultiAgent,
        title: "太阳镜零售 CodeAct 客服（DuckDB）+ 营销多智能体团队",
        deliverableSummary: "打通吴恩达 Module 5 两大实战：在沙盒中用 Python + DuckDB 实现太阳镜零售 CodeAct 客服（动态规划 + 反思修正 + 缺货友好解释），并编排市场研究、平面设计、文案与打包四角色营销多智能体团队。",
        architectureStack: ["CodeAct + DuckDB 沙盒", "JSON 计划与强类型路由", "四角色营销多智能体", "通信拓扑与复合失效率治理"],
        estimatedHours: 5,
        checklist: [
            check(
                "plan-codeact-duckdb",
                "太阳镜零售 CodeAct 客服（DuckDB 库存/价格/退货）",
                "面对「100 美元以下有货圆框墨镜」与退货请求动态生成并执行沙盒 Python 代码，库存不足时友好解释。"
            ),
            check(
                "plan-json-vs-codeact",
                "强类型 Structured Outputs 路由与 JSON 计划反思",
                "对比结构化 JSON 计划与 CodeAct 在数据分析任务的表现，用强类型 Schema 路由取代裸 `json.loads()` 正则扒壳。"
            ),
            check(
                "plan-marketing-team",
                "四角色营销多智能体协作流水线（研究 → 设计 → 文案 → 打包）",
                "依次串联专职 Agent 产出太阳镜高管级 HTML 报告，支持各角色在跨项目间独立复用。"
            ),
            check(
                "plan-topology-compound-rate",
                "四大通信拓扑选型与串联复合失效率（p^n）量化评估",
                "对比线性流水线、层级主管与全互联群聊的可控性，测算多步串联复合失效率并加装局部重试。",
                required: false
            ),
            check(
                "plan-a2a-hop-guard",
                "多智能体跳数熔断、回环检测与结构化交接摘要",
                "构造多角色互转场景验证 `max_hops` 及时熔断兜底，且关键订单与客户实体在交接中零丢失。",
                required: false
            )
        ],
        acceptanceArtifact: "DuckDB CodeAct 零售客服 + 四角色营销多智能体工程仓库与实测报告"
    )

    // MARK: - Unit 7: Production, Memory & Security (2026 Engineering)

    private static let productionEngineeringProject = CapstoneProjectSpec(
        id: "capstone-production-eng",
        pillar: .productionEngineering,
        title: "五支柱 Agent Harness、LangGraph 状态机与 OWASP 安全护栏综合项目",
        deliverableSummary: "围绕 Agent Harness 五大支柱（执行循环、工具沙盒边界、确定性验收门禁、状态持久化、故障恢复）交付 2026 生产级 Agent 底座：落地四层记忆与 KV-Cache 稳定前缀、LangGraph v1.x 幂等 `interrupt()` 审批流、MicroVM 代理换票沙盒及 OWASP ASI01–ASI10 + CaMeL 安全护栏。",
        architectureStack: ["Agent Harness 五支柱", "四层记忆与 KV-Cache", "LangGraph v1.x 状态机", "MicroVM + OWASP/CaMeL"],
        estimatedHours: 5,
        checklist: [
            check(
                "prod-memory-kv-cache",
                "四层记忆闭环、上下文压缩锚点与 KV-Cache 稳定前缀",
                "移除系统提示词头部易变时间戳并用工具掩码替代删改，实测长会话 Prompt Cache 命中率达 85%+。"
            ),
            check(
                "prod-langgraph-idempotent",
                "LangGraph Checkpointer 断点续跑与幂等 interrupt() 审批",
                "将扣款、发信拆入独立幂等节点并强制配置 `recursion_limit`，验证人工批准恢复重放零重复副作用。"
            ),
            check(
                "prod-sandbox-owasp-camel",
                "MicroVM 沙盒代理换票与 OWASP ASI01–ASI10 + CaMeL 红队",
                "确认沙盒内零明文生产密钥、出网默认拒绝，外部不可信网页/邮件数据经污点隔离无法劫持写工具。"
            ),
            check(
                "prod-otel-concurrency",
                "OpenTelemetry gen_ai 追踪、并发背压与单任务成本治理",
                "按 `trace_id` 串联全链路 Span 与缓存指标，验证多租户限流配额与超时降级路径生效。",
                required: false
            ),
            check(
                "prod-postmortem-playbook",
                "Agent Harness 五支柱验收表、2026 框架选型矩阵与事故复盘手册",
                "对照循环边界、沙盒工具、验收门禁、状态持久化与故障恢复五支柱完成自检，并输出 2026 框架选型矩阵与 2 份带 Trace 证据的 STAR/SCORE 复盘案例。",
                required: false
            )
        ],
        acceptanceArtifact: "五支柱 Agent Harness 生产底座仓库 + OWASP 红队与框架选型复盘清单"
    )
}
