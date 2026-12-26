from __future__ import annotations

import re

from analyzers_docs import (
    PILLAR_TITLE_PATTERNS,
    PROHIBITION_CUE_RE,
    WILD_COLLOQUIAL_LEXICON,
    cjk_stats,
    get_docs_snapshot,
    parse_headings,
    strip_fenced_code,
    strip_inline_code,
)
from models import SuiteCollector, read_utf8_strict
from tier2_skills_catalog import walk_no_follow


def _non_ws_len(text: str) -> int:
    return len(re.sub(r"\s+", "", text))


def _wild_term_count(text: str) -> int:
    return sum(1 for term in WILD_COLLOQUIAL_LEXICON if term in text)


def run_tier2_docs_a(c: SuiteCollector) -> None:
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    docs_dir = c.root / "docs"

    # --- F5: Document Encoding, CJK Volume, Placeholders & Structural Integrity (5 checks) ---
    def _t2_f05_01() -> tuple[bool, str]:
        if not docs_dir.is_dir():
            return False, "Missing docs/ directory"
        md_files = sorted(docs_dir.glob("*.md"))
        if not md_files:
            return False, "Zero .md files in docs/"
        errs: list[str] = []
        for mf in md_files:
            _, err = read_utf8_strict(mf)
            if err:
                errs.append(f"{mf.name}: {err}")
        return (not errs, f"Validated {len(md_files)} UTF-8 Markdown files" if not errs else f"Errors: {errs}")

    c.check("T2-F05-01", 2, "F5", "Strict UTF-8 validity, zero NUL bytes, and zero U+FFFD across docs/*.md", _t2_f05_01)

    def _t2_f05_02() -> tuple[bool, str]:
        if not dp:
            return False, snap.dp_err or "Missing DESIGN_PLAN_ZH.md"
        total_cjk, _, ratio = cjk_stats(dp)
        ok = total_cjk >= 6500 and 0.28 <= ratio <= 0.95
        return ok, f"total_cjk={total_cjk} (min 6500), prose_cjk_ratio={ratio:.2f} (0.28..0.95)"

    c.check("T2-F05-02", 2, "F5", "CJK character volume floor (>=6500) and bilingual ratio window on DESIGN_PLAN_ZH.md", _t2_f05_02)

    def _t2_f05_03() -> tuple[bool, str]:
        if not docs_dir.is_dir():
            return False, "Missing docs/"
        hits: list[str] = []
        raw_pat = re.compile(
            r"lorem\s+ipsum|\b(?:TBD|FIXME)\b|\[TODO[^\]]*\]|TODO\s*[:：]|<!--\s*TODO",
            re.I,
        )
        strict_cn_pat = re.compile(r"\bTODO\b|待补充|此处略|敬请期待")
        handoff_ctx_re = re.compile(r"Soft\s*Handoff|软交接|交接|接力|断点", re.I)
        for mf in sorted(docs_dir.glob("*.md")):
            txt, _ = read_utf8_strict(mf)
            if not txt:
                continue
            m1 = raw_pat.search(txt)
            if m1:
                hits.append(f"{mf.name}:{m1.group(0)}")
                continue
            prose = strip_inline_code(txt)
            m2 = strict_cn_pat.search(prose)
            if m2:
                hits.append(f"{mf.name}:{m2.group(0)}")
                continue
            for m3 in re.finditer(r"未完待续", prose):
                ctx = prose[max(0, m3.start() - 80) : min(len(prose), m3.end() + 80)]
                if not handoff_ctx_re.search(ctx):
                    hits.append(f"{mf.name}:未完待续")
                    break
        return (not hits, "Zero unfinished placeholders in docs/*.md" if not hits else f"Placeholders: {hits}")

    c.check("T2-F05-03", 2, "F5", "Zero unfinished TODO/TBD/FIXME/Lorem ipsum placeholders across docs/*.md", _t2_f05_03)

    def _t2_f05_04() -> tuple[bool, str]:
        if not dp:
            return False, "Missing DESIGN_PLAN_ZH.md"
        _, _, balanced = strip_fenced_code(dp)
        all_headings = parse_headings(dp)
        h2_nodes = [h for h in all_headings if h.level == 2]
        raw_lines = dp.splitlines()
        thin_h2: list[str] = []
        for idx, h in enumerate(h2_nodes):
            next_start = h2_nodes[idx + 1].line_idx if idx + 1 < len(h2_nodes) else len(raw_lines)
            sec_body = "\n".join(raw_lines[h.line_idx + 1 : next_start])
            if _non_ws_len(sec_body) >= 100:
                continue
            has_child_sub = any(
                ch.level > 2 and h.line_idx < ch.line_idx < next_start and _non_ws_len(ch.body) >= 100
                for ch in all_headings
            )
            is_pillar_group = (
                idx + 1 < len(h2_nodes)
                and _non_ws_len(h2_nodes[idx + 1].body) >= 200
                and any(p.search(h2_nodes[idx + 1].title) for p in PILLAR_TITLE_PATTERNS.values())
            )
            if not has_child_sub and not is_pillar_group:
                thin_h2.append(h.title[:40])
        ok = balanced and len(h2_nodes) >= 6 and not thin_h2
        return ok, f"balanced_fences={balanced}, h2_sections={len(h2_nodes)}, thin_h2={thin_h2}"

    c.check("T2-F05-04", 2, "F5", "Balanced Markdown code fences and zero empty H2 sections in DESIGN_PLAN_ZH.md", _t2_f05_04)

    def _t2_f05_05() -> tuple[bool, str]:
        if not docs_dir.is_dir():
            return False, "Missing docs/"
        _, doc_files = walk_no_follow(docs_dir)
        non_md = [p.name for p in doc_files if p.suffix.lower() != ".md"]
        sla_viols: list[str] = []
        for m in re.finditer(r"99\.9[89]%\s*(?:SLA|Uptime)", snap.combined, re.I):
            ctx = snap.combined[max(0, m.start() - 240) : min(len(snap.combined), m.end() + 240)]
            if not PROHIBITION_CUE_RE.search(ctx):
                sla_viols.append(m.group(0))
        return (not non_md and not sla_viols, f"non_md_in_docs={non_md}, fake_sla_slop={sla_viols}")

    c.check("T2-F05-05", 2, "F5", "Zero non-Markdown source leaks or fabricated SaaS SLA slop inside docs/", _t2_f05_05)

    # --- F6: Micro-Lesson Pacing & Cognitive-Load Boundaries (5 checks) ---
    def _t2_f06_01() -> tuple[bool, str]:
        has_short = bool(re.search(r"[23]\s*[~～\-—–至到]\s*[56]\s*分钟|5\s*分钟(?:以)?内", dp))
        neg_cue = re.compile(r"告别|拒绝|不做|不是|而非|不要|避免|传统|冗长|禁止|不再|动辄|长达")
        bloated: list[str] = []
        for m in re.finditer(r"(?:单节微课|每节微课|单个节点|每小节)[^。\n]{0,28}?(\d{1,3})\s*分钟", dp):
            mins = int(m.group(1))
            if mins > 10:
                ctx = dp[max(0, m.start() - 60) : min(len(dp), m.end() + 60)]
                if not neg_cue.search(ctx):
                    bloated.append(f"{mins}min")
        return (has_short and not bloated, f"has_3_5_min_target={has_short}, bloated_prescriptions={bloated}")

    c.check("T2-F06-01", 2, "F6", "Zero bloated lecture duration prescriptions for single micro-lessons (<=10 min)", _t2_f06_01)

    def _t2_f06_02() -> tuple[bool, str]:
        ok = bool(re.search(
            r"一节一(?:核|点|概念|机制)|单一(?:核心|原子|机制|知识点)|原子(?:化|知识|概念)|拒绝长文|不超(?:过)?\s*[5678]\s*(?:张|个|块)",
            dp, re.I,
        ))
        return (ok, f"atomic_concept_cognitive_load_guard={ok}")

    c.check("T2-F06-02", 2, "F6", "Explicit cognitive-load / single-atomic-mechanism-per-node guardrail", _t2_f06_02)

    def _t2_f06_03() -> tuple[bool, str]:
        loop_secs = [
            h for h in parse_headings(dp)
            if h.level in (2, 3) and re.search(r"学习闭环|Learning\s*Loop|微课|颗粒度|Duolingo|Craft", h.title, re.I)
        ]
        chars = sum(_non_ws_len(h.body) for h in loop_secs)
        return (chars >= 500, f"learning_loop_section_non_ws_chars={chars} (min 500)")

    c.check("T2-F06-03", 2, "F6", "Learning loop & lesson sizing section meets substantive depth floor (>=500 chars)", _t2_f06_03)

    def _t2_f06_04() -> tuple[bool, str]:
        anti_wall = bool(re.search(r"长文|万字|填鸭|纯文字|被动阅读|大段文字|wall[\s-]*of[\s-]*text", dp, re.I))
        active = bool(re.search(r"主动检索|互动|微挑战|动手|点选|拼装|Active\s*Retrieval", dp, re.I))
        return (anti_wall and active, f"rejects_passive_wall={anti_wall}, enforces_active_retrieval={active}")

    c.check("T2-F06-04", 2, "F6", "Active retrieval explicitly contrasted against passive wall-of-text reading", _t2_f06_04)

    def _t2_f06_05() -> tuple[bool, str]:
        ok = bool(re.search(r"折叠|抽屉|渐进式披露|切换视角|双视角|展开|details|Progressive\s*Disclosure", dp, re.I)) and bool(
            re.search(r"JSON|Schema|报文|协议原文", dp, re.I)
        )
        return (ok, f"beginner_safe_payload_drawer_or_toggle={ok}")

    c.check("T2-F06-05", 2, "F6", "Beginner-safe wire payload isolation via drawers or dual-view toggles", _t2_f06_05)

    # --- F7: MCP Pillar Anti-Stub & Protocol Accuracy Boundaries (6 checks) ---
    p_mcp = snap.pillars.get("F7_MCP")
    mcp_body = p_mcp.body if p_mcp else ""
    mcp_chs = snap.micro_chapters.get("F7_MCP", [])

    c.check(
        "T2-F07-01", 2, "F7",
        "MCP pillar explanation floor (>=1200 chars) & >=6 substantive micro-chapters (>=60 chars)",
        lambda: (
            _non_ws_len(mcp_body) >= 1200 and len(mcp_chs) >= 6,
            f"non_ws_chars={_non_ws_len(mcp_body)}, substantive_micro_chapters={len(mcp_chs)}",
        ),
    )

    def _t2_f07_02() -> tuple[bool, str]:
        has_io = "stdout" in mcp_body.lower() and "stderr" in mcp_body.lower()
        hazard = bool(re.search(r"污染|炸|崩溃|解析失败|乱码|破坏|严禁|禁止|print|帧|framing|corrupt", mcp_body, re.I))
        return (has_io and hazard, f"stdout_stderr={has_io}, corruption_hazard={hazard}")

    c.check("T2-F07-02", 2, "F7", "stdio stdout pollution hazard explicitly flagged as fatal to JSON-RPC framing", _t2_f07_02)

    def _t2_f07_03() -> tuple[bool, str]:
        has_sh = bool(re.search(r"Streamable\s*HTTP", mcp_body, re.I))
        has_old = bool(re.search(r"双端点|老版|旧版|老掉牙|传统|2024-11-05|HTTP\s*\+\s*SSE|/sse\b|演进|取代|替代", mcp_body, re.I))
        return (has_sh and has_old, f"streamable_http={has_sh}, legacy_sse_contrast={has_old}")

    c.check("T2-F07-03", 2, "F7", "Legacy dual-endpoint HTTP+SSE evolution to single-endpoint Streamable HTTP documented", _t2_f07_03)

    def _t2_f07_04() -> tuple[bool, str]:
        has_ann = bool(re.search(r"ToolAnnotations|readOnlyHint|destructiveHint", mcp_body, re.I))
        untrusted = bool(re.search(r"不可信|不能轻信|伪造|假标签|虚假|不等于|Untrusted|坏人|欺骗", mcp_body, re.I))
        return (has_ann and untrusted, f"annotations={has_ann}, untrusted_warning={untrusted}")

    c.check("T2-F07-04", 2, "F7", "ToolAnnotations explicitly marked as untrusted hints from third-party servers", _t2_f07_04)

    def _t2_f07_05() -> tuple[bool, str]:
        has_ie = "isError" in mcp_body
        self_fix = bool(re.search(r"自愈|自我修正|改参数|重试|self[\s-]*correct|JSON-RPC", mcp_body, re.I))
        return (has_ie and self_fix, f"isError={has_ie}, llm_self_correction={self_fix}")

    c.check("T2-F07-05", 2, "F7", "isError: true LLM self-correction boundary distinguished", _t2_f07_05)

    def _t2_f07_06() -> tuple[bool, str]:
        wt = _wild_term_count(mcp_body)
        prac = bool(re.search(r"互动|挑战|练习|点选|排雷|演练|模拟|看一看|拆解", dp, re.I))
        return (wt >= 2 and prac, f"mcp_wild_terms={wt}, practice_hook={prac}")

    c.check("T2-F07-06", 2, "F7", "MCP pillar includes colloquial human metaphors and interactive practice hooks", _t2_f07_06)

    # --- F8: Agent Skills Pillar Anti-Stub & Specification Boundaries (5 checks) ---
    p_sk = snap.pillars.get("F8_SKILLS")
    sk_body = p_sk.body if p_sk else ""
    sk_chs = snap.micro_chapters.get("F8_SKILLS", [])

    c.check(
        "T2-F08-01", 2, "F8",
        "Agent Skills pillar explanation floor (>=1100 chars) & >=6 substantive micro-chapters",
        lambda: (
            _non_ws_len(sk_body) >= 1100 and len(sk_chs) >= 6,
            f"non_ws_chars={_non_ws_len(sk_body)}, substantive_micro_chapters={len(sk_chs)}",
        ),
    )

    c.check(
        "T2-F08-02", 2, "F8",
        "Progressive disclosure numeric budget boundary (~100 tokens & <500 lines) cited",
        lambda: (
            bool(re.search(r"100\s*tokens?", sk_body, re.I)) and bool(re.search(r"500\s*行|5,?000\s*tokens?|5k\s*tokens?", sk_body, re.I)),
            "Checked ~100 tokens startup & <500 lines / <5000 tokens activation bounds",
        ),
    )

    c.check(
        "T2-F08-03", 2, "F8",
        "SKILL.md name validation boundary — lowercase hyphenated & matching parent folder",
        lambda: (
            bool(re.search(r"小写|连字符|横线|a-z0-9", sk_body, re.I)) and bool(re.search(r"文件夹|目录|同名|一致|严丝合缝|match", sk_body, re.I)),
            "Checked lowercase/hyphenated name matching parent directory rule",
        ),
    )

    c.check(
        "T2-F08-04", 2, "F8",
        "Anti-hallucination deterministic scripts/ offloading boundary documented",
        lambda: (
            "scripts" in sk_body.lower() and bool(re.search(r"确定性|概率|心算|校验|脚本|Deterministic", sk_body, re.I)),
            "Checked scripts/ deterministic offloading boundary",
        ),
    )

    c.check(
        "T2-F08-05", 2, "F8",
        "Agent Skills pillar includes colloquial human metaphors and concrete composition",
        lambda: (_wild_term_count(sk_body) >= 2, f"skills_wild_terms={_wild_term_count(sk_body)}"),
    )

    # --- F9: A2A Pillar Anti-Stub & State-Machine Boundaries (5 checks) ---
    p_a2a = snap.pillars.get("F9_A2A")
    a2a_body = p_a2a.body if p_a2a else ""
    a2a_chs = snap.micro_chapters.get("F9_A2A", [])

    c.check(
        "T2-F09-01", 2, "F9",
        "A2A pillar explanation floor (>=1100 chars) & >=6 substantive micro-chapters",
        lambda: (
            _non_ws_len(a2a_body) >= 1100 and len(a2a_chs) >= 6,
            f"non_ws_chars={_non_ws_len(a2a_body)}, substantive_micro_chapters={len(a2a_chs)}",
        ),
    )

    def _t2_f09_02() -> tuple[bool, str]:
        pats = (
            r"\bsubmitted\b", r"\bworking\b", r"input-required", r"auth-required",
            r"\bcompleted\b", r"\bfailed\b", r"\bcancell?ed\b", r"\brejected\b",
        )
        cnt = sum(1 for p in pats if re.search(p, a2a_body, re.I))
        return (cnt >= 7, f"canonical_a2a_states_matched={cnt}/8 (min 7)")

    c.check("T2-F09-02", 2, "F9", "Exhaustive 8-state A2A Task enumeration (>=7 of 8 canonical identifiers)", _t2_f09_02)

    c.check(
        "T2-F09-03", 2, "F9",
        "terminal-is-final immutability & contextId new-Task continuation boundary",
        lambda: (
            bool(re.search(r"终态|不可逆|封棺|诈尸|terminal-is-final|新单|新工单|新\s*Task", a2a_body, re.I))
            and bool(re.search(r"contextId", a2a_body, re.I)),
            "Checked terminal-is-final & contextId continuation",
        ),
    )

    c.check(
        "T2-F09-04", 2, "F9",
        "Dual well-known discovery URI version boundary (agent-card.json AND legacy agent.json)",
        lambda: ("agent-card.json" in a2a_body and "agent.json" in a2a_body, "Checked agent-card.json + legacy agent.json"),
    )

    c.check(
        "T2-F09-05", 2, "F9",
        "Webhook SSRF/auth safety and zero-prompt-leak opaque sovereignty boundary",
        lambda: (
            bool(re.search(r"Prompt|记忆|黑盒|不共享|不暴露|主权|Opaque", a2a_body, re.I))
            and bool(re.search(r"SSRF|签名|鉴权|认证|安全|伪造", a2a_body, re.I)),
            "Checked opaque sovereignty & webhook security",
        ),
    )
