import Foundation

/// Production framework guard scenarios & deterministic validators extending
/// `ToxicSchemaAuditorLabView` (LangGraph `interrupt()` + DeepSeek `reasoning_content`/DSML)
/// and `PacketCapsuleAssemblerView` (PiAgent 4-tool & bounded live-coding loops).
public enum ProductionFrameworkGuardEngine: Sendable {
    public static let frameworkToxicScenarios: [ToxicSchemaScenario] = [
        ToxicSchemaScenario(
            id: "lab-toxic-langgraph-interrupt",
            pillar: .reactLoopLangGraph,
            title: "LangGraph interrupt() 重放雷",
            protocolLabel: "LangGraph v1.x · interrupt()",
            uiSurfaceSummary: "审批节点在测试环境只点一次就能通过，但生产环境人工批准恢复后竟然扣了两次款。",
            uiBadgeText: "checkpointer: PostgresSaver（恢复时从节点头部重放）",
            instruction: "找出导致 `interrupt()` 恢复重放时触发重复扣款的危险副作用代码行。",
            lines: [
                ChallengeItem(id: "lg-1", label: "def approve_payout(state: PayoutState):", detail: "LangGraph 审批节点入口"),
                ChallengeItem(id: "lg-2", label: "    payment_api.charge_now(state[\"order_id\"])", detail: "裸写在 interrupt() 之前的非幂等外部扣款"),
                ChallengeItem(id: "lg-3", label: "    decision = interrupt({\"order\": state[\"order_id\"]})", detail: "挂起等待人工审批，恢复时会重跑本节点"),
                ChallengeItem(id: "lg-4", label: "    return {\"approved\": decision[\"ok\"]}", detail: "写回图状态供下游路由使用")
            ],
            correctLineIDs: ["lg-2"],
            successCelebration: "精准拆雷！把 `charge_now` 拆出 `interrupt()` 之前并封装进幂等节点，恢复重放再也不会双扣。",
            coaching: CoachingFeedback(
                whatHit: "第 02 行把不可逆外部扣款裸写在了 `interrupt()` 前面，恢复执行时会整段节点重放。",
                prodBlast: "只要进入人工审批并点击继续，同一笔订单会被重复扣款或重复打款，直接造成资损。",
                mantra: "interrupt() 之前严禁裸放外部副作用，必拆独立下游节点或包进幂等 @task。"
            ),
            forensicNote: "LangGraph 断点恢复会从包含 interrupt() 的节点开头重放，前置外部调用必须包裹在幂等任务节点内。"
        ),
        ToxicSchemaScenario(
            id: "lab-toxic-deepseek-dsml",
            pillar: .piDeepSeekHarness,
            title: "DeepSeek 推理循环 400 + DSML",
            protocolLabel: "DeepSeek Reasoner · Tool Loop",
            uiSurfaceSummary: "推理模型首轮分析正常，但把工具结果回传准备继续推理时接口直接 400，日志还泄出残缺标签。",
            uiBadgeText: "model: deepseek-reasoner（同回合需保留思考链）",
            instruction: "找出破坏 DeepSeek 工具回传协议并引发 400 / DSML 错乱的两处问题代码行。",
            lines: [
                ChallengeItem(id: "ds-1", label: "assistant_msg = {\"role\": \"assistant\", \"tool_calls\": calls}", detail: "遗漏上一轮返回的 reasoning_content 字段"),
                ChallengeItem(id: "ds-2", label: "tool_msg = {\"role\": \"tool\", \"tool_call_id\": cid, \"content\": out}", detail: "合规的工具执行结果回传消息"),
                ChallengeItem(id: "ds-3", label: "prompt += \"请手写 <｜DSML｜invoke name=run> 调用工具\"", detail: "在提示词里手搓内部 DSML 标签污染协议解析"),
                ChallengeItem(id: "ds-4", label: "payload = {\"model\": \"deepseek-reasoner\", \"tools\": schemas}", detail: "使用官方标准 tools Schema 声明")
            ],
            correctLineIDs: ["ds-1", "ds-3"],
            successCelebration: "双雷全清！同回合保住 `reasoning_content` 且彻底停用手写 DSML 提示词，推理工具链丝滑跑通。",
            coaching: CoachingFeedback(
                whatHit: "第 01 行回传工具调用时丢了 `reasoning_content`，第 03 行又在提示词里硬拼内部 DSML 标签。",
                prodBlast: "多轮工具调用必报 HTTP 400 中断，或触发模型输出畸形 `<｜DSML｜invoke>` 文本撞碎解析器。",
                mantra: "同回合工具循环原样带回 reasoning_content，工具声明老实走官方 tools 字段。"
            ),
            forensicNote: "DeepSeek 推理模型要求同回合内回传 reasoning_content，并禁止在提示词手工伪造 DSML 调用标签。"
        )
    ]

