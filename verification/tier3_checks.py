from __future__ import annotations

from pathlib import Path
import re
from urllib.parse import unquote

from analyzers_design import analyze_html_file, parse_css_declarations, validate_svg_board
from analyzers_docs import CJK_RE, get_docs_snapshot
from models import SuiteCollector, fm_str, parse_skill_frontmatter, read_utf8_strict
from tier1_design import _html_corpus, _links_tokens_css, _load_html
from tier1_skills_workspace import (
    DESIGN_SIGN_SKILL_REFS,
    REQUIRED_DESIGN_FILES,
    SWIFTUI_PRO_REFS,
)
from tier2_skills_catalog import SKILL_NAME_RE, walk_no_follow

DIRECTION_HTMLS = (
    "design/direction-a-craft-notebook.html",
    "design/direction-b-duolingo-quest.html",
    "design/direction-c-bento-harness-lab.html",
    "design/direction-d-flash-clinic.html",
    "design/direction-e-widgets-island-lottie.html",
)
DIRECTION_SVGS = (
    "design/assets/direction-a-board.svg",
    "design/assets/direction-b-board.svg",
    "design/assets/direction-c-board.svg",
    "design/assets/direction-d-board.svg",
    "design/assets/direction-e-board.svg",
)
ALL_HTMLS = ("design/index.html",) + DIRECTION_HTMLS
SURFACE_HEXES = ("#f7f5f0", "#161618", "#141416", "#ffffff", "#1f1f24", "#efece6", "#2a2a32")
ACCENT_SEM_HEXES = ("#d95d39", "#e87452", "#1f7a5c", "#3cc495", "#b86e00", "#f0a432", "#c93b3b", "#f26b6b")


def _broken_local_links(root: Path, html_rel: str) -> tuple[list[str], int]:
    doc, err = analyze_html_file(root / html_rel)
    if doc is None:
        return [err or f"Missing {html_rel}"], 0
    try:
        root_res, tw_res = root.resolve(), (root / ".agents" / "teamwork").resolve()
    except OSError:
        root_res, tw_res = root, root / ".agents" / "teamwork"
    broken: list[str] = []
    checked = 0
    for line, tag, attr, raw_target in doc.local_links:
        clean = unquote(raw_target.split("#", 1)[0].split("?", 1)[0]).strip()
        if not clean:
            continue
        checked += 1
        try:
            tgt = (doc.path.parent / clean).resolve()
            ok_t = tgt.is_file() and tgt.is_relative_to(root_res) and not tgt.is_relative_to(tw_res) and (not clean.lower().endswith(".css") or read_utf8_strict(tgt)[0] is not None)
        except OSError:
            ok_t = False
        if not ok_t:
            broken.append(f"{doc.path.name}:L{line} <{tag} {attr}={raw_target!r}>")
    return broken, checked


