from __future__ import annotations

import re

from analyzers_design import (
    effective_css_for_html,
    has_dom_aria_live,
    has_nonempty_reduced_motion_rule,
    scan_css_antislop,
    scan_html_css_antislop,
    validate_js_blocks_node_check,
    validate_svg_board,
)
from analyzers_docs import PILLAR_TITLE_PATTERNS, cjk_stats, get_docs_snapshot
from models import (
    SuiteCollector,
    fm_str,
    invoke_check_swift_sizes,
    parse_skill_frontmatter,
    probe_swift_size_in_tempdir,
    read_utf8_strict,
)
from tier1_design import _html_corpus, _load_html
from tier1_skills_workspace import REQUIRED_DESIGN_FILES
from tier2_skills_catalog import SKILL_NAME_RE, find_broken_skill_md_links, walk_no_follow
from tier3_checks import ALL_HTMLS, DIRECTION_SVGS, _broken_local_links


def run_tier4_checks(c: SuiteCollector) -> None:
    root = c.root
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    sg = snap.sg_text or ""
    skills_dir = root / ".agents" / "skills"
    s1_dir = skills_dir / "swift-software-engineering"
    s2_dir = skills_dir / "swiftui-design-skill"
    s3_dir = skills_dir / "swiftui-pro"

    # T4-01: First-Time Product Review Offline Hub Journey
    def _t4_01() -> tuple[bool, str]:
        idx, err = _load_html(c, "design/index.html")
        tok_raw, terr = read_utf8_strict(root / "design" / "styles" / "tokens.css")
        if idx is None or tok_raw is None:
            return False, err or terr or "Missing index.html or tokens.css"
        _, des_files = walk_no_follow(root / "design")
        for css_p in sorted(des_files):
            if css_p.suffix.lower() == ".css":
                ctxt, cerr = read_utf8_strict(css_p)
                if ctxt is None:
                    return False, cerr or f"Unreadable {css_p.name}"
                crep = scan_css_antislop(css_p.name, ctxt)
                if crep.external_css_url_hits or crep.pure_black_hits or crep.banned_font_hits or crep.purple_gradient_hits:
                    return False, f"{css_p.name} failed offline/anti-slop check"
        eff = effective_css_for_html(idx, root)
        idx_blob = _html_corpus(idx) + "\n" + eff
        presets_ok = (
            "393" in idx_blob and "852" in idx_blob
            and "402" in idx_blob and "874" in idx_blob
            and "834" in idx_blob and "1112" in idx_blob
            and "data-theme" in idx_blob
        )
        if not presets_ok:
            return False, "index.html missing 393x852, 402x874, 834x1112 presets, or data-theme controls"
        for hrel in ALL_HTMLS:
            doc, herr = _load_html(c, hrel)
            if doc is None:
                return False, herr or f"Missing {hrel}"
            js_ok, jmsg = validate_js_blocks_node_check(c, doc)
            if not js_ok:
                return False, jmsg
            brk, _ = _broken_local_links(root, hrel)
            hrep = scan_html_css_antislop(doc, root)
            if brk or doc.external_resource_hits or hrep.read_error_hits or hrep.external_css_url_hits or hrep.pure_black_hits or hrep.banned_font_hits:
                return False, f"Link/offline/slop failure in {hrel}: {brk or hrep.read_error_hits or doc.external_resource_hits or hrep.pure_black_hits}"
        for srel in DIRECTION_SVGS:
            sok, smsg, meta = validate_svg_board(c, root / srel)
            if not sok or meta.get("ext_hits") or meta.get("antislop_hits"):
                return False, smsg
        return True, "Traversed index.html (3 presets) -> design/**/*.css -> 6 HTML files -> 5 SVG boards (100% offline & JS valid)"

    c.check("T4-01", 4, "F1,F16,F27", "Scenario 1: First-Time Product Review Offline Hub Journey (3 Devices, 5 Directions)", _t4_01)

    # T4-02: Workspace Skill Discovery & Guardrail Dry-Run
    def _t4_02() -> tuple[bool, str]:
        if not skills_dir.is_dir():
            return False, "Missing .agents/skills"
        found_dirs = sorted(p for p in skills_dir.iterdir() if p.is_dir())
        if [p.name for p in found_dirs] != ["swift-software-engineering", "swiftui-design-skill", "swiftui-pro"]:
            return False, f"Unexpected skill catalog: {[p.name for p in found_dirs]}"
        catalog_chars = 0
        for sd in found_dirs:
            fm = parse_skill_frontmatter(sd / "SKILL.md")
            name = fm_str(fm, "name")
            desc = fm_str(fm, "description")
            if (
                not fm.valid
                or name is None
                or desc is None
                or len(desc) < 40
                or name != sd.name
                or not SKILL_NAME_RE.match(name)
                or not (40 <= fm.total_lines < 500)
            ):
                return False, f"Skill {sd.name} failed Tier-1/2 discovery contract"
            catalog_chars += len(name) + len(desc)
            bad_lks = find_broken_skill_md_links(sd, fm.body)
            if bad_lks:
                return False, f"Broken/escaping Tier-3 link {bad_lks[0]} in {sd.name}/SKILL.md"
        script = s1_dir / "scripts" / "check_swift_sizes.py"
        p_live = invoke_check_swift_sizes(c, script, root, ("--diff",))
        p_syn = probe_swift_size_in_tempdir(
            c, script,
            {"AgentStudy/App/AgentStudyApp.swift": 120, "AgentStudy/Features/MCPNodeView.swift": 280},
            ("--diff",),
        )
        ok = catalog_chars <= 3500 and p_live.returncode == 0 and p_syn.returncode == 0
        return ok, f"catalog_chars={catalog_chars}, live_rc={p_live.returncode}, synthetic_rc={p_syn.returncode}"

    c.check("T4-02", 4, "F2,F3,F4", "Scenario 2: Antigravity Skill Loader & Progressive Disclosure Dry-Run", _t4_02)

    # T4-03: Full 9-World Curriculum Learner Progression Walkthrough
    def _t4_03() -> tuple[bool, str]:
        if not dp:
            return False, "Missing DESIGN_PLAN_ZH.md"
        total_cjk, _, _ = cjk_stats(dp)
        expected_count = len(PILLAR_TITLE_PATTERNS)
        counts = {k: len(snap.micro_chapters.get(k, [])) for k in PILLAR_TITLE_PATTERNS}
        line_orders = [snap.pillars[k].line_idx for k in PILLAR_TITLE_PATTERNS if snap.pillars.get(k) is not None]
        ordered = len(line_orders) == expected_count and line_orders == sorted(line_orders)
        min_total = 63 if expected_count >= 9 else 36
        all_ge_6 = all(v >= 6 for v in counts.values()) and sum(counts.values()) >= min_total
        tone_ok = len(snap.tone_examples) >= 12
        pacing_ok = bool(re.search(r"[23]\s*[~～\-—–至到]\s*5\s*分钟", dp))
        ok = total_cjk >= 6500 and ordered and all_ge_6 and tone_ok and pacing_ok
        return ok, f"cjk={total_cjk}, ordered_{expected_count}_worlds={ordered}, micro_chapters={sum(counts.values())}/{min_total}, tones={len(snap.tone_examples)}"

    c.check("T4-03", 4, "F5,F6,F7,F8,F9,F10,F11,F12,F14,F24,F25,F26", "Scenario 3: Full 9-World Curriculum Learner Progression Walkthrough", _t4_03)

    # T4-04: Interactive Protocol Learning Session (Directions A & B)
    def _t4_04() -> tuple[bool, str]:
        da, ea = _load_html(c, "design/direction-a-craft-notebook.html")
        db, eb = _load_html(c, "design/direction-b-duolingo-quest.html")
        if da is None or db is None:
            return False, ea or eb or "Missing Direction A or B"
        ja_ok, _ = validate_js_blocks_node_check(c, da)
        jb_ok, _ = validate_js_blocks_node_check(c, db)
        sa_ok, _, _ = validate_svg_board(c, root / "design" / "assets" / "direction-a-board.svg")
        sb_ok, _, _ = validate_svg_board(c, root / "design" / "assets" / "direction-b-board.svg")
        ba = _html_corpus(da)
        bb = _html_corpus(db)
        a_flow = (
            bool(re.search(r"Tool\s*Poisoning|工具投毒", ba, re.I))
            and bool(re.search(r"人类视角|Human", ba, re.I))
            and bool(re.search(r"模型视角|Model|JSON", ba, re.I))
            and bool(re.search(r"避坑卡|手账|Vault", ba, re.I))
            and has_dom_aria_live(da)
        )
        b_flow = (
            all(bool(re.search(k, bb, re.I)) for k in ("agent-card.json", "submitted", "working", "completed", "contextId"))
            and bool(re.search(r"auth-required|input-required", bb, re.I))
            and has_dom_aria_live(db)
        )
        ok = ja_ok and jb_ok and sa_ok and sb_ok and a_flow and b_flow
        return ok, f"dirA(js={ja_ok},svg={sa_ok},flow={a_flow}), dirB(js={jb_ok},svg={sb_ok},flow={b_flow})"

    c.check("T4-04", 4, "F7,F9,F13,F16,F17,F18", "Scenario 4: Interactive Protocol Learning Session (Directions A & B)", _t4_04)

    # T4-05: Systems & Harness Debugging Lab Session (Direction C)
    def _t4_05() -> tuple[bool, str]:
        dc, ec = _load_html(c, "design/direction-c-bento-harness-lab.html")
        if dc is None:
            return False, ec or "Missing Direction C"
        jc_ok, _ = validate_js_blocks_node_check(c, dc)
        sc_ok, _, _ = validate_svg_board(c, root / "design" / "assets" / "direction-c-board.svg")
        bc = _html_corpus(dc)
        flow = (
            bool(re.search(r"Reward[\s-]*Hacking|作弊|篡改测试|删.*assert", bc, re.I))
            and bool(re.search(r"只读测试|Read[\s-]*Only", bc, re.I))
            and bool(re.search(r"BRIEFING\.md", bc, re.I))
            and bool(re.search(r"Challenger|法医|Forensic", bc, re.I))
            and has_dom_aria_live(dc)
        )
        p4_ok = snap.pillars.get("F10_HARNESS") is not None and snap.pillars.get("F11_MULTI_AGENT") is not None
        ok = jc_ok and sc_ok and flow and p4_ok
        return ok, f"dirC(js={jc_ok},svg={sc_ok},flow={flow},pillars_4_5={p4_ok})"

    c.check("T4-05", 4, "F10,F11,F19", "Scenario 5: Systems & Harness Debugging Lab Session (Direction C)", _t4_05)

    # T4-06: Daily Spaced-Repetition & 30s Emergency Clinic Session (Direction D)
    def _t4_06() -> tuple[bool, str]:
        dd, ed = _load_html(c, "design/direction-d-flash-clinic.html")
        if dd is None:
            return False, ed or "Missing Direction D"
        jd_ok, _ = validate_js_blocks_node_check(c, dd)
        sd_ok, _, _ = validate_svg_board(c, root / "design" / "assets" / "direction-d-board.svg")
        eff = effective_css_for_html(dd, root)
        bd = _html_corpus(dd)
        flow = (
            "stdout" in bd.lower() and "stderr" in bd.lower()
            and bool(re.search(r"FSRS|间隔|复习", bd, re.I))
            and bool(re.search(r"渐进式披露|Progressive\s*Disclosure", bd, re.I))
            and bool(re.search(r"Barge[\s-]*in|插嘴|打断", bd, re.I))
            and bool(re.search(r"CaMeL", bd, re.I))
            and has_nonempty_reduced_motion_rule(eff)
            and has_dom_aria_live(dd)
        )
        return (jd_ok and sd_ok and flow, f"dirD(js={jd_ok},svg={sd_ok},flow_and_reduced_motion={flow})")

    c.check("T4-06", 4, "F8,F12,F13,F20", "Scenario 6: Daily Spaced-Repetition & 30s Emergency Clinic Session (Direction D)", _t4_06)

    # T4-07: Round-2 SwiftUI Implementation Readiness Simulation
    def _t4_07() -> tuple[bool, str]:
        mb, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
        bs, _ = read_utf8_strict(s2_dir / "templates" / "brand-spec.md")
        sp_api, _ = read_utf8_strict(s3_dir / "references" / "api.md")
        script = s1_dir / "scripts" / "check_swift_sizes.py"
        if not (sg and mb and bs and sp_api and script.is_file()):
            return False, "Missing governance docs, skill templates, or check_swift_sizes.py"
        clean_tree = {
            "AgentStudy/App/AgentStudyApp.swift": 90,
            "AgentStudy/Models/LessonNode.swift": 140,
            "AgentStudy/Services/CurriculumLoader.swift": 180,
            "AgentStudy/SharedDesignTokens/ColorTokens.swift": 120,
            "AgentStudy/DesignSystem/ThemeTokens.swift": 160,
            "AgentStudy/LottieMotionKit/LottieBadgeView.swift": 150,
            "AgentStudy/InteractiveLabs/PacketLabEngine.swift": 260,
            "AgentStudy/Features/MCPWorldView.swift": 310,
            "AgentStudyWidget/StreakWidget.swift": 130,
            "AgentStudyWidget/LiveStudyActivityView.swift": 140,
        }
        p_ok = probe_swift_size_in_tempdir(c, script, clean_tree, ("--diff",))
        bloated_tree = {**clean_tree, "AgentStudy/Features/GodMonolithView.swift": 720}
        p_bad = probe_swift_size_in_tempdir(c, script, bloated_tree, ("--diff",))
        ok = p_ok.returncode == 0 and p_bad.returncode != 0 and "[FAIL]" in ((p_bad.stdout or "") + (p_bad.stderr or ""))
        return ok, f"multi_module_clean_rc={p_ok.returncode}, monolith_720L_rc={p_bad.returncode}"

    c.check("T4-07", 4, "F2,F15,F21", "Scenario 7: Round-2 SwiftUI Implementation Readiness Simulation", _t4_07)

    # T4-08: Final Chinese User Delivery & Zero-Violation Release Audit (P1-P16, N1-N9)
    def _t4_08() -> tuple[bool, str]:
        all_dirs, all_files = walk_no_follow(root)
        zero_swift = not any(p.name.lower().endswith((".swift", ".xcodeproj", ".xcworkspace")) or p.name == "Package.swift" for p in all_dirs + all_files)
        sk_dirs, sk_files = walk_no_follow(skills_dir)
        zero_nested_git = not any(p.name == ".git" for p in sk_dirs + sk_files)
        _, tw_files = walk_no_follow(root / ".agents" / "teamwork")
        tw_clean = all(not p.is_symlink() and p.suffix.lower() == ".md" for p in tw_files)
        p16_ok = (
            "agent_study" in root.name.lower()
            and "agent_study" in dp
            and all(f".agents/skills/{nm}" in dp for nm in ("swift-software-engineering", "swiftui-design-skill", "swiftui-pro"))
            and all((root / "design" / rel).is_file() for rel in REQUIRED_DESIGN_FILES)
            and all(rel.split("/")[-1] in dp for rel in REQUIRED_DESIGN_FILES)
        )
        ok = zero_swift and zero_nested_git and tw_clean and p16_ok
        return ok, f"zero_swift={zero_swift}, zero_nested_git={zero_nested_git}, teamwork_clean={tw_clean}, p16_ready={p16_ok}"

    c.check("T4-08", 4, "F1,F3,F4,F5,F14,F15,F21,F27,F28", "Scenario 8: Final Chinese User Delivery & Zero-Violation Release Audit", _t4_08)