    public static let frameworkCapsuleScenarios: [PacketCapsuleScenario] = [
        PacketCapsuleScenario(
            id: "lab-capsule-piagent-loop",
            pillar: .piDeepSeekHarness,
            title: "PiAgent 极简四工具闭环",
            protocolLabel: "PiAgent · Minimal 4-Tool Loop",
            instruction: "按极简外骨骼顺序装填 4 枚核心原语，剔除会导致上下文膨胀的“全量 40 工具灌入”干扰项。",
            capsules: [
                ChallengeItem(id: "pi-bash", label: "bash(pytest -q)", detail: "在只读考卷沙箱中执行客观验证"),
                ChallengeItem(id: "pi-read", label: "read(src/auth.py)", detail: "先读取真实源码与错误上下文"),
                ChallengeItem(id: "pi-bloat", label: "inject_40_unused_tools()", detail: "干扰项：启动时灌入 40 个冗余工具定义"),
                ChallengeItem(id: "pi-done", label: "emit_verified_patch()", detail: "测试全绿后提交最小补丁收工"),
                ChallengeItem(id: "pi-edit", label: "edit(src/auth.py)", detail: "针对定位出的根因做最小精准修改")
            ],
            correctCapsuleIDs: ["pi-read", "pi-edit", "pi-bash", "pi-done"],
            successCelebration: "极简即巅峰！仅靠 read -> edit -> bash 验证 -> 交付四步原语，稳定度吊打臃肿大杂烩。",
            coaching: CoachingFeedback(
                whatHit: "PiAgent 极简内核遵循“先读再改、命令验真、通过收口”，绝不混入冗余工具灌入步骤。",
                prodBlast: "把几十个用不上的工具定义全塞进提示词，会稀释模型注意力并显著拉低代码修复一次通过率。",
                mantra: "极简四工具走天下：先 read 定位、再 edit 最小改、bash 跑真测、绿灯才交卷。"
            ),
            expectedSequenceNote: "合法顺序：read -> edit -> bash(pytest -q) -> emit_verified_patch（舍弃 40 工具灌入）"
        ),
        PacketCapsuleScenario(
            id: "lab-capsule-livecoding-loop",
            pillar: .reactLoopLangGraph,
            title: "有界循环工程外骨骼",
            protocolLabel: "Loop Engineering · Bounded Guard",
            instruction: "按生产级循环控制顺序装填 4 枚护栏胶囊，踢掉危险的无上限死循环干扰项。",
            capsules: [
                ChallengeItem(id: "lp-commit", label: "checkpoint_commit()", detail: "验证通过后落盘检查点并结束回合"),
                ChallengeItem(id: "lp-exec", label: "execute_tool_with_timeout()", detail: "在超时与沙箱隔离内执行工具调用"),
                ChallengeItem(id: "lp-budget", label: "check_step_and_token_budget()", detail: "每轮入口先校验最大步数与 Token 预算"),
                ChallengeItem(id: "lp-infinite", label: "while True: retry_forever()", detail: "干扰项：无上限无退避死循环"),
                ChallengeItem(id: "lp-verify", label: "validate_output_schema()", detail: "用确定性 Schema 与断言验收输出")
            ],
            correctCapsuleIDs: ["lp-budget", "lp-exec", "lp-verify", "lp-commit"],
            successCelebration: "稳如磐石！预算守门 -> 限时执行 -> Schema 验真 -> 检查点落盘，生产循环再也不失控。",
            coaching: CoachingFeedback(
                whatHit: "循环顺序或护栏有偏差：必须先查预算墙，再限时调工具、做 Schema 验收，最后提交检查点。",
                prodBlast: "缺少预算守门与输出校验，一次上游抖动就会把 Agent 拖进无底洞空转烧光配额。",
                mantra: "外层循环先查预算再动手，产物过 Schema 才准写检查点。"
            ),
            expectedSequenceNote: "合法顺序：check_step_and_token_budget -> execute_tool_with_timeout -> validate_output_schema -> checkpoint_commit"
        )
    ]

    /// Returns `false` when a non-idempotent side effect runs before `interrupt()` without being
    /// isolated in a `@task` / separate node, preventing duplicate replay side effects on resume.
    public static func validateLangGraphInterruptReplay(
        hasSideEffectBeforeInterrupt: Bool,
        wrappedInTaskNode: Bool
    ) -> Bool {
        if hasSideEffectBeforeInterrupt && !wrappedInTaskNode {
            return false
        }
        return true
    }

    /// Validates that a DeepSeek Reasoner multi-turn tool call retains prior `reasoning_content`
    /// within the active user turn and emits well-formed protocol tool/DSML markup.
    public static func validateDeepSeekToolReplay(
        includesPriorReasoningContent: Bool,
        hasWellFormedDSMLTags: Bool
    ) -> Bool {
        includesPriorReasoningContent && hasWellFormedDSMLTags
    }
}
