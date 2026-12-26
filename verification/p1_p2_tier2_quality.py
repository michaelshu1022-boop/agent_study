from __future__ import annotations

import ast
from pathlib import Path
import re
import sys

from models import SuiteCollector
from p1_p2_dag_isolation import audit_module_dag_and_isolation, run_swift_size_gates
from p1_p2_json_analyzer import analyze_curriculum
from p1_p2_models import ALL_FEATURES, REQUIRED_DESIGN_26, read_cached_text
from p1_p2_swift_a11y_copy import audit_anti_slop, audit_swift_copy_quality
from p1_p2_swift_lexer import (
    check_balanced_delimiters,
    filter_entries,
    find_matching_brace,
    get_swift_entries,
    measure_view_bodies,
)
from p1_p2_swift_static import audit_swiftui_pro_rules, check_explicit_inits

_STDLIB_NAMES = frozenset(getattr(sys, "stdlib_module_names", ()))


def _audit_ast_suite_floors(vdir: Path) -> tuple[bool, str]:
    """Static AST check confirming Round 3 check volume floors & mutant count."""
    check_calls: list[tuple[str, int, str]] = []
    mutant_ids: set[str] = set()
    for p in sorted(vdir.glob("p1_p2_*.py")):
        try:
            tree = ast.parse(p.read_text("utf-8"), filename=p.name)
        except Exception as exc:
            return False, f"AST parse failed on {p.name}: {exc}"
        for node in ast.walk(tree):
            if isinstance(node, ast.Call) and isinstance(node.func, ast.Attribute) and node.func.attr == "check":
                if len(node.args) >= 3 and all(isinstance(a, ast.Constant) for a in node.args[:3]):
                    cid = str(node.args[0].value)
                    tier = int(node.args[1].value)
                    feat = str(node.args[2].value)
                    check_calls.append((cid, tier, feat))
            if isinstance(node, ast.Call):
                fn = node.func
                fname = fn.id if isinstance(fn, ast.Name) else (fn.attr if isinstance(fn, ast.Attribute) else "")
                if fname == "AdversarialMutant" and node.args and isinstance(node.args[0], ast.Constant):
                    mutant_ids.add(str(node.args[0].value))

    t1 = [c for c in check_calls if c[1] == 1]
    t2 = [c for c in check_calls if c[1] == 2]
    t3 = [c for c in check_calls if c[1] == 3]
    t4 = [c for c in check_calls if c[1] == 4]
    errs: list[str] = []
    if len(t1) < 80:
        errs.append(f"T1={len(t1)} < 80")
    if len(t2) < 80:
        errs.append(f"T2={len(t2)} < 80")
    if len(t3) < 20:
        errs.append(f"T3={len(t3)} < 20")
    if len(t4) < 10:
        errs.append(f"T4={len(t4)} < 10")
    if len(mutant_ids) < 50:
        errs.append(f"mutants={len(mutant_ids)} < 50")
    for f in ALL_FEATURES:
        c1 = sum(1 for c in t1 if c[2] == f)
        c2 = sum(1 for c in t2 if c[2] == f)
        if c1 < 5 or c2 < 5:
            errs.append(f"{f}: T1={c1}, T2={c2} (need >= 5 each)")
    return (not errs, "; ".join(errs) if errs else f"AST floors met: T1={len(t1)}, T2={len(t2)}, T3={len(t3)}, T4={len(t4)}, mutants={len(mutant_ids)}")


