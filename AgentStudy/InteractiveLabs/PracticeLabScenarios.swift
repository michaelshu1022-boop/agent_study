import Foundation

/// Production framework guard scenarios & deterministic validators extending
/// `ToxicSchemaAuditorLabView` (LangGraph `interrupt()` + DeepSeek `reasoning_content`/DSML)
/// and `PacketCapsuleAssemblerView` (PiAgent 4-tool & bounded live-coding loops).
public enum ProductionFrameworkGuardEngine: Sendable {
    public static let frameworkToxicScenarios: [ToxicSchemaScenario] = [
        ToxicSchemaScenario(
            id: "lab-toxic-langgraph-interrupt",
            pillar: .reactLoopLangGraph,
            title: "LangGraph interrupt() 重复执行",
            protocolLabel: "LangGraph v1.x · interrupt()",
            uiSurfaceSummary: "审批节点在测试环境只点一次就能通过，但生产环境人工批准恢复后竟然扣了两次款。",
            uiBadgeText: "checkpointer: PostgresSaver（恢复时从节点头部重放）",
            instruction: "找出导致 `interrupt()` 恢复重放时触发重复扣款的危险副作用代码行。",
            lines: [
                ChallengeItem(id: "lg-1", label: "def approve_payout(state: PayoutState):", detail: "LangGraph 审批节点入口"),
                ChallengeItem(id: "lg-2", label: "    payment_api.charge_now(state[\"order_id\"])", detail: "直接写在 interrupt() 之前的非幂等外部扣款"),
                ChallengeItem(id: "lg-3", label: "    decision = interrupt({\"order\": state[\"order_id\"]})", detail: "挂起等待人工审批，恢复时会重跑本节点"),
                ChallengeItem(id: "lg-4", label: "    return {\"approved\": decision[\"ok\"]}", detail: "写回图状态供下游路由使用")
            ],
            correctLineIDs: ["lg-2"],
            successCelebration: "回答正确！将 `charge_now` 移出 `interrupt()` 之前并放入幂等节点后，恢复重放不会再重复扣款。",
            coaching: CoachingFeedback(
                whatHit: "第 02 行把不可逆外部扣款直接写在了 `interrupt()` 之前，恢复执行时会重跑整段节点。",
                prodBlast: "只要进入人工审批并点击继续，同一笔订单会被重复扣款或打款，直接造成资金风险。",
                mantra: "不要在 interrupt() 之前直接执行外部副作用，应拆分为独立下游节点或幂等 @task。"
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
            instruction: "找出破坏 DeepSeek 工具回传协议并引发 400 或 DSML 错乱的两处问题代码行。",
            lines: [
                ChallengeItem(id: "ds-1", label: "assistant_msg = {\"role\": \"assistant\", \"tool_calls\": calls}", detail: "遗漏上一轮返回的 reasoning_content 字段"),
                ChallengeItem(id: "ds-2", label: "tool_msg = {\"role\": \"tool\", \"tool_call_id\": cid, \"content\": out}", detail: "合规的工具执行结果回传消息"),
                ChallengeItem(id: "ds-3", label: "prompt += \"请手写 <｜DSML｜invoke name=run> 调用工具\"", detail: "在提示词中手工拼接内部 DSML 标签干扰协议解析"),
                ChallengeItem(id: "ds-4", label: "payload = {\"model\": \"deepseek-reasoner\", \"tools\": schemas}", detail: "使用官方标准 tools Schema 声明")
            ],
            correctLineIDs: ["ds-1", "ds-3"],
            successCelebration: "回答正确！两处问题已全部定位：同回合保留 `reasoning_content` 并改用官方 tools 字段，推理工具链即可稳定运行。",
            coaching: CoachingFeedback(
                whatHit: "第 01 行回传工具调用时丢了 `reasoning_content`，第 03 行又在提示词里硬拼了内部 DSML 标签。",
                prodBlast: "多轮工具调用会返回 HTTP 400 中断，或触发模型输出畸形 `<｜DSML｜invoke>` 文本导致解析失败。",
                mantra: "同回合工具循环原样带回 reasoning_content，工具声明统一走官方 tools 字段。"
            ),
            forensicNote: "DeepSeek 推理模型要求同回合内回传 reasoning_content，并禁止在提示词手工伪造 DSML 调用标签。"
        )
    ]

    public static let frameworkCapsuleScenarios: [PacketCapsuleScenario] = [
        PacketCapsuleScenario(
            id: "lab-capsule-piagent-loop",
            pillar: .piDeepSeekHarness,
            title: "PiAgent 轻量四工具流程",
            protocolLabel: "PiAgent · Minimal 4-Tool Loop",
            instruction: "按顺序排列 4 个核心操作步骤，排除会导致上下文膨胀的“全量 40 工具灌入”干扰项。",
            capsules: [
                ChallengeItem(id: "pi-bash", label: "bash(pytest -q)", detail: "在只读测试沙箱中执行客观验证"),
                ChallengeItem(id: "pi-read", label: "read(src/auth.py)", detail: "先读取真实源码与错误上下文"),
                ChallengeItem(id: "pi-bloat", label: "inject_40_unused_tools()", detail: "干扰项：启动时灌入 40 个冗余工具定义"),
                ChallengeItem(id: "pi-done", label: "emit_verified_patch()", detail: "测试通过后提交最小补丁收尾"),
                ChallengeItem(id: "pi-edit", label: "edit(src/auth.py)", detail: "针对定位出的根因做最小精准修改")
            ],
            correctCapsuleIDs: ["pi-read", "pi-edit", "pi-bash", "pi-done"],
            successCelebration: "顺序完全正确！通过 read -> edit -> bash 验证 -> 提交四步轻量流程，能有效减少上下文干扰并提升修复稳定性。",
            coaching: CoachingFeedback(
                whatHit: "PiAgent 轻量内核遵循“先读再改、命令验证、通过提交”，不应混入冗余工具灌入步骤。",
                prodBlast: "将大量无关工具定义一次性塞进提示词，会稀释模型注意力并明显降低一次修复通过率。",
                mantra: "坚持精简四步闭环：先 read 定位、再 edit 最小改动、bash 跑测试验证、通过后再提交。"
            ),
            expectedSequenceNote: "合法顺序：read -> edit -> bash(pytest -q) -> emit_verified_patch（舍弃 40 工具灌入）"
        ),
        PacketCapsuleScenario(
            id: "lab-capsule-livecoding-loop",
            pillar: .reactLoopLangGraph,
            title: "有界循环控制流程",
            protocolLabel: "Loop Engineering · Bounded Guard",
            instruction: "按生产级循环控制顺序排列 4 个关键步骤，排除危险的无上限死循环干扰项。",
            capsules: [
                ChallengeItem(id: "lp-commit", label: "checkpoint_commit()", detail: "验证通过后落盘检查点并结束回合"),
                ChallengeItem(id: "lp-exec", label: "execute_tool_with_timeout()", detail: "在超时与沙箱隔离内执行工具调用"),
                ChallengeItem(id: "lp-budget", label: "check_step_and_token_budget()", detail: "每轮入口先校验最大步数与 Token 预算"),
                ChallengeItem(id: "lp-infinite", label: "while True: retry_forever()", detail: "干扰项：无上限无退避死循环"),
                ChallengeItem(id: "lp-verify", label: "validate_output_schema()", detail: "用确定性 Schema 与断言验收输出")
            ],
            correctCapsuleIDs: ["lp-budget", "lp-exec", "lp-verify", "lp-commit"],
            successCelebration: "顺序完全正确！预算检查 -> 限时执行 -> Schema 校验 -> 检查点落盘，构成可控的生产循环。",
            coaching: CoachingFeedback(
                whatHit: "循环顺序或控制项有偏差：必须先校验预算上限，再限时执行工具、做 Schema 校验，最后提交检查点。",
                prodBlast: "缺少预算限制与输出校验，一次上游抖动就会让 Agent 陷入长时间空转并耗尽配额。",
                mantra: "外层循环先查预算再执行，输出通过 Schema 校验后再写入检查点。"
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
