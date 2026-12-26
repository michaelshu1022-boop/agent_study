from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_dag_isolation import (
    audit_entitlements_and_plists,
    audit_module_dag_and_isolation,
    audit_project_yml,
    run_swift_size_gates,
)
from p1_p2_json_analyzer import analyze_curriculum
from p1_p2_models import (
    APP_GROUP_ID,
    REQUIRED_DESIGN_26,
    REQUIRED_EVOLUTION_CODES,
    REQUIRED_SKILLS,
    REQUIRED_TEST_FILES,
    WIDGET_SNAPSHOT_MAX_BYTES,
    WORLD_SPECS,
)
from p1_p2_swift_lexer import SwiftFileEntry, filter_entries, get_swift_entries


def _join(entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...]) -> tuple[str, str]:
    items = filter_entries(entries, prefixes)
    return (
        "\n".join(e.lex.code for e in items if e.lex is not None),
        "\n".join(e.src for e in items if e.src is not None),
    )


def _code_of(entries: dict[str, SwiftFileEntry], rel: str) -> str:
    e = entries.get(rel)
    return e.lex.code if (e is not None and e.lex is not None) else ""


def _src_of(entries: dict[str, SwiftFileEntry], rel: str) -> str:
    e = entries.get(rel)
    return e.src if (e is not None and e.src is not None) else ""


