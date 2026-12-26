from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_swift_a11y_copy import (
    audit_anti_slop,
    audit_embedded_long_prose,
    audit_heart_penalty_ban,
    audit_p0_retirement_and_hygiene,
    audit_reduce_motion,
    audit_tap_targets_and_buttons,
)
from p1_p2_swift_lexer import SwiftFileEntry, filter_entries, get_swift_entries
from p1_p2_swift_static import audit_paired_ios17_fallbacks, audit_swiftui_pro_rules


def _sw_hits(entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...], rules: frozenset[str]) -> list[str]:
    matched = filter_entries(entries, prefixes)
    if not matched:
        return [f"No Swift files found under {', '.join(prefixes)}"]
    out: list[str] = []
    for e in matched:
        if e.lex is None or e.src is None:
            continue
        for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
            if rid in rules:
                out.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
    return out


def run_tier2_ui(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)
    p0 = audit_p0_retirement_and_hygiene(collector.root, entries)

    # ---------------- F09: InteractiveLabs & PracticeLab Negative Guards (5 checks) ----------------
    def t2_f09_01() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/")):
            return False, "No Swift files found under InteractiveLabs/ or PracticeLab/"
        hits = audit_heart_penalty_ban(entries, ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/"))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero heart/life penalty mechanics in InteractiveLabs/ & PracticeLab/")

    def t2_f09_02() -> tuple[bool, str]:
        labs = filter_entries(entries, ("AgentStudy/InteractiveLabs/",))
        if not labs:
            return False, "Missing AgentStudy/InteractiveLabs/ files"
        hits = [e.rel_path for e in labs if e.lex and "AppStateStore" in e.lex.code]
        return (not hits, f"InteractiveLabs must not mutate AppStateStore directly: {hits}" if hits else "InteractiveLabs state cleanly leaf-localized (zero AppStateStore coupling)")

    def t2_f09_03() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/"), frozenset({"SW-16"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero UIKit haptic generators in InteractiveLabs/ & PracticeLab/")

    def t2_f09_04() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/"), frozenset({"SW-05"}))
        for e in filter_entries(entries, ("AgentStudy/InteractiveLabs/", "AgentStudy/Features/PracticeLab/")):
            if e.lex and re.search(r"func\s+`?if`?\s*<", e.lex.code):
                hits.append(f"{e.rel_path} defines structural-identity-breaking View.if helper")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero AnyView or View.if helpers in InteractiveLabs/ & PracticeLab/")

    def t2_f09_05() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/InteractiveLabs/",), frozenset({"SW-08"}))
        for e in filter_entries(entries, ("AgentStudy/InteractiveLabs/",)):
            if e.lex and "@unchecked Sendable" in e.lex.code:
                hits.append(f"{e.rel_path} uses @unchecked Sendable")
        return (not hits, "; ".join(hits[:5]) if hits else "InteractiveLabs uses strict Sendable with zero @unchecked Sendable or DispatchQueue")

    collector.check("T2-F09-01", 2, "F09", "Zero heart/HP deduction mechanics in InteractiveLabs/ & PracticeLab/", t2_f09_01)
    collector.check("T2-F09-02", 2, "F09", "InteractiveLabs keeps high-frequency state leaf-localized (no AppStateStore coupling)", t2_f09_02)
    collector.check("T2-F09-03", 2, "F09", "Zero UIImpactFeedbackGenerator/UIKit haptics in InteractiveLabs/ & PracticeLab/", t2_f09_03)
    collector.check("T2-F09-04", 2, "F09", "Zero AnyView or View.if helpers in InteractiveLabs/ & PracticeLab/", t2_f09_04)
    collector.check("T2-F09-05", 2, "F09", "Zero @unchecked Sendable or DispatchQueue in InteractiveLabs/", t2_f09_05)

    # ---------------- F10: PathMap Negative Guards (5 checks) ----------------
    def t2_f10_01() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/Features/PathMap/",), frozenset({"SW-18"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero .repeatForever / Timer idle-CPU animations in PathMap/")

    def t2_f10_02() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/Features/PathMap/",), frozenset({"SW-30"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero variable-shape top-level if/switch inside ForEach in PathMap/")

    def t2_f10_03() -> tuple[bool, str]:
        pm = filter_entries(entries, ("AgentStudy/Features/PathMap/",))
        if not pm:
            return False, "Missing Features/PathMap/ files"
        hits = audit_reduce_motion(entries, ("AgentStudy/Features/PathMap/",))
        has_any = any(e.lex and "accessibilityReduceMotion" in e.lex.code for e in pm)
        if not has_any:
            hits.append("Features/PathMap/ missing @Environment(\\.accessibilityReduceMotion)")
        return (not hits, "; ".join(hits[:5]) if hits else "Features/PathMap/ honors accessibilityReduceMotion")

    def t2_f10_04() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/Features/PathMap/",)):
            return False, "No Swift files found under Features/PathMap/"
        tap_issues, icon_issues = audit_tap_targets_and_buttons(entries, ("AgentStudy/Features/PathMap/",))
        all_i = tap_issues + icon_issues
        return (not all_i, "; ".join(all_i[:5]) if all_i else "PathMap uses native Buttons (zero .onTapGesture / unlabeled icon buttons)")

    def t2_f10_05() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/Features/PathMap/",)):
            return False, "No Swift files found under Features/PathMap/"
        slop = audit_anti_slop(entries, ("AgentStudy/Features/PathMap/",))
        hits = slop["emoji_ui"]
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Emoji UI icons in Features/PathMap/")

    collector.check("T2-F10-01", 2, "F10", "Zero .repeatForever / Timer idle-CPU animations in Features/PathMap/", t2_f10_01)
    collector.check("T2-F10-02", 2, "F10", "Zero variable-shape ForEach branching in Features/PathMap/", t2_f10_02)
    collector.check("T2-F10-03", 2, "F10", "Features/PathMap/ honors accessibilityReduceMotion", t2_f10_03)
    collector.check("T2-F10-04", 2, "F10", "PathMap uses native Button controls (zero .onTapGesture hacks)", t2_f10_04)
    collector.check("T2-F10-05", 2, "F10", "Zero Emoji UI icons in Features/PathMap/", t2_f10_05)

    # ---------------- F11: MicroLesson Negative Guards (5 checks) ----------------
    def t2_f11_01() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/Features/MicroLesson/",)):
            return False, "No Swift files found under Features/MicroLesson/"
        slop = audit_anti_slop(entries, ("AgentStudy/Features/MicroLesson/",))
        hits = slop["left_bar"]
        return (not hits, "; ".join(hits[:5]) if hits else "Zero 4pt colored left-edge accent bars in Features/MicroLesson/")

    def t2_f11_02() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/Features/MicroLesson/",), frozenset({"SW-32"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero fixed Font.system(size:) text styles in Features/MicroLesson/")

    def t2_f11_03() -> tuple[bool, str]:
        ml = filter_entries(entries, ("AgentStudy/Features/MicroLesson/",))
        if not ml:
            return False, "Missing Features/MicroLesson/ files"
        hits = audit_reduce_motion(entries, ("AgentStudy/Features/MicroLesson/",))
        has_any = any(e.lex and "accessibilityReduceMotion" in e.lex.code for e in ml)
        if not has_any:
            hits.append("Features/MicroLesson/ missing @Environment(\\.accessibilityReduceMotion)")
        return (not hits, "; ".join(hits[:5]) if hits else "Features/MicroLesson/ honors accessibilityReduceMotion")

    def t2_f11_04() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/Features/MicroLesson/",)):
            return False, "No Swift files found under Features/MicroLesson/"
        hits = audit_embedded_long_prose(entries, ("AgentStudy/Features/MicroLesson/",))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero hardcoded long lesson prose in Features/MicroLesson/ Swift files")

    def t2_f11_05() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/Features/MicroLesson/",), frozenset({"SW-26"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Text() + Text() concatenation anti-patterns in Features/MicroLesson/")

    collector.check("T2-F11-01", 2, "F11", "Zero 4pt colored left-edge accent bars in Features/MicroLesson/", t2_f11_01)
    collector.check("T2-F11-02", 2, "F11", "Zero fixed Font.system(size:) text styles in Features/MicroLesson/", t2_f11_02)
    collector.check("T2-F11-03", 2, "F11", "Features/MicroLesson/ honors accessibilityReduceMotion", t2_f11_03)
    collector.check("T2-F11-04", 2, "F11", "Zero hardcoded long lesson prose in Features/MicroLesson/ Swift files", t2_f11_04)
    collector.check("T2-F11-05", 2, "F11", "Zero Text() + Text() concatenation anti-patterns in Features/MicroLesson/", t2_f11_05)

    # ---------------- F12: CraftDeck Vault Negative Guards (5 checks) ----------------
    def t2_f12_01() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/Features/CraftDeck/",), frozenset({"SW-05", "SW-30"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero AnyView or variable-shape ForEach in Features/CraftDeck/")

    def t2_f12_02() -> tuple[bool, str]:
        cd = filter_entries(entries, ("AgentStudy/Features/CraftDeck/",))
        if not cd:
            return False, "Missing Features/CraftDeck/ files"
        hits = audit_reduce_motion(entries, ("AgentStudy/Features/CraftDeck/",))
        has_any = any(e.lex and "accessibilityReduceMotion" in e.lex.code for e in cd)
        if not has_any:
            hits.append("Features/CraftDeck/ missing @Environment(\\.accessibilityReduceMotion)")
        return (not hits, "; ".join(hits[:5]) if hits else "Features/CraftDeck/ honors accessibilityReduceMotion")

    def t2_f12_03() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/Features/CraftDeck/",), frozenset({"SW-14", "SW-32"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Font.system(size:) or .caption2 in Features/CraftDeck/")

    def t2_f12_04() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/Features/CraftDeck/",)):
            return False, "No Swift files found under Features/CraftDeck/"
        slop = audit_anti_slop(entries, ("AgentStudy/Features/CraftDeck/",))
        hits = slop["pure_black"] + slop["emoji_ui"] + slop["left_bar"] + slop["banned_font"]
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Anti-AI-Slop (#000000/Emoji/4pt-bar/banned fonts) in Features/CraftDeck/")

    def t2_f12_05() -> tuple[bool, str]:
        cd = filter_entries(entries, ("AgentStudy/Features/CraftDeck/",))
        if not cd:
            return False, "Missing Features/CraftDeck/ files"
        hits: list[str] = []
        has_search_impl = False
        for e in cd:
            if e.lex is None:
                continue
            c = e.lex.code
            if (
                "localizedStandardContains" in c
                or re.search(r"\b(?:appState|dataService|curriculumService)\s*\.\s*search\s*\(", c)
            ):
                has_search_impl = True
            if re.search(r"lowercased\s*\(\s*\)\s*\.\s*contains\s*\(", c):
                hits.append(f"{e.rel_path} uses raw lowercased().contains()")
        if not has_search_impl:
            hits.append("Features/CraftDeck/ should use localizedStandardContains or delegate to appState/dataService.search(")
        return (not hits, "; ".join(hits[:5]) if hits else "CraftDeck uses localizedStandardContains or delegated search (no raw lowercased().contains)")

    collector.check("T2-F12-01", 2, "F12", "Zero AnyView or variable-shape ForEach in Features/CraftDeck/", t2_f12_01)
    collector.check("T2-F12-02", 2, "F12", "Features/CraftDeck/ honors accessibilityReduceMotion", t2_f12_02)
    collector.check("T2-F12-03", 2, "F12", "Zero Font.system(size:) or .caption2 in Features/CraftDeck/", t2_f12_03)
    collector.check("T2-F12-04", 2, "F12", "Zero #000000 or Emoji UI icons in Features/CraftDeck/", t2_f12_04)
    collector.check("T2-F12-05", 2, "F12", "CraftDeck filters with localizedStandardContains (zero raw lowercased().contains)", t2_f12_05)

    # ---------------- F13: App Shells & Command Palette Negative Guards (6 checks) ----------------
    def t2_f13_01() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/App/",)):
            return False, "No Swift files found under AgentStudy/App/"
        hits = p0["p0_files"] + p0["p0_refs"]
        return (not hits, "; ".join(hits[:5]) if hits else "P0StageCanvasView & ChapterPreviewDetailView retired with zero references")

    def t2_f13_02() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/App/",), frozenset({"SW-21"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero horizontalSizeClass != .compact in AgentStudy/App/")

    def t2_f13_03() -> tuple[bool, str]:
        hits = _sw_hits(entries, ("AgentStudy/App/",), frozenset({"SW-06"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Binding(get:set:) in CompactTabShellView/RegularSplitShellView")

    def t2_f13_04() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/App/",)):
            return False, "No Swift files found under AgentStudy/App/"
        hits = p0["p0_copy"]
        return (not hits, "; ".join(hits[:5]) if hits else "Zero stale P0 placeholder copy in AgentStudy/App/")

    def t2_f13_05() -> tuple[bool, str]:
        e = entries.get("AgentStudy/App/CommandPaletteSheetView.swift")
        if e is None or e.lex is None:
            return False, "Missing CommandPaletteSheetView.swift"
        code = e.lex.code
        ok = "labelStyle(.iconOnly)" in code and (
            "minimumTapTarget" in code or bool(re.search(r"(?:minWidth|width)\s*:\s*44", code))
        )
        return ok, "CommandPaletteSheetView clear button enforces 44x44pt + iconOnly" if ok else "CommandPaletteSheetView missing 44pt iconOnly clear button"

    def t2_f13_06() -> tuple[bool, str]:
        hits: list[str] = []
        for fname in ("CompactTabShellView.swift", "RegularSplitShellView.swift"):
            e = entries.get(f"AgentStudy/App/{fname}")
            if e is None or e.lex is None:
                hits.append(f"Missing {fname}")
                continue
            for ln, msg in audit_paired_ios17_fallbacks(e.lex.code):
                hits.append(f"{fname}:{ln} {msg}")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero unguarded .toolbar(.hidden) directly in Compact/Regular shells")

    collector.check("T2-F13-01", 2, "F13", "P0StageCanvasView & ChapterPreviewDetailView cleanly retired", t2_f13_01)
    collector.check("T2-F13-02", 2, "F13", "Zero horizontalSizeClass != .compact in AgentStudy/App/", t2_f13_02)
    collector.check("T2-F13-03", 2, "F13", "Zero Binding(get:set:) in AgentStudy/App/ shells", t2_f13_03)
    collector.check("T2-F13-04", 2, "F13", "Zero stale P0 placeholder copy in AgentStudy/App/", t2_f13_04)
    collector.check("T2-F13-05", 2, "F13", "CommandPaletteSheetView clear button enforces 44pt + .labelStyle(.iconOnly)", t2_f13_05)
    collector.check("T2-F13-06", 2, "F13", "Zero unguarded .toolbar(.hidden) in CompactTabShellView/RegularSplitShellView", t2_f13_06)
