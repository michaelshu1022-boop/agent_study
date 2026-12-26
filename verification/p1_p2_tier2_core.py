from __future__ import annotations

import re

from models import SuiteCollector
from p1_p2_models import WIDGET_SNAPSHOT_MAX_BYTES, WORLD08_DRIFT
from p1_p2_swift_a11y_copy import audit_embedded_long_prose, audit_p0_retirement_and_hygiene
from p1_p2_swift_lexer import SwiftFileEntry, filter_entries, get_swift_entries
from p1_p2_swift_static import (
    audit_availability_guards,
    audit_paired_ios17_fallbacks,
    audit_swiftui_pro_rules,
)


def _collect_sw_hits(
    entries: dict[str, SwiftFileEntry],
    prefixes: tuple[str, ...],
    rule_ids: frozenset[str],
) -> list[str]:
    matched = filter_entries(entries, prefixes)
    if not matched:
        return [f"No Swift files found under {', '.join(prefixes)}"]
    hits: list[str] = []
    for e in matched:
        if e.lex is None or e.src is None:
            continue
        for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
            if rid in rule_ids:
                hits.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
    return hits


def _require_entries(entries: dict[str, SwiftFileEntry], prefixes: tuple[str, ...]) -> list[SwiftFileEntry]:
    return filter_entries(entries, prefixes)


