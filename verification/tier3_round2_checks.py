from __future__ import annotations

import re

from analyzers_design import effective_css_for_html, validate_svg_board
from analyzers_docs import get_docs_snapshot
from models import SuiteCollector, read_utf8_strict
from tier1_design import _html_corpus, _load_html
from tier1_skills_workspace import DESIGN_SIGN_SKILL_REFS, SWIFTUI_PRO_REFS
from tier2_round2_platform import _has_explicit_extension_lottie_ban, _scan_upstream_skill_leaks
from tier3_checks import ALL_HTMLS, DIRECTION_HTMLS, _broken_local_links


def run_tier3_round2_checks(c: SuiteCollector) -> None:
    root = c.root
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    sg = snap.sg_text or ""
    docs = snap.combined
    skills_dir = root / ".agents" / "skills"
    s1_dir = skills_dir / "swift-software-engineering"
    s2_dir = skills_dir / "swiftui-design-skill"
    s3_dir = skills_dir / "swiftui-pro"
    s1_sk, _ = read_utf8_strict(s1_dir / "SKILL.md")
    s1_mb, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
    s1_blob = (s1_sk or "") + "\n" + (s1_mb or "")

    # T3-29: iOS 17.0+, dual devices & #available(iOS 18/26) parity across Skill #1 <-> Docs
    def _t3_29() -> tuple[bool, str]:
        layers = {"skill1": s1_blob, "DESIGN_PLAN": dp, "SKILL_GOV": sg}
        bad: list[str] = []
        for name, txt in layers.items():
            ok_l = (
                bool(re.search(r"(?:iOS|iPadOS)\s*17\.0|IPHONEOS_DEPLOYMENT_TARGET\s*=\s*17\.0", txt, re.I))
                and bool(re.search(r"iPad\s*Pro\s*10\.5", txt, re.I))
                and "17.7" in txt
                and bool(re.search(r"iPhone\s*17", txt, re.I))
                and bool(re.search(r"iOS\s*26", txt, re.I))
                and bool(re.search(r"#available\s*\(\s*iOS\s*18", txt, re.I))
                and bool(re.search(r"#available\s*\(\s*iOS\s*26", txt, re.I))
            )
            if not ok_l:
                bad.append(name)
        stale_18 = any(
            bool(re.search(r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*18(?:\.0)?", txt, re.I))
            for txt in layers.values()
        )
        return (not bad and not stale_18, f"incomplete_layers={bad}, stale_ios18_target={stale_18}")

    c.check("T3-29", 3, "F2,F15,F22", "iOS 17.0+ baseline, iPad Pro 10.5\" (17.7) + iPhone 17 (iOS 26) & #available(18/26) parity across Skill #1 <-> Docs", _t3_29)

    # T3-30: Honest "一源双轨" parity across Skill #1 <-> Docs
    def _t3_30() -> tuple[bool, str]:
        layers = {
            "skill1": s1_blob,
            "module-boundaries": s1_mb or "",
            "DESIGN_PLAN": dp,
            "SKILL_GOV": sg,
        }
        bad: list[str] = []
        for name, txt in layers.items():
            ok_l = (
                "SharedDesignTokens" in txt
                and "LottieMotionKit" in txt
                and bool(re.search(r"lottie-spm|lottie-ios|airbnb/lottie", txt, re.I))
                and bool(re.search(r"AgentStudyWidget|AgentStudyLiveActivity", txt))
                and bool(re.search(r"30\s*MB", txt, re.I))
                and bool(re.search(r"4\s*KB|4096\s*B", txt, re.I))
                and _has_explicit_extension_lottie_ban(txt)
            )
            if not ok_l:
                bad.append(name)
        return (not bad, f"dual_track_parity_incomplete={bad}")

    c.check("T3-30", 3, "F2,F15,F23", "Honest Dual-Track (SharedDesignTokens, LottieMotionKit, zero-Lottie extension, 30MB/4KB) parity across Skill #1 <-> Docs", _t3_30)

    # T3-31: 9-Pillar 11-JSON Curriculum layout parity across Skill #1 <-> Docs
    def _t3_31() -> tuple[bool, str]:
        all_11 = (
            "curriculum-manifest.json", "mcp.json", "skills.json", "a2a.json",
            "agent-harness.json", "multi-agent.json", "frontier-topics.json",
            "react-loop-langgraph.json", "pi-deepseek-harness.json",
            "career-interview-arena.json", "flashcards.json",
        )
        miss_s1 = [j for j in all_11 if j not in s1_blob]
        all_9_worlds = all(snap.pillars.get(k) is not None for k in snap.pillars) and len(snap.pillars) == 9
        docs_r2_json = (
            all(j in docs for j in ("react-loop-langgraph.json", "pi-deepseek-harness.json", "career-interview-arena.json"))
            or bool(re.search(r"9\s*(?:大|个)?(?:世界|支柱|模块).{0,24}JSON|11\s*个?\s*JSON", docs, re.I))
        )
        return (not miss_s1 and all_9_worlds and docs_r2_json, f"miss_s1_jsons={miss_s1}, all_9_worlds={all_9_worlds}, docs_r2_json_ref={docs_r2_json}")

    c.check("T3-31", 3, "F2,F24,F25,F26", "9-Pillar 11-JSON Resources/Curriculum/ layout parity across Skill #1 <-> Docs", _t3_31)

    # T3-32: Dual-device viewport & iPadOS 17.7 degradation parity across Docs <-> index.html <-> Direction E
    def _t3_32() -> tuple[bool, str]:
        idx_doc, _ = _load_html(c, "design/index.html")
        de_doc, _ = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        if idx_doc is None or de_doc is None:
            return False, "Missing index.html or direction-e-widgets-island-lottie.html"
        idx_b = _html_corpus(idx_doc) + "\n" + effective_css_for_html(idx_doc, root)
        de_b = _html_corpus(de_doc)
        dev_ok = all(
            bool(re.search(r"iPad\s*Pro\s*10\.5", t, re.I)) and "17.7" in t and bool(re.search(r"iPhone\s*17", t, re.I))
            for t in (dp, idx_b, de_b)
        )
        pill_re = re.compile(r"Floating.*Pill|悬浮.{0,8}(?:胶囊|学习条|药丸|条)|应用内悬浮", re.I)
        pill_ok = bool(pill_re.search(dp)) and bool(pill_re.search(de_b))
        presets_ok = all(tok in idx_b for tok in ("402", "874", "393", "852", "834", "1112"))
        return (dev_ok and pill_ok and presets_ok, f"dual_devices_in_all3={dev_ok}, floating_pill_parity={pill_ok}, idx_3_presets={presets_ok}")

    c.check("T3-32", 3, "F22,F23,F27", "Dual-device presets & iPadOS 17.7 Floating Study Pill degradation parity across Docs <-> index.html <-> Direction E", _t3_32)

    # T3-33: Dual-Track Lottie assets, 6 Widget families & Dynamic Island parity across Docs <-> Direction E HTML & SVG
    def _t3_33() -> tuple[bool, str]:
        de_doc, _ = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        svg_ok, _, meta = validate_svg_board(c, root / "design" / "assets" / "direction-e-board.svg")
        if de_doc is None or not svg_ok:
            return False, "Missing or invalid Direction E HTML or SVG"
        de_b = _html_corpus(de_doc)
        shared_pats = (
            r"30\s*MB", r"4\s*KB|2\.5\s*KB", r"Reduce\s*Motion|减弱动态效果",
            r"Compact|紧凑", r"Minimal|极简", r"Expanded|展开",
            r"StandBy|待机", r"Tinted|Accented|着色|色调",
        )
        shared_ok = all(bool(re.search(p, docs, re.I)) and bool(re.search(p, de_b, re.I)) for p in shared_pats)
        asset_pats = (
            ("mastery_stamp", r"mastery[_-]?stamp|masteryStamp|通关(?:钢)?印章?|印章"),
            ("streak_flame", r"streak[_-]?flame|streakFlame|连胜火花|研习火花|火焰|火花"),
            ("shield_crystallize", r"shield[_-]?crystallize|shieldCrystallize|护盾结晶|护盾"),
            ("packet_flow", r"packet[_-]?flow|packetFlow|协议封包|封包|粒子流"),
            ("clinic_diagnosis", r"clinic[_-]?diagnosis|clinicDiagnosis|急诊脉搏|诊断"),
        )
        matched_assets = [
            name for name, pat in asset_pats
            if re.search(pat, docs, re.I) and re.search(pat, de_b, re.I)
        ]
        svg_raw = str(meta.get("raw", ""))
        svg_rel = bool(re.search(r"Dynamic\s*Island|灵动岛", svg_raw, re.I)) and bool(re.search(r"Widget|小组件", svg_raw, re.I)) and bool(re.search(r"Lottie|双轨", svg_raw, re.I))
        return (shared_ok and len(matched_assets) >= 3 and svg_rel, f"shared_specs={shared_ok}, shared_lottie_assets={matched_assets}, svg_rel={svg_rel}")

    c.check("T3-33", 3, "F23,F27", "Dual-Track Lottie assets, Widgets & Dynamic Island parity across Docs <-> Direction E HTML & SVG", _t3_33)

    # T3-34: Round 2 Curriculum Concepts (Worlds 07-09) parity across Docs <-> Direction E
    def _t3_34() -> tuple[bool, str]:
        de_doc, _ = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        if de_doc is None:
            return False, "Missing direction-e-widgets-island-lottie.html"
        de_b = _html_corpus(de_doc)
        dp_r2 = all(
            bool(re.search(p, dp, re.I))
            for p in (r"\bReAct\b", r"\bLangGraph\b", r"Loop\s*Engineering|循环工程", r"PiAgent|Pi\s*Agent", r"DeepSeek", r"初中级|Junior[\s-]*to[\s-]*Mid")
        )
        de_traces = sum(
            1 for p in (r"\bReAct\b", r"\bLangGraph\b", r"PiAgent|Pi\s*Agent|pi-mono", r"DeepSeek")
            if re.search(p, de_b, re.I)
        )
        return (dp_r2 and de_traces >= 3, f"docs_worlds07_09={dp_r2}, dir_e_trace_frameworks={de_traces}/4")

    c.check("T3-34", 3, "F24,F25,F26,F27", "Round 2 Curriculum frameworks (ReAct, LangGraph, PiAgent, DeepSeek) parity across Docs <-> Direction E", _t3_34)

    # T3-35: All 6 HTML files cross-navigation (.site-nav -> Direction E) & zero broken local links
    def _t3_35() -> tuple[bool, str]:
        broken_all: list[str] = []
        for rel in ALL_HTMLS:
            brk, _ = _broken_local_links(root, rel)
            broken_all.extend(brk)
        r1_missing_e: list[str] = []
        for rel in DIRECTION_HTMLS[:4]:
            doc, _ = _load_html(c, rel)
            if doc is None:
                r1_missing_e.append(rel)
                continue
            has_e_link = any(
                tag == "a" and "direction-e-widgets-island-lottie.html" in tgt
                for _, tag, _, tgt in doc.local_links
            )
            if not has_e_link:
                r1_missing_e.append(doc.path.name)
        de_doc, _ = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        de_back_ok = bool(de_doc) and any(
            tag == "a" and "index.html" in tgt for _, tag, _, tgt in de_doc.local_links
        )
        idx_doc, _ = _load_html(c, "design/index.html")
        idx_links_e = bool(idx_doc) and (
            any("direction-e-widgets-island-lottie.html" in tgt for _, _, _, tgt in idx_doc.local_links)
            or "direction-e-widgets-island-lottie.html" in idx_doc.raw_text
        )
        ok = not broken_all and not r1_missing_e and de_back_ok and idx_links_e
        return ok, f"broken_6_htmls={broken_all}, r1_missing_dir_e_nav={r1_missing_e}, dir_e_links_hub={de_back_ok}, hub_links_dir_e={idx_links_e}"

    c.check("T3-35", 3, "F16,F17,F18,F19,F20,F27", "All 6 HTML files resolve local links with zero broken targets & direction-a..d nav links Direction E", _t3_35)

    # T3-36: 6-Conflict Governance Reconciliation (#3 iOS 17.0+ & #6 Lottie vs Extensions) + Upstream Skill Pin Integrity
    def _t3_36() -> tuple[bool, str]:
        c3_ok = (
            "17.0" in sg
            and bool(re.search(r"#available\s*\(\s*iOS\s*18", sg, re.I))
            and bool(re.search(r"#available\s*\(\s*iOS\s*26", sg, re.I))
            and "swiftui-pro" in sg
        )
        c6_ok = (
            bool(re.search(r"冲突\s*#?6|Conflict\s*#?6|6\.", sg, re.I))
            and bool(re.search(r"lottie-spm|LottieMotionKit|\bLottie\b", sg, re.I))
            and _has_explicit_extension_lottie_ban(sg)
        )
        pins_intact = (
            (s2_dir / "SKILL.md").is_file()
            and (s2_dir / "LICENSE").is_file()
            and (s2_dir / "metadata.json").is_file()
            and all((s2_dir / "references" / r).is_file() for r in DESIGN_SIGN_SKILL_REFS)
            and (s3_dir / "SKILL.md").is_file()
            and (s3_dir / "LICENSE").is_file()
            and (s3_dir / "agents" / "openai.yaml").is_file()
            and all((s3_dir / "references" / r).is_file() for r in SWIFTUI_PRO_REFS)
        )
        s2_leaks = _scan_upstream_skill_leaks(s2_dir, is_swiftui_pro=False)
        s3_leaks = _scan_upstream_skill_leaks(s3_dir, is_swiftui_pro=True)
        unpolluted = not s2_leaks and not s3_leaks
        ok = c3_ok and c6_ok and pins_intact and unpolluted
        return ok, f"conflict3={c3_ok}, conflict6={c6_ok}, upstream_pins_intact={pins_intact}, unpolluted={unpolluted}, leaks={s2_leaks[:2] + s3_leaks[:2]}"

    c.check("T3-36", 3, "F3,F4,F15,F22,F23", "Governance Conflict #3 (iOS 17.0+) & Conflict #6 (Lottie vs Extensions) reconciled with intact upstream pins", _t3_36)