def run_tier3_checks(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)
    curr = analyze_curriculum(collector)

    # T3-01: curriculum-manifest.json <-> 9 <pillar>.json parity
    def t3_01() -> tuple[bool, str]:
        errs: list[str] = []
        if curr.manifest_error:
            errs.append(curr.manifest_error)
        for s in WORLD_SPECS:
            wa = curr.worlds.get(s.pillar)
            if wa is None or not wa.exists or wa.parse_error:
                errs.append(f"{s.filename}: {wa.parse_error if wa else 'missing'}")
        errs.extend(curr.parity_errors)
        if len(set(curr.all_lesson_ids)) != 63 or sorted(set(curr.all_card_numbers)) != list(range(1, 64)):
            errs.append(f"lessons={len(set(curr.all_lesson_ids))}, cards={len(set(curr.all_card_numbers))}")
        return (not errs, "; ".join(errs[:6]) if errs else "1:1 parity across manifest & all 9 world JSONs (63 chapters, #01-#63)")

    # T3-02: PillarID.swift <-> manifest <-> 9 world JSONs
    def t3_02() -> tuple[bool, str]:
        psrc = _src_of(entries, "AgentStudy/Models/PillarID.swift")
        if not psrc:
            return False, "Missing PillarID.swift"
        errs: list[str] = []
        for s in WORLD_SPECS:
            if f'"{s.pillar}"' not in psrc:
                errs.append(f"PillarID missing rawValue {s.pillar}")
            if f'"{s.title}"' not in psrc:
                errs.append(f"PillarID missing shortTitle {s.title}")
            if curr.manifest_world_titles.get(s.pillar) != s.title:
                errs.append(f"manifest title mismatch for {s.pillar}: {curr.manifest_world_titles.get(s.pillar)!r}")
            wa = curr.worlds.get(s.pillar)
            if wa is None or wa.data is None or wa.data.get("worldTitle") != s.title:
                errs.append(f"{s.filename} worldTitle mismatch")
        return (not errs, "; ".join(errs[:6]) if errs else "PillarID.swift, manifest & all 9 world JSONs match 100%")

    # T3-03: flashcards.json <-> manifest <-> WidgetAppIntents.swift
    def t3_03() -> tuple[bool, str]:
        ic = _code_of(entries, "AgentStudy/Models/WidgetAppIntents.swift")
        errs: list[str] = []
        if curr.flashcards_error:
            errs.append(curr.flashcards_error)
        errs.extend(curr.flashcards_invalid_refs)
        if curr.flashcards_missing_worlds:
            errs.append(f"Missing worlds in flashcards: {curr.flashcards_missing_worlds}")
        if curr.flashcards_harness_code != "4.4":
            errs.append(f"fc-harness-loop={curr.flashcards_harness_code!r} != '4.4'")
        if not ic or "% 12" in ic or ("totalFlashcards" not in ic and "max(1" not in ic):
            errs.append("WidgetAppIntents.swift not dynamically bound to totalFlashcards")
        return (not errs, "; ".join(errs[:6]) if errs else "flashcards.json <-> manifest <-> WidgetAppIntents aligned across all 9 worlds")

    # T3-04: project.yml <-> filesystem & Dual-Track isolation
    def t3_04() -> tuple[bool, str]:
        proj = audit_project_yml(collector)
        return proj.ok, "; ".join(proj.issues[:6]) if proj.issues else f"project.yml all {len(proj.all_paths)} paths verified & Widget extension isolated"

    # T3-05: Entitlements <-> WidgetSnapshotModels.swift App Group parity
    def t3_05() -> tuple[bool, str]:
        errs = audit_entitlements_and_plists(collector.root)
        wsrc = _src_of(entries, "AgentStudy/Models/WidgetSnapshotModels.swift")
        if APP_GROUP_ID not in wsrc:
            errs.append(f"WidgetSnapshotModels.swift missing App Group {APP_GROUP_ID}")
        return (not errs, "; ".join(errs[:5]) if errs else f"App, Widget entitlements & WidgetSnapshotModels share {APP_GROUP_ID}")

    # T3-06: Assets.xcassets <-> SharedDesignTokens.swift color references
    def t3_06() -> tuple[bool, str]:
        ssrc = _src_of(entries, "AgentStudy/SharedDesignTokens/SharedDesignTokens.swift")
        if not ssrc:
            return False, "Missing SharedDesignTokens.swift"
        color_names = sorted(set(re.findall(r'Color\s*\(\s*"([^"]+)"\s*\)', ssrc)))
        xc = collector.root / "AgentStudy" / "Resources" / "Assets.xcassets"
        missing = [c for c in color_names if not (xc / f"{c}.colorset" / "Contents.json").is_file()]
        return (bool(color_names) and not missing, f"Missing colorsets: {missing}" if missing else f"All {len(color_names)} Color(...) tokens backed by .colorset/Contents.json")

    # T3-07: MicroLessonModels.swift <-> 9 World JSON Schema keys
    def t3_07() -> tuple[bool, str]:
        mc = _code_of(entries, "AgentStudy/Models/MicroLessonModels.swift")
        if not mc:
            return False, "Missing MicroLessonModels.swift"
        req_keys = (
            "schemaVersion", "worldNumber", "worldTitle", "worldBadgeTitle", "lessons",
            "hookBlock", "conceptBlock", "quickCheck", "protocolDrawer", "challenge",
            "vaultCard", "evolutionTip", "fsrsSeed", "kickerMono", "plainExplanation",
            "humanViewSummary", "modelViewMono", "correctIndex", "monoPayload", "annotations",
            "archetype", "correctItemIDs", "requiresExactOrder", "coaching", "whatHit",
            "prodBlast", "mantra", "oneLineMantra", "plainSummary", "protocolTemplate",
            "productionChecklist", "badgeMono", "legacyBehavior", "modernStandard",
            "migrationAction", "initialIntervalsDays",
        )
        missing = [k for k in req_keys if k not in mc]
        return (not missing, f"MicroLessonModels.swift missing JSON schema properties: {missing[:8]}" if missing else "MicroLessonModels.swift maps all 36 unified World JSON Schema properties")

    # T3-08: CurriculumDataServing <-> CurriculumRepository <-> AppStateStore
    def t3_08() -> tuple[bool, str]:
        cm = _code_of(entries, "AgentStudy/Models/CurriculumModels.swift")
        cr = _code_of(entries, "AgentStudy/Services/CurriculumRepository.swift")
        st = _code_of(entries, "AgentStudy/Models/AppStateStore.swift")
        methods = ("loadManifest", "loadFlashcards", "loadWorld", "loadLesson", "loadAllVaultCards", "search")
        errs: list[str] = []
        for m in methods:
            if m not in cm:
                errs.append(f"CurriculumDataServing missing {m}")
            if f"func {m}" not in cr:
                errs.append(f"CurriculumRepository missing func {m}")
        if "CurriculumDataServing" not in st or "loadAllVaultCards" not in st or "loadLesson" not in st:
            errs.append("AppStateStore not wired to CurriculumDataServing loadLesson/loadAllVaultCards")
        return (not errs, "; ".join(errs[:6]) if errs else "CurriculumDataServing <-> CurriculumRepository <-> AppStateStore fully wired")

    # T3-09: ProgressPersistenceServing <-> ProgressPersistenceService <-> AppStateStore
    def t3_09() -> tuple[bool, str]:
        sp = _code_of(entries, "AgentStudy/Models/StudyProgressSnapshot.swift")
        ps = _code_of(entries, "AgentStudy/Services/ProgressPersistenceService.swift")
        st = _code_of(entries, "AgentStudy/Models/AppStateStore.swift")
        ok = (
            "ProgressPersistenceServing" in sp
            and "ProgressPersistenceServing" in ps
            and "loadProgress" in ps
            and "saveProgress" in ps
            and "loadProgress" in st
            and "saveProgress" in st
        )
        return ok, "ProgressPersistenceServing <-> ProgressPersistenceService <-> AppStateStore fully wired" if ok else "Incomplete persistence wiring"

    # T3-10: AppStateStore <-> AppGroupSnapshotBridge <-> WidgetStudySnapshot <= 16 KB
    def t3_10() -> tuple[bool, str]:
        st = _code_of(entries, "AgentStudy/Models/AppStateStore.swift")
        br = _code_of(entries, "AgentStudy/Services/AppGroupSnapshotBridge.swift")
        ws = _code_of(entries, "AgentStudy/Models/WidgetSnapshotModels.swift")
        cap_m = re.search(r"maxPayloadBytes\s*(?::\s*Int)?\s*=\s*([0-9_]+)", ws)
        if cap_m:
            cap_ok = int(cap_m.group(1).replace("_", "")) <= WIDGET_SNAPSHOT_MAX_BYTES
        else:
            cnt_m = re.search(r"count\s*<=\s*([0-9_]+)", ws)
            cap_ok = bool(cnt_m and int(cnt_m.group(1).replace("_", "")) <= WIDGET_SNAPSHOT_MAX_BYTES)
        ok = "snapshotBridge" in st and "publish" in br and "WidgetStudySnapshot" in br and cap_ok
        return ok, f"bridge_wired={('snapshotBridge' in st and 'publish' in br)}, cap16KB={cap_ok}"

    # T3-11: AppDestination <-> AppDestinationRouterView <-> Compact & Regular Shells
    def t3_11() -> tuple[bool, str]:
        rt = _code_of(entries, "AgentStudy/App/AppDestinationRouterView.swift")
        cs = _code_of(entries, "AgentStudy/App/CompactTabShellView.swift")
        rs = _code_of(entries, "AgentStudy/App/RegularSplitShellView.swift")
        ok = (
            all(c in rt for c in (".worldOverview", ".microLesson", ".vaultCardDetail", ".customizationStudio"))
            and "AppDestinationRouterView" in cs and "[pathFor:" in cs
            and "AppDestinationRouterView" in rs and "[pathFor:" in rs
        )
        return ok, "Shared AppDestinationRouterView & subscript(pathFor:) wired in both Compact and Regular shells" if ok else "Shell/router integration incomplete"

    # T3-12: AvailabilityChromeModifiers <-> App & Features
    def t3_12() -> tuple[bool, str]:
        am = _code_of(entries, "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift")
        app_c, _ = _join(entries, ("AgentStudy/App/",))
        feat_c, _ = _join(entries, ("AgentStudy/Features/",))
        ok = (
            "adaptiveNavigationBarHidden" in am
            and "adaptiveNavigationBarHidden" in app_c
            and ("adaptiveBottomActionBar" in feat_c or "adaptiveFloatingChrome" in feat_c)
        )
        return ok, "AvailabilityChromeModifiers consumed by App shells & Feature views" if ok else "AvailabilityChromeModifiers not consumed by App/Features"

    # T3-13: SemanticStatusBadgeView <-> Features
    def t3_13() -> tuple[bool, str]:
        sb = _code_of(entries, "AgentStudy/DesignSystem/SemanticStatusBadgeView.swift")
        users = [
            dom for dom in ("PathMap", "MicroLesson", "PracticeLab", "CraftDeck")
            if "SemanticStatusBadgeView" in _join(entries, (f"AgentStudy/Features/{dom}/",))[0]
        ]
        ok = "SemanticStatusBadgeView" in sb and len(users) >= 2
        return ok, f"SemanticStatusBadgeView reused in {users}" if ok else f"SemanticStatusBadgeView under-used: {users}"

    # T3-14: PracticeAttemptEvaluator <-> MicroLesson & PracticeLab
    def t3_14() -> tuple[bool, str]:
        labs, _ = _join(entries, ("AgentStudy/InteractiveLabs/",))
        ml, _ = _join(entries, ("AgentStudy/Features/MicroLesson/",))
        pl, _ = _join(entries, ("AgentStudy/Features/PracticeLab/",))
        ok = "PracticeAttemptEvaluator" in labs and "PracticeAttemptEvaluator" in ml and ("PracticeAttemptEvaluator" in pl or "PracticeArenaHostView" in pl)
        return ok, "Shared Sendable PracticeAttemptEvaluator drives MicroLesson & PracticeLab" if ok else "PracticeAttemptEvaluator not wired across MicroLesson/PracticeLab"

    # T3-15: A2A 8-state & Harness 6-step/3-guard <-> PracticeArenaHostView
    def t3_15() -> tuple[bool, str]:
        pl, _ = _join(entries, ("AgentStudy/Features/PracticeLab/",))
        ok = "A2ATaskLifecycleSimView" in pl and "HarnessTraceScrubberLabView" in pl
        return ok, "PracticeArenaHostView mounts both A2A 8-state & Harness trajectory simulators" if ok else "Missing A2A or Harness simulator in PracticeLab"

    # T3-16: PathMap <-> AppStateStore & ArcSpaceFrameView
    def t3_16() -> tuple[bool, str]:
        pm, _ = _join(entries, ("AgentStudy/Features/PathMap/",))
        ok = "ArcSpaceFrameView" in pm and "selectPillar" in pm and ".microLesson(" in pm
        return ok, "PathMap updates activePillar via ArcSpaceFrameView and pushes .microLesson" if ok else "PathMap missing ArcSpaceFrameView/selectPillar/.microLesson"

    # T3-17: MicroLesson <-> CoachingFeedbackSheetView & AppStateStore.completeLesson
    def t3_17() -> tuple[bool, str]:
        ml, _ = _join(entries, ("AgentStudy/Features/MicroLesson/",))
        ok = "CoachingFeedbackSheetView" in ml and "completeLesson(" in ml and ".sheet(" in ml
        return ok, "MicroLesson presents CoachingFeedbackSheetView & persists completeLesson" if ok else "MicroLesson missing CoachingFeedbackSheetView or completeLesson"

    # T3-18: CraftDeck <-> EvolutionTipCardView <-> AppDestination.microLesson
    def t3_18() -> tuple[bool, str]:
        cd, cd_src = _join(entries, ("AgentStudy/Features/CraftDeck/",))
        ok = (
            "EvolutionTipCardView" in cd
            and "极简人话版" in cd_src
            and "标准协议报文版" in cd_src
            and ".microLesson(" in cd
            and "ShareLink" in cd
        )
        return ok, "CraftDeck integrates plain/protocol flip, EvolutionTipCardView, ShareLink & .microLesson deep-link" if ok else "CraftDeck integration incomplete"

    # T3-19: CommandPaletteSheetView <-> CurriculumRepository.search <-> AppStateStore
    def t3_19() -> tuple[bool, str]:
        cp = _code_of(entries, "AgentStudy/App/CommandPaletteSheetView.swift")
        ok = ("search(" in cp or "performSearch" in cp) and ".microLesson(" in cp and ".vaultCardDetail(" in cp
        return ok, "CommandPaletteSheetView searches across entities and routes to lessons & vault cards" if ok else "CommandPaletteSheetView search/routing incomplete"

    # T3-20: Full 7-layer One-Way Acyclic DAG
    def t3_20() -> tuple[bool, str]:
        if not entries:
            return False, "No Swift files found under root"
        dag_v, widget_v, fw_v = audit_module_dag_and_isolation(entries)
        all_v = dag_v + widget_v + fw_v
        return (not all_v, "; ".join(all_v[:6]) if all_v else "Full 7-layer One-Way Acyclic Module DAG & Widget isolation verified")

    # T3-21: Tests/AgentStudyTests <-> Production modules
    def t3_21() -> tuple[bool, str]:
        missing_files = [f for f in REQUIRED_TEST_FILES if f"Tests/AgentStudyTests/{f}" not in entries]
        tcode, _ = _join(entries, ("Tests/AgentStudyTests/",))
        req_syms = (
            "WorldCurriculumDocument", "ProgressPersistenceService", "PracticeAttemptEvaluator",
            "AppStateStore", "WidgetStudySnapshot", "PillarID",
        )
        missing_syms = [s for s in req_syms if s not in tcode]
        ok = not missing_files and not missing_syms
        return ok, f"missing_files={missing_files}, missing_syms={missing_syms}" if not ok else "All 7 XCTest files reference real production symbols"

    # T3-22: check_swift_sizes.py <-> Swift tree (strict <= 500L)
    def t3_22() -> tuple[bool, str]:
        res = run_swift_size_gates(collector)
        ok = res.script_exists and res.strict_rc == 0 and res.strict_500_rc == 0 and res.diff_rc == 0
        return ok, f"script={res.script_exists}, strict={res.strict_rc}, strict500={res.strict_500_rc}, diff={res.diff_rc}"

    # T3-23: Plan B design/ (26) + skills (3) + Round 2 runner preserved
    def t3_23() -> tuple[bool, str]:
        missing_d = [r for r in REQUIRED_DESIGN_26 if not (collector.root / r).is_file()]
        missing_s = [s for s in REQUIRED_SKILLS if not (collector.root / ".agents" / "skills" / s / "SKILL.md").is_file()]
        has_r2 = (collector.root / "verification" / "run_e2e_suite.py").is_file()
        ok = not missing_d and not missing_s and has_r2
        return ok, f"missing_design={len(missing_d)}, missing_skills={missing_s}, has_r2={has_r2}"

    # T3-24: 13+ required evolutionTip JSON chapters <-> CraftDeck filter & EvolutionTipCardView
    def t3_24() -> tuple[bool, str]:
        missing_evo = sorted(REQUIRED_EVOLUTION_CODES - curr.all_evo_codes)
        cd, cd_src = _join(entries, ("AgentStudy/Features/CraftDeck/",))
        has_ui = "含版本演进" in cd_src and "EvolutionTipCardView" in cd and "evolutionTip" in cd
        ok = not missing_evo and has_ui
        return ok, f"missing_evo={missing_evo}, craftdeck_evo_ui={has_ui}"

    collector.check("T3-01", 3, "F06", "Manifest <-> 9 World JSONs 1:1 parity (63 chapters, #01-#63)", t3_01)
    collector.check("T3-02", 3, "F01", "PillarID.swift <-> manifest <-> 9 World JSONs exact title & rawValue parity", t3_02)
    collector.check("T3-03", 3, "F02", "flashcards.json <-> manifest <-> WidgetAppIntents dynamic cycling", t3_03)
    collector.check("T3-04", 3, "F15", "project.yml <-> filesystem paths & Dual-Track Widget isolation", t3_04)
    collector.check("T3-05", 3, "F02", "App & Widget entitlements <-> WidgetSnapshotModels App Group ID parity", t3_05)
    collector.check("T3-06", 3, "F04", "Assets.xcassets <-> SharedDesignTokens.swift 100% colorset backing", t3_06)
    collector.check("T3-07", 3, "F01", "MicroLessonModels.swift <-> 9 World JSON Schema key-for-key parity", t3_07)
    collector.check("T3-08", 3, "F03", "CurriculumDataServing <-> CurriculumRepository <-> AppStateStore wiring", t3_08)
    collector.check("T3-09", 3, "F02", "ProgressPersistenceServing <-> ProgressPersistenceService <-> AppStateStore", t3_09)
    collector.check("T3-10", 3, "F02", "AppStateStore <-> AppGroupSnapshotBridge <-> WidgetStudySnapshot <= 16KB", t3_10)
    collector.check("T3-11", 3, "F13", "AppDestination <-> AppDestinationRouterView <-> Compact & Regular Shells", t3_11)
    collector.check("T3-12", 3, "F04", "AvailabilityChromeModifiers consumed by App shells & Feature views", t3_12)
    collector.check("T3-13", 3, "F04", "SemanticStatusBadgeView reused across Feature modules", t3_13)
    collector.check("T3-14", 3, "F09", "PracticeAttemptEvaluator shared across MicroLesson & PracticeLab", t3_14)
    collector.check("T3-15", 3, "F09", "A2A 8-state & Harness trajectory simulators mounted in PracticeArenaHostView", t3_15)
    collector.check("T3-16", 3, "F10", "PathMap <-> AppStateStore.selectPillar & ArcSpaceFrameView & .microLesson", t3_16)
    collector.check("T3-17", 3, "F11", "MicroLesson <-> CoachingFeedbackSheetView & AppStateStore.completeLesson", t3_17)
    collector.check("T3-18", 3, "F12", "CraftDeck <-> EvolutionTipCardView <-> AppDestination.microLesson & ShareLink", t3_18)
    collector.check("T3-19", 3, "F13", "CommandPaletteSheetView <-> CurriculumRepository.search <-> AppStateStore routing", t3_19)
    collector.check("T3-20", 3, "F15", "Full 7-layer One-Way Acyclic Module DAG & Dual-Track isolation", t3_20)
    collector.check("T3-21", 3, "F14", "All 7 XCTest suites reference real production symbols", t3_21)
    collector.check("T3-22", 3, "F15", "check_swift_sizes.py strict-all, strict-500 & --diff pass against live tree", t3_22)
    collector.check("T3-23", 3, "F16", "Plan B 26 design/ files, 3 skills & Round 2 runner preserved", t3_23)
    collector.check("T3-24", 3, "F12", "13+ JSON evolutionTips <-> CraftDeck 含版本演进 filter & EvolutionTipCardView", t3_24)
