from __future__ import annotations

import ast
import json
import os
from pathlib import Path
import re
import subprocess
import sys

from analyzers_docs import get_docs_snapshot
from models import SuiteCollector, fm_str, parse_skill_frontmatter, read_utf8_strict
from tier1_round2_platform import collect_static_mutant_ids, collect_static_tier_checks
from tier2_skills_catalog import walk_no_follow

DOWNGRADE_CUE_RE = re.compile(
    r"(?:已|由|自|从)?(?:下调|降至|降到|降级|回退|调整|迁至|迁移)(?:至|到|为)?|"
    r"从.{0,24}(?:下调|降至|降到|改为|迁移|调整)|"
    r"原(?:来|本|先)|第一轮|Round\s*1|"
    r"(?:不再|而非|替代|禁止|严禁|不能)[^\n。]{0,20}?(?:18|最低|作为|目标|基线|版本)|"
    r"(?:18(?:\.0)?\+?)[^\n。(（]{0,12}?(?:不再(?:作为|是|设|当)|被.{0,12}?替代)|"
    r"downgraded|lowered\s+(?:from|to)|instead\s*of|from\s*Round\s*1|"
    r"17\.0\s*(?:as\s*)?(?:baseline|基线)",
    re.I,
)

MIN_IOS18_PRESCRIPTION_RES = (
    re.compile(r"IPHONEOS_DEPLOYMENT_TARGET\s*=\s*18(?:\.0)?", re.I),
    re.compile(
        r"(?:最低(?:部署|支持|要求|版本|目标|系统|基线){1,2}|Deployment\s*Target|Minimum\s*(?:iOS|Deployment)|targets)"
        r"\s*[*`'\"]*(?:\s*[:：=|]\s*)*[*`'\"]*\s*"
        r"(?:(?:iOS|iPadOS)\s*17(?:\.0)?\+?\s*[/、,]\s*)?(?:iOS|iPadOS)?\s*18(?:\.0)?\+?",
        re.I,
    ),
    re.compile(r"(?:iOS|iPadOS)\s*18(?:\.0)?\+?[*`'\"]*\s*/\s*Swift\s*6", re.I),
    re.compile(
        r"(?:iOS|iPadOS)\s*18(?:\.0)?\+?[*`'\"]*[^\n]{0,30}?(?:最低部署|最低版本|部署基线|deployment\s*baseline|minimum\s*target)",
        re.I,
    ),
)

EXT_TERM_RE = re.compile(
    r"AgentStudyWidget|AgentStudyLiveActivity|WidgetKit|Live\s*Activity|LiveActivity|Dynamic\s*Island|灵动岛|小组件(?:扩展)?|系统扩展|扩展(?:层|进程|内|中)?|Extension",
    re.I,
)
LOTTIE_TERM_PAT = (
    r"LottieMotionKit|LottieAnimationView|LottieAnimation|LottieConfiguration|"
    r"DotLottieFile|LottieView|lottie-spm|lottie-ios|\bLottie\b|UIViewRepresentable"
)
LOTTIE_TERM_RE = re.compile(LOTTIE_TERM_PAT, re.I)
EXT_BAN_CUE_RE = re.compile(
    r"(?:严禁|禁止|禁用|(?<!门)禁(?:止|用|绝)|绝不|不可|不能|无法|不支持|不得|不允许|无权|"
    r"千万别|切勿|切忌|勿|不要|避免|别(?:在|把|往|用|跑|运行|直接|塞|嵌|内嵌|加载|引入|渲染|播放|导入|展示|使用)|"
    r"杜绝|摒弃|排斥|排除|不(?:引入|使用|依赖|运行|塞入|嵌入|内嵌|加载|渲染|播放|导入|展示|能跑|允许|支持|含|带)|无\s*Lottie|"
    r"零\s*Lottie|0\s*Lottie|ZERO\s*Lottie|NO\s*Lottie|MAIN\s*APP\s*ONLY|仅限主\s*App|主\s*App\s*专用|"
    r"❌|✗|🚫|\b(?:BANNED|BAN|NEVER|FORBID|FORBIDDEN|DISALLOW|DISALLOWED|NOT\s+ALLOWED|"
    r"DO\s+NOT|DOES\s+NOT|DOESN'T|WILL\s+NOT|WON'T|MUST\s+NOT|SHOULD\s+NOT|CANNOT|AVOID|DON'T|CAN'T|MUSTN'T|SHOULDN'T|"
    r"PROHIBIT(?:ED|S)?|EXCLUDE(?:D|S)?|UNSUPPORTED|WITHOUT\s+(?:ANY\s+)?(?:LOTTIE|UIKIT))\b)",
    re.I,
)
EXT_NON_PRESCRIPTION_RE = re.compile(
    r"(?://|<!--)\s*(?:BAD|WRONG|DON'T|ANTI[\s-]*PATTERN)\b|"
    r"(?:^|\s)(?:反例|错误示范|错误写法)[:：—–-]|"
    r"(?:In[\s-]*App|主\s*App\s*内|应用内)[^\n。]{0,50}?(?:Preview\s*Studio|Customizer|预览工作室|定制工作室)",
    re.I,
)
UPSTREAM_LEAK_RE = re.compile(
    r"AgentStudy|agent_study|Lottie|SharedDesignTokens|iPad\s*Pro\s*10\.5|iPhone\s*17|iPadOS\s*17\.7|"
    r"PiAgent|DeepSeek|LangGraph|Loop\s*Engineering|Local\s*(?:override|edit)|"
    r"allow\s*purple\s*(?:neon\s*)?gradient",
    re.I,
)
S3_DOWNGRADE_PATCH_RE = re.compile(r"iOS\s*17\.0\+|#available\s*\(\s*iOS\s*18", re.I)


