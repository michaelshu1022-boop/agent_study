from __future__ import annotations

import re

from analyzers_docs import get_docs_snapshot
from models import SuiteCollector


def run_tier1_round2_curriculum(c: SuiteCollector) -> None:
    snap = get_docs_snapshot(c)
    p12 = snap.pillars.get("F12_FRONTIER")

    # --- F24: World 07 — ReAct, Loop Engineering, LangGraph v1.x (6 checks) ---
    p24 = snap.pillars.get("F24_REACT_LOOP_LANGGRAPH")
    b24 = p24.body if p24 else ""
    chs24 = snap.micro_chapters.get("F24_REACT_LOOP_LANGGRAPH", [])

    def _f24_01() -> tuple[bool, str]:
        after_w6 = p24 is not None and p12 is not None and p24.line_idx > p12.line_idx
        return (after_w6 and len(chs24) >= 7, f"found={p24 is not None}, after_world06={after_w6}, micro_chapters={len(chs24)} (min 7)")

    c.check("T1-F24-01", 1, "F24", "Dedicated World 07 (ReAct/Loop/LangGraph) strictly after World 06 with >= 7 micro-chapters", _f24_01)

    def _f24_02() -> tuple[bool, str]:
        react = bool(re.search(r"\bReAct\b", b24, re.I))
        loop_tri = all(bool(re.search(p, b24, re.I)) for p in (r"\bThought\b", r"\bAction\b", r"\bObservation\b"))
        variants = sum(
            1 for p in (r"\bReWOO\b", r"Plan[\s-]*and[\s-]*Execute|规划[\s-]*执行", r"\bReflexion\b|反思")
            if re.search(p, b24, re.I)
        )
        return (react and loop_tri and variants >= 2, f"react={react}, thought_action_obs={loop_tri}, variants={variants}/3")

    c.check("T1-F24-02", 1, "F24", "World 07 teaches ReAct (Thought->Action->Observation) and >= 2 paradigm contrasts", _f24_02)

    def _f24_03() -> tuple[bool, str]:
        le = bool(re.search(r"Loop\s*Engineering|循环工程", b24, re.I))
        stop = bool(re.search(r"停机|终止|退出|Stop\s*Contract", b24, re.I))
        doom = bool(re.search(r"死循环|鬼打墙|熔断|Doom[\s-]*Loop", b24, re.I))
        ralph = bool(re.search(r"Ralph\s*Wiggum|新鲜上下文|刷新上下文|Fresh[\s-]*Context|外层.{0,6}循环", b24, re.I))
        return (le and stop and doom and ralph, f"loop_eng={le}, stop_contract={stop}, doom_breaker={doom}, ralph_wiggum={ralph}")

    c.check("T1-F24-03", 1, "F24", "World 07 teaches Loop Engineering stop contracts, doom-loop breaker & Ralph Wiggum outer loop", _f24_03)

    def _f24_04() -> tuple[bool, str]:
        kv = bool(re.search(r"KV[\s-]*Cache|前缀稳定|Prefix\s*Stabilit|Manus", b24, re.I))
        inv = bool(re.search(r"时间戳|append[\s-]*only|追加|前缀失效|缓存失效|缓存雪崩|mask|命中率", b24, re.I))
        return (kv and inv, f"manus_kv_prefix={kv}, cache_invalidation_rule={inv}")

    c.check("T1-F24-04", 1, "F24", "World 07 teaches Manus KV-Cache prefix stability and append-only cache-invalidation rules", _f24_04)

    def _f24_05() -> tuple[bool, str]:
        lg = bool(re.search(r"\bLangGraph\b", b24, re.I))
        sg_ok = bool(re.search(r"\bStateGraph\b", b24))
        reds = sum(
            1 for p in (r"add_messages", r"\bOverwrite\b", r"\bRemoveMessage\b", r"\bReducer\b|归约")
            if re.search(p, b24, re.I)
        )
        apis = bool(re.search(r"create_agent|Functional\s*API|@entrypoint|@task", b24, re.I))
        return (lg and sg_ok and reds >= 2 and apis, f"langgraph={lg}, StateGraph={sg_ok}, reducers={reds}, modern_api={apis}")

    c.check("T1-F24-05", 1, "F24", "World 07 teaches LangGraph v1.x StateGraph, reducers (add_messages/Overwrite/RemoveMessage) & APIs", _f24_05)

    def _f24_06() -> tuple[bool, str]:
        chk = bool(re.search(r"PostgresSaver|Checkpointer|Time[\s-]*Travel|时间旅行|时光倒流", b24, re.I))
        intr = bool(re.search(r"\binterrupt\b", b24))
        cmd = bool(re.search(r"Command\s*\(\s*resume|\bCommand\b", b24))
        snd = bool(re.search(r"\bSend\b|Map[\s-]*Reduce", b24))
        stm = bool(re.search(r"stream|流式", b24, re.I))
        return (chk and intr and cmd and snd and stm, f"checkpointer={chk}, interrupt={intr}, Command={cmd}, Send={snd}, stream={stm}")

    c.check("T1-F24-06", 1, "F24", "World 07 teaches LangGraph durability: PostgresSaver, interrupt(), Command(resume), Send & streaming", _f24_06)

    # --- F25: World 08 — PiAgent & DeepSeek Harness (6 checks) ---
    p25 = snap.pillars.get("F25_PI_DEEPSEEK")
    b25 = p25.body if p25 else ""
    chs25 = snap.micro_chapters.get("F25_PI_DEEPSEEK", [])

    def _f25_01() -> tuple[bool, str]:
        after_w7 = p25 is not None and p24 is not None and p25.line_idx > p24.line_idx
        return (after_w7 and len(chs25) >= 7, f"found={p25 is not None}, after_world07={after_w7}, micro_chapters={len(chs25)} (min 7)")

    c.check("T1-F25-01", 1, "F25", "Dedicated World 08 (PiAgent & DeepSeek Harness) strictly after World 07 with >= 7 micro-chapters", _f25_01)

    def _f25_02() -> tuple[bool, str]:
        pi = bool(re.search(r"Pi\s*Agent|PiAgent|pi-mono|earendil-works/pi", b25, re.I))
        thin = bool(re.search(r"1,?000|极简|极薄|4\s*(?:个|把)?\s*(?:核心)?工具|4-tool", b25, re.I))
        tools4 = all(bool(re.search(rf"\b{t}\b", b25, re.I)) for t in ("read", "write", "edit", "bash"))
        return (pi and thin and tools4, f"pi_agent={pi}, minimalist_core={thin}, all_4_tools={tools4}")

    c.check("T1-F25-02", 1, "F25", "World 08 teaches PiAgent minimalist <1000-token core and all 4 tools (read/write/edit/bash)", _f25_02)

    def _f25_03() -> tuple[bool, str]:
        tree = bool(re.search(r"JSONL|/tree|树状|分支", b25, re.I))
        ext = bool(re.search(r"Extension|TypeScript|Codemode|Pi\s*Durable", b25, re.I))
        sdk = bool(re.search(r"OpenClaw|\bSDK\b", b25, re.I))
        return (tree and ext and sdk, f"jsonl_tree={tree}, extensions_codemode_durable={ext}, openclaw_sdk={sdk}")

    c.check("T1-F25-03", 1, "F25", "World 08 teaches PiAgent JSONL /tree branching, TS Extensions/Codemode/Pi Durable & OpenClaw SDK", _f25_03)

    def _f25_04() -> tuple[bool, str]:
        ds = bool(re.search(r"DeepSeek", b25, re.I))
        rc = bool(re.search(r"reasoning_content", b25))
        rule = bool(re.search(r"400|清空|剥离|回传|跨轮|多轮", b25))
        return (ds and rc and rule, f"deepseek={ds}, reasoning_content={rc}, lifecycle_400_rule={rule}")

    c.check("T1-F25-04", 1, "F25", "World 08 teaches DeepSeek Harness V3.2->V4 reasoning_content HTTP 400 lifecycle rule", _f25_04)

    def _f25_05() -> tuple[bool, str]:
        cache = bool(re.search(r"Context\s*Caching|硬盘缓存|磁盘缓存|Disk|KV\s*Cache|prompt_cache_hit_tokens", b25, re.I))
        win = bool(re.search(r"滑动窗口|Sliding\s*Window|前缀|64\s*tokens?", b25, re.I))
        defer = bool(re.search(r"defer_loading|延迟加载", b25, re.I))
        return (cache and win and defer, f"disk_context_caching={cache}, sliding_prefix={win}, defer_loading={defer}")

    c.check("T1-F25-05", 1, "F25", "World 08 teaches DeepSeek Disk Context Caching, sliding-window prefix rule & defer_loading", _f25_05)

    def _f25_06() -> tuple[bool, str]:
        strict = bool(re.search(r"\bstrict\b", b25, re.I))
        dsml = bool(re.search(r"\bDSML\b", b25))
        syn = bool(re.search(r"1,?800|合成|Synthetic|V3\.2|\bV4\b", b25, re.I))
        return (strict and dsml and syn, f"strict_schema={strict}, dsml_leakage={dsml}, synthetic_harnesses={syn}")

    c.check("T1-F25-06", 1, "F25", "World 08 teaches DeepSeek strict: true schema, DSML leakage repair & 1,800+ synthetic harnesses", _f25_06)

    # --- F26: World 09 — Junior-to-Mid Agent Development Engineer Career & Interview Arena (6 checks) ---
    p26 = snap.pillars.get("F26_CAREER_ARENA")
    b26 = p26.body if p26 else ""
    chs26 = snap.micro_chapters.get("F26_CAREER_ARENA", [])

    def _f26_01() -> tuple[bool, str]:
        after_w8 = p26 is not None and p25 is not None and p26.line_idx > p25.line_idx
        return (after_w8 and len(chs26) >= 7, f"found={p26 is not None}, after_world08={after_w8}, micro_chapters={len(chs26)} (min 7)")

    c.check("T1-F26-01", 1, "F26", "Dedicated World 09 (Career & Interview Arena) strictly after World 08 with >= 7 micro-chapters", _f26_01)

    def _f26_02() -> tuple[bool, str]:
        level = bool(re.search(r"初中级|Junior[\s-]*to[\s-]*Mid|0\s*[~～\-—–]\s*3\s*年", b26, re.I))
        l0_l3 = bool(
            re.search(
                r"(?<![A-Za-z0-9_])L0(?![A-Za-z0-9_]).{0,40}(?<![A-Za-z0-9_])L3(?![A-Za-z0-9_])|"
                r"(?<![A-Za-z0-9_])L0(?![A-Za-z0-9_]).{0,20}(?<![A-Za-z0-9_])L1(?![A-Za-z0-9_]).{0,20}(?<![A-Za-z0-9_])L2(?![A-Za-z0-9_])",
                b26,
                re.I | re.S,
            )
            or all(bool(re.search(rf"(?<![A-Za-z0-9_])L{i}(?![A-Za-z0-9_])", b26)) for i in range(4))
        )
        return (level and l0_l3, f"junior_to_mid={level}, l0_l3_matrix={l0_l3}")

    c.check("T1-F26-02", 1, "F26", "World 09 calibrates to Junior-to-Mid Agent Engineer (0-3 yr) with L0-L3 capability radar", _f26_02)

    def _f26_03() -> tuple[bool, str]:
        tree = bool(re.search(r"决策树|选型|Decision\s*Tree", b26, re.I))
        ways = sum(
            1 for p in (
                r"零框架|裸写|Zero[\s-]*Framework",
                r"\bLangGraph\b",
                r"Pi\s*Agent|PiAgent",
                r"\bMCP\b|\bReAct\b",
                r"\bA2A\b|多智能体|Multi[\s-]*Agent",
            )
            if re.search(p, b26, re.I)
        )
        return (tree and ways >= 4, f"decision_tree={tree}, framework_branches={ways}/5")

    c.check("T1-F26-03", 1, "F26", "World 09 teaches 5-way framework selection decision tree across modern Agent stacks", _f26_03)

    def _f26_04() -> tuple[bool, str]:
        obs = bool(re.search(r"可观测|Observability|Trace|Span|OpenTelemetry|LangSmith|Langfuse", b26, re.I))
        cost = bool(re.search(r"成本|Token|缓存命中|Cost|预算", b26, re.I))
        ev = bool(re.search(r"Golden\s*Dataset|黄金(?:数据|评测)集|Eval|评测", b26, re.I)) and bool(
            re.search(r"LLM[\s-]*as[\s-]*Judge|裁判|确定性|Deterministic", b26, re.I)
        )
        return (obs and cost and ev, f"observability={obs}, token_cache_cost={cost}, golden_evals={ev}")

    c.check("T1-F26-04", 1, "F26", "World 09 teaches production observability, Token/Cache cost accounting & Golden/LLM-as-Judge evals", _f26_04)

    def _f26_05() -> tuple[bool, str]:
        cap = bool(re.search(r"简历|作品集|Capstone|实战项目", b26, re.I))
        p1 = bool(re.search(r"零框架|Zero[\s-]*Framework|Debugger|调试器", b26, re.I))
        p2 = bool(re.search(r"LangGraph.{0,24}(?:HITL|运维|Ops|审批)", b26, re.I))
        p3 = bool(re.search(r"Pi\s*(?:SDK|Agent)|Extensible\s*Harness|可扩展外骨骼|外骨骼", b26, re.I))
        return (cap and p1 and p2 and p3, f"capstone={cap}, zero_fw_dbg={p1}, lg_hitl_ops={p2}, pi_sdk_harness={p3}")

    c.check("T1-F26-05", 1, "F26", "World 09 specifies 3 progressive resume-ready capstones (Zero-FW / LangGraph HITL / Pi SDK)", _f26_05)

    def _f26_06() -> tuple[bool, str]:
        live = bool(re.search(r"手撕|Live\s*Coding|编程题|上机|白板", b26, re.I))
        rubric = bool(re.search(r"\bSCORE\b", b26)) and bool(re.search(r"\bSTAR\b", b26))
        intr = bool(re.search(r"面试|Interview|系统设计", b26, re.I))
        return (live and rubric and intr, f"live_coding={live}, score_and_star={rubric}, interview_arena={intr}")

    c.check("T1-F26-06", 1, "F26", "World 09 specifies Junior-to-Mid live coding drills and SCORE + STAR Interview Arena", _f26_06)
