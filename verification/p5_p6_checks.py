from __future__ import annotations

import json
from pathlib import Path
import plistlib
import re
from typing import Any

from models import SuiteCollector
from p1_p2_dag_isolation import audit_module_dag_and_isolation
from p1_p2_display_p3_wcag import audit_display_p3_wcag_contrast
from p1_p2_hardening_checks import audit_widget_target_symbol_closure
from p1_p2_models import BANNED_MEDICAL_COPY_RE, REQUIRED_DESIGN_26, REQUIRED_SKILLS, read_cached_text
from p1_p2_project_yml import audit_project_yml, parse_project_yml_targets, run_swift_size_gates
from p1_p2_swift_a11y_copy import audit_reduce_motion, audit_tap_targets_and_buttons
from p1_p2_swift_init import check_explicit_inits
from p1_p2_swift_lexer import SwiftFileEntry, check_balanced_delimiters, filter_entries, get_swift_entries, measure_view_bodies
from p1_p2_swift_static import audit_availability_guards, audit_paired_ios17_fallbacks
from p3_p4_checks import check_stage2_copy_and_medical, check_stage2_swift_dates_and_rules

_LOTTIE_FILES = ("LottieMotionCatalog.swift", "LottieMotionPolicy.swift", "LottieMotionView.swift", "LottieFallbackGraphicView.swift")
_LOTTIE_BUDGETS = {
    "mastery_stamp.json": 46_080, "streak_flame.json": 25_600, "shield_crystallize.json": 30_720,
    "packet_flow.json": 35_840, "clinic_diagnosis.json": 30_720,
}
_WIDGET_FAMILIES = ("systemSmall", "systemMedium", "systemLarge", "accessoryCircular", "accessoryRectangular", "accessoryInline")
_STAGE3_TESTS = (
    ("Tests/AgentStudyTests/LottieIsolationTests.swift", 350),
    ("Tests/AgentStudyTests/WidgetFirstPrinciplesBudgetTests.swift", 350),
    ("Tests/AgentStudyTests/CustomizationStudioStoreTests.swift", 350),
)
_S3_UI_PREFIXES = ("AgentStudy/LottieMotionKit/", "AgentStudy/Features/CustomizationStudio/", "AgentStudyWidget/")
_VANITY_TRIPLE = ("freezeShields", "streakDays", "completedChapters")
_IMPORT_LOTTIE_RE = re.compile(r"^\s*(?:@\w+\s+)*import\s+Lottie\b", re.M)
_IMPORT_SWIFTUI_RE = re.compile(r"^\s*(?:@\w+\s+)*import\s+SwiftUI\b", re.M)
_LOCK_HEIGHT_RE = re.compile(r"maxHeight\s*:\s*(?:CGFloat\s*\(\s*)?(?:160(?:\.0)?|WidgetStudySnapshot\.Budget\.maxLockScreenHeightPoints)\b")


def _ok(issues: list[str], msg: str) -> tuple[bool, str]:
    return (not issues, "; ".join(issues[:6]) if issues else msg)


def _missing(code: str, syms: tuple[str, ...], owner: str, boundary: bool = True) -> list[str]:
    return [f"{owner} missing {s}" for s in syms if not (re.search(rf"\b{re.escape(s)}\b", code) if boundary else s in code)]


def _has_accent_fill(node: Any) -> bool:
    if isinstance(node, dict):
        return node.get("nm") == "AccentFill" or any(_has_accent_fill(v) for v in node.values())
    return isinstance(node, list) and any(_has_accent_fill(item) for item in node)