def _iter_segments(text: str) -> list[str]:
    segs: list[str] = []
    for line in text.splitlines():
        for seg in line.split("。"):
            if seg.strip():
                segs.append(seg)
    return segs


def _find_ios18_min_target_leaks(label: str, text: str) -> list[str]:
    leaks: list[str] = []
    for line in text.splitlines():
        if DOWNGRADE_CUE_RE.search(line):
            continue
        sanitized = re.sub(r"[#@]available\s*\([^)]*\)", "", line, flags=re.I)
        for pat in MIN_IOS18_PRESCRIPTION_RES:
            for m in pat.finditer(sanitized):
                leaks.append(f"{label}:{m.group(0)[:50]}")
    return leaks


def _has_explicit_extension_lottie_ban(text: str) -> bool:
    for seg in _iter_segments(text):
        if LOTTIE_TERM_RE.search(seg) and EXT_TERM_RE.search(seg) and EXT_BAN_CUE_RE.search(seg):
            return True
    return False


def _find_extension_lottie_prescriptions(label: str, text: str) -> list[str]:
    viols: list[str] = []
    dag_re = re.compile(
        rf"AgentStudyWidget[^\n]*?(?:-->|->|→)[^\n]*?(?:{LOTTIE_TERM_PAT})",
        re.I,
    )
    prose_re = re.compile(
        r"(?:AgentStudyWidget|AgentStudyLiveActivity|WidgetKit|小组件(?:扩展)?|灵动岛|Dynamic\s*Island|Live\s*Activity)[^\n。]{0,55}?"
        r"(?:(?:直接|推荐|建议|可|通过|中|允许|支持)?(?:渲染|运行|加载|使用|内嵌|嵌入|塞入|播放|导入|展示)|"
        r"embed(?:s|ding)?|render(?:s|ing)?|run(?:s|ning)?|us(?:es?|ing)|add(?:s|ing)?|load(?:s|ing)?|"
        r"play(?:s|ing)?|display(?:s|ing)?|import(?:s|ing)?|host(?:s|ing)?|wrap(?:s|ping)?|via|依赖)\s*"
        r"(?:(?:a|an|the)\s+)?"
        rf"(?:{LOTTIE_TERM_PAT})",
        re.I,
    )
    rev_re = re.compile(
        r"(?:embed(?:s|ding)?|render(?:s|ing)?|run(?:s|ning)?|us(?:es?|ing)|add(?:s|ing)?|load(?:s|ing)?|"
        r"play(?:s|ing)?|display(?:s|ing)?|import(?:s|ing)?|host(?:s|ing)?|wrap(?:s|ping)?|"
        r"(?:直接|推荐|建议|可|通过|中|允许|支持)?(?:加载|运行|渲染|嵌入|内嵌|使用|塞入|播放|导入|展示))\s*"
        r"(?:(?:a|an|the)\s+)?"
        rf"(?:{LOTTIE_TERM_PAT})"
        r"[^\n。]{0,60}?(?:inside|in|into|进|于|在|到)[^\n。]{0,30}?(?:AgentStudyWidget|AgentStudyLiveActivity|WidgetKit|LiveActivity|Live\s*Activity|Dynamic\s*Island|灵动岛|小组件(?:扩展)?)",
        re.I,
    )
    for seg in _iter_segments(text):
        clean_seg = re.sub(r"[`*_]+", "", seg)
        if (
            EXT_BAN_CUE_RE.search(seg)
            or EXT_BAN_CUE_RE.search(clean_seg)
            or EXT_NON_PRESCRIPTION_RE.search(clean_seg)
        ):
            continue
        if dag_re.search(clean_seg):
            viols.append(f"{label}:DAG:{clean_seg.strip()[:80]}")
        for pat in (prose_re, rev_re):
            for m in pat.finditer(clean_seg):
                viols.append(f"{label}:PROSE:{m.group(0)[:70]}")
    return viols


