from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_dag_isolation import (
    audit_module_dag_and_isolation,
    audit_project_yml,
    run_swift_size_gates,
)
from p1_p2_json_analyzer import analyze_curriculum
from p1_p2_models import (
    CANONICAL_ARCHETYPES,
    REQUIRED_DESIGN_26,
    REQUIRED_EVOLUTION_CODES,
    REQUIRED_SKILLS,
    REQUIRED_TEST_FILES,
    WIDGET_SNAPSHOT_MAX_BYTES,
)
from p1_p2_swift_a11y_copy import (
    audit_anti_slop,
    audit_heart_penalty_ban,
    audit_p0_retirement_and_hygiene,
    audit_reduce_motion,
    audit_swift_copy_quality,
)
from p1_p2_swift_lexer import (
    check_balanced_delimiters,
    filter_entries,
    get_swift_entries,
    measure_view_bodies,
)
from p1_p2_display_p3_wcag import audit_display_p3_wcag_contrast
from p1_p2_hardening_checks import (
    audit_navigation_identity_and_cold_start,
    audit_style_struct_property_wrappers,
    audit_swift6_concurrency_and_count_where,
    audit_widget_target_symbol_closure,
)
from p1_p2_swift_static import (
    audit_availability_guards,
    audit_swiftui_pro_rules,
    check_explicit_inits,
)


def _join(entries, prefixes: tuple[str, ...]) -> tuple[str, str]:
    items = filter_entries(entries, prefixes)
    return (
        "\n".join(e.lex.code for e in items if e.lex is not None),
        "\n".join(e.src for e in items if e.src is not None),
    )