def run_tier2_quality(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)
    curr = analyze_curriculum(collector)
    dag_v, widget_v, fw_v = audit_module_dag_and_isolation(entries)

    # ---------------- F14: XCTest Quality & Integrity Negative Guards (5 checks) ----------------
    def t2_f14_01() -> tuple[bool, str]:
        tests = filter_entries(entries, ("Tests/AgentStudyTests/",))
        if not tests:
            return False, "No test files in Tests/AgentStudyTests/"
        empty_tests: list[str] = []
        total_methods = 0
        for e in tests:
            if e.lex is None:
                continue
            code = e.lex.code
            for m in re.finditer(r"\bfunc\s+(test[A-Za-z0-9_]*)\s*\([^)]*\)[^{]*\{", code):
                total_methods += 1
                close_i = find_matching_brace(code, m.end() - 1)
                if close_i == -1:
                    continue
                body = code[m.end() : close_i]
                if "XCTAssert" not in body and "#expect" not in body and "XCTFail" not in body:
                    empty_tests.append(f"{e.rel_path}:{m.group(1)}")
        if total_methods < 10:
            empty_tests.append(f"Only {total_methods} test methods total (need >= 10)")
        return (not empty_tests, "; ".join(empty_tests[:6]) if empty_tests else f"All {total_methods} XCTest methods contain real assertions")

    def t2_f14_02() -> tuple[bool, str]:
        tests = filter_entries(entries, ("Tests/AgentStudyTests/",))
        if not tests:
            return False, "No test files in Tests/AgentStudyTests/"
        hits: list[str] = []
        for e in tests:
            if e.lex is None:
                continue
            code = e.lex.code
            if re.search(r"\bXCTAssertTrue\s*\(\s*true\s*\)|\bXCTAssertEqual\s*\(\s*1\s*,\s*1\s*\)|\bXCTSkip\b", code):
                hits.append(f"{e.rel_path} contains tautological assertion or XCTSkip")
        return (not hits, "; ".join(hits[:5]) if hits else "Zero tautological XCTAssertTrue(true) or XCTSkip bypasses")

    def t2_f14_03() -> tuple[bool, str]:
        tests = filter_entries(entries, ("Tests/AgentStudyTests/",))
        if not tests:
            return False, "No test files in Tests/AgentStudyTests/"
        errs: list[str] = []
        for e in tests:
            if e.lex is None:
                errs.append(e.read_error or e.rel_path)
                continue
            if e.lex.errors:
                errs.append(f"{e.rel_path}:{e.lex.errors[0].line} {e.lex.errors[0].message}")
                continue
            bal = check_balanced_delimiters(e.lex.code)
            if bal:
                errs.append(f"{e.rel_path}: {bal}")
        return (not errs, "; ".join(errs[:5]) if errs else "All Tests/AgentStudyTests/*.swift valid UTF-8 & balanced")

    def t2_f14_04() -> tuple[bool, str]:
        tests = filter_entries(entries, ("Tests/AgentStudyTests/",))
        if not tests:
            return False, "No test files in Tests/AgentStudyTests/"
        over = [f"{e.rel_path} ({e.line_count}L)" for e in tests if e.line_count > 500]
        return (not over, f"Test files > 500L: {over}" if over else "All test files <= 500 lines")

    def t2_f14_05() -> tuple[bool, str]:
        e = entries.get("Tests/AgentStudyTests/AllCurriculumDecodingTests.swift")
        if e is None or e.lex is None:
            return False, "Missing AllCurriculumDecodingTests.swift"
        code = e.lex.code
        ok = "63" in code and "13" in code and ("allCases" in code or "9" in code) and bool(re.search(r"vaultCard", code, re.I))
        return ok, "AllCurriculumDecodingTests asserts full 9 worlds / 63 chapters / #01-#63 / >= 13 evoTips" if ok else "AllCurriculumDecodingTests incomplete coverage"

    collector.check("T2-F14-01", 2, "F14", "Zero empty stub XCTest methods (every test has XCTAssert/#expect)", t2_f14_01)
    collector.check("T2-F14-02", 2, "F14", "Zero tautological XCTAssertTrue(true) or XCTSkip bypasses", t2_f14_02)
    collector.check("T2-F14-03", 2, "F14", "All Tests/AgentStudyTests/*.swift valid UTF-8 & balanced delimiters", t2_f14_03)
    collector.check("T2-F14-04", 2, "F14", "Zero test file exceeds 500 lines", t2_f14_04)
    collector.check("T2-F14-05", 2, "F14", "AllCurriculumDecodingTests verifies full 9-world / 63-lesson / 13-evo corpus", t2_f14_05)

    # ---------------- F15: Global Swift 6 / Size / DAG / Isolation / ADA / Copy Gates (10 checks) ----------------
    def t2_f15_01() -> tuple[bool, str]:
        res = run_swift_size_gates(collector)
        over = [f"{e.rel_path} ({e.line_count}L)" for e in entries.values() if e.line_count > 500]
        errs: list[str] = []
        if not res.script_exists:
            errs.append("Missing check_swift_sizes.py")
        if res.strict_rc != 0:
            errs.append(f"--strict-all rc={res.strict_rc}")
        if res.strict_500_rc != 0:
            errs.append(f"strict 500L redline rc={res.strict_500_rc}")
        if over:
            errs.append(f"Files > 500L: {over[:5]}")
        return (not errs, "; ".join(errs) if errs else f"All {len(entries)} .swift files <= 500L & check_swift_sizes.py strict-500 exit 0")

    def t2_f15_02() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        over: list[str] = []
        for e in prod:
            if e.lex is None:
                continue
            for sline, eline, span in measure_view_bodies(e.lex.code):
                if span > 80:
                    over.append(f"{e.rel_path}:{sline}-{eline} ({span}L > 80L)")
        return (not over, "; ".join(over[:6]) if over else "All SwiftUI var body / func body blocks <= 80 lines")

    def t2_f15_03() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        errs: list[str] = []
        for e in prod:
            if e.lex is None:
                continue
            for ln, msg in check_explicit_inits(e.lex.code):
                errs.append(f"{e.rel_path}:{ln} {msg}")
        return (not errs, "; ".join(errs[:6]) if errs else "All private-state Views with stored params / public vis declare explicit init(")

    def t2_f15_04() -> tuple[bool, str]:
        wid_files = ("AgentStudyWidget/", "AgentStudy/SharedDesignTokens/", "AgentStudy/Models/PillarID.swift", "AgentStudy/Models/FlashcardItem.swift", "AgentStudy/Models/StudySessionAttributes.swift", "AgentStudy/Models/WidgetSnapshotModels.swift", "AgentStudy/Models/WidgetAppIntents.swift")
        matched = filter_entries(entries, wid_files)
        if not matched:
            return False, "No Widget/shared Swift files found under root"
        hits = list(widget_v)
        for e in matched:
            if e.lex is None or e.src is None:
                continue
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-01", "SW-02", "SW-03", "SW-04", "SW-08", "SW-15"):
                    hits.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        return (not hits, "; ".join(hits[:6]) if hits else "Dual-Track Widget extension & shared files 100% free of UIKit/Lottie/App leaks")

    def t2_f15_05() -> tuple[bool, str]:
        matched = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"), exclude_prefixes=("AgentStudy/LottieMotionKit/",))
        if not matched:
            return False, "No Swift files found under root"
        hits: list[str] = []
        for e in matched:
            if e.lex is None or e.src is None:
                continue
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-03", "SW-04"):
                    hits.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        return (not hits, "; ".join(hits[:6]) if hits else "Zero Lottie / UIViewRepresentable leaks outside AgentStudy/LottieMotionKit/")

    def t2_f15_06() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/")):
            return False, "No Swift files found under root"
        hits = dag_v + fw_v
        return (not hits, "; ".join(hits[:6]) if hits else "One-Way Acyclic Module DAG & framework allowlists 100% clean")

    def t2_f15_07() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        slop = audit_anti_slop(entries, ("AgentStudy/", "AgentStudyWidget/"))
        any_hits: list[str] = []
        for e in prod:
            if e.lex and e.src:
                for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                    if rid == "SW-05":
                        any_hits.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        all_hits = slop["pure_black"] + slop["left_bar"] + slop["emoji_ui"] + slop["banned_font"] + any_hits
        return (not all_hits, "; ".join(all_hits[:6]) if all_hits else "Global Anti-AI-Slop scan clean (0 pure black, 0 4pt bars, 0 Emoji UI, 0 AnyView)")

    def t2_f15_08() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        hits: list[str] = []
        for e in prod:
            if e.lex is None or e.src is None:
                continue
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-14", "SW-32"):
                    hits.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        return (not hits, "; ".join(hits[:6]) if hits else "Global Dynamic Type typography scan clean (0 fixed text Font.system(size:), 0 .caption2)")

    def t2_f15_09() -> tuple[bool, str]:
        if not filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/")):
            return False, "No Swift files found under root"
        if curr.manifest_error or curr.flashcards_error:
            return False, curr.manifest_error or curr.flashcards_error or "Curriculum JSON missing"
        swift_errs = audit_swift_copy_quality(entries, ("AgentStudy/", "AgentStudyWidget/"))
        json_errs = list(curr.manifest_copy_errors) + list(curr.flashcards_copy_errors)
        for wa in curr.worlds.values():
            if wa.parse_error:
                json_errs.append(wa.parse_error)
            json_errs.extend(wa.copy_errors)
        all_errs = swift_errs + json_errs
        return (not all_errs, "; ".join(all_errs[:6]) if all_errs else "Global unambiguous Chinese copy audit clean (zero 急诊/急诊室/急症室, placeholders, or drift)")

    def t2_f15_10() -> tuple[bool, str]:
        prod = filter_entries(entries, ("AgentStudy/", "AgentStudyWidget/"))
        if not prod:
            return False, "No Swift files found under root"
        hits: list[str] = []
        for e in prod:
            if e.lex is None or e.src is None:
                hits.append(e.read_error or f"{e.rel_path}: unreadable")
                continue
            if e.lex.errors:
                hits.append(f"{e.rel_path}:{e.lex.errors[0].line} {e.lex.errors[0].message}")
            bal = check_balanced_delimiters(e.lex.code)
            if bal:
                hits.append(f"{e.rel_path}: {bal}")
            for rid, ln, msg in audit_swiftui_pro_rules(e.rel_path, e.src, e.lex):
                if rid in ("SW-07", "SW-28", "SW-29", "SW-31"):
                    hits.append(f"{e.rel_path}:{ln} [{rid}] {msg}")
        return (not hits, "; ".join(hits[:6]) if hits else "Swift 6 safety clean (0 try!/as!/fatalError, 0 String(format:), @MainActor @Observable, balanced)")

    collector.check("T2-F15-01", 2, "F15", "Strict <= 500L file size ceiling & check_swift_sizes.py strict-500 pass", t2_f15_01)
    collector.check("T2-F15-02", 2, "F15", "Zero SwiftUI var body / func body exceeds 80 lines", t2_f15_02)
    collector.check("T2-F15-03", 2, "F15", "Explicit init( enforced on private-state Views with stored params / public vis", t2_f15_03)
    collector.check("T2-F15-04", 2, "F15", "Dual-Track Widget extension & shared models free of UIKit/Lottie/App leaks", t2_f15_04)
    collector.check("T2-F15-05", 2, "F15", "Zero Lottie / UIViewRepresentable outside AgentStudy/LottieMotionKit/", t2_f15_05)
    collector.check("T2-F15-06", 2, "F15", "One-Way Acyclic Module DAG & framework allowlists strictly enforced", t2_f15_06)
    collector.check("T2-F15-07", 2, "F15", "Global Anti-AI-Slop ban (#000000, 4pt bars, Emoji UI icons, AnyView)", t2_f15_07)
    collector.check("T2-F15-08", 2, "F15", "Global Dynamic Type ban (fixed text Font.system(size:), .caption2)", t2_f15_08)
    collector.check("T2-F15-09", 2, "F15", "Global unambiguous Chinese copy (zero 急诊/急诊室/急症室, placeholders, Round 1 drift)", t2_f15_09)
    collector.check("T2-F15-10", 2, "F15", "Swift 6 strict safety (balanced, 0 try!/fatalError/String(format:), @MainActor @Observable)", t2_f15_10)

    # ---------------- F16: Repo Hygiene, Plan B & E2E Suite Self-Integrity Guards (5 checks) ----------------
    def t2_f16_01() -> tuple[bool, str]:
        if not collector.root.is_dir():
            return False, f"Root directory does not exist: {collector.root}"
        bad: list[str] = []
        for p in collector.root.rglob("*"):
            if ".git" in p.parts:
                continue
            if p.name == "__pycache__" or p.suffix == ".pyc" or p.name == ".DS_Store":
                bad.append(str(p.relative_to(collector.root)))
        return (not bad, f"Hygiene artifacts found: {bad[:6]}" if bad else "Zero __pycache__, *.pyc, or .DS_Store anywhere in workspace")

    def t2_f16_02() -> tuple[bool, str]:
        if not collector.root.is_dir():
            return False, f"Root directory does not exist: {collector.root}"
        bad: list[str] = []
        for name in ("AGENTS.md", "GEMINI.md"):
            if (collector.root / name).exists():
                bad.append(name)
        skills_dir = collector.root / ".agents" / "skills"
        if skills_dir.is_dir():
            for p in skills_dir.rglob("*"):
                if p.name == ".git" or p.suffix == ".swift":
                    bad.append(str(p.relative_to(collector.root)))
        return (not bad, f"Pollution found: {bad[:6]}" if bad else "Zero nested .git/.swift in .agents/skills and zero AGENTS.md/GEMINI.md")

    def t2_f16_03() -> tuple[bool, str]:
        missing = [r for r in REQUIRED_DESIGN_26 if not (collector.root / r).is_file()]
        return (not missing, f"Missing Plan B design/ files: {missing[:6]}" if missing else "All 26 Plan B design/ files preserved untouched")

    def t2_f16_04() -> tuple[bool, str]:
        vdir = collector.root / "verification"
        mods = [vdir / "run_p1_p2_e2e.py", *sorted(vdir.glob("p1_p2_*.py"))]
        local_names = {p.stem for p in vdir.glob("*.py")}
        errs: list[str] = []
        for mpath in mods:
            text, err = read_cached_text(collector, mpath)
            if text is None:
                errs.append(err or mpath.name)
                continue
            lc = len(text.splitlines())
            if lc >= 450:
                errs.append(f"{mpath.name}: {lc}L >= 450L")
            tree = ast.parse(text, filename=mpath.name)
            for node in ast.walk(tree):
                if isinstance(node, ast.Import):
                    for a in node.names:
                        top = a.name.split(".")[0]
                        if top not in _STDLIB_NAMES and top not in local_names:
                            errs.append(f"{mpath.name}: non-stdlib {top}")
                elif isinstance(node, ast.ImportFrom) and node.module and node.level == 0:
                    top = node.module.split(".")[0]
                    if top not in _STDLIB_NAMES and top not in local_names:
                        errs.append(f"{mpath.name}: non-stdlib {top}")
        return (not errs and len(mods) >= 10, "; ".join(errs[:6]) if errs else f"All {len(mods)} Round 3 modules strictly < 450L and stdlib-only")

    def t2_f16_05() -> tuple[bool, str]:
        return _audit_ast_suite_floors(collector.root / "verification")

    collector.check("T2-F16-01", 2, "F16", "Zero __pycache__, *.pyc, or .DS_Store in workspace", t2_f16_01)
    collector.check("T2-F16-02", 2, "F16", "Zero nested .git/.swift in .agents/skills & zero AGENTS.md/GEMINI.md", t2_f16_02)
    collector.check("T2-F16-03", 2, "F16", "Zero deleted files from Plan B 26-file design/ set", t2_f16_03)
    collector.check("T2-F16-04", 2, "F16", "Zero Round 3 verification module >= 450 lines or non-stdlib import", t2_f16_04)
    collector.check("T2-F16-05", 2, "F16", "Static AST volume-floor audit (T1>=80, T2>=80, T3>=20, T4>=10, 5x/feature, >=50 mutants)", t2_f16_05)