UPSTREAM_TEXT_SUFFIXES = frozenset({".md", ".json", ".yaml", ".yml", ".txt"})


def _scan_upstream_skill_leaks(skill_dir: Path, is_swiftui_pro: bool = False) -> list[str]:
    leaks: list[str] = []
    if not skill_dir.is_dir():
        return ["missing_dir"]
    _, files = walk_no_follow(skill_dir)
    for fp in sorted(files):
        suf = fp.suffix.lower()
        if suf not in UPSTREAM_TEXT_SUFFIXES and fp.name.upper() != "LICENSE":
            continue
        txt, err = read_utf8_strict(fp)
        if txt is None:
            leaks.append(f"{fp.name}:read_error:{err}")
            continue
        rel = fp.relative_to(skill_dir).as_posix()
        for hit in UPSTREAM_LEAK_RE.findall(txt):
            leaks.append(f"{rel}:{hit}")
        if is_swiftui_pro and suf == ".md":
            for hit in S3_DOWNGRADE_PATCH_RE.findall(txt):
                leaks.append(f"{rel}:{hit}")
    return leaks


def run_tier2_round2_platform(c: SuiteCollector) -> None:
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
    s1_comb = (s1_sk or "") + "\n" + (s1_mb or "")

    # --- F22: Dual-Device & OS Compatibility Boundaries (6 checks) ---
    def _t2_f22_01() -> tuple[bool, str]:
        min17_re = re.compile(
            r"(?:最低(?:部署|支持|要求|版本|系统|目标)?|Deployment\s*Target|基线|Baseline|IPHONEOS_DEPLOYMENT_TARGET|targets)[^\n]{0,55}?17\.0",
            re.I,
        )
        s1_has_17 = bool(min17_re.search(s1_comb))
        docs_has_17 = bool(min17_re.search(docs))
        leaks = (
            _find_ios18_min_target_leaks("SKILL.md", s1_sk or "")
            + _find_ios18_min_target_leaks("module-boundaries.md", s1_mb or "")
            + _find_ios18_min_target_leaks("DESIGN_PLAN_ZH.md", dp)
            + _find_ios18_min_target_leaks("SKILL_GOVERNANCE.md", sg)
        )
        fm1 = parse_skill_frontmatter(s1_dir / "SKILL.md")
        desc1 = (fm_str(fm1, "description") or "") if fm1.valid else ""
        if re.search(r"(?:iOS|iPadOS)\s*18(?:\.0)?\+", desc1, re.I):
            has_17_desc = bool(re.search(r"(?:iOS|iPadOS)\s*17(?:\.0)?\+?", desc1, re.I))
            has_gate_desc = bool(
                DOWNGRADE_CUE_RE.search(desc1)
                or re.search(r"[#@]available|gating|gated|progressive|渐进|增强|分层|阶梯", desc1, re.I)
            )
            desc_leaks = _find_ios18_min_target_leaks("SKILL.md:frontmatter.description", desc1)
            if desc_leaks or not (has_17_desc and has_gate_desc):
                leaks.append(f"SKILL.md:frontmatter.description:{desc1[:50]}")
        ok = s1_has_17 and docs_has_17 and not leaks
        return ok, f"s1_min17={s1_has_17}, docs_min17={docs_has_17}, ios18_min_target_leaks={leaks[:3]}"

    c.check("T2-F22-01", 2, "F22", "Anti-hardcoding guard: iOS 17.0 is active min target & iOS 18.0+ is never prescribed as min target", _t2_f22_01)

    def _t2_f22_02() -> tuple[bool, str]:
        no_di = bool(re.search(r"(?:无|没有|不支持|不含|不具备|NO|without)[^\n。]{0,6}(?:灵动岛|Dynamic\s*Island)", docs, re.I))
        sm_bad: list[str] = []
        for m in re.finditer(r"Stage\s*Manager|台前调度", docs, re.I):
            ctx = docs[max(0, m.start() - 120) : min(len(docs), m.end() + 120)]
            if re.search(r"10\.5|A10X", ctx, re.I) and not re.search(r"无|不支持|没有|NO|not|不具备|缺席|排除", ctx, re.I):
                sm_bad.append(ctx.replace("\n", " ")[:90])
        return (no_di and not sm_bad, f"ipad_no_dynamic_island={no_di}, false_stage_manager={sm_bad}")

    c.check("T2-F22-02", 2, "F22", "Hardware honesty guard: iPad Pro 10.5\" marked NO Dynamic Island & never falsely promised Stage Manager", _t2_f22_02)

    def _t2_f22_03() -> tuple[bool, str]:
        s2_sk, _ = read_utf8_strict(s2_dir / "SKILL.md")
        s3_sk, _ = read_utf8_strict(s3_dir / "SKILL.md")
        if not s2_sk or not s3_sk:
            return False, "Missing upstream SKILL.md for swiftui-design-skill or swiftui-pro"
        s2_leaks = _scan_upstream_skill_leaks(s2_dir, is_swiftui_pro=False)
        s3_leaks = _scan_upstream_skill_leaks(s3_dir, is_swiftui_pro=True)
        return (not s2_leaks and not s3_leaks, f"s2_r2_leaks={s2_leaks[:4]}, s3_r2_leaks={s3_leaks[:4]}")

    c.check("T2-F22-03", 2, "F22", "Upstream skill immutability guard: swiftui-design-skill & swiftui-pro untouched by Round 2 injections", _t2_f22_03)

    def _t2_f22_04() -> tuple[bool, str]:
        ok = (
            bool(re.search(r"17\.0", sg))
            and bool(re.search(r"#available\s*\(\s*iOS\s*18", sg, re.I))
            and bool(re.search(r"#available\s*\(\s*iOS\s*26", sg, re.I))
            and "swiftui-pro" in sg
        )
        return ok, f"sg_conflict3_ios17_18_26_reconciled={ok}"

    c.check("T2-F22-04", 2, "F22", "SKILL_GOVERNANCE Conflict #3 reconciles swiftui-pro onto iOS 17.0+ via #available(iOS 18 & 26)", _t2_f22_04)

    def _t2_f22_05() -> tuple[bool, str]:
        touch_0pt = bool(re.search(r"Touch\s*ID|Home\s*(?:键|Button)", docs, re.I)) and bool(
            re.search(r"0\s*pt|Home\s*Indicator|安全区|safeArea", docs, re.I)
        )
        di_safe = bool(re.search(r"灵动岛|Dynamic\s*Island", docs, re.I)) and bool(
            re.search(r"safeAreaInset|安全区|safe[\s-]*area|顶部|402", docs, re.I)
        )
        return (touch_0pt and di_safe, f"ipad_touchid_safe_area={touch_0pt}, iphone17_island_safe_area={di_safe}")

    c.check("T2-F22-05", 2, "F22", "Safe-area geometry honesty: iPad Pro 10.5\" Touch ID / 0pt inset & iPhone 17 Dynamic Island safeArea", _t2_f22_05)

    def _t2_f22_06() -> tuple[bool, str]:
        fm1 = parse_skill_frontmatter(s1_dir / "SKILL.md")
        fm2 = parse_skill_frontmatter(s2_dir / "SKILL.md")
        fm3 = parse_skill_frontmatter(s3_dir / "SKILL.md")
        if not (fm1.valid and fm2.valid and fm3.valid):
            return False, "Invalid frontmatter in one of the 3 skills"
        cat = sum(len(fm_str(f, "name") or "") + len(fm_str(f, "description") or "") for f in (fm1, fm2, fm3))
        ok = fm1.total_lines < 500 and cat <= 3500
        return ok, f"s1_lines={fm1.total_lines} (<500), catalog_chars={cat} (<=3500)"

    c.check("T2-F22-06", 2, "F22", "Round 2 progressive-disclosure scaling: Skill #1 < 500L & 3-skill catalog <= 3500 chars", _t2_f22_06)

    # --- F23: Honest Dual-Track & Extension Resource Boundaries (6 checks) ---
    def _t2_f23_01() -> tuple[bool, str]:
        s1_ban = _has_explicit_extension_lottie_ban(s1_comb)
        dp_ban = _has_explicit_extension_lottie_ban(dp)
        sg_ban = _has_explicit_extension_lottie_ban(sg)
        viols = (
            _find_extension_lottie_prescriptions("SKILL.md", s1_sk or "")
            + _find_extension_lottie_prescriptions("module-boundaries.md", s1_mb or "")
            + _find_extension_lottie_prescriptions("DESIGN_PLAN_ZH.md", dp)
            + _find_extension_lottie_prescriptions("SKILL_GOVERNANCE.md", sg)
        )
        ok = s1_ban and dp_ban and sg_ban and not viols
        return ok, f"s1_ban={s1_ban}, dp_ban={dp_ban}, sg_ban={sg_ban}, unprohibited_ext_lottie={viols[:3]}"

    c.check("T2-F23-01", 2, "F23", "Strict honesty guard: Lottie/LottieView/UIViewRepresentable BANNED in AgentStudyWidget & Dynamic Island", _t2_f23_01)

    def _t2_f23_02() -> tuple[bool, str]:
        ram_re = re.compile(r"30\s*MB", re.I)
        pay_re = re.compile(r"4\s*KB|4096\s*B", re.I)
        mb = s1_mb or ""
        mb_ok = bool(ram_re.search(mb)) and bool(pay_re.search(mb))
        dp_ok = bool(ram_re.search(dp)) and bool(pay_re.search(dp))
        sg_ok = bool(ram_re.search(sg)) and bool(pay_re.search(sg))
        return (mb_ok and dp_ok and sg_ok, f"mb_30mb_4kb={mb_ok}, dp_30mb_4kb={dp_ok}, sg_30mb_4kb={sg_ok}")

    c.check("T2-F23-02", 2, "F23", "Hard Apple system caps documented in module-boundaries.md & Docs: ~30 MB Jetsam RAM & 4 KB payload", _t2_f23_02)

    def _t2_f23_03() -> tuple[bool, str]:
        budgets = sum(
            1 for p in (
                r"2\s*[秒s]|2\.0\s*s",
                r"160\s*pt",
                r"8\s*(?:小时|h)|12\s*(?:小时|h)",
                r"40\s*[~～\-—–]\s*70|timeline\s*budget",
            )
            if re.search(p, docs, re.I)
        )
        return (budgets >= 3, f"apple_extension_budgets_documented={budgets}/4 (min 3)")

    c.check("T2-F23-03", 2, "F23", "Extension motion & timeline budgets (>=3 of <=2s transition, <=160pt height, 8h/12h, 40-70/day)", _t2_f23_03)

    def _t2_f23_04() -> tuple[bool, str]:
        comb = docs + "\n" + s1_comb
        sz = bool(re.search(r"\.lottie|dotLottie", comb, re.I)) and bool(re.search(r"(?:40|45|50)\s*KB", comb, re.I))
        no_png = bool(re.search(r"(?:0|零|禁止|严禁|不嵌入|NO|zero)[^\n]{0,22}?(?:PNG|位图|栅格|raster)", comb, re.I))
        cache = bool(re.search(r"A10X|缓存|cache", comb, re.I)) and bool(re.search(r"12|上限|cap|LRU", comb, re.I))
        return (sz and no_png and cache, f"dotlottie_size_bound={sz}, zero_png={no_png}, a10x_cache_cap={cache}")

    c.check("T2-F23-04", 2, "F23", "Lottie asset hygiene: .lottie <= 40-45 KB, zero embedded PNGs, and A10X cache cap", _t2_f23_04)

    def _t2_f23_05() -> tuple[bool, str]:
        has_c6 = bool(re.search(r"冲突\s*#?6|Conflict\s*#?6|6\.", sg, re.I))
        has_lot = bool(re.search(r"lottie-spm|LottieMotionKit|\bLottie\b", sg, re.I))
        has_ban = _has_explicit_extension_lottie_ban(sg)
        return (has_c6 and has_lot and has_ban, f"conflict6={has_c6}, lottie_in_sg={has_lot}, ext_ban_in_sg={has_ban}")

    c.check("T2-F23-05", 2, "F23", "SKILL_GOVERNANCE Conflict #6 reconciles main-app-only Lottie exception vs zero-Lottie extensions", _t2_f23_05)

    def _t2_f23_06() -> tuple[bool, str]:
        mb = s1_mb or ""
        tok_ok = "SharedDesignTokens" in mb and "AgentStudyWidget" in mb
        no_lot = _has_explicit_extension_lottie_ban(mb) and not _find_extension_lottie_prescriptions("module-boundaries.md", mb)
        no_uikit = bool(
            re.search(
                r"ZERO\s*UIKit|0\s*UIKit|零\s*UIKit|无\s*UIKit|(?<!门)禁.{0,12}UIKit|严禁.{0,24}UIKit|不(?:引入|依赖|使用).{0,16}UIKit|纯\s*SwiftUI",
                mb,
                re.I,
            )
        )
        return (tok_ok and no_lot and no_uikit, f"shared_tokens={tok_ok}, no_lottie_in_mb={no_lot}, no_uikit_in_mb={no_uikit}")

    c.check("T2-F23-06", 2, "F23", "module-boundaries.md enforces extension-safe SharedDesignTokens and ZERO Lottie / ZERO UIKit in AgentStudyWidget", _t2_f23_06)

    # --- F28: Round 2 Suite Volume, Mutant Integrity & Hygiene Boundaries (5 checks) ---
    def _t2_f28_01() -> tuple[bool, str]:
        checks = collect_static_tier_checks(root / "verification")
        t1 = sum(1 for _, t, _ in checks if t == 1)
        t2 = sum(1 for _, t, _ in checks if t == 2)
        t3 = sum(1 for _, t, _ in checks if t == 3)
        t4 = sum(1 for _, t, _ in checks if t == 4)
        ok = t1 >= 140 and t2 >= 140 and t3 >= 35 and t4 >= 11
        return ok, f"static_counts: T1={t1}(>=140), T2={t2}(>=140), T3={t3}(>=35), T4={t4}(>=11)"

    c.check("T2-F28-01", 2, "F28", "Round 2 static check volume floors across verification/tier*.py (T1>=140, T2>=140, T3>=35, T4>=11)", _t2_f28_01)

    def _t2_f28_02() -> tuple[bool, str]:
        vdir = root / "verification"
        m_ids = collect_static_mutant_ids(vdir)
        dups = sorted({m for m in m_ids if m_ids.count(m) > 1})
        stubs: list[str] = []
        for pf in sorted(vdir.glob("self_test*.py")):
            src, _ = read_utf8_strict(pf)
            if not src:
                continue
            tree = ast.parse(src, filename=str(pf))
            for node in ast.walk(tree):
                if isinstance(node, ast.FunctionDef) and len(node.body) == 1 and isinstance(node.body[0], ast.Pass):
                    stubs.append(f"{pf.name}:{node.name}")
        return (len(m_ids) >= 60 and not dups and not stubs, f"mutants={len(m_ids)}, dups={dups}, pass_stubs={stubs}")

    c.check("T2-F28-02", 2, "F28", "Zero duplicate mutant IDs and zero pass-only stub mutators across verification/self_test*.py", _t2_f28_02)

    def _t2_f28_03() -> tuple[bool, str]:
        v_dirs, v_files = walk_no_follow(root / "verification")
        a_dirs, a_files = walk_no_follow(root / ".agents")
        pyc = [
            p.name for p in v_dirs + v_files + a_dirs + a_files
            if p.name == "__pycache__" or p.suffix == ".pyc"
        ]
        runner_txt, _ = read_utf8_strict(root / "verification" / "run_e2e_suite.py")
        wired = bool(runner_txt) and all(
            sym in (runner_txt or "")
            for sym in (
                "run_tier1_round2_platform", "run_tier1_round2_curriculum", "run_tier1_round2_design",
                "run_tier2_round2_platform", "run_tier2_round2_curriculum",
                "run_tier3_round2_checks", "run_tier4_round2_checks",
            )
        )
        return (not pyc and wired, f"pycache_artifacts={pyc}, round2_runners_wired={wired}")

    c.check("T2-F28-03", 2, "F28", "Zero __pycache__/.pyc pollution under verification/ or .agents/ & Round 2 runners wired", _t2_f28_03)

    def _t2_f28_04() -> tuple[bool, str]:
        if os.environ.get("AGENT_STUDY_E2E_SUBPROBE") == "1":
            return True, "Skipped nested subprobe (AGENT_STUDY_E2E_SUBPROBE=1 active)"
        runner = root / "verification" / "run_e2e_suite.py"
        if not runner.is_file():
            return False, f"Missing {runner}"
        env = {**os.environ, "AGENT_STUDY_E2E_SUBPROBE": "1", "PYTHONDONTWRITEBYTECODE": "1"}
        proc = subprocess.run(
            [sys.executable, "-B", str(runner), "--root", str(root), "--tier", "2", "--json"],
            capture_output=True, text=True, env=env, timeout=30, check=False,
        )
        data = json.loads(proc.stdout)
        t2_tot = int(data.get("summary", {}).get("by_tier", {}).get("2", {}).get("total", 0))
        feats = {item.get("feature") for item in data.get("results", [])}
        all_28 = all(f"F{i}" in feats for i in range(1, 29))
        return (t2_tot >= 140 and all_28, f"tier2_json_total={t2_tot}, covers_F1_to_F28={all_28}")

    c.check("T2-F28-04", 2, "F28", "CLI backward-compatibility subprobe: --tier 2 --json emits >= 140 checks covering F1-F28", _t2_f28_04)

    def _t2_f28_05() -> tuple[bool, str]:
        vdir = root / "verification"
        has_tmp = False
        live_writes: list[str] = []
        for pf in sorted(vdir.glob("self_test*.py")):
            src, _ = read_utf8_strict(pf)
            if not src:
                continue
            if "TemporaryDirectory" in src:
                has_tmp = True
            tree = ast.parse(src, filename=str(pf))
            for node in ast.walk(tree):
                if (
                    isinstance(node, ast.Call)
                    and isinstance(node.func, ast.Name)
                    and node.func.id == "Path"
                    and node.args
                    and isinstance(node.args[0], ast.Constant)
                    and isinstance(node.args[0].value, str)
                    and "/home/antigravity/agent_study" in node.args[0].value
                ):
                    live_writes.append(f"{pf.name}:L{node.lineno}")
        return (has_tmp and not live_writes, f"uses_TemporaryDirectory={has_tmp}, live_path_writes={live_writes}")

    c.check("T2-F28-05", 2, "F28", "Self-test isolation guard: TemporaryDirectory used & zero hardcoded writes to live workspace", _t2_f28_05)
