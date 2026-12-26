from __future__ import annotations

from pathlib import Path
import re

from analyzers_docs import (
    ROUND1_PILLAR_KEYS,
    WILD_COLLOQUIAL_LEXICON,
    get_docs_snapshot,
    parse_headings,
    verify_banned_token_only_prohibited,
)
from models import SuiteCollector
from tier1_skills_workspace import REQUIRED_DESIGN_FILES

CANONICAL_SKILLS = frozenset({"swift-software-engineering", "swiftui-design-skill", "swiftui-pro"})
PEDAGOGICAL_SKILL_CTX_RE = re.compile(
    r"例如|比如|示例|举例|反例|错误|非法|违规|假设|形如|模板|example|e\.g\.|"
    r"my-|foo|demo|sample|custom|SwiftUI_Design",
    re.I,
)
HASKELL_PROVENANCE_RE = re.compile(
    r"haskell-learning-iphone|上游|原项目|参考|来源|源自|改编|迁移|替换|禁止|不修改|只读|"
    r"read-only|Adapted|provenance|commit|仓库|旧项目|继承|保留",
    re.I,
)


def _non_ws_len(text: str) -> int:
    return len(re.sub(r"\s+", "", text))


def _wild_term_count(text: str) -> int:
    return sum(1 for term in WILD_COLLOQUIAL_LEXICON if term in text)


