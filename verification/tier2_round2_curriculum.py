from __future__ import annotations

import re

from analyzers_docs import (
    PROHIBITION_CUE_RE,
    ROUND1_PILLAR_KEYS,
    ROUND2_PILLAR_KEYS,
    WILD_COLLOQUIAL_LEXICON,
    get_docs_snapshot,
)
from models import SuiteCollector, read_utf8_strict


def _non_ws_len(text: str) -> int:
    return len(re.sub(r"\s+", "", text))


def _wild_term_count(text: str) -> int:
    return sum(1 for term in WILD_COLLOQUIAL_LEXICON if term in text)


def run_tier2_round2_curriculum(c: SuiteCollector) -> None:
    root = c.root
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    s1_dir = root / ".agents" / "skills" / "swift-software-engineering"
    s1_sk, _ = read_utf8_strict(s1_dir / "SKILL.md")
    s1_mb, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
    s1_comb = (s1_sk or "") + "\n" + (s1_mb or "")

    # --- F24: World 07 (ReAct, Loop Engineering, LangGraph) Anti-Stub & Pitfall Boundaries (6 checks) ---
    p24 = snap.pillars.get("F24_REACT_LOOP_LANGGRAPH")
    b24 = p24.body if p24 else ""
    chs24 = snap.micro_chapters.get("F24_REACT_LOOP_LANGGRAPH", [])

    c.check(
        "T2-F24-01", 2, "F24",
        "World 07 depth floor (>=1400 non-ws chars) & >= 7 substantive micro-chapters",
        lambda: (
            _non_ws_len(b24) >= 1400 and len(chs24) >= 7,
            f"non_ws_chars={_non_ws_len(b24)}, substantive_micro_chapters={len(chs24)} (min 7)",
        ),
    )

    c.check(
        "T2-F24-02", 2, "F24",
        "ReAct stop-sequence hallucination trap (preventing fabricated Observation) documented",
        lambda: (
            bool(re.search(r"stop[\s-]*sequence|停止序列|自问自答|脑补|抢答|编造.{0,12}Observation|伪造.{0,12}Observation|幻觉.{0,12}Observation", b24, re.I)),
            "Checked ReAct stop-sequence Observation hallucination trap in World 07",
        ),
    )

    c.check(
        "T2-F24-03", 2, "F24",
        "LangGraph interrupt() replay / side-effect idempotency hazard documented",
        lambda: (
            bool(re.search(r"\binterrupt\b", b24))
            and bool(re.search(r"重放|重复执行|副作用|幂等|Replay|Idempoten", b24, re.I)),
            "Checked LangGraph interrupt() replay hazard & idempotency boundary",
        ),
    )

    c.check(
        "T2-F24-04", 2, "F24",
        "LangGraph v1.1 recursion_limit=10007 runaway-loop / cost trap documented",
        lambda: (
            bool(re.search(r"recursion_limit", b24))
            and bool(re.search(r"10007|默认|上限|失控|烧钱|兜底|陷阱", b24, re.I)),
            "Checked LangGraph recursion_limit=10007 runaway-loop trap",
        ),
    )

    def _t2_f24_05() -> tuple[bool, str]:
        conds = sum(
            1 for p in (
                r"最大步数|步数上限|max[\s_-]*steps?",
                r"预算|Token|成本|budget|cost",
                r"超时|timeout|时间上限",
                r"死循环|鬼打墙|重复|doom[\s-]*loop|熔断",
                r"HITL|人工|审批|升级|escalat|verifier|校验",
            )
            if re.search(p, b24, re.I)
        )
        return (conds >= 3, f"stop_contract_dimensions={conds}/5 (min 3)")

    c.check("T2-F24-05", 2, "F24", "Loop Engineering multi-condition stop contract taxonomy (>= 3 stop dimensions)", _t2_f24_05)

    c.check(
        "T2-F24-06", 2, "F24",
        "World 07 maintains wild-human colloquial tone (>= 2 terms) & interactive micro-lesson hook",
        lambda: (
            _wild_term_count(b24) >= 2 and bool(re.search(r"挑战|排雷|练习|交互|卡片|手账|微课", b24)),
            f"world07_wild_terms={_wild_term_count(b24)}",
        ),
    )

    # --- F25: World 08 (PiAgent & DeepSeek Harness) Anti-Stub & Collision Boundaries (6 checks) ---
    p10 = snap.pillars.get("F10_HARNESS")
    p25 = snap.pillars.get("F25_PI_DEEPSEEK")
    b25 = p25.body if p25 else ""
    chs25 = snap.micro_chapters.get("F25_PI_DEEPSEEK", [])

    c.check(
        "T2-F25-01", 2, "F25",
        "World 08 depth floor (>=1400 non-ws chars) & >= 7 substantive micro-chapters",
        lambda: (
            _non_ws_len(b25) >= 1400 and len(chs25) >= 7,
            f"non_ws_chars={_non_ws_len(b25)}, substantive_micro_chapters={len(chs25)} (min 7)",
        ),
    )

    def _t2_f25_02() -> tuple[bool, str]:
        if p10 is None or p25 is None:
            return False, f"p10={p10 is not None}, p25={p25 is not None}"
        disjoint = p10.end_line_idx <= p25.line_idx
        clean_p10 = not re.search(r"Pi\s*Agent|PiAgent|DeepSeek", p10.title, re.I)
        return (disjoint and clean_p10, f"p10_end={p10.end_line_idx} <= p25_start={p25.line_idx}, p10_clean_title={clean_p10}")

    c.check("T2-F25-02", 2, "F25", "Non-collision proof: World 04 (F10_HARNESS) and World 08 (F25_PI_DEEPSEEK) are disjoint & ordered", _t2_f25_02)

    c.check(
        "T2-F25-03", 2, "F25",
        "PiAgent multi-tenant & bash execution security isolation caveat documented",
        lambda: (
            bool(re.search(r"多租户|Multi[\s-]*Tenant|安全隔离|沙箱|容器|隔离|权限|逃逸", b25, re.I))
            and bool(re.search(r"\bbash\b|OpenClaw|SDK", b25, re.I)),
            "Checked PiAgent multi-tenant / bash security boundary in World 08",
        ),
    )

    def _t2_f25_04() -> tuple[bool, str]:
        retain = bool(re.search(r"保留|回传|原样|同一轮|同轮|工具调用", b25))
        strip = bool(re.search(r"清空|丢弃|剥离|移除|下一轮|新问题|新用户|400", b25))
        rc = "reasoning_content" in b25
        return (rc and retain and strip, f"reasoning_content={rc}, intra_turn_retain={retain}, inter_turn_strip={strip}")

    c.check("T2-F25-04", 2, "F25", "DeepSeek reasoning_content intra-turn retain vs inter-turn strip (HTTP 400) both documented", _t2_f25_04)

    c.check(
        "T2-F25-05", 2, "F25",
        "DeepSeek strict: true schema limits OR DSML raw-output fallback repair boundary documented",
        lambda: (
            bool(re.search(r"DSML|strict", b25, re.I))
            and bool(re.search(r"additionalProperties|不支持|受限|子集|容错|降级解析|兜底|fallback|修复", b25, re.I)),
            "Checked DeepSeek strict schema / DSML raw-leakage fallback boundary",
        ),
    )

    c.check(
        "T2-F25-06", 2, "F25",
        "World 08 maintains wild-human tone (>= 2 terms) & explicit PiAgent vs LangGraph engineering tradeoff",
        lambda: (
            _wild_term_count(b25) >= 2
            and bool(re.search(r"LangGraph", b25, re.I))
            and bool(re.search(r"取舍|对比|权衡|对照|Tradeoff|\bvs\b", b25, re.I)),
            f"world08_wild_terms={_wild_term_count(b25)}",
        ),
    )

    # --- F26: World 09 (Junior-to-Mid Career Track) & Global 9-World / 63-Lesson Floor (6 checks) ---
    p26 = snap.pillars.get("F26_CAREER_ARENA")
    b26 = p26.body if p26 else ""
    chs26 = snap.micro_chapters.get("F26_CAREER_ARENA", [])

    def _t2_f26_01() -> tuple[bool, str]:
        r1_counts = {k: len(snap.micro_chapters.get(k, [])) for k in ROUND1_PILLAR_KEYS}
        r2_counts = {k: len(snap.micro_chapters.get(k, [])) for k in ROUND2_PILLAR_KEYS}
        tot = sum(r1_counts.values()) + sum(r2_counts.values())
        ok = (
            _non_ws_len(b26) >= 1400
            and all(n >= 6 for n in r1_counts.values())
            and all(n >= 7 for n in r2_counts.values())
            and tot >= 63
        )
        return ok, f"w9_chars={_non_ws_len(b26)}, total_9_worlds={tot}(>=63), r1={r1_counts}, r2={r2_counts}"

    c.check("T2-F26-01", 2, "F26", "World 09 depth (>=1400 chars) & global 9-world floor (Worlds 01-06 >=6, 07-09 >=7, sum >=63)", _t2_f26_01)

    def _t2_f26_02() -> tuple[bool, str]:
        p1 = snap.pillars.get("F7_MCP")
        top_part = "\n".join(dp.splitlines()[: p1.line_idx]) if (dp and p1) else dp[:3000]
        pat = re.compile(r"初中级.{0,12}Agent|Agent\s*开发(?:工程师|人员)|Junior[\s-]*to[\s-]*Mid", re.I)
        in_top = bool(pat.search(top_part))
        in_w9 = bool(pat.search(b26))
        hype_bad: list[str] = []
        for m in re.finditer(r"包分配|保就业|三天速成|100%\s*拿到?\s*Offer", dp, re.I):
            ctx = dp[max(0, m.start() - 120) : min(len(dp), m.end() + 120)]
            if not PROHIBITION_CUE_RE.search(ctx):
                hype_bad.append(m.group(0))
        return (in_top and in_w9 and not hype_bad, f"career_in_top_overview={in_top}, in_world09={in_w9}, hype_leaks={hype_bad}")

    c.check("T2-F26-02", 2, "F26", "Career realism & placement: Junior-to-Mid goal in overview + World 09 & zero hype guarantees", _t2_f26_02)

    c.check(
        "T2-F26-03", 2, "F26",
        "World 09 evaluation rigor contrasts vibes-only checks against deterministic + LLM-as-Judge / Golden Dataset",
        lambda: (
            bool(re.search(r"确定性|Deterministic|断言|Assert|Schema", b26, re.I))
            and bool(re.search(r"LLM[\s-]*as[\s-]*Judge|裁判|Golden\s*Dataset|黄金(?:数据|评测)集", b26, re.I)),
            "Checked deterministic + LLM-as-Judge / Golden Dataset eval rigor",
        ),
    )

    def _t2_f26_04() -> tuple[bool, str]:
        sigs = sum(
            1 for p in (
                r"延迟|Latency|P95|P99",
                r"成本|Token|Cache|缓存",
                r"评测|Eval|通过率",
                r"Trace|Span|可观测|日志",
                r"GitHub|架构图|复盘|简历|Capstone",
            )
            if re.search(p, b26, re.I)
        )
        return (sigs >= 3, f"production_capstone_signals={sigs}/5 (min 3)")

    c.check("T2-F26-04", 2, "F26", "Production-grade capstone bar (>= 3 quantitative engineering signals in World 09)", _t2_f26_04)

    def _t2_f26_05() -> tuple[bool, str]:
        req_jsons = (
            "curriculum-manifest.json", "mcp.json", "skills.json", "a2a.json",
            "agent-harness.json", "multi-agent.json", "frontier-topics.json",
            "react-loop-langgraph.json", "pi-deepseek-harness.json",
            "career-interview-arena.json", "flashcards.json",
        )
        miss = [jf for jf in req_jsons if jf not in s1_comb]
        return (not miss, f"skill1_11_curriculum_jsons_missing={miss}")

    c.check("T2-F26-05", 2, "F26", "Skill #1 declares complete 11-file 9-pillar Resources/Curriculum/*.json layout", _t2_f26_05)

    def _t2_f26_06() -> tuple[bool, str]:
        exs = snap.tone_examples
        r2_topic_re = re.compile(r"ReAct|LangGraph|Loop|PiAgent|Pi\s*Agent|DeepSeek|灵动岛|小组件|Lottie|面试|初中级|iPad\s*Pro", re.I)
        r2_hits = sum(1 for ex in exs if r2_topic_re.search(ex))
        ok = len(exs) >= 20 and r2_hits >= 2
        return ok, f"total_tone_examples={len(exs)} (min 20), round2_topic_examples={r2_hits} (min 2)"

    c.check("T2-F26-06", 2, "F26", "Round 2 tone expansion: >= 20 distinct Chinese copy examples including >= 2 Round 2 topics", _t2_f26_06)
