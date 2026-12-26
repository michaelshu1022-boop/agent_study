from __future__ import annotations

import json
from pathlib import Path
import re

from models import SuiteCollector
from p1_p2_dag_isolation import audit_module_dag_and_isolation
from p1_p2_display_p3_wcag import audit_display_p3_wcag_contrast
from p1_p2_hardening_checks import (
    audit_retired_routes_ax5_and_dates, audit_style_struct_property_wrappers,
    audit_swift6_concurrency_and_count_where, audit_widget_target_symbol_closure,
)
from p1_p2_json_analyzer import analyze_curriculum
from p1_p2_models import (
    BANNED_CHINESE_COPY, BANNED_MEDICAL_COPY_RE, FLASHCARDS_MAX_BYTES,
    REQUIRED_DESIGN_26, REQUIRED_SKILLS, WORLD_SPECS, read_cached_text,
)
from p1_p2_project_yml import audit_project_yml, run_swift_size_gates
from p1_p2_swift_a11y_copy import (
    audit_anti_slop, audit_heart_penalty_ban, audit_reduce_motion,
    audit_swift_copy_quality, audit_tap_targets_and_buttons,
)
from p1_p2_swift_init import check_explicit_inits
from p1_p2_swift_lexer import (
    SwiftFileEntry, check_balanced_delimiters, filter_entries, get_swift_entries, measure_view_bodies,
)
from p1_p2_swift_static import audit_availability_guards, audit_paired_ios17_fallbacks, audit_swiftui_pro_rules

_PARADIGM_CASES = ("routerWorkflow", "copilot", "autopilot", "orchestratorWorker", "swarm")
_PARADIGM_LABELS = ("Swarm", "Copilot", "Autopilot", "Orchestrator", "Router")
_SIX_LABS = ("toxicSchemaAuditor", "packetCapsuleAssembler", "a2aTaskLifecycle", "harnessTraceScrubber", "agentParadigmLab", "incidentReplayDesk")
_S2_UI = ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/", "AgentStudy/Features/ReviewDesk/", "AgentStudy/Features/CareerArena/")
_FLASHCARD_KEYS = frozenset({"id", "pillar", "chapterCode", "prompt", "takeaway", "protocolHint"})
_TIMER_BAN_RE = re.compile(r"\bTimer\s*\.\s*(?:publish|scheduledTimer)\b|\.\s*repeatForever\s*\(|\bTask\s*\.\s*sleep\s*\(\s*nanoseconds\s*:")
_NON_MAINACTOR_CB_RE = re.compile(r"@escaping\b(?![^(\n]*@MainActor\b)[^(\n]*\([^)\n]*\)\s*->\s*Void\b|:\s*\(\s*\([^)\n]*\)\s*->\s*Void\s*\)\?")
_STAGE2_TESTS = (("Tests/AgentStudyTests/FSRSSchedulerTests.swift", 380), ("Tests/AgentStudyTests/AgentParadigmLabTests.swift", 360), ("Tests/AgentStudyTests/CareerArenaTests.swift", 360))


def _ok(issues: list[str], msg: str) -> tuple[bool, str]:
    return (not issues, "; ".join(issues[:6]) if issues else msg)


def _joined_code(entries: dict[str, SwiftFileEntry], prefix: str) -> str:
    return "\n".join(e.lex.code for e in filter_entries(entries, (prefix,)) if e.lex)


def _missing(code: str, syms: tuple[str, ...], owner: str, boundary: bool = True) -> list[str]:
    return [f"{owner} missing {s}" for s in syms if not (re.search(rf"\b{re.escape(s)}\b", code) if boundary else s in code)]


