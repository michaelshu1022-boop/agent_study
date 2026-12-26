from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_swift_lexer import SwiftFileEntry, filter_entries, get_swift_entries


def _join_dir_code(entries: dict[str, SwiftFileEntry], prefix: str) -> tuple[int, str, str]:
    items = filter_entries(entries, (prefix,))
    code = "\n".join(e.lex.code for e in items if e.lex is not None)
    src = "\n".join(e.src for e in items if e.src is not None)
    return len(items), code, src


def run_tier1_ui(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)

    # ---------------- F09: Deterministic Interactive Lab Engines & Practice Arena (6 checks) ----------------
    def t1_f09_01() -> tuple[bool, str]:
        cnt, code, _ = _join_dir_code(entries, "AgentStudy/InteractiveLabs/")
        has_eval = "PracticeAttemptEvaluator" in code
        has_sendable = "Sendable" in code
        has_order = "requiresExactOrder" in code
        has_all5 = all(
            k in code
            for k in ("packetAssembly", "toxicLineHunt", "protocolRoutingStepper", "guardSwitchReplay", "clinicTriage")
        ) or ("ChallengeArchetype" in code and "correctItemIDs" in code)
        ok = cnt >= 4 and has_eval and has_sendable and has_order and has_all5
        return ok, f"files={cnt}, evaluator={has_eval}, Sendable={has_sendable}, order={has_order}, archetypes={has_all5}"

    def t1_f09_02() -> tuple[bool, str]:
        _, code, src = _join_dir_code(entries, "AgentStudy/InteractiveLabs/")
        states = (
            ("submitted",),
            ("working",),
            ("inputRequired", "input-required"),
            ("authRequired", "auth-required"),
            ("completed",),
            ("failed",),
            ("canceled", "cancelled"),
            ("rejected",),
        )
        missing = [alts[0] for alts in states if not any(a in src for a in alts)]
        has_ctx = "contextId" in src or "contextID" in code
        has_term = bool(re.search(r"\b(?:isTerminal|terminal)\b", code, re.I))
        ok = not missing and has_ctx and has_term
        return ok, f"missing_states={missing}, contextId={has_ctx}, terminal_guard={has_term}"

    def t1_f09_03() -> tuple[bool, str]:
        _, code, src = _join_dir_code(entries, "AgentStudy/InteractiveLabs/")
        has_scrub = bool(re.search(r"\b(?:HarnessTraceScrubber|Scrubber|Trajectory|stepIndex)\b", code, re.I))
        has_guards = len(re.findall(r"\b(?:guard|toggle|Toggle|Bool)\b", code)) >= 3
        has_leaf_state = "@State" in code
        ok = has_scrub and has_guards and has_leaf_state
        return ok, f"scrubber={has_scrub}, guard_switches={has_guards}, leaf_state={has_leaf_state}"

    def t1_f09_04() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/InteractiveLabs/")
        has_toxic = bool(re.search(r"\bToxicSchema\w*View\b", code))
        has_capsule = bool(re.search(r"\bPacketCapsule\w*View\b", code))
        has_buttons = "Button(" in code or "Button {" in code
        ok = has_toxic and has_capsule and has_buttons
        return ok, f"toxic_view={has_toxic}, capsule_view={has_capsule}, tap_buttons={has_buttons}"

    def t1_f09_05() -> tuple[bool, str]:
        _, pl_code, _ = _join_dir_code(entries, "AgentStudy/Features/PracticeLab/")
        _, lab_code, _ = _join_dir_code(entries, "AgentStudy/InteractiveLabs/")
        _, ml_code, _ = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        f9_code = pl_code + "\n" + lab_code
        has_sheet = "CoachingFeedbackSheetView" in f9_code
        has_parts = all(k in f9_code for k in ("whatHit", "prodBlast", "mantra"))
        has_detents = "presentationDetents" in f9_code or "presentationDetents" in ml_code
        has_haptics = "sensoryFeedback" in f9_code
        ok = has_sheet and has_parts and has_detents and has_haptics
        return ok, f"sheet={has_sheet}, 3parts={has_parts}, detents={has_detents}, sensoryFeedback={has_haptics}"

    def t1_f09_06() -> tuple[bool, str]:
        cnt, code, _ = _join_dir_code(entries, "AgentStudy/Features/PracticeLab/")
        lab_cnt, _, _ = _join_dir_code(entries, "AgentStudy/InteractiveLabs/")
        has_host = bool(re.search(r"\bPracticeArena\w*View\b", code))
        has_labs = bool(re.search(r"\b(?:A2ATaskLifecycleSimView|HarnessTraceScrubberLabView|ToxicSchemaAuditorLabView|PacketCapsuleAssemblerView)\b", code))
        ok = cnt >= 1 and (cnt + lab_cnt) >= 6 and has_host and has_labs
        return ok, f"pl_files={cnt}, total_f09_files={cnt + lab_cnt}, arena_host={has_host}, mounts_labs={has_labs}"

    collector.check("T1-F09-01", 1, "F09", "InteractiveLabs contains Sendable PracticeAttemptEvaluator for all 5 archetypes", t1_f09_01)
    collector.check("T1-F09-02", 1, "F09", "A2A 8-state lifecycle simulator models terminal-is-final & contextId", t1_f09_02)
    collector.check("T1-F09-03", 1, "F09", "Harness trajectory scrubber models 6 steps & 3 guardrail switches with leaf @State", t1_f09_03)
    collector.check("T1-F09-04", 1, "F09", "ToxicSchemaAuditor & PacketCapsuleAssembler views use tap selection", t1_f09_04)
    collector.check("T1-F09-05", 1, "F09", "CoachingFeedbackSheetView renders 3-part coaching with half-sheet detents & haptics", t1_f09_05)
    collector.check("T1-F09-06", 1, "F09", "PracticeArenaHostView mounts interactive labs for PracticeLab tab", t1_f09_06)

    # ---------------- F10: 9-World 3-Act Learning Star Map (6 checks) ----------------
    def t1_f10_01() -> tuple[bool, str]:
        cnt, code, _ = _join_dir_code(entries, "AgentStudy/Features/PathMap/")
        has_views = "PathMapScreenView" in code and "View" in code
        return (cnt >= 4 and has_views, f"PathMap files={cnt} (need >= 4), PathMapScreenView={has_views}")

    def t1_f10_02() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/PathMap/")
        has_mge = "matchedGeometryEffect" in code
        has_spring = bool(re.search(r"\b(?:standardSpring|snappySpring)\b|\.\s*spring\s*\(", code))
        has_select = "selectPillar" in code
        has_haptic = "sensoryFeedback" in code
        ok = has_mge and has_spring and has_select and has_haptic
        return ok, f"matchedGeometryEffect={has_mge}, spring={has_spring}, selectPillar={has_select}, sensoryFeedback={has_haptic}"

    def t1_f10_03() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/PathMap/")
        has_draw = ("Canvas" in code or "Shape" in code) and "Path" in code
        has_dash = "dash" in code or "StrokeStyle" in code or "addCurve" in code or "addQuadCurve" in code or "sin(" in code
        return (has_draw and has_dash, f"Canvas/Shape+Path={has_draw}, curved/dashed={has_dash}")

    def t1_f10_04() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/PathMap/")
        has_tap = "minimumTapTarget" in code or bool(re.search(r"\b(?:minHeight|minWidth|height|width)\s*:\s*44\b", code))
        has_foreach = "ForEach(" in code
        has_badge = "SemanticStatusBadgeView" in code or "statusVerified" in code or "checkmark" in code
        return (has_tap and has_foreach and has_badge, f"tap44={has_tap}, ForEach={has_foreach}, triple_status={has_badge}")

    def t1_f10_05() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/PathMap/")
        ok = "ArcSpaceFrameView" in code and "activePillar" in code
        return ok, "PathMap wraps active world inside ArcSpaceFrameView synced to activePillar" if ok else "Missing ArcSpaceFrameView + activePillar"

    def t1_f10_06() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/PathMap/")
        has_mono = "monospacedDigit" in code
        has_hud = "streakDays" in code and "freezeShields" in code
        has_pop = "popover" in code or "sheet" in code
        return (has_mono and has_hud and has_pop, f"monospacedDigit={has_mono}, streak+shield={has_hud}, popover/sheet={has_pop}")

    collector.check("T1-F10-01", 1, "F10", "Features/PathMap decomposed into >= 4 modular SwiftUI views", t1_f10_01)
    collector.check("T1-F10-02", 1, "F10", "World/Act switcher uses matchedGeometryEffect, spring, selectPillar & sensoryFeedback", t1_f10_02)
    collector.check("T1-F10-03", 1, "F10", "Winding skill path renders custom Canvas/Path curved dashed route", t1_f10_03)
    collector.check("T1-F10-04", 1, "F10", "Stepping-stone nodes enforce >= 44pt tap target, ForEach & status encoding", t1_f10_04)
    collector.check("T1-F10-05", 1, "F10", "PathMap integrates ArcSpaceFrameView synchronized with activePillar", t1_f10_05)
    collector.check("T1-F10-06", 1, "F10", "Streak & freeze-shield HUD uses monospacedDigit and info popover", t1_f10_06)

    # ---------------- F11: Craft Tactile Brick Micro-Lesson Engine (6 checks) ----------------
    def t1_f11_01() -> tuple[bool, str]:
        cnt, code, _ = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        has_store = "@MainActor" in code and "@Observable" in code
        has_runner = "MicroLessonRunnerView" in code
        return (cnt >= 5 and has_store and has_runner, f"MicroLesson files={cnt} (need >= 5), store={has_store}, runner={has_runner}")

    def t1_f11_02() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        has_bottom = "adaptiveBottomActionBar" in code or "safeAreaInset(edge: .bottom" in code
        has_prog = bool(re.search(r"0\s*\.\.<\s*6|segments|progress|stepIndex", code, re.I))
        return (has_bottom and has_prog, f"sticky_bottom={has_bottom}, 6_segment_progress={has_prog}")

    def t1_f11_03() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        has_inset = "isInset: true" in code or "surfaceInset" in code
        has_qc = "quickCheck" in code and "correctIndex" in code
        return (has_inset and has_qc, f"inset_hook_callout={has_inset}, quickCheck={has_qc}")

    def t1_f11_04() -> tuple[bool, str]:
        _, code, src = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        has_dual = "humanViewSummary" in code and "modelViewMono" in code
        has_mono = any(
            tok in code
            for tok in ("protocolCode", "protocolBadge", "monoCode", "design: .monospaced", ".monospaced()")
        )
        has_leaf = "@State" in code
        return (has_dual and has_mono and has_leaf, f"dual_fields={has_dual}, SFMono={has_mono}, leaf_state={has_leaf}")

    def t1_f11_05() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        has_drawer = "protocolDrawer" in code and "monoPayload" in code and "annotations" in code
        has_collapsed = bool(re.search(r"@State\s+private\s+var\s+\w*(?:Expanded|Open|Shown)\w*\s*(?::\s*Bool)?\s*=\s*false", code, re.I)) or "= false" in code
        return (has_drawer and has_collapsed, f"drawer_fields={has_drawer}, collapsed_default={has_collapsed}")

    def t1_f11_06() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/MicroLesson/")
        has_complete = "completeLesson(" in code
        has_vault = "vaultCard" in code
        has_evo = "evolutionTip" in code
        return (has_complete and has_vault and has_evo, f"completeLesson={has_complete}, vaultCard={has_vault}, evolutionTip={has_evo}")

    collector.check("T1-F11-01", 1, "F11", "Features/MicroLesson decomposed into >= 5 files with @MainActor @Observable store", t1_f11_01)
    collector.check("T1-F11-02", 1, "F11", "MicroLessonRunnerView renders 6-segment progress & sticky thumb CTA", t1_f11_02)
    collector.check("T1-F11-03", 1, "F11", "Wild Hook Callout uses surfaceInset well & inline 20s Quick Check", t1_f11_03)
    collector.check("T1-F11-04", 1, "F11", "Dual-Perspective X-Ray Card toggles human UI <-> model JSON with SF Mono", t1_f11_04)
    collector.check("T1-F11-05", 1, "F11", "Protocol Trace Drawer defaults collapsed and shows wire payload + annotations", t1_f11_05)
    collector.check("T1-F11-06", 1, "F11", "Takeaway celebration unlocks vault card, renders evolutionTip & calls completeLesson", t1_f11_06)

    # ---------------- F12: Complete Craft Vault (6 checks) ----------------
    def t1_f12_01() -> tuple[bool, str]:
        cnt, code, _ = _join_dir_code(entries, "AgentStudy/Features/CraftDeck/")
        has_store = "@MainActor" in code and "@Observable" in code and "CraftVaultStore" in code
        has_evo = "EvolutionTipCardView" in code
        has_detail = "VaultCardDetailView" in code
        return (cnt >= 4 and has_store and has_evo and has_detail, f"files={cnt}, store={has_store}, detail={has_detail}, evoCard={has_evo}")

    def t1_f12_02() -> tuple[bool, str]:
        _, code, src = _join_dir_code(entries, "AgentStudy/Features/CraftDeck/")
        filters = ("全部", "已解锁", "已收藏", "已掌握", "含版本演进")
        missing = [f for f in filters if f not in src]
        has_world_tag = "PillarID" in code and ("tags" in code or "selectedTag" in code)
        return (not missing and has_world_tag, f"missing_filters={missing}, world_and_tag={has_world_tag}")

    def t1_f12_03() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/CraftDeck/")
        has_unavail = "ContentUnavailableView" in code
        has_search = "searchQuery" in code or "searchable" in code or "TextField" in code
        return (has_unavail and has_search, f"ContentUnavailableView={has_unavail}, search={has_search}")

    def t1_f12_04() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/CraftDeck/")
        has_grid = "LazyVGrid" in code or "horizontalSizeClass" in code
        has_mono = "monospacedDigit" in code
        return (has_grid and has_mono, f"adaptive_grid={has_grid}, monospacedDigit={has_mono}")

    def t1_f12_05() -> tuple[bool, str]:
        _, code, src = _join_dir_code(entries, "AgentStudy/Features/CraftDeck/")
        has_flip = "极简人话版" in src and "标准协议报文版" in src
        has_toggles = "toggleFavorite" in code and "toggleMastery" in code
        has_share = "ShareLink" in code
        has_jump = ".microLesson(" in code
        return (has_flip and has_toggles and has_share and has_jump, f"flip={has_flip}, toggles={has_toggles}, ShareLink={has_share}, jumpLesson={has_jump}")

    def t1_f12_06() -> tuple[bool, str]:
        _, code, _ = _join_dir_code(entries, "AgentStudy/Features/CraftDeck/")
        req = ("EvolutionTipCardView", "badgeMono", "legacyBehavior", "modernStandard", "migrationAction")
        missing = [r for r in req if r not in code]
        return (not missing, f"EvolutionTipCardView missing: {missing}" if missing else "EvolutionTipCardView renders all 4 structured evolution fields")

    collector.check("T1-F12-01", 1, "F12", "Features/CraftDeck decomposed into >= 4 files with CraftVaultStore & Detail/Evo views", t1_f12_01)
    collector.check("T1-F12-02", 1, "F12", "Craft Vault supports 9-world, 5-status & canonical tag filtering", t1_f12_02)
    collector.check("T1-F12-03", 1, "F12", "Craft Vault provides live search with ContentUnavailableView empty state", t1_f12_03)
    collector.check("T1-F12-04", 1, "F12", "Craft Vault uses adaptive grid layout & monospacedDigit counters", t1_f12_04)
    collector.check("T1-F12-05", 1, "F12", "VaultCardDetailView supports plain/protocol flip, fav/mastery, ShareLink & lesson jump", t1_f12_05)
    collector.check("T1-F12-06", 1, "F12", "EvolutionTipCardView renders badgeMono, legacyBehavior, modernStandard & migrationAction", t1_f12_06)

    # ---------------- F13: Dual-Device Adaptive Root Shells & Command Palette (6 checks) ----------------
    def t1_f13_01() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/AppDestinationRouterView.swift")
        if e is None or e.lex is None:
            return False, "Missing AgentStudy/App/AppDestinationRouterView.swift"
        code = e.lex.code
        req = (".worldOverview", ".microLesson", ".vaultCardDetail", ".customizationStudio")
        missing = [r for r in req if r not in code]
        return (not missing, f"AppDestinationRouterView missing cases: {missing}" if missing else "AppDestinationRouterView centralizes all 4 AppDestination routes")

    def t1_f13_02() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/CompactTabShellView.swift")
        if e is None or e.lex is None:
            return False, "Missing AgentStudy/App/CompactTabShellView.swift"
        code = e.lex.code
        has_sub = "[pathFor:" in code
        has_adapt = "adaptiveNavigationBarHidden" in code
        has_tabs = all(v in code for v in ("PathMapScreenView", "CraftVaultBrowserView", "PracticeArenaHostView"))
        has_router = "AppDestinationRouterView" in code
        return (has_sub and has_adapt and has_tabs and has_router, f"subscript={has_sub}, adaptiveNav={has_adapt}, tabs={has_tabs}, router={has_router}")

    def t1_f13_03() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/RegularSplitShellView.swift")
        if e is None or e.lex is None:
            return False, "Missing AgentStudy/App/RegularSplitShellView.swift"
        code = e.lex.code
        has_sub = "[pathFor:" in code
        has_tabs = all(v in code for v in ("PathMapScreenView", "CraftVaultBrowserView", "PracticeArenaHostView"))
        has_router = "AppDestinationRouterView" in code
        has_counts = "completedChapterIDs" in code or "completedCount" in code
        return (has_sub and has_tabs and has_router and has_counts, f"subscript={has_sub}, tabs={has_tabs}, router={has_router}, completion_counts={has_counts}")

    def t1_f13_04() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/AgentStudyApp.swift")
        if e is None or e.src is None:
            return False, "Missing AgentStudy/App/AgentStudyApp.swift"
        src = e.src
        route_e = entries.get("AgentStudy/Models/AppRoute.swift")
        route_src = route_e.src if (route_e is not None and route_e.src is not None) else ""
        has_k = '"k"' in src and "keyboardShortcut" in src
        has_14 = all(f'"{n}"' in src for n in ("1", "2", "3", "4")) or (
            "shortcutDigit" in src and all(f'"{n}"' in route_src for n in ("1", "2", "3", "4"))
        )
        return (has_k and has_14, f"cmd_K={has_k}, cmd_1_4={has_14}")

    def t1_f13_05() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/CommandPaletteSheetView.swift")
        if e is None or e.lex is None:
            return False, "Missing AgentStudy/App/CommandPaletteSheetView.swift"
        code = e.lex.code
        has_icon_only = "labelStyle(.iconOnly)" in code
        has_44 = "minimumTapTarget" in code or bool(re.search(r"\b(?:minWidth|width|minHeight|height)\s*:\s*44\b", code))
        has_unavail = "ContentUnavailableView" in code
        has_deep = ".microLesson(" in code and ".vaultCardDetail(" in code
        return (has_icon_only and has_44 and has_unavail and has_deep, f"iconOnly={has_icon_only}, 44pt={has_44}, emptyView={has_unavail}, deepLinks={has_deep}")

    def t1_f13_06() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/RootAdaptiveShellView.swift")
        if e is None or e.lex is None:
            return False, "Missing AgentStudy/App/RootAdaptiveShellView.swift"
        code = e.lex.code
        app_e = entries.get("AgentStudy/App/AgentStudyApp.swift")
        app_code = app_e.lex.code if (app_e is not None and app_e.lex is not None) else ""
        has_regular = bool(re.search(r"horizontalSizeClass\s*==\s*\.regular", code))
        has_load = (
            "loadInitialDataIfNeeded" in code
            or ".task" in code
            or "loadInitialDataIfNeeded" in app_code
            or ".task" in app_code
        )
        return (has_regular and has_load, f"sizeClass_regular={has_regular}, initial_load={has_load}")

    collector.check("T1-F13-01", 1, "F13", "AppDestinationRouterView routes all 4 AppDestination cases", t1_f13_01)
    collector.check("T1-F13-02", 1, "F13", "CompactTabShellView wires real tabs, subscript(pathFor:) & adaptiveNavBarHidden", t1_f13_02)
    collector.check("T1-F13-03", 1, "F13", "RegularSplitShellView wires 3-Act sidebar counts, real tabs & subscript(pathFor:)", t1_f13_03)
    collector.check("T1-F13-04", 1, "F13", "AgentStudyApp preserves Cmd+K and Cmd+1..4 hardware shortcuts", t1_f13_04)
    collector.check("T1-F13-05", 1, "F13", "CommandPaletteSheetView enforces 44pt iconOnly clear, empty view & deep links", t1_f13_05)
    collector.check("T1-F13-06", 1, "F13", "RootAdaptiveShellView checks horizontalSizeClass == .regular & loads initial state", t1_f13_06)
