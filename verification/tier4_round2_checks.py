from __future__ import annotations

import re

from analyzers_design import (
    effective_css_for_html,
    has_dom_aria_live,
    has_nonempty_reduced_motion_rule,
    scan_html_css_antislop,
    validate_js_blocks_node_check,
    validate_svg_board,
)
from analyzers_docs import PILLAR_TITLE_PATTERNS, ROUND2_PILLAR_KEYS, get_docs_snapshot
from models import SuiteCollector, read_utf8_strict
from tier1_design import _html_corpus, _load_html
from tier2_round2_platform import _find_extension_lottie_prescriptions, _has_explicit_extension_lottie_ban
from tier3_checks import _broken_local_links


def run_tier4_round2_checks(c: SuiteCollector) -> None:
    root = c.root
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    sg = snap.sg_text or ""
    docs = snap.combined
    s1_dir = root / ".agents" / "skills" / "swift-software-engineering"
    s1_sk, _ = read_utf8_strict(s1_dir / "SKILL.md")
    s1_mb, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
    s1_blob = (s1_sk or "") + "\n" + (s1_mb or "")

    # T4-09: Scenario 9 — Dual-Device Compatibility & Availability Ladder Audit
    def _t4_09() -> tuple[bool, str]:
        idx, ei = _load_html(c, "design/index.html")
        de, ee = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        if idx is None or de is None:
            return False, ei or ee or "Missing index.html or direction-e"
        layers_ok = all(
            "17.0" in t
            and bool(re.search(r"#available\s*\(\s*iOS\s*18", t, re.I))
            and bool(re.search(r"#available\s*\(\s*iOS\s*26", t, re.I))
            for t in (s1_blob, dp, sg)
        )
        hw_ok = (
            bool(re.search(r"iPad\s*Pro\s*10\.5", docs, re.I))
            and "17.7" in docs
            and bool(re.search(r"A10X|4\s*GB", docs, re.I))
            and bool(re.search(r"Touch\s*ID|Home\s*(?:键|Button)", docs, re.I))
            and bool(re.search(r"Split\s*View|NavigationSplitView", docs, re.I))
            and bool(re.search(r"iPhone\s*17", docs, re.I))
            and bool(re.search(r"402\s*[×x*]\s*874|2622\s*[×x*]\s*1206", docs, re.I))
            and bool(re.search(r"iOS\s*26", docs, re.I))
        )
        idx_b = _html_corpus(idx) + "\n" + effective_css_for_html(idx, root)
        de_b = _html_corpus(de)
        hub_presets = all(tok in idx_b for tok in ("402", "874", "393", "852", "834", "1112"))
        de_fallback = (
            bool(re.search(r"iPad\s*Pro\s*10\.5|17\.7", de_b, re.I))
            and bool(re.search(r"Lock\s*Screen|锁屏", de_b, re.I))
            and bool(re.search(r"Floating.*Pill|悬浮.{0,8}(?:胶囊|学习条|药丸|条)|应用内悬浮", de_b, re.I))
        )
        ok = layers_ok and hw_ok and hub_presets and de_fallback
        return ok, f"ladder_3_layers={layers_ok}, hw_matrix={hw_ok}, hub_3_presets={hub_presets}, dir_e_ipad17_7_fallback={de_fallback}"

    c.check("T4-09", 4, "F2,F15,F22,F27", "Scenario 9: Dual-Device iPad Pro 10.5\" (iPadOS 17.7) + iPhone 17 (iOS 26) Compatibility Audit", _t4_09)

    # T4-10: Scenario 10 — Honest Single-Source Dual-Track Direction E Walkthrough
    def _t4_10() -> tuple[bool, str]:
        de, ee = _load_html(c, "design/direction-e-widgets-island-lottie.html")
        if de is None:
            return False, ee or "Missing Direction E"
        js_ok, jmsg = validate_js_blocks_node_check(c, de)
        svg_ok, smsg, meta = validate_svg_board(c, root / "design" / "assets" / "direction-e-board.svg")
        brk, _ = _broken_local_links(root, "design/direction-e-widgets-island-lottie.html")
        hrep = scan_html_css_antislop(de, root)
        eff = effective_css_for_html(de, root)
        clean_e = (
            js_ok and svg_ok and not brk
            and not de.external_resource_hits
            and not hrep.read_error_hits and not hrep.pure_black_hits
            and not hrep.banned_font_hits and not hrep.purple_gradient_hits
            and not meta.get("ext_hits") and not meta.get("antislop_hits")
            and has_nonempty_reduced_motion_rule(eff) and has_dom_aria_live(de)
        )
        de_b = _html_corpus(de)
        honest_dual = (
            _has_explicit_extension_lottie_ban(s1_blob)
            and _has_explicit_extension_lottie_ban(dp)
            and _has_explicit_extension_lottie_ban(sg)
            and _has_explicit_extension_lottie_ban(de_b)
            and not _find_extension_lottie_prescriptions("s1", s1_blob)
            and not _find_extension_lottie_prescriptions("docs", docs)
            and not _find_extension_lottie_prescriptions("direction-e", de_b)
            and bool(re.search(r"30\s*MB", de_b, re.I))
            and bool(re.search(r"4\s*KB|2\.5\s*KB", de_b, re.I))
        )
        de_js = "\n".join(code for _, _, code in de.script_blocks)
        wf_blob = de.visible_text + "\n" + de_js
        studio_ok = (
            all(bool(re.search(p, de_b, re.I)) for p in (r"Compact|紧凑", r"Minimal|极简", r"Expanded|展开", r"StandBy|待机"))
            and all(
                bool(re.search(p, wf_blob, re.I))
                for p in (
                    r"systemSmall|小号(?:组件|卡片)?|(?<![A-Za-z0-9_-])Small(?![A-Za-z0-9_-])",
                    r"systemMedium|中号(?:组件|卡片)?|(?<![A-Za-z0-9_-])Medium(?![A-Za-z0-9_-])",
                    r"systemLarge|大号(?:组件|卡片)?|(?<![A-Za-z0-9_-])Large(?![A-Za-z0-9_-])",
                    r"accessoryCircular|圆形(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Circular(?![A-Za-z0-9_-])",
                    r"accessoryRectangular|矩形(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Rectangular(?![A-Za-z0-9_-])",
                    r"accessoryInline|行内(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Inline(?![A-Za-z0-9_-])",
                )
            )
            and bool(re.search(r"Tinted|Accented|着色|色调", de_b, re.I))
            and bool(re.search(r"Reduce\s*Motion|减弱动态效果", de_b, re.I))
        )
        ok = clean_e and honest_dual and studio_ok
        return ok, f"clean_dirE={clean_e} ({jmsg}; {smsg}), honest_dual_track={honest_dual}, studio_features={studio_ok}"

    c.check("T4-10", 4, "F2,F15,F23,F27", "Scenario 10: Honest Dual-Track Direction E Widgets, Dynamic Island & Lottie Studio Walkthrough", _t4_10)

    # T4-11: Scenario 11 — 9-World / 63-Lesson Junior-to-Mid Agent Engineer Career Track Progression
    def _t4_11() -> tuple[bool, str]:
        orders = [snap.pillars[k].line_idx for k in PILLAR_TITLE_PATTERNS if snap.pillars.get(k) is not None]
        ordered_9 = len(orders) == 9 and orders == sorted(orders)
        counts = {k: len(snap.micro_chapters.get(k, [])) for k in PILLAR_TITLE_PATTERNS}
        r2_ge_7 = all(counts.get(k, 0) >= 7 for k in ROUND2_PILLAR_KEYS)
        sum_ge_63 = sum(counts.values()) >= 63
        p24 = snap.pillars.get("F24_REACT_LOOP_LANGGRAPH")
        p25 = snap.pillars.get("F25_PI_DEEPSEEK")
        p26 = snap.pillars.get("F26_CAREER_ARENA")
        b24 = p24.body if p24 else ""
        b25 = p25.body if p25 else ""
        b26 = p26.body if p26 else ""
        w7_ok = all(bool(re.search(p, b24, re.I)) for p in (r"\bReAct\b", r"Loop\s*Engineering|循环工程", r"\bLangGraph\b", r"\bStateGraph\b", r"\binterrupt\b"))
        w8_ok = all(bool(re.search(p, b25, re.I)) for p in (r"PiAgent|Pi\s*Agent|pi-mono", r"\bread\b", r"\bbash\b", r"DeepSeek", r"reasoning_content", r"\bDSML\b"))
        l0_l3_ok = bool(
            re.search(
                r"(?<![A-Za-z0-9_])L0(?![A-Za-z0-9_]).{0,40}(?<![A-Za-z0-9_])L3(?![A-Za-z0-9_])|"
                r"(?<![A-Za-z0-9_])L0(?![A-Za-z0-9_]).{0,20}(?<![A-Za-z0-9_])L1(?![A-Za-z0-9_]).{0,20}(?<![A-Za-z0-9_])L2(?![A-Za-z0-9_])",
                b26,
                re.I | re.S,
            )
            or all(bool(re.search(rf"(?<![A-Za-z0-9_])L{i}(?![A-Za-z0-9_])", b26)) for i in range(4))
        )
        w9_ok = l0_l3_ok and all(
            bool(re.search(p, b26, re.I))
            for p in (r"初中级|Junior[\s-]*to[\s-]*Mid", r"决策树|Decision\s*Tree", r"Eval|评测", r"Capstone|简历|实战项目", r"\bSCORE\b|\bSTAR\b")
        )
        tones_ok = len(snap.tone_examples) >= 20
        jsons_ok = all(j in s1_blob for j in ("react-loop-langgraph.json", "pi-deepseek-harness.json", "career-interview-arena.json"))
        ok = ordered_9 and r2_ge_7 and sum_ge_63 and w7_ok and w8_ok and w9_ok and tones_ok and jsons_ok
        return (
            ok,
            f"ordered_9={ordered_9}, r2_ge7={r2_ge_7}, total_mc={sum(counts.values())}/63, w7={w7_ok}, w8={w8_ok}, w9={w9_ok}, tones={len(snap.tone_examples)}, jsons={jsons_ok}",
        )

    c.check("T4-11", 4, "F2,F5,F6,F13,F14,F24,F25,F26", "Scenario 11: 9-World / 63-Lesson Junior-to-Mid Agent Engineer Career Track Progression", _t4_11)