def run_tier2_core(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)
    p0_hygiene = audit_p0_retirement_and_hygiene(collector.root, entries)

    # ---------------- F01: Models Boundary & Negative Guards (5 checks) ----------------
    def t2_f01_01() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/Models/",), frozenset({"SW-09"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero legacy ObservableObject/Combine wrappers in Models/")

    def t2_f01_02() -> tuple[bool, str]:
        matched = _require_entries(entries, ("AgentStudy/Models/",))
        if not matched:
            return False, "No Swift files found under AgentStudy/Models/"
        hits: list[str] = []
        for e in matched:
            if e.lex is None:
                continue
            if re.search(r"^\s*import\s+(?:SwiftUI|UIKit)\b", e.lex.code, re.M):
                hits.append(f"{e.rel_path} imports SwiftUI/UIKit")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero import SwiftUI/UIKit in AgentStudy/Models/")

    def t2_f01_03() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/Models/",), frozenset({"SW-28"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero force-unwraps/try!/as!/fatalError in AgentStudy/Models/")

    def t2_f01_04() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/Models/",), frozenset({"SW-07"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero String(format:) in AgentStudy/Models/")

    def t2_f01_05() -> tuple[bool, str]:
        matched = _require_entries(entries, ("AgentStudy/Models/",))
        if not matched:
            return False, "No Swift files found under AgentStudy/Models/"
        hits: list[str] = []
        for e in matched:
            if e.lex is None:
                continue
            for s in e.lex.strings:
                if WORLD08_DRIFT in s.text:
                    hits.append(f"{e.rel_path}:{s.start_line} has World 08 drift '{WORLD08_DRIFT}'")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero World 08 title drift in Models/")

    collector.check("T2-F01-01", 2, "F01", "Zero ObservableObject/@Published legacy wrappers in Models/", t2_f01_01)
    collector.check("T2-F01-02", 2, "F01", "Zero import SwiftUI or UIKit in AgentStudy/Models/", t2_f01_02)
    collector.check("T2-F01-03", 2, "F01", "Zero try!/as!/fatalError in AgentStudy/Models/", t2_f01_03)
    collector.check("T2-F01-04", 2, "F01", "Zero String(format:) in AgentStudy/Models/", t2_f01_04)
    collector.check("T2-F01-05", 2, "F01", "Zero World 08 title drift ('极简与推理外骨骼岛') in Models/", t2_f01_05)

    # ---------------- F02: Persistence & App Group Sync Negative Guards (5 checks) ----------------
    def t2_f02_01() -> tuple[bool, str]:
        if not _require_entries(entries, ("AgentStudy/Models/", "AgentStudy/Services/")):
            return False, "No Swift files found under AgentStudy/Models/ or Services/"
        hits = p0_hygiene["mod12"]
        return (not hits, "; ".join(hits[:5]) if hits else "Zero hardcoded % 12 in WidgetAppIntents / Models / Services")

    def t2_f02_02() -> tuple[bool, str]:
        e = entries.get("AgentStudy/Models/WidgetSnapshotModels.swift")
        if e is None or e.lex is None:
            return False, "Missing WidgetSnapshotModels.swift"
        code = e.lex.code
        m = re.search(r"maxPayloadBytes\s*(?::\s*Int)?\s*=\s*([0-9_]+)", code)
        if m:
            val = int(m.group(1).replace("_", ""))
            if val <= WIDGET_SNAPSHOT_MAX_BYTES:
                return True, f"SharedWidgetSnapshotStore enforces maxPayloadBytes={val} (<= {WIDGET_SNAPSHOT_MAX_BYTES})"
            return False, f"maxPayloadBytes={val} exceeds {WIDGET_SNAPSHOT_MAX_BYTES} cap"
        m2 = re.search(r"count\s*<=\s*([0-9_]+)", code)
        if m2 and int(m2.group(1).replace("_", "")) <= WIDGET_SNAPSHOT_MAX_BYTES:
            return True, f"WidgetSnapshotModels enforces <= {m2.group(1)} bytes"
        return False, "Missing <= 16_384 byte payload cap in WidgetSnapshotModels.swift"

    def t2_f02_03() -> tuple[bool, str]:
        e = entries.get("AgentStudy/Services/ProgressPersistenceService.swift")
        if e is None or e.lex is None:
            return False, "Missing ProgressPersistenceService.swift"
        code = e.lex.code
        has_nonthrowing = bool(re.search(r"func\s+loadProgress\s*\(\s*\)\s*(?:async\s*)?->\s*StudyProgressSnapshot", code))
        has_catch = "catch" in code or "try?" in code
        return (has_nonthrowing and has_catch, f"nonthrowing_load={has_nonthrowing}, corrupt_fallback={has_catch}")

    def t2_f02_04() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/Services/",), frozenset({"SW-08"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero DispatchQueue/Thread.sleep in Services/")

    def t2_f02_05() -> tuple[bool, str]:
        targets = ("AgentStudy/Services/AppGroupSnapshotBridge.swift", "AgentStudy/Models/WidgetSnapshotModels.swift")
        hits: list[str] = []
        for rel in targets:
            e = entries.get(rel)
            if e is None or e.lex is None or e.src is None:
                hits.append(f"Missing {rel}")
                continue
            for rid, ln, msg in audit_swiftui_pro_rules(rel, e.src, e.lex):
                if rid == "SW-27":
                    hits.append(f"{rel}:{ln} {msg}")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero legacy Date() calls in AppGroupSnapshotBridge & WidgetSnapshotModels")

    collector.check("T2-F02-01", 2, "F02", "Zero hardcoded % 12 modulo in WidgetAppIntents/Models/Services", t2_f02_01)
    collector.check("T2-F02-02", 2, "F02", "SharedWidgetSnapshotStore enforces <= 16_384 byte cap", t2_f02_02)
    collector.check("T2-F02-03", 2, "F02", "ProgressPersistenceService recovers cleanly from missing/corrupt JSON", t2_f02_03)
    collector.check("T2-F02-04", 2, "F02", "Zero DispatchQueue/Thread.sleep in Services/", t2_f02_04)
    collector.check("T2-F02-05", 2, "F02", "Zero legacy Date() calls in AppGroupSnapshotBridge & WidgetSnapshotModels", t2_f02_05)

    # ---------------- F03: Curriculum Repository Negative Guards (5 checks) ----------------
    def t2_f03_01() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/Services/",), frozenset({"SW-07"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero String(format:) in Services/")

    def t2_f03_02() -> tuple[bool, str]:
        e = entries.get("AgentStudy/Services/CurriculumRepository.swift")
        if e is None or e.lex is None:
            return False, "Missing CurriculumRepository.swift"
        code = e.lex.code
        has_lsc = "localizedStandardContains" in code
        raw_contains = bool(re.search(r"lowercased\s*\(\s*\)\s*\.\s*contains\s*\(", code))
        return (has_lsc and not raw_contains, f"localizedStandardContains={has_lsc}, raw_lowercased_contains={raw_contains}")

    def t2_f03_03() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/Services/",), frozenset({"SW-28"}))
        for e in filter_entries(entries, ("AgentStudy/Services/",)):
            if e.lex and re.search(r"Bundle\.\w+\.url\([^)]*\)!", e.lex.code):
                hits.append(f"{e.rel_path} force-unwraps Bundle.url(...)!")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero try!/as!/Bundle.url! in Services/")

    def t2_f03_04() -> tuple[bool, str]:
        matched = _require_entries(entries, ("AgentStudy/Services/",))
        if not matched:
            return False, "No Swift files found under AgentStudy/Services/"
        hits: list[str] = []
        for e in matched:
            if e.lex and re.search(r"^\s*import\s+(?:SwiftUI|UIKit|Lottie)\b", e.lex.code, re.M):
                hits.append(f"{e.rel_path} imports forbidden UI framework")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero SwiftUI/UIKit/Lottie imports in Services/")

    def t2_f03_05() -> tuple[bool, str]:
        if not _require_entries(entries, ("AgentStudy/Services/", "AgentStudy/Models/")):
            return False, "No Swift files found under AgentStudy/Services/ or Models/"
        hits = audit_embedded_long_prose(entries, ("AgentStudy/Services/", "AgentStudy/Models/"))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero hardcoded long lesson prose embedded in Services/ or Models/")

    collector.check("T2-F03-01", 2, "F03", "Zero String(format:) in Services/", t2_f03_01)
    collector.check("T2-F03-02", 2, "F03", "CurriculumRepository uses localizedStandardContains (no raw .lowercased().contains)", t2_f03_02)
    collector.check("T2-F03-03", 2, "F03", "Zero try!/as!/force-unwrapped Bundle.url in Services/", t2_f03_03)
    collector.check("T2-F03-04", 2, "F03", "Zero import SwiftUI/UIKit/Lottie in Services/", t2_f03_04)
    collector.check("T2-F03-05", 2, "F03", "Zero hardcoded long Chinese prose in Services/ or Models/", t2_f03_05)

    # ---------------- F04: Dual-Device Availability & DesignSystem Negative Guards (5 checks) ----------------
    def t2_f04_01() -> tuple[bool, str]:
        matched = _require_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not matched:
            return False, "No Swift files found under AgentStudy/ or AgentStudyWidget/"
        hits: list[str] = []
        for e in matched:
            if e.lex is None:
                continue
            for ln, api, req, eff in audit_availability_guards(e.lex.code):
                if req == 26:
                    hits.append(f"{e.rel_path}:{ln} {api} requires iOS 26 (active={eff})")
        return (not hits, "; ".join(hits[:6]) if hits else "Zero unguarded iOS 26 APIs across entire production codebase")

    def t2_f04_02() -> tuple[bool, str]:
        matched = _require_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not matched:
            return False, "No Swift files found under AgentStudy/ or AgentStudyWidget/"
        hits: list[str] = []
        for e in matched:
            if e.lex is None:
                continue
            for ln, api, req, eff in audit_availability_guards(e.lex.code):
                if req == 18:
                    hits.append(f"{e.rel_path}:{ln} {api} requires iOS 18 (active={eff})")
        return (not hits, "; ".join(hits[:6]) if hits else "Zero unguarded iOS 18 APIs across entire production codebase")

    def t2_f04_03() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/",), frozenset({"SW-19"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero hardcoded .padding(.bottom, 34) (iPad Touch ID safe)")

    def t2_f04_04() -> tuple[bool, str]:
        hits = _collect_sw_hits(
            entries,
            ("AgentStudy/DesignSystem/", "AgentStudy/SharedDesignTokens/"),
            frozenset({"SW-01", "SW-02", "SW-15"}),
        )
        return (not hits, "; ".join(hits[:5]) if hits else "Zero UIKit/UIColor/UIScreen/UIDevice in DesignSystem & SharedDesignTokens")

    def t2_f04_05() -> tuple[bool, str]:
        hits = _collect_sw_hits(
            entries,
            ("AgentStudy/DesignSystem/", "AgentStudy/SharedDesignTokens/"),
            frozenset({"SW-32"}),
        )
        return (not hits, "; ".join(hits[:5]) if hits else "Zero fixed Font.system(size:) text styles in DesignSystem & SharedDesignTokens")

    collector.check("T2-F04-01", 2, "F04", "Zero unguarded iOS 26 APIs outside #available(iOS 26)", t2_f04_01)
    collector.check("T2-F04-02", 2, "F04", "Zero unguarded iOS 18 APIs outside #available(iOS 18)", t2_f04_02)
    collector.check("T2-F04-03", 2, "F04", "Zero hardcoded .padding(.bottom, 34) across AgentStudy/", t2_f04_03)
    collector.check("T2-F04-04", 2, "F04", "Zero UIKit/UIColor/UIScreen/UIDevice in DesignSystem & SharedDesignTokens", t2_f04_04)
    collector.check("T2-F04-05", 2, "F04", "Zero fixed Font.system(size:) text styles in DesignSystem & SharedDesignTokens", t2_f04_05)

    # ---------------- F05: P0 Hygiene & Deprecated API Negative Guards (5 checks) ----------------
    def t2_f05_01() -> tuple[bool, str]:
        if not _require_entries(entries, ("AgentStudy/",)):
            return False, "No Swift files found under AgentStudy/"
        hits = p0_hygiene["hardcoded_counters"]
        return (not hits, "; ".join(hits[:5]) if hits else "Zero hardcoded demo streakDays=12 or completedChapters=6")

    def t2_f05_02() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/",), frozenset({"SW-06"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Binding(get:set:) in SwiftUI views")

    def t2_f05_03() -> tuple[bool, str]:
        matched = _require_entries(entries, ("AgentStudy/",))
        if not matched:
            return False, "No Swift files found under AgentStudy/"
        hits: list[str] = []
        for e in matched:
            if e.lex is None:
                continue
            for ln, msg in audit_paired_ios17_fallbacks(e.lex.code):
                hits.append(f"{e.rel_path}:{ln} {msg}")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero unguarded .toolbar(.hidden) or .tabItem fallbacks")

    def t2_f05_04() -> tuple[bool, str]:
        hits = _collect_sw_hits(
            entries,
            ("AgentStudy/",),
            frozenset({"SW-09", "SW-10", "SW-11", "SW-12", "SW-13", "SW-14", "SW-17", "SW-22", "SW-24", "SW-25"}),
        )
        return (not hits, "; ".join(hits[:6]) if hits else "Zero deprecated SwiftUI APIs across AgentStudy/")

    def t2_f05_05() -> tuple[bool, str]:
        hits = _collect_sw_hits(entries, ("AgentStudy/",), frozenset({"SW-20", "SW-23"}))
        return (not hits, "; ".join(hits[:5]) if hits else "Zero Task.sleep(nanoseconds:) or 1-param .onChange across AgentStudy/")

    collector.check("T2-F05-01", 2, "F05", "Zero hardcoded demo counters (streakDays=12, completedChapters=6)", t2_f05_01)
    collector.check("T2-F05-02", 2, "F05", "Zero Binding(get:set:) in AgentStudy/ views", t2_f05_02)
    collector.check("T2-F05-03", 2, "F05", "Zero unguarded .toolbar(.hidden) / .tabItem outside paired #available(iOS 18)", t2_f05_03)
    collector.check("T2-F05-04", 2, "F05", "Zero deprecated PreviewProvider/NavigationView/foregroundColor/cornerRadius/ObservableObject", t2_f05_04)
    collector.check("T2-F05-05", 2, "F05", "Zero Task.sleep(nanoseconds:) or 1-param .onChange across AgentStudy/", t2_f05_05)