def check_lottie_isolation_and_policy(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    kit_entries = filter_entries(entries, ("AgentStudy/LottieMotionKit/",))
    if not kit_entries:
        return False, "Missing AgentStudy/LottieMotionKit/ Swift files"
    existing = {Path(e.rel_path).name for e in kit_entries}
    issues = [f"Missing AgentStudy/LottieMotionKit/{f}" for f in _LOTTIE_FILES if f not in existing]
    for rel, e in sorted(entries.items()):
        if e.lex and not rel.startswith(("Tests/", "AgentStudy/LottieMotionKit/")) and _IMPORT_LOTTIE_RE.search(e.lex.code):
            issues.append(f"{rel} leaks forbidden 'import Lottie' outside LottieMotionKit/")

    kit_code = "\n".join(e.lex.code for e in kit_entries if e.lex)
    if not _IMPORT_LOTTIE_RE.search(kit_code):
        issues.append("LottieMotionKit/ missing 'import Lottie'")
    if "DefaultAnimationCache" not in kit_code:
        issues.append("LottieMotionKit/ missing DefaultAnimationCache budget config")
    cap_m = re.search(r"\bmaxCacheEntries\s*(?::\s*Int\s*)?=\s*(\d+)", kit_code)
    if not cap_m or not (1 <= int(cap_m.group(1)) <= 12):
        issues.append("LottieMotionKit/ missing maxCacheEntries <= 12")
    if not re.search(r"LottieConfiguration\s*\(\s*renderingEngine\s*:\s*\.coreAnimation\s*\)", kit_code):
        issues.append("LottieMotionKit/ missing LottieConfiguration(renderingEngine: .coreAnimation)")
    if ".resolve(in:" not in kit_code:
        issues.append("LottieMotionKit/ missing SwiftUI Color.resolve(in:) color binding")
    if re.search(r"\b(?:UIKit|UIColor)\b", kit_code):
        issues.append("LottieMotionKit/ forbids UIKit/UIColor")
    if not re.search(r"\baccessibilityReduceMotion\b", kit_code) or "isLowPowerModeEnabled" not in kit_code:
        issues.append("LottieMotionKit/ missing accessibilityReduceMotion + isLowPowerModeEnabled static fallback")
    if re.search(r"\bPillarID\b", kit_code):
        issues.append("LottieMotionKit/ forbids direct PillarID / Models dependency")
    dag_v, _, fw_v = audit_module_dag_and_isolation(entries)
    issues.extend(v for v in dag_v + fw_v if "LottieMotionKit" in v)
    return _ok(issues, "LottieMotionKit sole Lottie owner, coreAnimation, cache<=12, ReduceMotion/LowPower, 0 UIKit/Models")


def check_lottie_json_assets(asset_texts: dict[str, str | None]) -> tuple[bool, str]:
    issues: list[str] = []
    total_bytes = 0
    for filename, max_bytes in _LOTTIE_BUDGETS.items():
        raw = asset_texts.get(filename)
        if raw is None:
            issues.append(f"Missing AgentStudy/Resources/Lottie/{filename}")
            continue
        size = len(raw.encode("utf-8"))
        total_bytes += size
        if not (0 < size <= max_bytes):
            issues.append(f"{filename} size {size} B outside (0, {max_bytes}] B")
        if "data:image/" in raw or ";base64," in raw:
            issues.append(f"{filename} embeds forbidden base64/bitmap image")
        try:
            data = json.loads(raw)
        except json.JSONDecodeError as exc:
            issues.append(f"{filename} invalid JSON: {exc}")
            continue
        if not isinstance(data, dict):
            issues.append(f"{filename} root must be JSON object")
            continue
        v, fr, ip, op = data.get("v"), data.get("fr"), data.get("ip"), data.get("op")
        if not (isinstance(v, str) and v.strip()) or not (isinstance(fr, (int, float)) and fr > 0):
            issues.append(f"{filename} invalid 'v' or 'fr'")
        if not (isinstance(ip, (int, float)) and isinstance(op, (int, float)) and op > ip):
            issues.append(f"{filename} requires op > ip")
        layers, assets, markers = data.get("layers"), data.get("assets"), data.get("markers")
        if not isinstance(layers, list) or not layers:
            issues.append(f"{filename} missing non-empty 'layers'")
        if not isinstance(assets, list) or len(assets) != 0:
            issues.append(f"{filename} must have assets == [] (pure vector)")
        if not (isinstance(markers, list) and any(isinstance(m, dict) and m.get("cm") == "reducedMotion" for m in markers)):
            issues.append(f"{filename} missing 'reducedMotion' marker")
        if not _has_accent_fill(layers):
            issues.append(f"{filename} missing 'AccentFill' fill node")
    return _ok(issues, f"All 5 pure-vector Lottie JSON assets valid ({total_bytes} B total, 0 bitmaps, reducedMotion + AccentFill)")


def check_project_yml_lottie_mount(project_yml_text: str | None) -> tuple[bool, str]:
    if not project_yml_text:
        return False, "Missing project.yml"
    targets = parse_project_yml_targets("\n".join(ln.split("#", 1)[0] for ln in project_yml_text.splitlines()))
    app_blk, wid_blk = targets.get("AgentStudy", ""), targets.get("AgentStudyWidgetExtension", "")
    issues = [] if "AgentStudy/Resources/Lottie" in app_blk else ["project.yml AgentStudy target missing AgentStudy/Resources/Lottie mount"]
    if "AgentStudy/Resources/Lottie" in wid_blk or re.search(r"\bLottie(?:MotionKit)?\b|\bUIKit\b", wid_blk):
        issues.append("project.yml AgentStudyWidgetExtension must NEVER include Lottie/Resources/Lottie/UIKit")
    return _ok(issues, "project.yml mounts AgentStudy/Resources/Lottie in AgentStudy ONLY")


def check_widget_matrix_and_availability(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    wid_entries = filter_entries(entries, ("AgentStudyWidget/",))
    if not wid_entries:
        return False, "Missing AgentStudyWidget/ Swift files"
    code = "\n".join(e.lex.code for e in wid_entries if e.lex)
    all_strings = " ".join(s.text for e in wid_entries if e.lex for s in e.lex.strings)
    issues = _missing(code, _WIDGET_FAMILIES, "AgentStudyWidget/")
    issues.extend(_missing(code, ("compactLeading", "compactTrailing", "minimal"), "DynamicIsland"))
    if not re.search(r"\b(?:DynamicIslandExpandedRegion|expanded)\b", code):
        issues.append("DynamicIsland missing expanded region (DynamicIslandExpandedRegion)")
    if not _LOCK_HEIGHT_RE.search(code):
        issues.append("AgentStudyWidget/ missing Lock Screen <= 160pt height guard")
    if "isLuminanceReduced" not in code:
        issues.append("AgentStudyWidget/ missing isLuminanceReduced Always-On handling")
    if ".keylineTint(" not in code:
        issues.append("AgentStudyWidget/ missing .keylineTint(")
    for sym in ("ControlWidget", "StaticControlConfiguration", "ControlWidgetButton", ".widgetAccentedRenderingMode(", ".glassEffect("):
        if sym not in code:
            issues.append(f"AgentStudyWidget/ missing progressive API {sym}")
    if not ((".widgetURL(" in code or "Link(" in code) and ("agentstudy://" in all_strings or "primaryDeepLinkURL" in code)):
        issues.append("AgentStudyWidget/ missing agentstudy:// deep-link (.widgetURL / Link)")
    for e in wid_entries:
        if e.lex:
            issues.extend(f"{e.rel_path}:{ln} unguarded {api} (iOS {req})" for ln, api, req, _ in audit_availability_guards(e.lex.code))
            issues.extend(f"{e.rel_path}:{ln} {msg}" for ln, msg in audit_paired_ios17_fallbacks(e.lex.code))
    return _ok(issues, "6 Widget families, DI 4 states, <=160pt Lock Screen, iOS 18/26 guarded + iOS 17 fallback & deep-links OK")


def check_widget_first_principles_and_isolation(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    wid_entries = filter_entries(entries, ("AgentStudyWidget/",))
    if not wid_entries:
        return False, "Missing AgentStudyWidget/ Swift files"
    issues: list[str] = []
    for e in wid_entries:
        if not e.lex:
            continue
        if re.search(r"\b(?:UIKit|UIColor|Lottie|LottieMotionKit)\b", e.lex.code):
            issues.append(f"{e.rel_path} violates Track B zero UIKit/UIColor/Lottie isolation")
        if re.search(r"\bLazyVGrid\b", e.lex.code):
            issues.append(f"{e.rel_path} violates First-Principles Anti-Bloat Gate (forbids LazyVGrid KPI grid)")
    for target_name in ("DailyFlashcardWidget.swift", "QuickFocusLockScreenWidget.swift"):
        entry = entries.get(f"AgentStudyWidget/{target_name}")
        if not (entry and entry.lex):
            issues.append(f"Missing AgentStudyWidget/{target_name}")
        elif all(re.search(rf"\b{m}\b", entry.lex.code) for m in _VANITY_TRIPLE):
            issues.append(f"{entry.rel_path} piles all 3 vanity metrics ({'+'.join(_VANITY_TRIPLE)}) in Small/Medium/Lock widget")
    return _ok(issues, "First-Principles Anti-Bloat Gate & Track B zero UIKit/UIColor/Lottie verified")


def check_studio_models_and_sync(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    issues: list[str] = []
    snap = entries.get("AgentStudy/Models/WidgetSnapshotModels.swift")
    if not (snap and snap.lex):
        issues.append("Missing AgentStudy/Models/WidgetSnapshotModels.swift")
    else:
        sc = snap.lex.code
        issues.extend(_missing(sc, ("StudioPreference", "FocusActionMode", "SurfaceFinish", "Budget"), "WidgetSnapshotModels.swift"))
        for k, v in (("maxSnapshotBytes", "16_384"), ("maxActivityPayloadBytes", "2_560")):
            if not re.search(rf"{k}\s*(?::\s*Int\s*)?=\s*{v}\b", sc):
                issues.append(f"WidgetSnapshotModels.swift missing {k} = {v}")
        if not re.search(r"decodeIfPresent\s*\([^)]*forKey\s*:\s*\.studioPreference\b", sc):
            issues.append("WidgetSnapshotModels.swift missing backward-compatible decodeIfPresent for .studioPreference")

    smod = entries.get("AgentStudy/Models/StudioCustomizationModels.swift")
    if not (smod and smod.lex):
        issues.append("Missing AgentStudy/Models/StudioCustomizationModels.swift")
    else:
        if _IMPORT_SWIFTUI_RE.search(smod.lex.code):
            issues.append("StudioCustomizationModels.swift must be pure Foundation (zero SwiftUI)")
        issues.extend(_missing(smod.lex.code, ("StudioPreviewStageMode", "DynamicIslandPreviewState", "FloatingStudyCapsuleSession"), "StudioCustomizationModels.swift"))

    sync = entries.get("AgentStudy/Services/StudioPreferenceSyncService.swift")
    if not (sync and sync.lex):
        issues.append("Missing AgentStudy/Services/StudioPreferenceSyncService.swift")
    else:
        yc = sync.lex.code
        if _IMPORT_SWIFTUI_RE.search(yc):
            issues.append("StudioPreferenceSyncService.swift forbids import SwiftUI")
        issues.extend(_missing(yc, ("StudioPreferenceSyncService", "startOrUpdateLiveActivity"), "StudioPreferenceSyncService.swift"))
        if not re.search(r"2_560|maxActivityPayloadBytes", yc):
            issues.append("StudioPreferenceSyncService.swift missing <= 2_560 ActivityKit payload cap enforcement")
    return _ok(issues, "StudioPreference + Budget + StudioCustomizationModels (pure Foundation) + StudioPreferenceSyncService OK")


def check_studio_views_and_pad_capsule(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    issues: list[str] = []
    store = entries.get("AgentStudy/Features/CustomizationStudio/CustomizationStudioStore.swift")
    if not (store and store.lex):
        issues.append("Missing CustomizationStudioStore.swift")
    elif not ("@MainActor" in store.lex.code and "@Observable" in store.lex.code and re.search(r"\bpublic\s+final\s+class\s+CustomizationStudioStore\b", store.lex.code)):
        issues.append("CustomizationStudioStore must be @MainActor @Observable public final class")

    screen = entries.get("AgentStudy/Features/CustomizationStudio/CustomizationStudioScreenView.swift")
    studio_code = "\n".join(e.lex.code for e in filter_entries(entries, ("AgentStudy/Features/CustomizationStudio/",)) if e.lex)
    if not (screen and screen.lex):
        issues.append("Missing CustomizationStudioScreenView.swift")
    else:
        c = screen.lex.code
        for tok, msg in (
            (".adaptiveBottomActionBar", "CustomizationStudioScreenView missing .adaptiveBottomActionBar Single Visual Focus CTA"),
            (".sheet(", "CustomizationStudioScreenView missing .sheet( progressive disclosure"),
        ):
            if tok not in c:
                issues.append(msg)
        if "LottieMotionView" not in studio_code:
            issues.append("Features/CustomizationStudio/ must consume LottieMotionView")
        if _IMPORT_LOTTIE_RE.search(studio_code):
            issues.append("Features/CustomizationStudio/ forbids direct 'import Lottie'")

    cap = entries.get("AgentStudy/Features/CustomizationStudio/FloatingStudyCapsuleView.swift")
    if not (cap and cap.lex):
        issues.append("Missing FloatingStudyCapsuleView.swift")
    else:
        c = cap.lex.code
        if ".adaptiveFloatingChrome" not in c:
            issues.append("FloatingStudyCapsuleView missing .adaptiveFloatingChrome")
        if not re.search(r"\baccessibilityReduceMotion\b|\breduceMotion\b", c):
            issues.append("FloatingStudyCapsuleView missing accessibilityReduceMotion fallback")
        if "UIDevice.current" in c:
            issues.append("FloatingStudyCapsuleView forbids UIDevice.current")
        if re.search(r"\.\s*padding\s*\(\s*\.bottom\s*,\s*34\b", c):
            issues.append("FloatingStudyCapsuleView forbids hardcoded .padding(.bottom, 34)")
    return _ok(issues, "CustomizationStudioStore + Single-Focus ScreenView + iPadOS FloatingStudyCapsuleView OK")


def check_wave2_app_wiring(entries: dict[str, SwiftFileEntry], info_plist_bytes: bytes | None) -> tuple[bool, str]:
    issues: list[str] = []
    router = entries.get("AgentStudy/App/AppDestinationRouterView.swift")
    if not (router and router.lex and ".customizationStudio" in router.lex.code and "CustomizationStudioScreenView" in router.lex.code):
        issues.append("AppDestinationRouterView.swift must route .customizationStudio to CustomizationStudioScreenView")
    for sh in ("AgentStudy/App/RegularSplitShellView.swift", "AgentStudy/App/CommandPaletteSheetView.swift", "AgentStudy/App/AgentStudyApp.swift"):
        e = entries.get(sh)
        if not (e and e.lex and ".customizationStudio" in e.lex.code):
            issues.append(f"{sh} missing .customizationStudio entry")
    root_v = entries.get("AgentStudy/App/RootAdaptiveShellView.swift")
    if not (root_v and root_v.lex and "FloatingStudyCapsuleView" in root_v.lex.code and ".onOpenURL" in root_v.lex.code):
        issues.append("RootAdaptiveShellView.swift must mount FloatingStudyCapsuleView & .onOpenURL")
    route = entries.get("AgentStudy/Models/AppRoute.swift")
    if not (route and route.lex and re.search(r"\benum\s+AppDeepLink\b", route.lex.code) and re.search(r"\bfunc\s+parse\s*\(\s*_", route.lex.code)):
        issues.append("AppRoute.swift must define AppDeepLink.parse(_:)")
    store = entries.get("AgentStudy/Models/AppStateStore.swift")
    if not (store and store.lex):
        issues.append("Missing AppStateStore.swift")
    else:
        if store.line_count > 400:
            issues.append(f"AppStateStore.swift is {store.line_count}L (> 400L)")
        if "handleDeepLink(" not in store.lex.code:
            issues.append("AppStateStore.swift missing handleDeepLink(_:)")
    if info_plist_bytes is None:
        issues.append("Missing AgentStudy/Info.plist")
    else:
        try:
            url_types = plistlib.loads(info_plist_bytes).get("CFBundleURLTypes", [])
            schemes = [s for it in (url_types if isinstance(url_types, list) else []) if isinstance(it, dict) for s in (it.get("CFBundleURLSchemes") or [])]
            if "agentstudy" not in schemes:
                issues.append("AgentStudy/Info.plist CFBundleURLTypes missing 'agentstudy' scheme")
        except Exception as exc:
            issues.append(f"AgentStudy/Info.plist invalid XML: {exc}")
    return _ok(issues, "Wave 2 App wiring, FloatingStudyCapsuleView, .onOpenURL, agentstudy:// Info.plist & AppStateStore <=400L OK")


def run_p5_p6_checks(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)
    collector.check("S3-LT-01", 3, "P5-Lottie", "LottieMotionKit sole Lottie owner, coreAnimation, cache<=12, ReduceMotion/LowPower, 0 UIKit/Models", lambda: check_lottie_isolation_and_policy(entries))
    collector.check(
        "S3-LT-02", 3, "P5-Lottie", "5 pure-vector Lottie JSON assets valid, within byte budgets, reducedMotion + AccentFill",
        lambda: check_lottie_json_assets({n: read_cached_text(collector, collector.root / "AgentStudy/Resources/Lottie" / n)[0] for n in _LOTTIE_BUDGETS}),
    )
    collector.check(
        "S3-LT-03", 3, "P5-Lottie", "project.yml mounts AgentStudy/Resources/Lottie in AgentStudy ONLY",
        lambda: check_project_yml_lottie_mount(read_cached_text(collector, collector.root / "project.yml")[0]),
    )
    collector.check("S3-WD-01", 3, "P5-Widget", "6 Widget families, DI 4 states, <=160pt Lock Screen, iOS 18/26 guarded & deep-links", lambda: check_widget_matrix_and_availability(entries))
    collector.check("S3-WD-02", 3, "P5-Widget", "First-Principles Anti-Bloat Gate & Track B zero UIKit/UIColor/Lottie", lambda: check_widget_first_principles_and_isolation(entries))
    collector.check("S3-ST-01", 3, "P6-Studio", "StudioPreference, Budget, StudioCustomizationModels (pure Foundation) & SyncService <=2.5KB", lambda: check_studio_models_and_sync(entries))
    collector.check("S3-ST-02", 3, "P6-Studio", "CustomizationStudioStore, Single-Focus ScreenView & iPadOS FloatingStudyCapsuleView", lambda: check_studio_views_and_pad_capsule(entries))

    def s3_st_03() -> tuple[bool, str]:
        p = collector.root / "AgentStudy/Info.plist"
        return check_wave2_app_wiring(entries, p.read_bytes() if p.is_file() else None)

    def s3_st_04() -> tuple[bool, str]:
        tap_i, icon_i = audit_tap_targets_and_buttons(entries, _S3_UI_PREFIXES)
        return _ok(audit_reduce_motion(entries, _S3_UI_PREFIXES) + tap_i + icon_i, "Stage 3 UI Reduce Motion, tap targets & accessible Buttons OK")

    def s3_hr_01() -> tuple[bool, str]:
        sg = run_swift_size_gates(collector)
        issues = ([] if sg.script_exists else ["Missing check_swift_sizes.py"])
        if sg.strict_500_rc != 0:
            issues.append(f"--strict-all failed: {sg.strict_500_out.strip()[:120]}")
        if sg.diff_rc != 0:
            issues.append(f"--diff failed: {sg.diff_out.strip()[:120]}")
        issues.extend(f"{r} ({e.line_count}L > 500L)" for r, e in sorted(entries.items()) if e.line_count > 500)
        return _ok(issues, f"check_swift_sizes.py --strict-all & --diff passed ({len(entries)} Swift files <=500L)")

    def s3_hr_02() -> tuple[bool, str]:
        issues: list[str] = []
        for rel, e in sorted(entries.items()):
            if not e.lex:
                issues.append(f"{rel}: {e.read_error}")
                continue
            issues.extend(f"{rel}:{le.line} {le.message}" for le in e.lex.errors)
            if bal := check_balanced_delimiters(e.lex.code):
                issues.append(f"{rel}: {bal}")
            if not rel.startswith("Tests/"):
                issues.extend(f"{rel}:{s}-{en} var body {sp}L (>80L)" for s, en, sp in measure_view_bodies(e.lex.code) if sp > 80)
                issues.extend(f"{rel}:{ln} {msg}" for ln, msg in check_explicit_inits(e.lex.code))
        return _ok(issues, f"All {len(entries)} Swift files balanced, var body <=80L & explicit init OK")

    def s3_hr_04() -> tuple[bool, str]:
        issues = audit_display_p3_wcag_contrast(collector.root, entries)
        for e in filter_entries(entries, _S3_UI_PREFIXES):
            if e.lex and "accentTerracotta" in e.lex.code:
                lines = e.lex.code.splitlines()
                if any(
                    re.search(r"\.\s*foregroundStyle\s*\([^)]*(?:Color\s*)?\.white\b", lines[j])
                    for i, ln in enumerate(lines) if "accentTerracotta" in ln
                    for j in range(max(0, i - 10), min(len(lines), i + 11))
                ):
                    issues.append(f"{e.rel_path} pairs accentTerracotta with static white foreground")
        return _ok(issues, "Display P3 WCAG 2.1 contrast & Terracotta foreground guard passed")

    def s3_hr_05() -> tuple[bool, str]:
        dag_v, wid_v, fw_v = audit_module_dag_and_isolation(entries)
        copy_ok, copy_msg = check_stage2_copy_and_medical(entries)
        issues = ([] if copy_ok else [copy_msg]) + list(audit_project_yml(collector).issues)
        issues.extend(audit_widget_target_symbol_closure(collector, entries) + dag_v + wid_v + fw_v)
        return _ok(issues, "Zero medical/mock copy, DAG acyclic, project.yml & Track B symbol closure OK")

    def s3_hr_06() -> tuple[bool, str]:
        issues: list[str] = []
        for rel, max_l in _STAGE3_TESTS:
            e = entries.get(rel)
            if not (e and e.lex):
                issues.append(f"Missing {rel}")
                continue
            if e.line_count > max_l:
                issues.append(f"{rel} is {e.line_count}L (> {max_l}L)")
            tests_n = len(re.findall(r"\bfunc\s+test[A-Z]\w*\s*\(", e.lex.code))
            asserts_n = len(re.findall(r"\bXCT(?:Assert\w*|Unwrap)\s*\(", e.lex.code))
            if tests_n < 5 or asserts_n < 15 or "XCTSkip" in e.lex.code:
                issues.append(f"{rel} fails substantive test gate (tests={tests_n}>=5, asserts={asserts_n}>=15, 0 XCTSkip)")
            if re.search(r"\bDate\s*\(\s*\)", e.lex.code):
                issues.append(f"{rel} contains forbidden legacy Date()")
            for s in e.lex.strings:
                if BANNED_MEDICAL_COPY_RE.search(s.text) or re.search(r"\bmock\b", s.text, re.I):
                    issues.append(f"{rel}:{s.start_line} forbidden medical/mock string literal")
        issues.extend(f"Missing Plan B design asset: {p}" for p in REQUIRED_DESIGN_26 if not (collector.root / p).is_file())
        issues.extend(f"Missing skill {sk}" for sk in REQUIRED_SKILLS if not (collector.root / ".agents/skills" / sk / "SKILL.md").is_file())
        return _ok(issues, "All 3 Stage 3 XCTest suites substantive (<=350L, >=5 tests, >=15 asserts, 0 XCTSkip/Date()/mock) & Plan B intact")

    collector.check("S3-ST-03", 3, "P6-App", "Wave 2 App wiring, FloatingCapsule, .onOpenURL, Info.plist agentstudy:// & AppStateStore <=400L", s3_st_03)
    collector.check("S3-ST-04", 3, "P6-A11y", "Stage 3 UI Reduce Motion, zero .onTapGesture & accessible Buttons", s3_st_04)
    collector.check("S3-HR-01", 3, "HR", "check_swift_sizes.py --strict-all (<=500L) & --diff", s3_hr_01)
    collector.check("S3-HR-02", 3, "HR", "Balanced Swift lexing, var body <=80L & explicit init(", s3_hr_02)
    collector.check("S3-HR-03", 3, "HR", "Swift 6 SW-01..32, #available(18/26), GAP-01/03/05 & zero Date() repo-wide", lambda: check_stage2_swift_dates_and_rules(entries))
    collector.check("S3-HR-04", 3, "HR", "Display P3 WCAG 2.1 contrast & Terracotta foreground guard", s3_hr_04)
    collector.check("S3-HR-05", 3, "HR", "Zero medical/mock copy, DAG, project.yml & Track B symbol closure", s3_hr_05)
    collector.check("S3-HR-06", 3, "HR", "All 3 Stage 3 XCTest suites substantive & Plan B design/skills intact", s3_hr_06)
