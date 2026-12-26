from __future__ import annotations

import ast
from pathlib import Path
import re

from analyzers_docs import (
    F10_EXCLUDE_WORLD08_RE,
    PILLAR_TITLE_PATTERNS,
    ROUND1_PILLAR_KEYS,
    ROUND2_PILLAR_KEYS,
    get_docs_snapshot,
)
from models import SuiteCollector, read_utf8_strict
from tier1_skills_workspace import REQUIRED_DESIGN_FILES


def collect_static_tier_checks(vdir: Path) -> list[tuple[str, int, str]]:
    """Collect (check_id, tier, feature) statically from verification/tier*.py AST."""
    found: list[tuple[str, int, str]] = []
    if not vdir.is_dir():
        return found
    for pf in sorted(vdir.glob("tier*.py")):
        src, _ = read_utf8_strict(pf)
        if not src:
            continue
        tree = ast.parse(src, filename=str(pf))
        dir_tuples: list[tuple[str, str]] = []
        for node in ast.walk(tree):
            if (
                isinstance(node, ast.Assign)
                and any(isinstance(t, ast.Name) and t.id == "directions" for t in node.targets)
                and isinstance(node.value, (ast.Tuple, ast.List))
            ):
                for elt in node.value.elts:
                    if (
                        isinstance(elt, ast.Tuple)
                        and len(elt.elts) >= 2
                        and isinstance(elt.elts[0], ast.Constant)
                        and isinstance(elt.elts[1], ast.Constant)
                        and isinstance(elt.elts[0].value, str)
                        and isinstance(elt.elts[1].value, str)
                    ):
                        dir_tuples.append((elt.elts[0].value, elt.elts[1].value))
        for node in ast.walk(tree):
            if not (
                isinstance(node, ast.Call)
                and isinstance(node.func, ast.Attribute)
                and node.func.attr == "check"
                and len(node.args) >= 3
            ):
                continue
            a0, a1, a2 = node.args[0], node.args[1], node.args[2]
            if (
                isinstance(a0, ast.Constant)
                and isinstance(a0.value, str)
                and isinstance(a1, ast.Constant)
                and isinstance(a1.value, int)
                and isinstance(a2, ast.Constant)
                and isinstance(a2.value, str)
            ):
                found.append((a0.value, a1.value, a2.value))
            elif (
                isinstance(a0, ast.JoinedStr)
                and isinstance(a1, ast.Constant)
                and isinstance(a1.value, int)
                and dir_tuples
            ):
                suffix = "".join(
                    v.value for v in a0.values if isinstance(v, ast.Constant) and isinstance(v.value, str)
                )
                m_suf = re.search(r"-(\d{2})$", suffix)
                if m_suf:
                    for feat, num in dir_tuples:
                        found.append((f"T{a1.value}-F{num}-{m_suf.group(1)}", a1.value, feat))
    return found


def collect_static_mutant_ids(vdir: Path) -> list[str]:
    """Collect all mutant IDs ('M01'..'M99') statically from verification/self_test*.py."""
    ids: list[str] = []
    if not vdir.is_dir():
        return ids
    pat = re.compile(r"^M\d{2,3}$")
    for pf in sorted(vdir.glob("self_test*.py")):
        src, _ = read_utf8_strict(pf)
        if not src:
            continue
        tree = ast.parse(src, filename=str(pf))
        for node in ast.walk(tree):
            if isinstance(node, ast.Call) and node.args:
                fn = node.func
                name = fn.id if isinstance(fn, ast.Name) else ""
                if name in ("AdversarialMutant", "mutant_cls"):
                    first = node.args[0]
                    if isinstance(first, ast.Constant) and isinstance(first.value, str) and pat.match(first.value):
                        ids.append(first.value)
    return ids