def check_paradigm_enum_coverage(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    target = entries.get("AgentStudy/InteractiveLabs/AgentParadigmSimModels.swift") or next(
        (e for e in filter_entries(entries, ("AgentStudy/InteractiveLabs/",)) if e.lex and "enum AgentParadigmKind" in e.lex.code), None
    )
    if not (target and target.lex):
        return False, "Missing AgentStudy/InteractiveLabs/AgentParadigmSimModels.swift"
    code = target.lex.code
    issues = [] if re.search(r"\benum\s+AgentParadigmKind\b", code) else ["Missing enum AgentParadigmKind"]
    issues.extend(_missing(code, _PARADIGM_CASES, "AgentParadigmKind"))
    blob = " ".join(s.text for s in target.lex.strings).lower()
    issues.extend(f"AgentParadigmKind metadata missing '{lbl}'" for lbl in _PARADIGM_LABELS if lbl.lower() not in blob)
    return _ok(issues, "AgentParadigmKind covers all 5 paradigms & metadata")


def check_review_desk_3d_a11y(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    rd_entries = filter_entries(entries, ("AgentStudy/Features/ReviewDesk/",))
    if not rd_entries:
        return False, "Missing AgentStudy/Features/ReviewDesk/ Swift files"
    existing = {Path(e.rel_path).name for e in rd_entries}
    issues = [f"Missing Features/ReviewDesk/{r}" for r in ("ReviewDeskStore.swift", "Flashcard3DStageView.swift", "ReviewDeskSettingsSheetView.swift", "ReviewDeskScreenView.swift") if r not in existing]
    rot_found, space_found = False, False
    for e in rd_entries:
        if not e.lex:
            continue
        if ".rotation3DEffect" in e.lex.code:
            rot_found = True
            if not re.search(r"\baccessibilityReduceMotion\b|\breduceMotion\b", e.lex.code):
                issues.append(f"{e.rel_path} uses .rotation3DEffect without accessibilityReduceMotion fallback")
        if re.search(r"\.\s*keyboardShortcut\s*\(\s*\.space\b", e.lex.code):
            space_found = True
    if not rot_found:
        issues.append("Features/ReviewDesk/ missing .rotation3DEffect 3D flip")
    if not space_found:
        issues.append("Features/ReviewDesk/ missing .keyboardShortcut(.space)")
    screen = entries.get("AgentStudy/Features/ReviewDesk/ReviewDeskScreenView.swift")
    if screen and screen.lex and ".sheet(" not in screen.lex.code:
        issues.append("ReviewDeskScreenView missing .sheet( progressive disclosure (Single Visual Focus)")
    return _ok(issues, "ReviewDesk 3D flip + Reduce Motion + Space shortcut + Sheet focus OK")


def check_flashcards_stage2(raw_text: str | None, valid_pairs: set[str] | None = None) -> tuple[bool, str]:
    if raw_text is None:
        return False, "Missing AgentStudy/Resources/Curriculum/flashcards.json"
    byte_len = len(raw_text.encode("utf-8"))
    issues = [f"flashcards.json size {byte_len} B > {FLASHCARDS_MAX_BYTES} B"] if byte_len > FLASHCARDS_MAX_BYTES else []
    try:
        data = json.loads(raw_text)
    except json.JSONDecodeError as exc:
        return False, f"Invalid JSON in flashcards.json: {exc}"
    if not isinstance(data, list):
        return False, "flashcards.json must be a JSON array"
    if len(data) < 24:
        issues.append(f"flashcards.json has {len(data)} cards (< 24)")
    seen_ids, pillars, harness_code, corpus = set(), set(), None, []
    for idx, item in enumerate(data):
        if not isinstance(item, dict):
            issues.append(f"flashcards[{idx}] not dict")
            continue
        if set(item.keys()) != _FLASHCARD_KEYS or any(not isinstance(item.get(k), str) or not item[k].strip() for k in _FLASHCARD_KEYS):
            issues.append(f"flashcards[{idx}] must have exact 6 non-empty string keys")
        fid, pil, code = str(item.get("id", "")), str(item.get("pillar", "")), str(item.get("chapterCode", ""))
        if not fid or fid in seen_ids:
            issues.append(f"Duplicate/empty flashcard id {fid!r}")
        seen_ids.add(fid)
        pillars.add(pil)
        if fid == "fc-harness-loop":
            harness_code = code
        if valid_pairs is not None and f"{pil}|{code}" not in valid_pairs:
            issues.append(f"{fid} invalid manifest pair ({pil}, {code})")
        corpus.append(f"{fid} {item.get('prompt', '')} {item.get('takeaway', '')} {item.get('protocolHint', '')}")
    missing_p = sorted({w.pillar for w in WORLD_SPECS} - pillars)
    if missing_p:
        issues.append(f"flashcards.json missing worlds: {missing_p}")
    if harness_code != "4.4":
        issues.append(f"fc-harness-loop chapterCode={harness_code!r} (expected '4.4')")
    blob = " ".join(corpus).lower()
    issues.extend(f"flashcards.json missing '{t}' paradigm coverage" for t in ("swarm", "copilot") if t not in blob)
    return _ok(issues, f"{len(data)} cards, {byte_len} B, 9 worlds, Swarm+Copilot OK")


def check_radar_canvas_hygiene(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    radar = entries.get("AgentStudy/Features/CareerArena/CompetencyRadarCanvasView.swift")
    if not (radar and radar.lex):
        return False, "Missing AgentStudy/Features/CareerArena/CompetencyRadarCanvasView.swift"
    c = radar.lex.code
    rules = (
        (r"\bCanvas\s*\{", True, "CompetencyRadarCanvasView must use pure SwiftUI Canvas"),
        (r"\bPath\b", True, "CompetencyRadarCanvasView must draw polygon via Path"),
        (r"\.accessibility(?:Label|Value|Element|Representation)\s*\(", True, "CompetencyRadarCanvasView missing VoiceOver summary"),
        (r"\bGeometryReader\b", False, "CompetencyRadarCanvasView forbids GeometryReader"),
        (r"\bUIScreen\s*\.\s*main\b", False, "CompetencyRadarCanvasView forbids UIScreen.main"),
    )
    issues = [msg for pat, req, msg in rules if bool(re.search(pat, c)) != req]
    issues.extend(audit_anti_slop({radar.rel_path: radar}, ("AgentStudy/",))["pure_black"])
    return _ok(issues, "CompetencyRadarCanvasView pure Canvas+Path+VoiceOver, 0 GeometryReader/#000000")


def check_stage2_swift_dates_and_rules(entries: dict[str, SwiftFileEntry]) -> tuple[bool, str]:
    issues: list[str] = []
    for rel, e in sorted(entries.items()):
        if not e.lex or rel.startswith("Tests/"):
            continue
        code = e.lex.code
        issues.extend(f"{rel}:{ln} [{rid}] {msg}" for rid, ln, msg in audit_swiftui_pro_rules(rel, e.src or "", e.lex))
        issues.extend(f"{rel}:{ln} unguarded {api} (iOS {req})" for ln, api, req, _ in audit_availability_guards(code))
        issues.extend(f"{rel}:{ln} {msg}" for ln, msg in audit_paired_ios17_fallbacks(code))
        for m in re.finditer(r"\bImage\s*\(\s*systemName\s*:[^)]*\)", code):
            tail = code[m.end() : m.end() + 360].split("}", 1)[0]
            if re.search(r"\.\s*frame\s*\(\s*width\s*:\s*SharedDesignTokens\.minimumTapTarget\b", tail) and ".resizable()" not in tail:
                issues.append(f"{rel}:{code.count(chr(10), 0, m.start()) + 1} rigid .frame(width: minimumTapTarget) on Image(systemName:) without .resizable()")
        if rel.startswith(_S2_UI):
            issues.extend(f"{rel}:{code.count(chr(10), 0, m.start()) + 1} non-@MainActor escaping View callback" for m in _NON_MAINACTOR_CB_RE.finditer(code))
    issues.extend(audit_style_struct_property_wrappers(entries))
    issues.extend(audit_swift6_concurrency_and_count_where(entries))
    issues.extend(audit_retired_routes_ax5_and_dates(entries))
    return _ok(issues, "SW-01..32, #available(18/26), GAP-01/03/05, @MainActor callbacks & zero Date() OK")


def check_stage2_copy_and_medical(entries: dict[str, SwiftFileEntry], json_copy_errors: list[str] | None = None) -> tuple[bool, str]:
    issues = audit_swift_copy_quality(entries, ("AgentStudy/", "AgentStudyWidget/"))
    for e in filter_entries(entries, ("Tests/AgentStudyTests/",)):
        if not e.lex:
            continue
        for s in e.lex.strings:
            if m := BANNED_MEDICAL_COPY_RE.search(s.text):
                issues.append(f"{e.rel_path}:{s.start_line} medical term {m.group(0)!r}")
            if re.search(r"\bmock\b", s.text, re.I):
                issues.append(f"{e.rel_path}:{s.start_line} banned 'mock' literal")
            issues.extend(f"{e.rel_path}:{s.start_line} banned cliché {t!r}" for t in BANNED_CHINESE_COPY if t in s.text)
    if json_copy_errors:
        issues.extend(json_copy_errors)
    return _ok(issues, "Zero medical terms, zero banned clichés, zero 'mock' literals across Swift & JSON")


def run_p3_p4_checks(collector: SuiteCollector) -> None:
    entries, curr = get_swift_entries(collector), analyze_curriculum(collector)

    # --- P3 Labs & Agent Paradigm Lab (S2-P3-01..06) ---
    collector.check("S2-P3-01", 2, "P3", "AgentParadigmKind covers all 5 paradigms & Chinese metadata", lambda: check_paradigm_enum_coverage(entries))

    def s2_p3_02() -> tuple[bool, str]:
        lab = _joined_code(entries, "AgentStudy/InteractiveLabs/")
        if not lab:
            return False, "No files found under AgentStudy/InteractiveLabs/"
        issues = [f"Missing Sendable {eng}" for eng in ("AgentParadigmEngine", "ProductionFrameworkGuardEngine", "IncidentReplayEngine") if not re.search(rf"\b(?:struct|enum)\s+{eng}\b[^{{]*\bSendable\b", lab)]
        issues.extend(_missing(lab, ("evaluateSelection", "simulateSwarmHandoff", "simulateCopilotTurn", "validateLangGraphInterruptReplay", "validateDeepSeekToolReplay", "tickets"), "InteractiveLabs/"))
        issues.extend(f"{e.rel_path} leaks AppStateStore" for e in filter_entries(entries, ("AgentStudy/InteractiveLabs/",)) if e.lex and re.search(r"\bAppStateStore\b", e.lex.code))
        return _ok(issues, "All 3 P3 Sendable engines present, zero AppStateStore leaks")

    def s2_p3_03() -> tuple[bool, str]:
        issues = _missing(_joined_code(entries, "AgentStudy/InteractiveLabs/"), _SIX_LABS, "PracticeLabKind")
        host = entries.get("AgentStudy/Features/PracticeLab/PracticeArenaHostView.swift")
        if not (host and host.lex):
            issues.append("Missing PracticeArenaHostView.swift")
        else:
            issues.extend(f"PracticeArenaHostView missing .{c}" for c in _SIX_LABS if f".{c}" not in host.lex.code)
            if ".sheet(" not in host.lex.code:
                issues.append("PracticeArenaHostView missing .sheet( progressive disclosure")
            if "switch " not in host.lex.code:
                issues.append("PracticeArenaHostView must switch single active lab")
        if "AgentStudy/Features/PracticeLab/PracticeLabPickerSheetView.swift" not in entries:
            issues.append("Missing PracticeLabPickerSheetView.swift")
        return _ok(issues, "All 6 labs mounted via single-focus switch + PracticeLabPickerSheetView")

    def s2_p3_04() -> tuple[bool, str]:
        issues = audit_heart_penalty_ban(entries, ("AgentStudy/", "AgentStudyWidget/"))
        issues.extend(
            f"{e.rel_path}:{e.lex.code.count(chr(10), 0, m.start()) + 1} banned timer/sleep"
            for e in filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/")) if e.lex for m in _TIMER_BAN_RE.finditer(e.lex.code)
        )
        return _ok(issues, "Zero heart penalties & zero Timer/.repeatForever/Task.sleep(nanoseconds:)")

    def s2_p3_05() -> tuple[bool, str]:
        issues = [f"Missing {r}" for r in ("AgentStudy/InteractiveLabs/AgentParadigmLabView.swift", "AgentStudy/InteractiveLabs/IncidentReplayLabView.swift") if r not in entries]
        pfx = ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/")
        tap_i, icon_i = audit_tap_targets_and_buttons(entries, pfx)
        return _ok(issues + audit_reduce_motion(entries, pfx) + tap_i + icon_i, "P3 lab views present with Reduce Motion & native accessible Buttons")

    def s2_p3_06() -> tuple[bool, str]:
        text, err = read_cached_text(collector, collector.root / "docs" / "DESIGN_PLAN_ZH.md")
        if text is None:
            return False, err or "Missing docs/DESIGN_PLAN_ZH.md"
        issues = [f"DESIGN_PLAN_ZH.md missing '{p}'" for p in _PARADIGM_LABELS if p.lower() not in text.lower()]
        fences = sum(1 for ln in text.splitlines() if ln.strip().startswith("```"))
        if fences % 2 != 0:
            issues.append(f"Unbalanced code fences ({fences})")
        if re.search(r"\b(?:TODO|FIXME|TBD)\b|待补充", text):
            issues.append("Contains TODO/FIXME/TBD/待补充")
        return _ok(issues, f"DESIGN_PLAN_ZH.md covers 5 paradigms, {fences // 2} balanced fences, 0 TODO")

    collector.check("S2-P3-02", 2, "P3", "P3 Sendable engines & zero AppStateStore in InteractiveLabs/", s2_p3_02)
    collector.check("S2-P3-03", 2, "P3", "PracticeLabKind (6 labs) & single-focus PracticeArenaHostView sheet disclosure", s2_p3_03)
    collector.check("S2-P3-04", 2, "P3", "Zero heart penalties & zero Timer/.repeatForever/Task.sleep(nanoseconds:)", s2_p3_04)
    collector.check("S2-P3-05", 2, "P3", "AgentParadigmLabView & IncidentReplayLabView a11y + Reduce Motion", s2_p3_05)
    collector.check("S2-P3-06", 2, "P3", "docs/DESIGN_PLAN_ZH.md 5 paradigms, balanced code fences, zero TODO", s2_p3_06)

    # --- P4 FSRS & Review Desk (S2-P4-01..07) ---
    def s2_p4_01() -> tuple[bool, str]:
        fmod, fsvc = entries.get("AgentStudy/Models/FSRSModels.swift"), entries.get("AgentStudy/Services/FSRSSchedulerService.swift")
        issues: list[str] = []
        if not (fmod and fmod.lex):
            issues.append("Missing FSRSModels.swift")
        else:
            mc = fmod.lex.code
            issues.extend(_missing(mc, ("FSRSReviewRating", "again10m", "good3d", "easy14d", "FSRSCardState", "DailyReviewLedger", "FSRSShieldOutcome"), "FSRSModels.swift"))
            for k, v in (("maxDailyFlashcards", 5), ("maxDailyDrills", 1)):
                if not re.search(rf"{k}\s*(?::\s*Int\s*)?=\s*{v}\b", mc):
                    issues.append(f"DailyReviewLedger missing {k} = {v}")
        if not (fsvc and fsvc.lex):
            issues.append("Missing FSRSSchedulerService.swift")
        else:
            sc = fsvc.lex.code
            if not re.search(r"\b(?:struct|actor|final\s+class)\s+FSRSSchedulerService\b[^{]*\bSendable\b", sc):
                issues.append("FSRSSchedulerService must conform to Sendable")
            if not re.search(r"\[\s*1\s*,\s*3\s*,\s*7\s*,\s*21\s*,\s*60\s*\]", sc):
                issues.append("FSRSSchedulerService missing [1, 3, 7, 21, 60] ladder")
            issues.extend(_missing(sc, ("schedule(", "buildDailyQueue(", "dueCount(", "evaluateShieldProtection("), "FSRSSchedulerService", False))
        return _ok(issues, "FSRS [1,3,7,21,60] ladder, 3 ratings, 5+1 cap & freeze-shield OK")

    def s2_p4_02() -> tuple[bool, str]:
        snap, store = entries.get("AgentStudy/Models/StudyProgressSnapshot.swift"), entries.get("AgentStudy/Models/AppStateStore.swift")
        issues: list[str] = []
        if not (snap and snap.lex):
            issues.append("Missing StudyProgressSnapshot.swift")
        else:
            if not re.search(r"currentSchemaVersion\s*(?::\s*Int\s*)?=\s*1\b", snap.lex.code):
                issues.append("currentSchemaVersion must stay 1")
            issues.extend(f"StudyProgressSnapshot missing decodeIfPresent .{f}" for f in ("fsrsCardStates", "dailyReviewLedger", "weekendShieldSnooze", "careerSelfAuditIDs") if not re.search(rf"decodeIfPresent\s*\([^)]*forKey\s*:\s*\.{f}\b", snap.lex.code))
        if not (store and store.lex):
            issues.append("Missing AppStateStore.swift")
        else:
            if store.line_count > 400:
                issues.append(f"AppStateStore.swift is {store.line_count}L (> 400L)")
            issues.extend(_missing(store.lex.code, ("recordFSRSReview", "recordFaultDrillCompletion", "setWeekendShieldSnooze", "toggleCareerSelfAudit"), "AppStateStore"))
        return _ok(issues, f"Snapshot v1 decodeIfPresent + AppStateStore ({store.line_count if store else 0}L) OK")

    def s2_p4_04() -> tuple[bool, str]:
        ftext, _ = read_cached_text(collector, collector.root / "AgentStudy/Resources/Curriculum/flashcards.json")
        pairs = {f"{w.get('id')}|{ch.get('code')}" for w in curr.manifest_data.get("worlds", []) if isinstance(w, dict) for ch in w.get("chapters", []) if isinstance(ch, dict)} if curr.manifest_data else None
        return check_flashcards_stage2(ftext, pairs)

    def s2_p4_05() -> tuple[bool, str]:
        issues = [curr.manifest_error] if curr.manifest_error else []
        if len(curr.all_lesson_ids) != 63 or sorted(curr.all_card_numbers) != list(range(1, 64)):
            issues.append(f"Expected 63 lessons & #01-#63 cards (found {len(curr.all_lesson_ids)} lessons)")
        for w in WORLD_SPECS:
            wa = curr.worlds.get(w.pillar)
            if wa is None or wa.lesson_count != 7:
                issues.append(f"{w.filename} lessons={wa.lesson_count if wa else 0} (expected 7)")
            elif wa.schema_errors or wa.tag_arch_errors:
                issues.append(f"{w.filename} errors: {(wa.schema_errors + wa.tag_arch_errors)[:2]}")
        issues.extend(curr.parity_errors[:3])
        for wf in ("multi-agent.json", "react-loop-langgraph.json", "career-interview-arena.json"):
            low = (read_cached_text(collector, collector.root / "AgentStudy/Resources/Curriculum" / wf)[0] or "").lower()
            if "swarm" not in low or "copilot" not in low:
                issues.append(f"{wf} missing Swarm/Copilot paradigm links")
        return _ok(issues, "9 worlds x 7 = 63 lessons (#01-#63, 9 tags) + Worlds 05/07/09 Swarm/Copilot OK")

    def s2_p4_06() -> tuple[bool, str]:
        st, sc = entries.get("AgentStudy/Features/ReviewDesk/ReviewDeskStore.swift"), entries.get("AgentStudy/Features/ReviewDesk/ReviewDeskScreenView.swift")
        issues: list[str] = []
        if not (st and st.lex):
            issues.append("Missing ReviewDeskStore.swift")
        elif not ("@MainActor" in st.lex.code and "@Observable" in st.lex.code and re.search(r"\bpublic\s+final\s+class\s+ReviewDeskStore\b", st.lex.code) and "FSRSSchedulerService" in st.lex.code):
            issues.append("ReviewDeskStore must be @MainActor @Observable public final class using FSRSSchedulerService")
        issues.extend(["Missing ReviewDeskScreenView.swift"] if not (sc and sc.lex) else _missing(sc.lex.code, ("appState", "onLaunchFaultDrill", "onOpenCareerArena"), "ReviewDeskScreenView"))
        return _ok(issues, "ReviewDeskStore & ReviewDeskScreenView contract verified")

    def s2_p4_07() -> tuple[bool, str]:
        issues = ["Retired ReviewDeskPreviewView.swift still exists"] if (collector.root / "AgentStudy/App/ReviewDeskPreviewView.swift").exists() else []
        for sh in ("AgentStudy/App/CompactTabShellView.swift", "AgentStudy/App/RegularSplitShellView.swift"):
            se = entries.get(sh)
            if not (se and se.lex and "ReviewDeskScreenView" in se.lex.code):
                issues.append(f"{sh} does not wire ReviewDeskScreenView")
        issues.extend(f"{e.rel_path} references retired ReviewDeskPreviewView" for e in filter_entries(entries, ("AgentStudy/",)) if e.lex and "ReviewDeskPreviewView" in e.lex.code)
        return _ok(issues, "App shells wire ReviewDeskScreenView & ReviewDeskPreviewView retired")

    collector.check("S2-P4-01", 2, "P4", "FSRSSchedulerService [1,3,7,21,60] ladder, 3 ratings, 5+1 cap & shields", s2_p4_01)
    collector.check("S2-P4-02", 2, "P4", "StudyProgressSnapshot v1 backward compat & AppStateStore Stage 2 API", s2_p4_02)
    collector.check("S2-P4-03", 2, "P4", "ReviewDesk 3D flip + Reduce Motion + Space shortcut + Single Visual Focus", lambda: check_review_desk_3d_a11y(entries))
    collector.check("S2-P4-04", 2, "P4", "flashcards.json expanded (>=24 cards, <=20KB, 9 worlds, Swarm+Copilot, 4.4)", s2_p4_04)
    collector.check("S2-P4-05", 2, "P4", "63 lessons (#01-#63, 9 tags) preserved & Worlds 05/07/09 Swarm/Copilot links", s2_p4_05)
    collector.check("S2-P4-06", 2, "P4", "ReviewDeskStore & ReviewDeskScreenView Swift 6 contract", s2_p4_06)
    collector.check("S2-P4-07", 2, "P4", "App shells mount ReviewDeskScreenView & retire ReviewDeskPreviewView", s2_p4_07)

    # --- P4 Career Arena (S2-CR-01..05) ---
    def s2_cr_01() -> tuple[bool, str]:
        cm = entries.get("AgentStudy/Models/CareerArenaModels.swift")
        if not (cm and cm.lex):
            return False, "Missing CareerArenaModels.swift"
        issues = _missing(cm.lex.code, ("CareerReadinessLevel", "l0Explorer", "l1JuniorBuilder", "l2ProductionEngineer", "l3SystemArchitect", "CareerAxisScore", "CareerReadinessReport", "CareerReadinessEngine"), "CareerArenaModels.swift")
        if "PillarID.allCases" not in cm.lex.code or "0.85" not in cm.lex.code or "0.55" not in cm.lex.code:
            issues.append("CareerReadinessEngine missing PillarID.allCases or L3 breadth guard (0.85 & 0.55)")
        return _ok(issues, "CareerReadinessEngine 9-axis L0-L3 + breadth guard (0.85 / 0.55) OK")

    def s2_cr_03() -> tuple[bool, str]:
        cm, tv = entries.get("AgentStudy/Models/CareerArenaModels.swift"), entries.get("AgentStudy/Features/CareerArena/FrameworkDecisionTreeView.swift")
        issues = ["Missing CareerArenaModels.swift"] if not (cm and cm.lex) else _missing(cm.lex.code, ("FrameworkDecisionInput", "FrameworkRecommendation", "FrameworkDecisionEngine", "recommend(", "isDeterministicWorkflow", "requiresHumanCoDriving", "requiresDecentralizedHandoff", "requiresDurableApprovalResume", "usesReasoningModelTools", "prefersMinimalTokenFootprint"), "CareerArenaModels.swift", False)
        if not (tv and tv.lex):
            issues.append("Missing FrameworkDecisionTreeView.swift")
        return _ok(issues, "FrameworkDecisionEngine (5-dim) & FrameworkDecisionTreeView verified")

    def s2_cr_04() -> tuple[bool, str]:
        cm, dv = entries.get("AgentStudy/Models/CareerArenaModels.swift"), entries.get("AgentStudy/Features/CareerArena/InterviewDebriefDrillView.swift")
        issues = ["Missing CareerArenaModels.swift"] if not (cm and cm.lex) else _missing(cm.lex.code, ("ScoreStarScenario", "ScoreStarAuditResult", "ScoreStarRubricEvaluator", "scenarios", "evaluate("), "CareerArenaModels.swift", False)
        if not (dv and dv.lex):
            issues.append("Missing InterviewDebriefDrillView.swift")
        elif any(re.search(r"\bmock\b", s.text, re.I) for s in dv.lex.strings):
            issues.append("InterviewDebriefDrillView contains forbidden 'mock' literal")
        return _ok(issues, "ScoreStarRubricEvaluator & InterviewDebriefDrillView (0 mock) verified")

    def s2_cr_05() -> tuple[bool, str]:
        route, router = entries.get("AgentStudy/Models/AppRoute.swift"), entries.get("AgentStudy/App/AppDestinationRouterView.swift")
        issues = ([] if (route and route.lex and re.search(r"\bcase\s+careerArena\b", route.lex.code)) else ["AppRoute.swift missing .careerArena"]) + ([] if (router and router.lex and ".careerArena" in router.lex.code) else ["AppDestinationRouterView.swift missing .careerArena"])
        issues.extend(f"Missing {r}" for r in ("AgentStudy/Features/CareerArena/CareerArenaStore.swift", "AgentStudy/Features/CareerArena/CareerArenaScreenView.swift") if r not in entries)
        return _ok(issues + audit_module_dag_and_isolation(entries)[0][:4], ".careerArena route wired + CareerArenaStore/Screen + 0 DAG violations")

    collector.check("S2-CR-01", 2, "P4-CR", "CareerReadinessEngine 9-axis L0-L3 + breadth guard", s2_cr_01)
    collector.check("S2-CR-02", 2, "P4-CR", "CompetencyRadarCanvasView pure Canvas+Path+VoiceOver, 0 GeometryReader/#000000", lambda: check_radar_canvas_hygiene(entries))
    collector.check("S2-CR-03", 2, "P4-CR", "FrameworkDecisionEngine (5-dim) & FrameworkDecisionTreeView", s2_cr_03)
    collector.check("S2-CR-04", 2, "P4-CR", "ScoreStarRubricEvaluator & InterviewDebriefDrillView (0 mock)", s2_cr_04)
    collector.check("S2-CR-05", 2, "P4-CR", ".careerArena route wired & zero cross-feature DAG violations", s2_cr_05)

    # --- Global Hard Redlines (S2-HR-01..08) ---
    def s2_hr_01() -> tuple[bool, str]:
        sg = run_swift_size_gates(collector)
        issues = ([] if sg.script_exists else ["Missing check_swift_sizes.py"]) + ([f"--strict-all failed: {sg.strict_500_out.strip()[:120]}"] if sg.strict_500_rc != 0 else []) + ([f"--diff failed: {sg.diff_out.strip()[:120]}"] if sg.diff_rc != 0 else [])
        issues.extend(f"{r} ({e.line_count}L > 500L)" for r, e in sorted(entries.items()) if e.line_count > 500)
        return _ok(issues, f"check_swift_sizes.py --strict-all & --diff passed ({len(entries)} Swift files <=500L)")

    def s2_hr_02() -> tuple[bool, str]:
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
        return _ok(issues, f"All {len(entries)} Swift files balanced, var body <=80L, explicit init OK")

    def s2_hr_04() -> tuple[bool, str]:
        issues = audit_display_p3_wcag_contrast(collector.root, entries)
        for e in filter_entries(entries, _S2_UI):
            if not (e.lex and "accentTerracotta" in e.lex.code):
                continue
            lines = e.lex.code.splitlines()
            if re.search(r"\.\s*foregroundStyle\s*\(\s*(?:Color\s*)?\.\s*white\s*\)", e.lex.code) or any(
                re.search(r"\.\s*foregroundStyle\s*\([^)]*(?:Color\s*)?\.white\b", lines[j])
                for i, ln in enumerate(lines) if "accentTerracotta" in ln
                for j in range(max(0, i - 10), min(len(lines), i + 11))
            ):
                issues.append(f"{e.rel_path} pairs accentTerracotta with static white foreground")
        return _ok(issues, "Display P3 WCAG 2.1 contrast & Terracotta foreground checks passed")

    def s2_hr_05() -> tuple[bool, str]:
        _, wid_v, fw_v = audit_module_dag_and_isolation(entries)
        return _ok(list(audit_project_yml(collector).issues) + audit_widget_target_symbol_closure(collector, entries) + wid_v + fw_v, "Track B Widget isolation, project.yml & Models/Services framework allowlist OK")

    def s2_hr_06() -> tuple[bool, str]:
        return check_stage2_copy_and_medical(entries, list(curr.manifest_copy_errors) + list(curr.flashcards_copy_errors) + [err for wa in curr.worlds.values() for err in wa.copy_errors])

    def s2_hr_07() -> tuple[bool, str]:
        issues: list[str] = []
        for rel, max_l in _STAGE2_TESTS:
            e = entries.get(rel)
            if not (e and e.lex):
                issues.append(f"Missing {rel}")
                continue
            if e.line_count > max_l:
                issues.append(f"{rel} is {e.line_count}L (> {max_l}L)")
            if len(re.findall(r"\bfunc\s+test[A-Z]\w*\s*\(", e.lex.code)) < 5 or len(re.findall(r"\bXCT(?:Assert\w*|Unwrap)\s*\(", e.lex.code)) < 15 or "XCTSkip" in e.lex.code:
                issues.append(f"{rel} fails substantive test gate (>=5 tests, >=15 asserts, 0 XCTSkip)")
        return _ok(issues, "All 3 Stage 2 XCTest suites present, within budget, >=5 tests & substantive")

    def s2_hr_08() -> tuple[bool, str]:
        issues = [f"Missing Plan B design asset: {p}" for p in REQUIRED_DESIGN_26 if not (collector.root / p).is_file()] + [f"Missing skill {sk}" for sk in REQUIRED_SKILLS if not (collector.root / ".agents/skills" / sk / "SKILL.md").is_file()]
        pycaches = [p.relative_to(collector.root).as_posix() for p in collector.root.rglob("*") if (p.is_dir() and p.name == "__pycache__") or (p.is_file() and p.suffix == ".pyc")]
        if pycaches:
            issues.append(f"Found __pycache__/.pyc: {pycaches[:4]}")
        return _ok(issues, "Plan B design/ (26/26), .agents/skills/ (3/3) intact, zero __pycache__")

    collector.check("S2-HR-01", 2, "HR", "check_swift_sizes.py --strict-all (<=500L) & --diff", s2_hr_01)
    collector.check("S2-HR-02", 2, "HR", "var body <=80L, explicit init(, balanced Swift lexing", s2_hr_02)
    collector.check("S2-HR-03", 2, "HR", "Swift 6 SW-01..32, #available(18/26), GAP-01/03 & zero Date() repo-wide", lambda: check_stage2_swift_dates_and_rules(entries))
    collector.check("S2-HR-04", 2, "HR", "Display P3 WCAG 2.1 contrast (GAP-04) & Terracotta foreground guard", s2_hr_04)
    collector.check("S2-HR-05", 2, "HR", "Track B Widget isolation (GAP-02), project.yml & framework allowlist", s2_hr_05)
    collector.check("S2-HR-06", 2, "HR", "Zero medical copy, zero banned clichés & zero 'mock' literals", s2_hr_06)
    collector.check("S2-HR-07", 2, "HR", "All 3 Stage 2 XCTest suites exist, within budget & substantive", s2_hr_07)
    collector.check("S2-HR-08", 2, "HR", "Plan B design/ (26/26), .agents/skills/ (3/3) & zero __pycache__", s2_hr_08)