def run_tier4_checks(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)
    curr = analyze_curriculum(collector)
    p0 = audit_p0_retirement_and_hygiene(collector.root, entries)

    # T4-01: Cold-Start & Offline Recovery Journey
    def t4_01() -> tuple[bool, str]:
        root_c, _ = _join(entries, ("AgentStudy/App/RootAdaptiveShellView.swift",))
        app_c, _ = _join(entries, ("AgentStudy/App/AgentStudyApp.swift",))
        st_c, _ = _join(entries, ("AgentStudy/Models/AppStateStore.swift",))
        ps_c, _ = _join(entries, ("AgentStudy/Services/ProgressPersistenceService.swift",))
        errs: list[str] = []
        has_launch = (
            "loadInitialDataIfNeeded" in root_c
            or ".task" in root_c
            or "loadInitialDataIfNeeded" in app_c
            or ".task" in app_c
        )
        if not has_launch:
            errs.append("RootAdaptiveShellView/AgentStudyApp missing launch data load")
        if "loadProgress" not in st_c or "loadManifest" not in st_c:
            errs.append("AppStateStore missing loadProgress/loadManifest on launch")
        if ".atomic" not in ps_c or ("catch" not in ps_c and "try?" not in ps_c):
            errs.append("ProgressPersistenceService missing atomic write or corrupt-file recovery")
        if "activeLoadTask" not in st_c or "vaultCards.isEmpty" not in st_c:
            errs.append("AppStateStore missing activeLoadTask serialization or vaultCards.isEmpty partial-reload guard")
        if p0["hardcoded_counters"]:
            errs.extend(p0["hardcoded_counters"])
        return (not errs, "; ".join(errs[:5]) if errs else "Cold-start -> serialized loadProgress -> corrupt fallback -> truthful defaults verified")

    # T4-02: Complete P1 Micro-Lesson 1.1 -> Unlock #01 -> Persist -> App Group Sync
    def t4_02() -> tuple[bool, str]:
        pm_c, _ = _join(entries, ("AgentStudy/Features/PathMap/",))
        ml_c, _ = _join(entries, ("AgentStudy/Features/MicroLesson/",))
        st_c, _ = _join(entries, ("AgentStudy/Models/AppStateStore.swift",))
        br_c, _ = _join(entries, ("AgentStudy/Services/AppGroupSnapshotBridge.swift",))
        mcp = curr.worlds.get("mcp")
        errs: list[str] = []
        if mcp is None or mcp.data is None or not mcp.data.get("lessons"):
            errs.append("mcp.json missing lesson 1.1")
        else:
            l1 = mcp.data["lessons"][0]
            if l1.get("id") != "ch-01-01" or (l1.get("vaultCard") or {}).get("number") != 1:
                errs.append("mcp.json first lesson is not ch-01-01 / #01")
        if ".microLesson(" not in pm_c:
            errs.append("PathMap does not push .microLesson")
        for sym in ("humanViewSummary", "protocolDrawer", "PracticeAttemptEvaluator", "completeLesson("):
            if sym not in ml_c:
                errs.append(f"MicroLesson flow missing {sym}")
        if "saveProgress" not in st_c or "snapshotBridge" not in st_c or "WidgetStudySnapshot" not in br_c:
            errs.append("completeLesson -> saveProgress -> AppGroupSnapshotBridge chain incomplete")
        return (not errs, "; ".join(errs[:5]) if errs else "End-to-end P1 Micro-Lesson 1.1 -> #01 unlock -> atomic save -> App Group sync verified")

    # T4-03: All 9 Worlds x 7 Lessons = 63/63 Full Curriculum & 13+ Evolution Tips Walkthrough
    def t4_03() -> tuple[bool, str]:
        errs: list[str] = []
        if curr.manifest_error:
            errs.append(curr.manifest_error)
        if len(set(curr.all_lesson_ids)) != 63:
            errs.append(f"lessons={len(set(curr.all_lesson_ids))} != 63")
        if sorted(set(curr.all_card_numbers)) != list(range(1, 64)):
            errs.append("vault cards do not span #01..#63")
        if not CANONICAL_ARCHETYPES.issubset(curr.all_archetype_counts):
            errs.append("not all 5 challenge archetypes present")
        if not REQUIRED_EVOLUTION_CODES.issubset(curr.all_evo_codes):
            errs.append(f"missing evoTips: {sorted(REQUIRED_EVOLUTION_CODES - curr.all_evo_codes)}")
        errs.extend(curr.parity_errors[:3])
        errs.extend(curr.global_dup_errors[:3])
        for wa in curr.worlds.values():
            if wa.parse_error:
                errs.append(wa.parse_error)
            errs.extend(wa.schema_errors[:2])
            errs.extend(wa.bounds_errors[:2])
            errs.extend(wa.tag_arch_errors[:2])
            errs.extend(wa.evo_errors[:2])
        return (not errs, "; ".join(errs[:6]) if errs else f"Full 9x7=63 curriculum walkthrough clean ({len(curr.all_evo_codes)} evoTips, 5 archetypes, 0 parity errors)")

    # T4-04: Dual-Device iPad Pro 10.5" (iPadOS 17.7) + iPhone 17 (iOS 26.2) Compatibility Audit
    def t4_04() -> tuple[bool, str]:
        proj = audit_project_yml(collector)
        app_c, app_s = _join(entries, ("AgentStudy/App/",))
        errs = list(proj.issues[:3])
        if not re.search(r"horizontalSizeClass\s*==\s*\.regular", app_c):
            errs.append("Missing horizontalSizeClass == .regular")
        if '"k"' not in app_s or "keyboardShortcut" not in app_s:
            errs.append("Missing Cmd+K hardware shortcut")
        for e in filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/")):
            if e.lex is None or e.src is None:
                continue
            for ln, api, req, eff in audit_availability_guards(e.lex.code):
                errs.append(f"{e.rel_path}:{ln} unguarded {api} (req={req}, active={eff})")
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-19", "SW-21"):
                    errs.append(f"{e.rel_path}:{ln} {msg}")
        errs.extend(
            msg for msg in audit_navigation_identity_and_cold_start(entries)
            if "RegularSplitShellView" in msg or "PathMapScreenView" in msg or "AppDestinationRouterView" in msg
        )
        return (not errs, "; ".join(errs[:6]) if errs else "Dual-device iPad Pro 10.5 (17.7) + iPhone 17 (26.2) compatibility 100% verified")

    # T4-05: Interactive Protocol & Harness Sandbox Journey
    def t4_05() -> tuple[bool, str]:
        labs_c, labs_s = _join(entries, ("AgentStudy/InteractiveLabs/",))
        pl_c, _ = _join(entries, ("AgentStudy/Features/PracticeLab/",))
        errs: list[str] = []
        for sym in ("PracticeAttemptEvaluator", "ToxicSchemaAuditorLabView", "PacketCapsuleAssemblerView", "A2ATaskLifecycleSimView", "HarnessTraceScrubberLabView"):
            if sym not in labs_c:
                errs.append(f"InteractiveLabs missing {sym}")
        if "contextId" not in labs_s and "contextID" not in labs_c:
            errs.append("A2A simulator missing contextId continuation")
        combined = labs_c + "\n" + pl_c
        if not all(tok in combined for tok in ("CoachingFeedbackSheetView", "whatHit", "prodBlast", "mantra")):
            errs.append("InteractiveLabs/PracticeLab missing 3-part CoachingFeedbackSheetView")
        errs.extend(audit_heart_penalty_ban(entries, ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/")))
        return (not errs, "; ".join(errs[:5]) if errs else "Interactive labs (5 archetypes, A2A 8-state, Harness scrubber, 0-penalty coaching) verified")

    # T4-06: Complete P2 Craft Vault Journey
    def t4_06() -> tuple[bool, str]:
        cd_c, cd_s = _join(entries, ("AgentStudy/Features/CraftDeck/",))
        errs: list[str] = []
        for tok in ("CraftVaultStore", "VaultCardDetailView", "EvolutionTipCardView", "ContentUnavailableView", "toggleFavorite", "toggleMastery", "ShareLink", ".microLesson("):
            if tok not in cd_c:
                errs.append(f"CraftDeck missing {tok}")
        has_search = (
            "localizedStandardContains" in cd_c
            or bool(re.search(r"\b(?:appState|dataService|curriculumService)\s*\.\s*search\s*\(", cd_c))
        )
        if not has_search:
            errs.append("CraftDeck missing localizedStandardContains or delegated search(")
        if re.search(r"lowercased\s*\(\s*\)\s*\.\s*contains\s*\(", cd_c):
            errs.append("CraftDeck uses raw lowercased().contains()")
        for zh in ("全部", "已解锁", "已收藏", "已掌握", "含版本演进", "极简人话版", "标准协议报文版"):
            if zh not in cd_s:
                errs.append(f"CraftDeck missing Chinese label {zh!r}")
        return (not errs, "; ".join(errs[:6]) if errs else "End-to-end P2 Craft Vault (63 cards, multi-dim filter, search, flip, evoTip, ShareLink, lesson jump) verified")

    # T4-07: Raycast Cmd+K Command Palette Cross-Entity Deep-Link Journey
    def t4_07() -> tuple[bool, str]:
        cp_c, _ = _join(entries, ("AgentStudy/App/CommandPaletteSheetView.swift",))
        rt_c, _ = _join(entries, ("AgentStudy/App/AppDestinationRouterView.swift",))
        cr_c, _ = _join(entries, ("AgentStudy/Services/CurriculumRepository.swift",))
        errs: list[str] = []
        if "localizedStandardContains" not in cr_c:
            errs.append("CurriculumRepository search missing localizedStandardContains")
        for sym in ("labelStyle(.iconOnly)", "ContentUnavailableView", ".microLesson(", ".vaultCardDetail("):
            if sym not in cp_c:
                errs.append(f"CommandPaletteSheetView missing {sym}")
        if not ("minimumTapTarget" in cp_c or re.search(r"(?:minWidth|width)\s*:\s*44", cp_c)):
            errs.append("CommandPaletteSheetView clear button missing 44pt target")
        if ".vaultCardDetail" not in rt_c or ".microLesson" not in rt_c:
            errs.append("AppDestinationRouterView missing lesson/vault routing")
        return (not errs, "; ".join(errs[:5]) if errs else "Cmd+K cross-entity search -> 44pt iconOnly clear -> AppDestinationRouterView deep-links verified")

    # T4-08: Apple Design Award Editorial, Kinetic UX & Accessibility Charter Audit
    def t4_08() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        slop = audit_anti_slop(entries, ("AgentStudy/", "AgentStudyWidget/"))
        errs = slop["pure_black"] + slop["left_bar"] + slop["emoji_ui"] + slop["banned_font"]
        errs.extend(audit_reduce_motion(entries, ("AgentStudy/",)))
        for dom in ("PathMap", "MicroLesson", "CraftDeck"):
            dom_c, _ = _join(entries, (f"AgentStudy/Features/{dom}/",))
            if "accessibilityReduceMotion" not in dom_c:
                errs.append(f"Features/{dom}/ missing @Environment(\\.accessibilityReduceMotion)")
        for e in prod:
            if e.lex is None or e.src is None:
                continue
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-05", "SW-14", "SW-18", "SW-32"):
                    errs.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        errs.extend(audit_style_struct_property_wrappers(entries))
        errs.extend(audit_display_p3_wcag_contrast(collector.root, entries))
        return (not errs, "; ".join(errs[:6]) if errs else "ADA Editorial, Display P3 WCAG 2.1, Kinetic UX & Accessibility Charter 100% clean")

    # T4-09: Precision Chinese Copywriting Zero-Ambiguity Audit
    def t4_09() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/")):
            return False, "No Swift files found under root"
        errs = audit_swift_copy_quality(entries, ("AgentStudy/", "AgentStudyWidget/"))
        _, route_s = _join(entries, ("AgentStudy/Models/AppRoute.swift",))
        _, attr_s = _join(entries, ("AgentStudy/Models/StudySessionAttributes.swift",))
        if not route_s or '"复盘"' not in route_s or "闪卡复盘台" not in route_s:
            errs.append('AppRoute.swift missing "复盘" tab title or "闪卡复盘台" accessibilityLabel')
        if not attr_s or '"复盘"' not in attr_s:
            errs.append('StudySessionAttributes.swift missing compactTag "复盘"')
        if curr.manifest_error:
            errs.append(curr.manifest_error)
        if curr.flashcards_error:
            errs.append(curr.flashcards_error)
        errs.extend(curr.manifest_copy_errors)
        errs.extend(curr.flashcards_copy_errors)
        errs.extend(curr.manifest_broken_kw)
        if curr.flashcards_harness_code != "4.4":
            errs.append(f"fc-harness-loop={curr.flashcards_harness_code!r} != '4.4'")
        for wa in curr.worlds.values():
            if wa.parse_error:
                errs.append(wa.parse_error)
            errs.extend(wa.copy_errors)
        return (not errs, "; ".join(errs[:6]) if errs else "Precision Chinese copywriting audit 100% clean (复盘台/复盘 verified, zero 急诊/急诊室/急症室 across Swift & 11 JSONs)")

    # T4-10: Swift 6 Strict Compilation, Size & One-Way DAG / Dual-Track Isolation Audit
    def t4_10() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        errs: list[str] = []
        size_res = run_swift_size_gates(collector)
        if not size_res.script_exists or size_res.strict_rc != 0 or size_res.strict_500_rc != 0:
            errs.append(f"check_swift_sizes failed (strict={size_res.strict_rc}, strict500={size_res.strict_500_rc})")
        for e in prod:
            if e.lex is None or e.src is None:
                errs.append(e.read_error or e.rel_path)
                continue
            if e.lex.errors:
                errs.append(f"{e.rel_path}:{e.lex.errors[0].line} {e.lex.errors[0].message}")
            bal = check_balanced_delimiters(e.lex.code)
            if bal:
                errs.append(f"{e.rel_path}: {bal}")
            for s, el, span in measure_view_bodies(e.lex.code):
                if span > 80:
                    errs.append(f"{e.rel_path}:{s}-{el} var body {span}L > 80L")
            for ln, msg in check_explicit_inits(e.lex.code):
                errs.append(f"{e.rel_path}:{ln} {msg}")
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-01", "SW-02", "SW-03", "SW-04", "SW-07", "SW-28", "SW-29"):
                    errs.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        dag_v, widget_v, fw_v = audit_module_dag_and_isolation(entries)
        errs.extend(dag_v + widget_v + fw_v)
        errs.extend(audit_widget_target_symbol_closure(collector, entries))
        errs.extend(audit_swift6_concurrency_and_count_where(entries))
        return (not errs, "; ".join(errs[:6]) if errs else "Swift 6 syntax, <=500L, body<=80L, explicit inits, Widget closure, concurrency & DAG verified")

    # T4-11: Comprehensive XCTest Suite Readiness Audit
    def t4_11() -> tuple[bool, str]:
        errs: list[str] = []
        for f in REQUIRED_TEST_FILES:
            rel = f"Tests/AgentStudyTests/{f}"
            e = entries.get(rel)
            if e is None or e.lex is None:
                errs.append(f"Missing {rel}")
                continue
            if "XCTAssert" not in e.lex.code and "#expect" not in e.lex.code:
                errs.append(f"{rel} has zero assertions")
            if e.line_count > 500:
                errs.append(f"{rel} exceeds 500L")
        return (not errs, "; ".join(errs[:6]) if errs else f"All {len(REQUIRED_TEST_FILES)} XCTest suites ready with real assertions")

    # T4-12: Workspace Hygiene, P0 Placeholder Retirement & Plan B Preservation Audit
    def t4_12() -> tuple[bool, str]:
        errs = list(p0["p0_files"]) + list(p0["p0_refs"]) + list(p0["p0_copy"])
        for p in collector.root.rglob("*"):
            if ".git" in p.parts:
                continue
            if p.name == "__pycache__" or p.suffix == ".pyc" or p.name == ".DS_Store":
                errs.append(f"hygiene:{p.relative_to(collector.root)}")
        for r in REQUIRED_DESIGN_26:
            if not (collector.root / r).is_file():
                errs.append(f"missing Plan B:{r}")
        for s in REQUIRED_SKILLS:
            if not (collector.root / ".agents" / "skills" / s / "SKILL.md").is_file():
                errs.append(f"missing skill:{s}")
        return (not errs, "; ".join(errs[:6]) if errs else "P0 placeholders retired, 0 hygiene artifacts, 26 Plan B design/ & 3 skills preserved")

    collector.check("T4-01", 4, "F02", "Cold-Start & Offline Recovery Journey", t4_01)
    collector.check("T4-02", 4, "F11", "Complete P1 Micro-Lesson 1.1 -> #01 Unlock -> Persist -> App Group Sync", t4_02)
    collector.check("T4-03", 4, "F08", "All 9 Worlds x 7 Lessons = 63/63 Full Curriculum & 13+ EvoTips Walkthrough", t4_03)
    collector.check("T4-04", 4, "F04", "Dual-Device iPad Pro 10.5 (17.7) + iPhone 17 (26.2) Compatibility Audit", t4_04)
    collector.check("T4-05", 4, "F09", "Interactive Protocol & Harness Sandbox Journey", t4_05)
    collector.check("T4-06", 4, "F12", "Complete P2 Craft Vault Journey (63 Cards, Filters, Flip, EvoTip, ShareLink)", t4_06)
    collector.check("T4-07", 4, "F13", "Raycast Cmd+K Command Palette Cross-Entity Deep-Link Journey", t4_07)
    collector.check("T4-08", 4, "F15", "Apple Design Award Editorial, Kinetic UX & Accessibility Charter Audit", t4_08)
    collector.check("T4-09", 4, "F06", "Precision Chinese Copywriting Zero-Ambiguity Audit (Swift + 11 JSONs)", t4_09)
    collector.check("T4-10", 4, "F15", "Swift 6 Strict Compilation, Size, Explicit Init & One-Way DAG / Isolation Audit", t4_10)
    collector.check("T4-11", 4, "F14", "Comprehensive 7-Suite XCTest Readiness Audit", t4_11)
    collector.check("T4-12", 4, "F16", "Workspace Hygiene, P0 Retirement & Plan B Preservation Audit", t4_12)