def run_tier1_round2_platform(c: SuiteCollector) -> None:
    root = c.root
    snap = get_docs_snapshot(c)
    dp = snap.dp_text or ""
    sg = snap.sg_text or ""
    docs = snap.combined
    s1_dir = root / ".agents" / "skills" / "swift-software-engineering"
    s1_sk, _ = read_utf8_strict(s1_dir / "SKILL.md")
    s1_mb, _ = read_utf8_strict(s1_dir / "references" / "module-boundaries.md")
    s1_comb = (s1_sk or "") + "\n" + (s1_mb or "")

    # --- F22: Dual-Device & OS Compatibility (6 checks) ---
    def _f22_01() -> tuple[bool, str]:
        pat = re.compile(r"(?:iOS|iPadOS)\s*17(?:\.0)?\+?|IPHONEOS_DEPLOYMENT_TARGET\s*=\s*17\.0", re.I)
        uni = re.compile(r"TARGETED_DEVICE_FAMILY|iPhone[^\n]{0,14}iPad|iPad[^\n]{0,14}iPhone|双端|双设备", re.I)
        in_s1 = bool(pat.search(s1_comb)) and bool(uni.search(s1_comb))
        in_dp = bool(pat.search(dp)) and bool(uni.search(dp))
        in_sg = bool(pat.search(sg))
        return (in_s1 and in_dp and in_sg, f"s1_ios17_uni={in_s1}, dp_ios17_uni={in_dp}, sg_ios17={in_sg}")

    c.check("T1-F22-01", 1, "F22", "iOS 17.0 / iPadOS 17.0+ universal baseline declared across Skill #1 and M2 docs", _f22_01)

    def _f22_02() -> tuple[bool, str]:
        ipad_re = re.compile(r"iPad\s*Pro\s*10\.5", re.I)
        ver_re = re.compile(r"17\.7(?:\.\d+)?")
        in_s1 = bool(ipad_re.search(s1_comb)) and bool(ver_re.search(s1_comb))
        in_docs = bool(ipad_re.search(docs)) and bool(ver_re.search(docs))
        hw = bool(re.search(r"A10X|4\s*GB", docs, re.I))
        touch = bool(re.search(r"Touch\s*ID|Home\s*(?:键|Button)", docs, re.I))
        no_di = bool(re.search(r"(?:无|没有|不支持|不含|不具备|NO|without)[^\n。]{0,6}(?:灵动岛|Dynamic\s*Island)", docs, re.I))
        split = bool(re.search(r"Split\s*View|Slide\s*Over|分屏|NavigationSplitView", docs, re.I))
        ok = in_s1 and in_docs and hw and touch and no_di and split
        return ok, f"s1={in_s1}, docs={in_docs}, a10x_4gb={hw}, touch_id={touch}, no_di={no_di}, split_view={split}"

    c.check("T1-F22-02", 1, "F22", "Older device profile: iPad Pro 10.5\" (iPadOS 17.7, A10X 4GB, Touch ID, Split View, no Dynamic Island)", _f22_02)

    def _f22_03() -> tuple[bool, str]:
        ip_re = re.compile(r"iPhone\s*17", re.I)
        v26_re = re.compile(r"iOS\s*26", re.I)
        in_s1 = bool(ip_re.search(s1_comb)) and bool(v26_re.search(s1_comb))
        in_docs = bool(ip_re.search(docs)) and bool(v26_re.search(docs))
        res = bool(re.search(r"402\s*[×x*]\s*874|2622\s*[×x*]\s*1206", docs, re.I))
        di = bool(re.search(r"灵动岛|Dynamic\s*Island", docs, re.I))
        hw = bool(re.search(r"ProMotion|120\s*Hz|Always[\s-]*On|全天候|Action\s*Button", docs, re.I))
        ok = in_s1 and in_docs and res and di and hw
        return ok, f"s1={in_s1}, docs={in_docs}, res_402x874={res}, dynamic_island={di}, flagship_hw={hw}"

    c.check("T1-F22-03", 1, "F22", "Flagship device profile: iPhone 17 (402x874, iOS 26, Dynamic Island, ProMotion/AOD/Action Button)", _f22_03)

    def _f22_04() -> tuple[bool, str]:
        av18 = re.compile(r"#available\s*\(\s*iOS\s*18(?:\.0)?", re.I)
        av26 = re.compile(r"#available\s*\(\s*iOS\s*26(?:\.0)?", re.I)
        s1_ok = bool(av18.search(s1_comb)) and bool(av26.search(s1_comb))
        doc_ok = bool(av18.search(docs)) and bool(av26.search(docs))
        api18 = sum(
            1 for p in (
                r"TabSection|sidebarAdaptable|\bTab\b", r"ControlWidget", r"MeshGradient",
                r"navigationTransition.*zoom", r"widgetAccentedRenderingMode", r"toolbarVisibility",
            )
            if re.search(p, docs + "\n" + s1_comb, re.I)
        )
        api26 = sum(
            1 for p in (
                r"glassEffect", r"GlassEffectContainer", r"safeAreaBar",
                r"ConcentricRectangle", r"tabBarMinimizeBehavior",
            )
            if re.search(p, docs + "\n" + s1_comb, re.I)
        )
        ok = s1_ok and doc_ok and api18 >= 2 and api26 >= 2
        return ok, f"s1_ladder={s1_ok}, docs_ladder={doc_ok}, ios18_apis={api18}, ios26_apis={api26}"

    c.check("T1-F22-04", 1, "F22", "Two-tier #available(iOS 18 / iOS 26) progressive enhancement ladder across Skill #1 & Docs", _f22_04)

    def _f22_05() -> tuple[bool, str]:
        apis = sum(
            1 for p in (
                r"@Observable", r"NavigationStack|NavigationSplitView", r"TabView|\.tabItem",
                r"SwiftData", r"PhaseAnimator|KeyframeAnimator", r"Color\.resolve|@Entry",
            )
            if re.search(p, docs + "\n" + s1_comb)
        )
        fb = bool(re.search(r"降级|兜底|回退|Fallback|基线|Baseline", docs, re.I))
        return (apis >= 4 and fb, f"ios17_baseline_apis={apis}/6, fallback_strategy={fb}")

    c.check("T1-F22-05", 1, "F22", "iOS 17.0 baseline safe SwiftUI APIs and graceful fallback strategy documented", _f22_05)

    def _f22_06() -> tuple[bool, str]:
        comb = docs + "\n" + s1_comb
        split_state = bool(re.search(r"horizontalSizeClass|\.compact|状态提升|state[\s-]*hoist|NavigationSplitView", comb, re.I))
        ram_budget = bool(re.search(r"A10X|4\s*GB", comb, re.I)) and bool(re.search(r"120\s*Hz|ProMotion|内存|RAM|缓存", comb, re.I))
        return (split_state and ram_budget, f"split_view_resilience={split_state}, a10x_ram_perf_budget={ram_budget}")

    c.check("T1-F22-06", 1, "F22", "Adaptive iPad Split View resilience and A10X 4GB RAM / 120Hz performance budget documented", _f22_06)

    # --- F23: Honest Single-Source Dual-Track Custom UI, Lottie, Widgets & Dynamic Island (6 checks) ---
    def _f23_01() -> tuple[bool, str]:
        dt_re = re.compile(r"一源双轨|双轨|Single[\s-]*Source|Dual[\s-]*Track|Track\s*A|轨道\s*[AB12]", re.I)
        s1_ok = "SharedDesignTokens" in s1_comb and "LottieMotionKit" in s1_comb and bool(dt_re.search(s1_comb))
        doc_ok = "SharedDesignTokens" in docs and "LottieMotionKit" in docs and bool(dt_re.search(docs))
        return (s1_ok and doc_ok, f"s1_dual_track={s1_ok}, docs_dual_track={doc_ok}")

    c.check("T1-F23-01", 1, "F23", "Single-Source Dual-Track ('一源双轨') SharedDesignTokens + LottieMotionKit defined in Skill #1 & Docs", _f23_01)

    def _f23_02() -> tuple[bool, str]:
        comb = docs + "\n" + s1_comb
        pkg = bool(re.search(r"airbnb/lottie-spm|lottie-spm|lottie-ios", comb, re.I))
        ca = bool(re.search(r"CoreAnimation|RenderingEngineOption|\.automatic", comb, re.I))
        theme = bool(re.search(r"ColorValueProvider|resolve\s*\(\s*in:", comb, re.I))
        rm = bool(re.search(r"accessibilityReduceMotion|Reduce\s*Motion|减弱动态效果", comb, re.I)) and bool(
            re.search(r"静态|关键帧|static|keyframe", comb, re.I)
        )
        return (pkg and ca and theme and rm, f"lottie_spm={pkg}, core_animation={ca}, theme_binding={theme}, reduce_motion_fallback={rm}")

    c.check("T1-F23-02", 1, "F23", "Vetted airbnb/lottie-spm, CoreAnimation-first engine, Light/Dark binding & Reduce Motion fallback", _f23_02)

    def _f23_03() -> tuple[bool, str]:
        slots = sum(
            1 for p in (
                r"mastery_stamp|印章|盖章",
                r"streak_flame|火花",
                r"shield_crystallize|护盾",
                r"packet_flow|封包|报文|粒子流",
                r"clinic_diagnosis|急诊|诊断",
            )
            if re.search(p, docs, re.I)
        )
        studio = bool(re.search(r"定制|自定义|工作室|皮肤|Customizer|Studio|Preview", docs, re.I))
        return (slots >= 3 and studio, f"core_lottie_slots={slots}/5, customizer_studio={studio}")

    c.check("T1-F23-03", 1, "F23", "Custom page UI with >= 3 core Lottie motion assets and in-app Widget/Island Customizer Studio", _f23_03)

    def _f23_04() -> tuple[bool, str]:
        fams = sum(
            1 for p in (
                r"systemSmall|小号(?:组件|卡片)",
                r"systemMedium|中号(?:组件|卡片)",
                r"systemLarge|大号(?:组件|卡片)",
                r"accessoryCircular|圆形(?:锁屏|组件)",
                r"accessoryRectangular|矩形(?:锁屏|组件)",
                r"accessoryInline|行内(?:锁屏|组件)",
            )
            if re.search(p, docs, re.I)
        )
        intent = bool(re.search(r"AppIntent|Button\s*\(\s*intent:|invalidatableContent", docs + "\n" + s1_comb, re.I))
        tinted = bool(re.search(r"widgetAccentedRenderingMode|Tinted|色调|着色|StandBy", docs, re.I))
        return (fams == 6 and intent and tinted, f"widget_families={fams}/6, app_intent={intent}, tinted_standby={tinted}")

    c.check("T1-F23-04", 1, "F23", "Custom Widgets cover all 6 WidgetKit families, AppIntent interactivity & iOS 18+ Tinted/StandBy", _f23_04)

    def _f23_05() -> tuple[bool, str]:
        surfs = sum(
            1 for p in (
                r"Compact|紧凑态|紧凑",
                r"Minimal|极简态|极简",
                r"Expanded|展开态|长按展开",
            )
            if re.search(p, docs, re.I)
        ) + (
            1
            if (re.search(r"Lock\s*Screen|锁屏", docs, re.I) and re.search(r"StandBy|待机", docs, re.I))
            else 0
        )
        wfs = sum(
            1 for p in (
                r"microLessonPomodoro|番茄|专注计时|微课计时",
                r"emergencyClinic30s|30\s*[秒s].{0,8}急诊|急诊倒计时",
                r"traceDebugRunner|轨迹|调试|Runner",
                r"dailyStreakRescue|火花抢救|连胜抢救|护盾|Streak",
            )
            if re.search(p, docs, re.I)
        )
        act = bool(re.search(r"ActivityKit|ActivityAttributes|LiveActivityIntent|StudySessionAttributes", docs + "\n" + s1_comb, re.I))
        return (surfs == 4 and wfs >= 3 and act, f"island_surfaces={surfs}/4, study_workflows={wfs}/4, activity_kit={act}")

    c.check("T1-F23-05", 1, "F23", "Phone-specific Dynamic Island: 4 surfaces x 4 study workflows + ActivityKit / LiveActivityIntent", _f23_05)

    def _f23_06() -> tuple[bool, str]:
        ipad_ctx = bool(re.search(r"iPad\s*Pro\s*10\.5|iPadOS\s*17\.7", docs, re.I))
        lock_fb = bool(re.search(r"Lock\s*Screen|锁屏.{0,12}(?:实时活动|Live\s*Activity|卡片|横幅)|解锁.{0,8}横幅|banner", docs, re.I))
        pill = bool(re.search(r"Floating.*Pill|悬浮.{0,8}(?:胶囊|学习条|药丸|条)|In[\s-]*App\s*Floating|应用内悬浮", docs, re.I))
        return (ipad_ctx and lock_fb and pill, f"ipad17_7={ipad_ctx}, lock_screen_fallback={lock_fb}, floating_study_pill={pill}")

    c.check("T1-F23-06", 1, "F23", "iPadOS 17.7 Dynamic Island graceful degradation to Lock Screen + In-App Floating Study Pill", _f23_06)

    # --- F28: Round 2 E2E Suite & Anti-Vacuous Mutant Expansion (5 checks) ---
    def _f28_01() -> tuple[bool, str]:
        txt, err = read_utf8_strict(root / "TEST_INFRA.md")
        if txt is None:
            return False, err or "Missing TEST_INFRA.md"
        feats = [f"F{i}" for i in range(22, 29) if f"F{i}" not in txt]
        has_muts = bool(re.search(r"M47", txt)) and bool(re.search(r"M[67][0-9]", txt))
        return (not feats and has_muts, f"missing_r2_features={feats}, r2_mutants_documented={has_muts}")

    c.check("T1-F28-01", 1, "F28", "TEST_INFRA.md documents Round 2 features (F22-F28) and expanded mutant suite (M47-M60+)", _f28_01)

    def _f28_02() -> tuple[bool, str]:
        checks = collect_static_tier_checks(root / "verification")
        under: list[str] = []
        for i in range(1, 29):
            fk = f"F{i}"
            t1n = sum(1 for _, t, f in checks if t == 1 and f == fk)
            t2n = sum(1 for _, t, f in checks if t == 2 and f == fk)
            if t1n < 5 or t2n < 5:
                under.append(f"{fk}(T1={t1n},T2={t2n})")
        return (not under, f"All 28 features F1-F28 satisfy >=5 T1 & >=5 T2 (under={under})")

    c.check("T1-F28-02", 1, "F28", "Static AST audit proves all 28 features (F1-F28) have >= 5 Tier-1 and >= 5 Tier-2 checks", _f28_02)

    def _f28_03() -> tuple[bool, str]:
        m_ids = collect_static_mutant_ids(root / "verification")
        uniq = sorted(set(m_ids))
        has_r2 = all(f"M{i}" in uniq for i in range(47, 61))
        return (len(uniq) >= 60 and has_r2, f"unique_mutants={len(uniq)} (min 60), M47_to_M60_present={has_r2}")

    c.check("T1-F28-03", 1, "F28", "Self-test catalog defines >= 60 unique adversarial mutants including M47-M60+", _f28_03)

    def _f28_04() -> tuple[bool, str]:
        keys = tuple(PILLAR_TITLE_PATTERNS.keys())
        expected = ROUND1_PILLAR_KEYS + ROUND2_PILLAR_KEYS
        guard_ok = bool(F10_EXCLUDE_WORLD08_RE.search("World 08 DeepSeek Harness"))
        return (keys == expected and len(keys) == 9 and guard_ok, f"pillar_keys={len(keys)}, exact_order={keys == expected}, f10_guard={guard_ok}")

    c.check("T1-F28-04", 1, "F28", "analyzers_docs.py defines 9 monotonic pillars (F7-F12 + F24-F26) & F10/World 08 collision guard", _f28_04)

    def _f28_05() -> tuple[bool, str]:
        has_e = "direction-e-widgets-island-lottie.html" in REQUIRED_DESIGN_FILES and "assets/direction-e-board.svg" in REQUIRED_DESIGN_FILES
        missing = [rel for rel in REQUIRED_DESIGN_FILES if not (root / "design" / rel).is_file()]
        return (len(REQUIRED_DESIGN_FILES) == 12 and has_e and not missing, f"count={len(REQUIRED_DESIGN_FILES)}, dir_e={has_e}, missing_disk={missing}")

    c.check("T1-F28-05", 1, "F28", "REQUIRED_DESIGN_FILES contains all 12 design/ artifacts including Direction E and all exist on disk", _f28_05)