def run_tier3_checks(c: SuiteCollector) -> None:
    root = c.root
    snap = get_docs_snapshot(c)
    dp, sg, docs = snap.dp_text or "", snap.sg_text or "", snap.combined
    skills_dir = root / ".agents" / "skills"
    s1_dir = skills_dir / "swift-software-engineering"
    s2_dir = skills_dir / "swiftui-design-skill"
    s3_dir = skills_dir / "swiftui-pro"

    def _t3_01() -> tuple[bool, str]:
        _, des_f = walk_no_follow(root / "design")
        _, doc_f = walk_no_follow(root / "docs")
        _, tw_f = walk_no_follow(root / ".agents" / "teamwork")
        bad_des = [p.name for p in des_f if p.suffix.lower() not in {".html", ".css", ".js", ".mjs", ".svg", ".json", ".png", ".webp"}]
        bad_doc = [p.name for p in doc_f if p.suffix.lower() != ".md"]
        bad_tw = [p.name for p in tw_f if p.suffix.lower() != ".md"]
        sk_subdirs = sorted(p.name for p in skills_dir.iterdir() if p.is_dir()) if skills_dir.is_dir() else []
        ok = (
            bool(des_f) and bool(doc_f) and not bad_des and not bad_doc and not bad_tw
            and sk_subdirs == ["swift-software-engineering", "swiftui-design-skill", "swiftui-pro"]
        )
        return ok, f"skills={sk_subdirs}, bad_design={bad_des}, bad_docs={bad_doc}, bad_teamwork={bad_tw}"

    c.check("T3-01", 3, "F1", "Disjoint layer separation across .agents/skills, docs, design, and .agents/teamwork", _t3_01)
    c.check(
        "T3-02", 3, "F2,F15",
        "DESIGN_PLAN_ZH.md <-> .agents/skills/swift-software-engineering path & provenance parity",
        lambda: (
            ".agents/skills/swift-software-engineering" in dp
            and bool(re.search(r"haskell-learning-iphone", dp, re.I))
            and parse_skill_frontmatter(s1_dir / "SKILL.md").valid,
            "Verified citation, provenance, and valid on-disk SKILL.md",
        ),
    )

    def _t3_03() -> tuple[bool, str]:
        mb, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
        sk, _ = read_utf8_strict(s1_dir / "SKILL.md")
        s1_blob = (sk or "") + "\n" + (mb or "")
        layers_ok = all(k in s1_blob and k in docs for k in ("AgentStudy", "Features", "Services", "Models"))
        body_ok = bool(re.search(r"\b80\b", s1_blob)) and bool(re.search(r"\b80\b", docs))
        script_ok = (s1_dir / "scripts" / "check_swift_sizes.py").is_file() and "check_swift_sizes.py" in docs
        return (layers_ok and body_ok and script_ok, f"layers={layers_ok}, body_80={body_ok}, script={script_ok}")

    c.check("T3-03", 3, "F2,F15", "Skill #1 module DAG & file-size caps match M2 governance docs", _t3_03)
    c.check(
        "T3-04", 3, "F3,F15",
        "DESIGN_PLAN_ZH.md <-> .agents/skills/swiftui-design-skill path & provenance parity",
        lambda: (
            ".agents/skills/swiftui-design-skill" in dp
            and bool(re.search(r"wholiver/swiftui-design-skill", dp, re.I))
            and parse_skill_frontmatter(s2_dir / "SKILL.md").valid
            and (s2_dir / "metadata.json").is_file(),
            "Verified citation, Wholiver provenance, SKILL.md, and metadata.json",
        ),
    )

    def _t3_05() -> tuple[bool, str]:
        anti, _ = read_utf8_strict(s2_dir / "references" / "anti-ai-slop.md")
        rev, _ = read_utf8_strict(s2_dir / "references" / "design-review.md")
        sk_ok = bool(anti and rev) and bool(re.search(r"7", rev or ""))
        doc_ok = "#000000" in docs and bool(re.search(r"\bInter\b", docs)) and bool(re.search(r"7\s*/\s*10|7\s*分|>= ?7", docs))
        return (sk_ok and doc_ok, f"skill_refs={sk_ok}, docs_enforce_antislop_7_of_10={doc_ok}")

    c.check("T3-05", 3, "F3,F14,F15", "Skill #2 anti-slop rules & 5-dimension >=7/10 rubric align with M2 docs", _t3_05)
    c.check(
        "T3-06", 3, "F4,F15",
        "DESIGN_PLAN_ZH.md <-> .agents/skills/swiftui-pro path & provenance parity",
        lambda: (
            ".agents/skills/swiftui-pro" in dp
            and bool(re.search(r"twostraws/SwiftUI-Agent-Skill", dp, re.I))
            and parse_skill_frontmatter(s3_dir / "SKILL.md").valid
            and all((s3_dir / "references" / r).is_file() for r in SWIFTUI_PRO_REFS),
            "Verified citation, twostraws provenance, SKILL.md, and all 12 references",
        ),
    )

    def _t3_07() -> tuple[bool, str]:
        data_md, _ = read_utf8_strict(s3_dir / "references" / "data.md")
        nav_md, _ = read_utf8_strict(s3_dir / "references" / "navigation.md")
        sk_ok = bool(data_md and nav_md) and "@Observable" in (data_md or "") and "NavigationStack" in (nav_md or "")
        doc_ok = "@Observable" in docs and "NavigationStack" in docs and bool(re.search(r"Dynamic\s*Type", docs, re.I))
        return (sk_ok and doc_ok, f"swiftui_pro_refs={sk_ok}, docs_governance={doc_ok}")

    c.check("T3-07", 3, "F4,F15", "swiftui-pro modern APIs (@Observable, NavigationStack, Dynamic Type) align with M2 docs", _t3_07)

    def _t3_08() -> tuple[bool, str]:
        proj, _ = read_utf8_strict(root / "PROJECT.md")
        idx_doc, _ = _load_html(c, "design/index.html")
        idx_blob = _html_corpus(idx_doc) if idx_doc else ""
        ok = all(bool(txt) and bool(re.search(r"AgentStudy|agent_study|智能体", txt, re.I)) for txt in (proj, dp, sg, idx_blob))
        return (ok, f"identity_consistent_across_4_layers={ok}")

    c.check("T3-08", 3, "F5", "Product identity consistent across PROJECT.md, DESIGN_PLAN_ZH.md, SKILL_GOVERNANCE, and index.html", _t3_08)

    def _t3_09() -> tuple[bool, str]:
        da, _ = _load_html(c, "design/direction-a-craft-notebook.html")
        db, _ = _load_html(c, "design/direction-b-duolingo-quest.html")
        if not da or not db:
            return False, "Missing direction-a or direction-b"
        dp_ok = bool(re.search(r"[23]\s*[~～\-—–至到]\s*5\s*分钟", dp))
        da_ok = da.tag_counts["article"] + da.tag_counts["section"] >= 2
        db_ok = bool(re.search(r"分钟|微课|闯关|Quest|MCP", _html_corpus(db), re.I))
        return (dp_ok and da_ok and db_ok, f"plan_3_5m={dp_ok}, dir_a_blocks={da_ok}, dir_b_quest={db_ok}")

    c.check("T3-09", 3, "F6", "3-5 min micro-lesson & Duolingo x Craft fusion reflected in Directions A & B", _t3_09)

    def _t3_10() -> tuple[bool, str]:
        da, _ = _load_html(c, "design/direction-a-craft-notebook.html")
        if not da:
            return False, "Missing direction-a"
        blob = _html_corpus(da)
        ok = (
            bool(re.search(r"渐进式披露|Progressive\s*Disclosure", dp, re.I))
            and (da.tag_counts["details"] >= 1 or any("aria-expanded" in e.attrs for e in da.elements))
            and bool(re.search(r"手账|避坑卡|知识卡|收藏|Vault", dp, re.I))
            and bool(re.search(r"手账|避坑卡|知识卡|收藏|Vault", blob, re.I))
        )
        return (ok, f"progressive_drawer_and_vault_card_parity={ok}")

    c.check("T3-10", 3, "F6", "Progressive disclosure drawers & Vault takeaway cards align between DESIGN_PLAN_ZH.md and Direction A", _t3_10)

    def _t3_11() -> tuple[bool, str]:
        p1 = snap.pillars.get("F7_MCP")
        da, _ = _load_html(c, "design/direction-a-craft-notebook.html")
        svg_ok, _, meta = validate_svg_board(c, root / "design" / "assets" / "direction-a-board.svg")
        if not p1 or not da or not svg_ok:
            return False, "Missing MCP pillar, direction-a HTML, or SVG"
        ok = all(
            bool(re.search(r"Tool\s*Poisoning|工具投毒", txt, re.I))
            and bool(re.search(r"Hash|Pinning|哈希|锁死|Rug\s*Pull|拔地毯", txt, re.I))
            for txt in (p1.body, _html_corpus(da))
        ) and bool(re.search(r"MCP|Poison|投毒|手账", str(meta.get("raw", "")), re.I))
        return (ok, f"mcp_tool_poisoning_pinning_parity={ok}")

    c.check("T3-11", 3, "F7,F17", "Pillar 1 MCP Tool Poisoning & Pinning match Direction A HTML and SVG board", _t3_11)

    def _t3_12() -> tuple[bool, str]:
        p2 = snap.pillars.get("F8_SKILLS")
        if not p2:
            return False, "Missing Pillar 2 Skills"
        doc_ok = "SKILL.md" in p2.body and ".agents/skills" in p2.body
        skills_ok = all(
            (fm := parse_skill_frontmatter(d / "SKILL.md")).valid
            and fm_str(fm, "name") == d.name
            and fm_str(fm, "description") is not None
            and bool(SKILL_NAME_RE.match(d.name))
            for d in (s1_dir, s2_dir, s3_dir)
        )
        return (doc_ok and skills_ok, f"pillar2_teaches_spec={doc_ok}, installed_skills_comply={skills_ok}")

    c.check("T3-12", 3, "F8", "Pillar 2 SKILL.md specification matches all 3 installed skills in .agents/skills/", _t3_12)

    def _t3_13() -> tuple[bool, str]:
        p3 = snap.pillars.get("F9_A2A")
        db, _ = _load_html(c, "design/direction-b-duolingo-quest.html")
        svg_ok, _, meta = validate_svg_board(c, root / "design" / "assets" / "direction-b-board.svg")
        if not p3 or not db or not svg_ok:
            return False, "Missing A2A pillar, direction-b HTML, or SVG"
        db_b = _html_corpus(db)
        shared = ("agent-card.json", "submitted", "working", "completed", "Artifact", "contextId")
        ok = all(re.search(re.escape(tok), p3.body, re.I) and re.search(re.escape(tok), db_b, re.I) for tok in shared)
        svg_rel = bool(re.search(r"A2A|submitted|working|completed", str(meta.get("raw", "")), re.I))
        return (ok and svg_rel, f"a2a_state_machine_parity={ok}, svg_parity={svg_rel}")

    c.check("T3-13", 3, "F9,F18", "Pillar 3 A2A agent-card.json & Task lifecycle match Direction B simulator & SVG", _t3_13)

    def _t3_14() -> tuple[bool, str]:
        p4 = snap.pillars.get("F10_HARNESS")
        dc, _ = _load_html(c, "design/direction-c-bento-harness-lab.html")
        svg_ok, _, meta = validate_svg_board(c, root / "design" / "assets" / "direction-c-board.svg")
        if not p4 or not dc or not svg_ok:
            return False, "Missing Harness pillar, direction-c HTML, or SVG"
        dc_b = _html_corpus(dc)
        ok = (
            "briefing.md" in p4.body.lower() and "briefing.md" in dc_b.lower()
            and bool(re.search(r"只读|read[\s-]*only", p4.body, re.I))
            and bool(re.search(r"只读|Read[\s-]*Only", dc_b, re.I))
            and bool(re.search(r"Harness|BRIEFING|Challenger|外骨骼", str(meta.get("raw", "")), re.I))
        )
        return (ok, f"harness_guards_and_svg_parity={ok}")

    c.check("T3-14", 3, "F10,F19", "Pillar 4 Harness guards (read-only tests, BRIEFING.md) match Direction C & SVG", _t3_14)

    def _t3_15() -> tuple[bool, str]:
        p1, p6 = snap.pillars.get("F7_MCP"), snap.pillars.get("F12_FRONTIER")
        dd, _ = _load_html(c, "design/direction-d-flash-clinic.html")
        svg_ok, _, _ = validate_svg_board(c, root / "design" / "assets" / "direction-d-board.svg")
        if not p1 or not p6 or not dd or not svg_ok:
            return False, "Missing Pillar 1/6, direction-d HTML, or SVG"
        dd_b = _html_corpus(dd)
        ok = (
            "stdout" in p1.body.lower() and "stderr" in p1.body.lower()
            and "stdout" in dd_b.lower() and "stderr" in dd_b.lower()
            and bool(re.search(r"Barge[\s-]*in|插嘴|打断", p6.body, re.I))
            and bool(re.search(r"Barge[\s-]*in|插嘴|打断", dd_b, re.I))
            and "camel" in p6.body.lower() and "camel" in dd_b.lower()
        )
        return (ok, f"stdio_bargein_camel_parity={ok}")

    c.check("T3-15", 3, "F7,F12,F20", "Pillars 1 & 6 (stdio stdout/stderr, Barge-in, CaMeL) match Direction D flash-clinic", _t3_15)

    def _t3_16() -> tuple[bool, str]:
        p5 = snap.pillars.get("F11_MULTI_AGENT")
        db, _ = _load_html(c, "design/direction-b-duolingo-quest.html")
        dc, _ = _load_html(c, "design/direction-c-bento-harness-lab.html")
        if not p5 or not db or not dc:
            return False, "Missing Pillar 5, direction-b, or direction-c"
        ok = (
            "Challenger" in p5.body
            and bool(re.search(r"多智能体|Multi[\s-]*Agent", _html_corpus(db), re.I))
            and "Challenger" in _html_corpus(dc)
        )
        return (ok, f"multi_agent_challenger_parity={ok}")

    c.check("T3-16", 3, "F11", "Pillar 5 Multi-Agent & Challenger role align across Directions B and C", _t3_16)

    def _t3_17() -> tuple[bool, str]:
        p6 = snap.pillars.get("F12_FRONTIER")
        dc, _ = _load_html(c, "design/direction-c-bento-harness-lab.html")
        dd, _ = _load_html(c, "design/direction-d-flash-clinic.html")
        if not p6 or not dc or not dd:
            return False, "Missing Pillar 6, direction-c, or direction-d"
        ok = (
            bool(re.search(r"Reward[\s-]*Hacking|反作弊|法医", p6.body, re.I))
            and bool(re.search(r"Reward[\s-]*Hacking|作弊|法医", _html_corpus(dc), re.I))
            and bool(re.search(r"急诊|抢救|Clinic", dp, re.I))
            and bool(re.search(r"急诊|抢救|Clinic", _html_corpus(dd), re.I))
        )
        return (ok, f"anti_reward_hacking_and_clinic_parity={ok}")

    c.check("T3-17", 3, "F12,F13", "Forensic Anti-Reward-Hacking & 30s Clinic align across DESIGN_PLAN_ZH.md and Directions C & D", _t3_17)

    def _t3_18() -> tuple[bool, str]:
        dd, _ = _load_html(c, "design/direction-d-flash-clinic.html")
        lines = [parse_skill_frontmatter(d / "SKILL.md").total_lines for d in (s1_dir, s2_dir, s3_dir)]
        ok = all(0 < n < 500 for n in lines) and bool(dd) and bool(re.search(r"渐进式披露|Progressive\s*Disclosure", _html_corpus(dd), re.I))
        return (ok, f"skill_line_counts={lines} (<500), dir_d_pd_parity={ok}")

    c.check("T3-18", 3, "F8", "All 3 installed SKILL.md files obey <500L progressive disclosure taught in Pillar 2 & Direction D", _t3_18)
    c.check(
        "T3-19", 3, "F2,F15",
        "SKILL_GOVERNANCE_AND_TOKENS_ZH.md reconciles all 3 installed skills on disk",
        lambda: (
            bool(sg)
            and (s1_dir / "references" / "module-boundaries.md").is_file()
            and (s2_dir / "templates" / "brand-spec.md").is_file()
            and (s3_dir / "references" / "design.md").is_file()
            and bool(re.search(r"Dynamic\s*Type", sg, re.I))
            and bool(re.search(r"Assets\.xcassets|Asset\s*Catalog", sg, re.I))
            and "#available" in sg,
            "Checked cross-skill Dynamic Type, Assets.xcassets Color, and #available reconciliation",
        ),
    )

    def _t3_20() -> tuple[bool, str]:
        db, _ = _load_html(c, "design/direction-b-duolingo-quest.html")
        dd, _ = _load_html(c, "design/direction-d-flash-clinic.html")
        if not db or not dd:
            return False, "Missing direction-b or direction-d"
        ok = (
            bool(re.search(r"护盾|Shield", dp, re.I))
            and bool(re.search(r"护盾|Shield|火花|Streak", _html_corpus(db), re.I))
            and bool(re.search(r"FSRS|间隔重复", dp, re.I))
            and bool(re.search(r"FSRS|间隔|复习", _html_corpus(dd), re.I))
        )
        return (ok, f"streak_shield_and_fsrs_parity={ok}")

    c.check("T3-20", 3, "F13", "FSRS spaced review & streak shields align across DESIGN_PLAN_ZH.md and Directions B & D", _t3_20)

    def _t3_21() -> tuple[bool, str]:
        tok_raw, _ = read_utf8_strict(root / "design" / "styles" / "tokens.css")
        tok_clean, _ = parse_css_declarations(tok_raw or "")
        core4 = ("#f7f5f0", "#161618", "#d95d39", "#e87452")
        all7 = core4 + ("#1f7a5c", "#b86e00", "#c93b3b")
        c_ok = all(h in dp.lower() and h in sg.lower() and h in tok_clean.lower() for h in core4)
        s_ok = all(h in docs.lower() and h in tok_clean.lower() for h in all7)
        return (c_ok and s_ok, f"core4_in_all_3={c_ok}, all7_in_docs_and_tokens_css={s_ok}")

    c.check("T3-21", 3, "F14,F16", "Exact 7-hex brand/semantic palette parity across M2 docs and design/styles/tokens.css", _t3_21)

    def _t3_22() -> tuple[bool, str]:
        uncited = [Path(f).name for f in REQUIRED_DESIGN_FILES if Path(f).name not in dp]
        missing = [f for f in REQUIRED_DESIGN_FILES if not (root / "design" / f).is_file()]
        return (not uncited and not missing, f"uncited={uncited}, missing_disk={missing}")

    c.check("T3-22", 3, "F16,F17,F18,F19,F20,F27", "DESIGN_PLAN_ZH.md cites all 12 design/ reference files and all exist on disk", _t3_22)

    def _t3_23() -> tuple[bool, str]:
        broken, cnt = _broken_local_links(root, "design/index.html")
        return (cnt >= 6 and not broken, f"checked_links={cnt}, broken={broken}")

    c.check("T3-23", 3, "F16,F27", "Every local href/src in design/index.html resolves cleanly inside design/", _t3_23)

    def _t3_24() -> tuple[bool, str]:
        broken_all, no_tok, no_back = [], [], []
        for rel in DIRECTION_HTMLS:
            doc, _ = _load_html(c, rel)
            if doc is None:
                broken_all.append(f"Missing {rel}")
                continue
            brk, _ = _broken_local_links(root, rel)
            broken_all.extend(brk)
            if not _links_tokens_css(doc):
                no_tok.append(doc.path.name)
            if "index.html" not in doc.raw_text:
                no_back.append(doc.path.name)
        ok = not broken_all and not no_tok and not no_back
        return ok, f"broken={broken_all}, missing_tokens={no_tok}, missing_hub_nav={no_back}"

    c.check("T3-24", 3, "F17,F18,F19,F20,F27", "All 5 direction HTMLs resolve local links, import tokens.css, and link back to index.html", _t3_24)

    def _t3_25() -> tuple[bool, str]:
        req_paths = [
            root / "PROJECT.md", root / "TEST_INFRA.md", root / "verification" / "run_e2e_suite.py",
            root / "docs" / "DESIGN_PLAN_ZH.md", root / "docs" / "SKILL_GOVERNANCE_AND_TOKENS_ZH.md",
            s1_dir / "SKILL.md", s1_dir / "references" / "module-boundaries.md", s1_dir / "scripts" / "check_swift_sizes.py",
            s2_dir / "SKILL.md", s2_dir / "metadata.json", s2_dir / "templates" / "brand-spec.md",
            s3_dir / "SKILL.md", s3_dir / "agents" / "openai.yaml",
        ] + [root / "design" / rel for rel in REQUIRED_DESIGN_FILES] + [
            s2_dir / "references" / fn for fn in DESIGN_SIGN_SKILL_REFS
        ] + [s3_dir / "references" / fn for fn in SWIFTUI_PRO_REFS]
        miss = [str(p.relative_to(root)) for p in req_paths if not p.is_file()]
        _, all_f = walk_no_follow(root)
        swifts = [str(p.relative_to(root)) for p in all_f if p.suffix.lower() == ".swift"]
        return (not miss and not swifts, f"checked={len(req_paths)}, missing={miss[:5]}, swifts={swifts}")

    c.check("T3-25", 3, "F1,F21", "Complete PROJECT.md deliverable manifest exists on disk with zero .swift files", _t3_25)

    def _t3_26() -> tuple[bool, str]:
        bs, _ = read_utf8_strict(s2_dir / "templates" / "brand-spec.md")
        tok, _ = read_utf8_strict(root / "design" / "styles" / "tokens.css")
        ok = (
            bool(bs and sg and tok)
            and all(h in sg.lower() and h in (tok or "").lower() for h in ("#f7f5f0", "#161618", "#d95d39", "#e87452"))
            and bool(re.search(r"8\s*pt", sg, re.I))
            and bool(re.search(r"--[a-z0-9-]*radius", tok or "", re.I))
        )
        return (ok, f"brand_spec_template_populated_in_SG_and_tokens_css={ok}")

    c.check("T3-26", 3, "F3,F14,F16", "brand-spec.md token categories consistently populated across SKILL_GOVERNANCE and tokens.css", _t3_26)

    def _t3_27() -> tuple[bool, str]:
        low_cjk, slop_stubs = [], []
        for rel in DIRECTION_HTMLS:
            doc, _ = _load_html(c, rel)
            if doc is None:
                low_cjk.append(rel)
                continue
            blob = _html_corpus(doc)
            cn = len(CJK_RE.findall(blob))
            if cn < 150:
                low_cjk.append(f"{doc.path.name}({cn})")
            if re.search(r"Lorem\s+ipsum|\b(?:TBD|FIXME)\b|TODO\s*[:：]|\[TODO", blob, re.I):
                slop_stubs.append(doc.path.name)
        return (not low_cjk and not slop_stubs, f"low_cjk={low_cjk}, placeholders={slop_stubs}")

    c.check("T3-27", 3, "F14,F17,F18,F19,F20,F27", "Chinese human voice (>=150 CJK chars, zero placeholders) carries across all 5 HTML prototypes", _t3_27)

    def _t3_28() -> tuple[bool, str]:
        html_no_var = [
            rel for rel in ALL_HTMLS
            if (_load_html(c, rel)[0] is None)
            or ("var(--" not in (_load_html(c, rel)[0].raw_text) and not _links_tokens_css(_load_html(c, rel)[0]))
        ]
        svg_issues: list[str] = []
        for srel in DIRECTION_SVGS:
            ok, msg, meta = validate_svg_board(c, root / srel)
            if not ok:
                svg_issues.append(msg)
                continue
            raw_low = str(meta.get("raw", "")).lower()
            has_surf = any(h in raw_low for h in SURFACE_HEXES)
            has_acc = any(h in raw_low for h in ACCENT_SEM_HEXES)
            slop = list(meta.get("antislop_hits", [])) if isinstance(meta.get("antislop_hits"), list) else []
            if not has_surf or not has_acc or slop:
                svg_issues.append(f"{Path(srel).name}(surf={has_surf},acc={has_acc},slop={len(slop)})")
        return (not html_no_var and not svg_issues, f"html_var_issues={html_no_var}, svg_palette_issues={svg_issues}")

    c.check("T3-28", 3, "F16,F17,F18,F19,F20,F27", "All 6 HTMLs consume tokens.css var(--*) & all 5 SVG boards use calibrated surface+accent palette", _t3_28)