def run_tier2_docs_b(c: SuiteCollector) -> None:
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    sg = snap.sg_text or ""
    docs = snap.combined

    # --- F10: Agent Harness Pillar Anti-Stub & Safety Boundaries (5 checks) ---
    p_har = snap.pillars.get("F10_HARNESS")
    har_body = p_har.body if p_har else ""
    har_chs = snap.micro_chapters.get("F10_HARNESS", [])

    c.check(
        "T2-F10-01", 2, "F10",
        "Agent Harness pillar explanation floor (>=1200 chars) & >=6 substantive micro-chapters",
        lambda: (
            _non_ws_len(har_body) >= 1200 and len(har_chs) >= 6,
            f"non_ws_chars={_non_ws_len(har_body)}, substantive_micro_chapters={len(har_chs)}",
        ),
    )

    def _t2_f10_02() -> tuple[bool, str]:
        at_k = bool(re.search(r"Pass@(?:k|\d+)", har_body, re.I))
        pow_k = bool(re.search(r"Pass\^(?:k|\d+)", har_body, re.I))
        rel = bool(re.search(r"全过|连续|稳定|一致|下限|老狗|运气|撞大运|consisten|reliab", har_body, re.I))
        return (at_k and pow_k and rel, f"Pass@k={at_k}, Pass^k={pow_k}, reliability_contrast={rel}")

    c.check("T2-F10-02", 2, "F10", "Pass@k capability ceiling vs Pass^k reliability consistency boundary", _t2_f10_02)

    c.check(
        "T2-F10-03", 2, "F10",
        "Immutable / read-only test directory sandbox boundary explicitly required",
        lambda: (
            bool(re.search(r"只读|不可写|禁止修改|写权限|read[\s-]*only|immutable", har_body, re.I))
            and bool(re.search(r"测试|单测|test", har_body, re.I)),
            "Checked read-only test directory boundary in Harness pillar",
        ),
    )

    c.check(
        "T2-F10-04", 2, "F10",
        "Large-output byte/line truncation & context-explosion guardrail documented",
        lambda: (
            bool(re.search(r"截断|分页|ContentOffset|超大日志|撑爆|上限|byte|truncat|pagination", har_body, re.I)),
            "Checked large-output truncation/pagination guardrail",
        ),
    )

    c.check(
        "T2-F10-05", 2, "F10",
        "Agent Harness pillar includes colloquial human metaphors",
        lambda: (_wild_term_count(har_body) >= 2, f"harness_wild_terms={_wild_term_count(har_body)}"),
    )

    # --- F11: Multi-Agent Pillar Anti-Stub & Coordination Boundaries (5 checks) ---
    p_ma = snap.pillars.get("F11_MULTI_AGENT")
    ma_body = p_ma.body if p_ma else ""
    ma_chs = snap.micro_chapters.get("F11_MULTI_AGENT", [])

    c.check(
        "T2-F11-01", 2, "F11",
        "Multi-Agent pillar explanation floor (>=1100 chars) & >=6 substantive micro-chapters",
        lambda: (
            _non_ws_len(ma_body) >= 1100 and len(ma_chs) >= 6,
            f"non_ws_chars={_non_ws_len(ma_body)}, substantive_micro_chapters={len(ma_chs)}",
        ),
    )

    def _t2_f11_02() -> tuple[bool, str]:
        roles = [r for r in ("Explorer", "Worker", "Reviewer", "Challenger", "Auditor") if re.search(rf"\b{r}\b", ma_body, re.I)]
        sep = bool(re.search(r"只读|不改代码|挑刺|找茬|掀桌子|独立|审计|验尸|分工|分立", ma_body, re.I))
        return (len(roles) == 5 and sep, f"roles={roles}, duty_separation={sep}")

    c.check("T2-F11-02", 2, "F11", "All 5 specialized roles distinctly defined with separation of duties", _t2_f11_02)

    c.check(
        "T2-F11-03", 2, "F11",
        "Concurrent filesystem collision guard — git worktree + exclusive state folders",
        lambda: (
            bool(re.search(r"worktree", ma_body, re.I))
            and bool(re.search(r"状态仓|专属|独立目录|隔离|teamwork|文件夹|不撞车", ma_body, re.I)),
            "Checked git worktree + exclusive per-agent state folder isolation",
        ),
    )

    c.check(
        "T2-F11-04", 2, "F11",
        "5-section artifact handoff anti-telephone-game boundary",
        lambda: (
            sum(
                1 for p in (r"Observation|观察", r"Logic|逻辑", r"Caveats?|盲区|注意", r"Conclusion|结论", r"Verification|验证")
                if re.search(p, ma_body, re.I)
            ) >= 4,
            "Checked 5-section handoff elements in Multi-Agent pillar",
        ),
    )

    c.check(
        "T2-F11-05", 2, "F11",
        "Bounded review oscillation circuit-breaker escalating to Orchestrator/Human",
        lambda: (
            bool(re.search(r"乒乓|Oscillation|震荡|死循环|上限|轮", ma_body, re.I))
            and bool(re.search(r"拉闸|熔断|上报|升级|人类|Orchestrator|escalat", ma_body, re.I)),
            "Checked bounded oscillation circuit-breaker escalation",
        ),
    )

    # --- F12: Frontier Pillar & Global 36-Micro-Chapter Floor Boundaries (6 checks) ---
    p_fr = snap.pillars.get("F12_FRONTIER")
    fr_body = p_fr.body if p_fr else ""
    fr_chs = snap.micro_chapters.get("F12_FRONTIER", [])

    def _t2_f12_01() -> tuple[bool, str]:
        per_pillar = {k: len(snap.micro_chapters.get(k, [])) for k in ROUND1_PILLAR_KEYS}
        tot_mc = sum(per_pillar.values())
        all_ge_6 = all(n >= 6 for n in per_pillar.values())
        fr_ok = _non_ws_len(fr_body) >= 1200 and len(fr_chs) >= 6
        return (fr_ok and all_ge_6 and tot_mc >= 36, f"r1_total_micro_chapters={tot_mc} (min 36), per_pillar={per_pillar}")

    c.check("T2-F12-01", 2, "F12", "Frontier floor (>=1200 chars) AND global 6-pillar sum >= 36 micro-chapters", _t2_f12_01)

    def _t2_f12_02() -> tuple[bool, str]:
        audio = bool(re.search(r"音频|缓冲|播放|jitter|buffer|掐断|清空", fr_body, re.I))
        trans = bool(re.search(r"台词|文本|记忆|上下文|撤回|回滚|截断|transcript|rollback|truncat", fr_body, re.I))
        return (audio and trans, f"audio_buffer_flush={audio}, transcript_rollback={trans}")

    c.check("T2-F12-02", 2, "F12", "Voice barge-in dual rollback — audio buffer flush + unspoken transcript truncation", _t2_f12_02)

    def _t2_f12_03() -> tuple[bool, str]:
        ctrl_data = bool(re.search(r"控制流", fr_body)) and bool(re.search(r"数据流", fr_body))
        en_cd = bool(re.search(r"Control\s*Flow", fr_body, re.I)) and bool(re.search(r"Data\s*Flow", fr_body, re.I))
        ok = (ctrl_data or en_cd) and bool(re.search(r"CaMeL|Dual[\s-]*LLM|特权|隔离", fr_body, re.I))
        return (ok, f"control_vs_data_flow_separation={ok}")

    c.check("T2-F12-03", 2, "F12", "CaMeL structural control-flow vs data-flow separation boundary", _t2_f12_03)

    def _t2_f12_04() -> tuple[bool, str]:
        cf = bool(re.search(r"跨家族|不同模型|交叉审|Cross[\s-]*Family|模型\s*B", fr_body, re.I))
        cheat = bool(re.search(r"assert|exit\(0\)|硬编码|删.*单测|篡改测试|monkey[\s-]*patch|hardcod", fr_body, re.I))
        return (cf and cheat, f"cross_family_critic={cf}, concrete_reward_hacking_vector={cheat}")

    c.check("T2-F12-04", 2, "F12", "Cross-family model critic and concrete reward-hacking cheat vectors documented", _t2_f12_04)

    c.check(
        "T2-F12-05", 2, "F12",
        "Multi-agent capability/provenance composition caveat documented",
        lambda: (
            bool(re.search(r"血缘|标签|Provenance|taint", fr_body, re.I))
            and bool(re.search(r"多智能体|跨\s*Agent|串门|传递|传播|丢失|A2A|Handoff", fr_body, re.I)),
            "Checked multi-agent provenance propagation caveat",
        ),
    )

    c.check(
        "T2-F12-06", 2, "F12",
        "Deterministic API/MCP-over-GUI pixel clicking fallback boundary",
        lambda: (
            bool(re.search(r"API|\bMCP\b|确定性", fr_body, re.I))
            and bool(re.search(r"优先|降级|兜底|绝不硬点|不要.*点屏幕|fallback", fr_body, re.I)),
            "Checked API/MCP preferred over GUI pixel clicking",
        ),
    )

    # --- F13: Practice, Retention & Anti-Dark-Pattern UX Boundaries (5 checks) ---
    c.check(
        "T2-F13-01", 2, "F13",
        "Explicit rejection of passive 4-choice MCQ trivia exams",
        lambda: (
            bool(re.search(r"选择题|传统刷题|死记硬背|单选|ABCD|trivia|multiple[\s-]*choice", dp, re.I))
            and bool(re.search(r"拒绝|不做|告别|超越|代替|无聊|枯燥", dp, re.I)),
            "Checked rejection of passive MCQ trivia",
        ),
    )

    c.check(
        "T2-F13-02", 2, "F13",
        "Zero-guilt / non-punitive streak shield and error coaching boundary",
        lambda: (
            bool(re.search(r"零焦虑|不绑架|不\s*PUA|非惩罚|不惩罚|温和|容错|免死|护盾", dp, re.I)),
            "Checked non-punitive streak & feedback UX",
        ),
    )

    def _t2_f13_03() -> tuple[bool, str]:
        pats = (r"10\s*分钟", r"1\s*[d天]", r"3\s*[d天]", r"7\s*[d天]", r"14\s*[d天]", r"21\s*[d天]")
        cnt = sum(1 for p in pats if re.search(p, dp, re.I))
        return (cnt >= 3, f"distinct_fsrs_intervals={cnt} (min 3)")

    c.check("T2-F13-03", 2, "F13", ">= 3 concrete graduated FSRS spaced-repetition intervals specified", _t2_f13_03)

    def _t2_f13_04() -> tuple[bool, str]:
        cases = sum(
            1 for p in (
                r"50\s*个?\s*Skill|技能.*撑爆|渐进式披露",
                r"插嘴|打断|Barge[\s-]*in",
                r"CaMeL|注入|通讯录|邮件",
                r"stdio.*print|stdout.*乱码",
            )
            if re.search(p, dp, re.I)
        )
        return (cases >= 3, f"diagnostic_clinic_cases={cases} (min 3)")

    c.check("T2-F13-04", 2, "F13", "30s Emergency Clinic specifies >= 3 concrete diagnostic failure cases", _t2_f13_04)

    def _t2_f13_05() -> tuple[bool, str]:
        secs = [
            h for h in parse_headings(dp)
            if h.level in (2, 3) and re.search(r"练习|反馈|进度|复习|手账库|FSRS|急诊|Practice|Feedback|Progress|Review|Vault", h.title, re.I)
        ]
        chars = sum(_non_ws_len(h.body) for h in secs)
        return (chars >= 800, f"practice_progress_review_chars={chars} (min 800)")

    c.check("T2-F13-05", 2, "F13", "Practice, progress, Vault & review sections meet substantive depth floor (>=800 chars)", _t2_f13_05)

    # --- F14: Anti-Slop Prohibition, Tone Density & Path Hygiene Boundaries (6 checks) ---
    def _t2_f14_01() -> tuple[bool, str]:
        ok, cnt, viols = verify_banned_token_only_prohibited(docs, re.compile(r"#000000\b", re.I), window=240)
        return ok, f"mentions={cnt}, unprohibited_violations={viols[:2]}"

    c.check("T2-F14-01", 2, "F14", "#000000 documented as banned AND never prescribed as active canvas token", _t2_f14_01)

    def _t2_f14_02() -> tuple[bool, str]:
        ok, cnt, viols = verify_banned_token_only_prohibited(docs, re.compile(r"(?<!-)\bInter\b(?!-)"), window=240)
        grad_ban = bool(re.search(r"紫|霓虹|渐变|Roboto|purple", docs, re.I))
        return (ok and grad_ban, f"Inter_mentions={cnt}, violations={viols[:2]}, gradient_or_roboto_ban={grad_ban}")

    c.check("T2-F14-02", 2, "F14", "Inter font documented as banned (ignoring hyphenated compounds) & never prescribed", _t2_f14_02)

    def _t2_f14_03() -> tuple[bool, str]:
        single_acc = bool(re.search(r"单一.*强调色|唯一.*强调色|1\s*个.*强调色|Single.*Accent|Max\s*1", docs, re.I))
        wcag = bool(re.search(r"4\.5\s*:\s*1|WCAG|对比度", docs, re.I))
        non_color = bool(re.search(r"图标|文案|文字|不能仅靠颜色|不仅靠颜色|SF\s*Symbols", docs, re.I))
        return (single_acc and wcag and non_color, f"single_accent={single_acc}, wcag_4.5={wcag}, icon_plus_text={non_color}")

    c.check("T2-F14-03", 2, "F14", "Single interactive brand accent, WCAG 4.5:1, and non-color-only state cues", _t2_f14_03)

    def _t2_f14_04() -> tuple[bool, str]:
        lex_hits = _wild_term_count(dp)
        exs = snap.tone_examples
        if not exs:
            return False, "0 tone examples extracted"
        lively = sum(
            1 for ex in exs
            if any(t in ex for t in WILD_COLLOQUIAL_LEXICON)
            or any(m in ex for m in ("！", "？", "——", "别", "就像", "好比", "说白了", "千万", "居然", "当场", "你"))
        )
        ratio = lively / len(exs)
        return (lex_hits >= 15 and ratio >= 0.70, f"distinct_lexicon_hits={lex_hits} (min 15), lively_ratio={ratio:.2f}")

    c.check("T2-F14-04", 2, "F14", "Wild/colloquial lexical richness (>=15 terms & >=70% lively examples)", _t2_f14_04)

    def _t2_f14_05() -> tuple[bool, str]:
        neg = bool(re.search(r"❌|反例|技术腔|说明书|学术黑话|枯燥版|传统写法", dp))
        pos = bool(re.search(r"✅|正例|人话版|野性|研习社|AgentStudy\s*腔调|推荐写法", dp))
        return (neg and pos, f"stiff_counterexample={neg}, wild_human_positive={pos}")

    c.check("T2-F14-05", 2, "F14", "Contrastive 'stiff technical jargon vs wild human translation' rubric present", _t2_f14_05)

    def _t2_f14_06() -> tuple[bool, str]:
        raw_cited = sorted(set(re.findall(r"(?<![a-zA-Z0-9_-])(design/[a-zA-Z0-9_./-]+\.(?:html|css|svg))", dp)))
        cited = [p for p in raw_cited if not re.search(r"[a-zA-Z0-9]\.\.[a-zA-Z0-9]", p)]
        uncited = [Path(f).name for f in REQUIRED_DESIGN_FILES if Path(f).name not in dp]
        broken: list[str] = []
        try:
            des_res = (c.root / "design").resolve()
        except OSError:
            des_res = c.root / "design"
        for p in cited:
            try:
                tgt = (c.root / p).resolve()
                exists_ok = tgt.is_file() and tgt.is_relative_to(des_res)
            except OSError:
                exists_ok = False
            if not exists_ok:
                broken.append(p)
        ok = not uncited and not broken
        return ok, f"cited_design_paths={len(cited)}, uncited_canonical={uncited}, broken={broken}"

    c.check("T2-F14-06", 2, "F14", "Zero invented or broken design/ relative paths cited in DESIGN_PLAN_ZH.md", _t2_f14_06)

    # --- F15: Cross-Skill Conflict Reconciliation & Governance Consistency (6 checks) ---
    c.check(
        "T2-F15-01", 2, "F15",
        "Reconciliation #1: Fixed-point serif typography reconciled with Dynamic Type scaling",
        lambda: (
            bool(re.search(r"serif|New\s*York", docs, re.I))
            and bool(re.search(r"Dynamic\s*Type|动态字号|@ScaledMetric", docs, re.I)),
            "Checked serif + Dynamic Type / @ScaledMetric reconciliation",
        ),
    )

    c.check(
        "T2-F15-02", 2, "F15",
        "Reconciliation #2: UIColor bridge reconciled to pure SwiftUI Color / Assets.xcassets",
        lambda: (
            bool(re.search(r"Assets\.xcassets|Asset\s*Catalog|ColorSet", docs, re.I))
            and bool(re.search(r"\bColor\b", docs)),
            "Checked Assets.xcassets pure SwiftUI Color token guidance",
        ),
    )

    c.check(
        "T2-F15-03", 2, "F15",
        "Reconciliation #3: iOS deployment target baseline and #available gating documented",
        lambda: (
            bool(re.search(r"iOS\s*(?:17|18|26)", docs, re.I))
            and bool(re.search(r"#available|最低部署|Deployment\s*Target|渐进增强|降级", docs, re.I)),
            "Checked iOS deployment target & #available progressive enhancement",
        ),
    )

    def _t2_f15_04() -> tuple[bool, str]:
        as_cnt = len(re.findall(r"\bAgentStudy\b", docs))
        bad_hl: list[str] = []
        for m in re.finditer(r"HaskellLearning", docs):
            ctx = docs[max(0, m.start() - 260) : min(len(docs), m.end() + 260)]
            if not HASKELL_PROVENANCE_RE.search(ctx):
                bad_hl.append(ctx.replace("\n", " ")[:100])
        return (as_cnt >= 5 and not bad_hl, f"AgentStudy_mentions={as_cnt}, uncontextualized_HaskellLearning={bad_hl}")

    c.check("T2-F15-04", 2, "F15", "Zero leftover HaskellLearning active target prescription (±260-char provenance check)", _t2_f15_04)

    def _t2_f15_05() -> tuple[bool, str]:
        hexes = ("#f7f5f0", "#161618", "#d95d39", "#e87452")
        dp_ok = all(h in dp.lower() for h in hexes)
        sg_ok = all(h in sg.lower() for h in hexes)
        return (dp_ok and sg_ok, f"DESIGN_PLAN_hex_ok={dp_ok}, SKILL_GOVERNANCE_hex_ok={sg_ok}")

    c.check("T2-F15-05", 2, "F15", "Cross-document hex palette consistency between DESIGN_PLAN_ZH.md & SKILL_GOVERNANCE_AND_TOKENS_ZH.md", _t2_f15_05)

    def _t2_f15_06() -> tuple[bool, str]:
        cited = sorted(set(re.findall(r"\.agents/skills/([a-zA-Z0-9_-]+)", docs)))
        p2 = snap.pillars.get("F8_SKILLS")
        if p2 is not None and dp:
            dp_lines = dp.splitlines()
            non_p2_dp = "\n".join(dp_lines[: p2.line_idx] + dp_lines[p2.end_line_idx :])
        else:
            non_p2_dp = dp
        scan_text = non_p2_dp + "\n" + sg
        unknown: list[str] = []
        for m in re.finditer(r"\.agents/skills/([a-zA-Z0-9_-]+)", scan_text):
            sk = m.group(1)
            if sk in CANONICAL_SKILLS:
                continue
            ctx = scan_text[max(0, m.start() - 120) : min(len(scan_text), m.end() + 120)]
            if not PEDAGOGICAL_SKILL_CTX_RE.search(sk) and not PEDAGOGICAL_SKILL_CTX_RE.search(ctx):
                unknown.append(sk)
        unknown_u = sorted(set(unknown))
        ok = CANONICAL_SKILLS.issubset(cited) and not unknown_u
        return ok, f"cited_skills={cited}, unknown={unknown_u}"

    c.check("T2-F15-06", 2, "F15", "Zero hallucinated or invalid .agents/skills/<name> folders cited in docs/*.md", _t2_f15_06)
