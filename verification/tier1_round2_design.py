from __future__ import annotations

import re

from analyzers_design import effective_css_for_html, has_dom_aria_live, validate_svg_board
from models import SuiteCollector
from tier1_design import _html_corpus, _links_tokens_css, _load_html


def run_tier1_round2_design(c: SuiteCollector) -> None:
    root = c.root
    rel_e = "design/direction-e-widgets-island-lottie.html"
    svg_e = root / "design" / "assets" / "direction-e-board.svg"

    # --- F27: Reference UI Direction E (Widgets, Dynamic Island & Lottie Studio) + Upgraded Hub (7 checks) ---
    def _f27_01() -> tuple[bool, str]:
        doc, err = _load_html(c, rel_e)
        if doc is None or not svg_e.is_file():
            return False, err or "Missing direction-e HTML or SVG"
        hb = len(doc.raw_text.encode("utf-8"))
        sb = svg_e.stat().st_size
        tok = _links_tokens_css(doc)
        return (hb >= 2000 and sb >= 500 and tok, f"html={hb}B, svg={sb}B, links_tokens={tok}")

    c.check("T1-F27-01", 1, "F27", "direction-e-widgets-island-lottie.html and direction-e-board.svg exist and link tokens.css", _f27_01)

    def _f27_02() -> tuple[bool, str]:
        doc, err = _load_html(c, rel_e)
        if doc is None:
            return False, err or "Missing direction-e"
        blob = _html_corpus(doc)
        di = bool(re.search(r"Dynamic\s*Island|灵动岛", blob, re.I))
        surfs = all(
            bool(re.search(p, blob, re.I))
            for p in (
                r"Compact|紧凑态|紧凑|Leading|Trailing",
                r"Minimal|极简态|极简",
                r"Expanded|展开态|长按展开",
                r"Lock\s*Screen|锁屏",
                r"StandBy|待机",
            )
        )
        wfs = all(
            bool(re.search(p, blob, re.I))
            for p in (
                r"microLessonPomodoro|番茄|专注(?:倒计时|计时|学习)|微课计时",
                r"emergencyClinic30s|30\s*[秒s]|急诊|抢救",
                r"traceDebugRunner|轨迹|调试|Runner|回放",
                r"dailyStreakRescue|连胜|火花|护盾|Streak|Rescue",
            )
        )
        r2_fws = sum(
            1 for p in (r"\bReAct\b", r"\bLangGraph\b", r"PiAgent|Pi\s*Agent|pi-mono", r"DeepSeek")
            if re.search(p, blob, re.I)
        )
        ok = di and surfs and wfs and r2_fws >= 3
        return ok, f"island={di}, 4_surfaces_and_standby={surfs}, 4_workflows={wfs}, trace_r2_frameworks={r2_fws}/4"

    c.check("T1-F27-02", 1, "F27", "Direction E models Phone-Specific Dynamic Island (4 surfaces x 4 workflows incl. Round 2 traces)", _f27_02)

    def _f27_03() -> tuple[bool, str]:
        doc, err = _load_html(c, rel_e)
        if doc is None:
            return False, err or "Missing direction-e"
        blob = _html_corpus(doc)
        dev = bool(re.search(r"iPad\s*Pro\s*10\.5|10\.5\s*(?:寸|英寸|\")", blob, re.I))
        os17 = bool(re.search(r"17\.7|iPadOS\s*17", blob, re.I))
        deg = bool(re.search(r"降级|优雅降级|无灵动岛|没有灵动岛|degrad|fallback|Touch\s*ID", blob, re.I))
        lock_fb = bool(re.search(r"Lock\s*Screen|锁屏.{0,12}(?:活动|卡片|Live\s*Activity)", blob, re.I))
        pill = bool(re.search(r"Floating.*Pill|悬浮.{0,8}(?:胶囊|学习条|药丸|条)|In[\s-]*App\s*Floating|应用内悬浮", blob, re.I))
        ok = dev and os17 and deg and lock_fb and pill
        return ok, f"ipad105={dev}, ipados17_7={os17}, degradation={deg}, lock_screen={lock_fb}, floating_pill={pill}"

    c.check("T1-F27-03", 1, "F27", "Direction E models iPad Pro 10.5\" (iPadOS 17.7) Graceful Degradation + In-App Floating Study Pill", _f27_03)

    def _f27_04() -> tuple[bool, str]:
        doc, err = _load_html(c, rel_e)
        if doc is None:
            return False, err or "Missing direction-e"
        blob = _html_corpus(doc)
        js = "\n".join(code for _, _, code in doc.script_blocks)
        wf_blob = doc.visible_text + "\n" + js
        fams = sum(
            1 for p in (
                r"systemSmall|小号(?:组件|卡片)?|(?<![A-Za-z0-9_-])Small(?![A-Za-z0-9_-])",
                r"systemMedium|中号(?:组件|卡片)?|(?<![A-Za-z0-9_-])Medium(?![A-Za-z0-9_-])",
                r"systemLarge|大号(?:组件|卡片)?|(?<![A-Za-z0-9_-])Large(?![A-Za-z0-9_-])",
                r"accessoryCircular|圆形(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Circular(?![A-Za-z0-9_-])",
                r"accessoryRectangular|矩形(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Rectangular(?![A-Za-z0-9_-])",
                r"accessoryInline|行内(?:组件|锁屏)?|(?<![A-Za-z0-9_-])Inline(?![A-Za-z0-9_-])",
            )
            if re.search(p, wf_blob, re.I)
        )
        skin_flip = bool(re.search(r"皮肤|主题肤色|定制|Skin|翻面|翻转|Flip|AppIntent", blob, re.I))
        tinted = bool(re.search(r"Tinted|Accented|widgetAccentedRenderingMode|着色模式|色调模式", blob, re.I)) and bool(
            re.search(r"iOS\s*18", blob, re.I)
        )
        return (fams == 6 and skin_flip and tinted, f"widget_families={fams}/6, skin_or_flip={skin_flip}, ios18_tinted={tinted}")

    c.check("T1-F27-04", 1, "F27", "Direction E models Custom Widgets Gallery (6 families + skin/flip + iOS 18+ Tinted toggle)", _f27_04)

    def _f27_05() -> tuple[bool, str]:
        doc, err = _load_html(c, rel_e)
        if doc is None:
            return False, err or "Missing direction-e"
        blob = _html_corpus(doc)
        has_lot = bool(re.search(r"\bLottie\b", blob, re.I))
        assets = sum(
            1 for p in (
                r"mastery_stamp|通关印章|印章",
                r"streak_flame|连胜火花|火焰",
                r"shield_crystallize|护盾结晶|护盾",
                r"packet_flow|协议封包|封包",
                r"clinic_diagnosis|急诊脉搏|诊断",
            )
            if re.search(p, blob, re.I)
        )
        ctrl = (
            doc.tag_counts["input"] >= 1
            or bool(re.search(r"播放|暂停|Play|Pause|时间轴|进度|倍速|0\.5x|1x|1\.5x|2x", blob, re.I))
        ) and doc.tag_counts["button"] >= 6
        rm = bool(re.search(r"Reduce\s*Motion|accessibilityReduceMotion|减弱动态效果|静态关键帧", blob, re.I))
        dual = (
            bool(re.search(r"一源双轨|双轨|Dual[\s-]*Track", blob, re.I))
            and bool(re.search(r"30\s*MB", blob, re.I))
            and bool(re.search(r"4\s*KB|2\.5\s*KB", blob, re.I))
            and has_dom_aria_live(doc)
        )
        ok = has_lot and assets >= 3 and ctrl and rm and dual
        return ok, f"lottie={has_lot}, assets={assets}/5, controls={ctrl}, reduce_motion={rm}, dual_budget_live={dual}"

    c.check("T1-F27-05", 1, "F27", "Direction E models Custom Page UI & Lottie Choreographer + Honest Dual-Track Budget Inspector", _f27_05)

    def _f27_06() -> tuple[bool, str]:
        ok, msg, meta = validate_svg_board(c, svg_e)
        if not ok:
            return False, msg
        txt = str(meta.get("joined_text", "")) + " " + str(meta.get("raw", ""))
        di = bool(re.search(r"Dynamic\s*Island|灵动岛", txt, re.I))
        wg = bool(re.search(r"Widget|小组件|组件", txt, re.I))
        lt = bool(re.search(r"Lottie|一源双轨|Dual[\s-]*Track", txt, re.I))
        return (di and wg and lt, f"{msg}, island={di}, widget={wg}, lottie_dual_track={lt}")

    c.check("T1-F27-06", 1, "F27", "direction-e-board.svg is valid vector XML SVG with Dynamic Island, Widget & Lottie Dual-Track labels", _f27_06)

    def _f27_07() -> tuple[bool, str]:
        idx_doc, err = _load_html(c, "design/index.html")
        if idx_doc is None:
            return False, err or "Missing design/index.html"
        eff = effective_css_for_html(idx_doc, root)
        blob = _html_corpus(idx_doc) + "\n" + eff
        all_5_html = all(
            fn in idx_doc.raw_text
            for fn in (
                "direction-a-craft-notebook.html",
                "direction-b-duolingo-quest.html",
                "direction-c-bento-harness-lab.html",
                "direction-d-flash-clinic.html",
                "direction-e-widgets-island-lottie.html",
            )
        )
        all_5_svg = all(
            f"direction-{ch}-board.svg" in idx_doc.raw_text for ch in ("a", "b", "c", "d", "e")
        )
        presets = all(tok in blob for tok in ("402", "874", "393", "852", "834", "1112"))
        touch_cue = bool(re.search(r"Touch\s*ID|无灵动岛|经典边框|Home\s*键|17\.7", blob, re.I))
        return (
            all_5_html and all_5_svg and presets and touch_cue,
            f"all_5_html={all_5_html}, all_5_svg={all_5_svg}, 3_presets={presets}, ipad17_7_cue={touch_cue}",
        )

    c.check("T1-F27-07", 1, "F27", "Upgraded design/index.html integrates Direction E + all 5 boards + 3 device presets & Touch ID framing", _f27_07)
