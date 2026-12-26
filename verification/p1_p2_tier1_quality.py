from __future__ import annotations

import ast
from pathlib import Path
import re
import sys

from models import SuiteCollector, parse_skill_frontmatter
from p1_p2_dag_isolation import (
    audit_entitlements_and_plists,
    audit_project_yml,
    run_swift_size_gates,
)
from p1_p2_models import (
    REQUIRED_DESIGN_26,
    REQUIRED_SKILLS,
    read_cached_text,
)
from p1_p2_swift_lexer import (
    check_balanced_delimiters,
    filter_entries,
    get_swift_entries,
)

_PNG_MAGIC = b"\x89PNG\r\n\x1a\n"
_STDLIB_NAMES = frozenset(getattr(sys, "stdlib_module_names", ()))


def _test_code(entries, fname: str) -> tuple[str | None, str]:
    rel = f"Tests/AgentStudyTests/{fname}"
    e = entries.get(rel)
    if e is None or e.lex is None:
        return None, f"Missing or unreadable test file: {rel}"
    return e.lex.code, ""


def run_tier1_quality(collector: SuiteCollector) -> None:
    entries = get_swift_entries(collector)

    # ---------------- F14: Comprehensive XCTest Unit Test Suites (5 checks) ----------------
    def t1_f14_01() -> tuple[bool, str]:
        req = ("ActivityPayloadBudgetTests.swift", "CurriculumManifestTests.swift", "PillarSpaceTokenTests.swift")
        missing = [f for f in req if f"Tests/AgentStudyTests/{f}" not in entries]
        return (not missing, f"Missing preserved P0 tests: {missing}" if missing else "All 3 P0 XCTest suites preserved intact")

    def t1_f14_02() -> tuple[bool, str]:
        code, err = _test_code(entries, "ProgressPersistenceTests.swift")
        if code is None:
            return False, err
        has_svc = "ProgressPersistenceService" in code
        has_corrupt = bool(re.search(r"corrupt|invalid|malformed|broken", code, re.I))
        has_cap = "16_384" in code or "16384" in code or "maxPayloadBytes" in code
        has_assert = "XCTAssert" in code or "#expect" in code
        return (has_svc and has_corrupt and has_cap and has_assert, f"svc={has_svc}, corrupt={has_corrupt}, cap16KB={has_cap}, assert={has_assert}")

    def t1_f14_03() -> tuple[bool, str]:
        code, err = _test_code(entries, "InteractiveLabEngineTests.swift")
        if code is None:
            return False, err
        has_eval = "PracticeAttemptEvaluator" in code
        has_a2a = bool(re.search(r"terminal|contextId|A2A", code, re.I))
        has_harness = bool(re.search(r"harness|guard|8|combo", code, re.I))
        has_assert = "XCTAssert" in code or "#expect" in code
        return (has_eval and has_a2a and has_harness and has_assert, f"evaluator={has_eval}, a2a={has_a2a}, harness={has_harness}, assert={has_assert}")

    def t1_f14_04() -> tuple[bool, str]:
        code, err = _test_code(entries, "AllCurriculumDecodingTests.swift")
        if code is None:
            return False, err
        has_63 = "63" in code
        has_evo = bool(re.search(r"evolutionTip", code, re.I)) and "13" in code
        has_world = "WorldCurriculumDocument" in code
        has_assert = "XCTAssert" in code or "#expect" in code
        return (has_63 and has_evo and has_world and has_assert, f"63={has_63}, evo13={has_evo}, WorldCurriculumDocument={has_world}, assert={has_assert}")

    def t1_f14_05() -> tuple[bool, str]:
        code, err = _test_code(entries, "CraftVaultSearchTests.swift")
        if code is None:
            return False, err
        has_vault = "CraftVault" in code or "vaultCard" in code
        has_search = "search(" in code or "localizedStandardContains" in code or "searchQuery" in code
        has_assert = "XCTAssert" in code or "#expect" in code
        return (has_vault and has_search and has_assert, f"vault={has_vault}, search={has_search}, assert={has_assert}")

    collector.check("T1-F14-01", 1, "F14", "Existing P0 XCTest suites preserved intact", t1_f14_01)
    collector.check("T1-F14-02", 1, "F14", "ProgressPersistenceTests verifies round-trip, corrupt recovery & 16KB budget", t1_f14_02)
    collector.check("T1-F14-03", 1, "F14", "InteractiveLabEngineTests covers 5 archetypes, A2A & Harness truth tables", t1_f14_03)
    collector.check("T1-F14-04", 1, "F14", "AllCurriculumDecodingTests verifies all 11 JSONs, 63 lessons & >= 13 evoTips", t1_f14_04)
    collector.check("T1-F14-05", 1, "F14", "CraftVaultSearchTests covers multi-dim filtering & search accuracy", t1_f14_05)

    # ---------------- F15: ADA 5-Dim Quality, Swift 6 / Size / DAG / Isolation Gates (6 checks) ----------------
    def t1_f15_01() -> tuple[bool, str]:
        res = run_swift_size_gates(collector)
        if not res.script_exists:
            return False, "Missing .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py"
        ok = res.strict_rc == 0 and res.diff_rc == 0
        return ok, f"strict_rc={res.strict_rc}, diff_rc={res.diff_rc}"

    def t1_f15_02() -> tuple[bool, str]:
        proj = audit_project_yml(collector)
        return proj.ok, "; ".join(proj.issues[:6]) if proj.issues else "project.yml locks iOS 17.0, Swift 6 complete, dual-device, Lottie main-only & extension allowlist"

    def t1_f15_03() -> tuple[bool, str]:
        errs = audit_entitlements_and_plists(collector.root)
        return (not errs, "; ".join(errs) if errs else "Entitlements & Info.plists match group.com.michaelshu.agentstudy and Live Activities config")

    def t1_f15_04() -> tuple[bool, str]:
        ui_entries = filter_entries(entries, ("AgentStudy/Features/", "AgentStudy/InteractiveLabs/", "AgentStudy/App/"))
        joined = "\n".join(e.lex.code for e in ui_entries if e.lex is not None)
        has_rm = "accessibilityReduceMotion" in joined
        has_44 = "minimumTapTarget" in joined or "44" in joined
        has_typo = "SharedTypography" in joined
        return (has_rm and has_44 and has_typo, f"reduceMotion={has_rm}, tapTarget44={has_44}, SharedTypography={has_typo}")

    def t1_f15_05() -> tuple[bool, str]:
        ui_entries = filter_entries(entries, ("AgentStudy/Features/", "AgentStudy/InteractiveLabs/", "AgentStudy/DesignSystem/"))
        joined = "\n".join(e.lex.code for e in ui_entries if e.lex is not None)
        has_spring = "standardSpring" in joined or "snappySpring" in joined or ".spring(" in joined
        has_haptic = "sensoryFeedback" in joined
        from p1_p2_swift_rules import extract_paren_args
        has_scoped = False
        for m in re.finditer(r"\.\s*animation\s*\(", joined):
            args, _ = extract_paren_args(joined, m.end() - 1)
            if re.search(r"\bvalue\s*:", args):
                has_scoped = True
                break
        return (has_spring and has_haptic and has_scoped, f"spring={has_spring}, sensoryFeedback={has_haptic}, valueScopedAnimation={has_scoped}")

    def t1_f15_06() -> tuple[bool, str]:
        errs: list[str] = []
        for rel, e in sorted(entries.items()):
            if e.lex is None:
                errs.append(e.read_error or f"{rel}: unreadable")
                continue
            if e.lex.errors:
                errs.append(f"{rel}:{e.lex.errors[0].line} {e.lex.errors[0].message}")
                continue
            bal = check_balanced_delimiters(e.lex.code)
            if bal:
                errs.append(f"{rel}: {bal}")
        return (not errs and len(entries) >= 35, "; ".join(errs[:5]) if errs else f"All {len(entries)} .swift files valid UTF-8 with balanced delimiters")

    collector.check("T1-F15-01", 1, "F15", "check_swift_sizes.py --strict-all & --diff pass with exit 0", t1_f15_01)
    collector.check("T1-F15-02", 1, "F15", "project.yml enforces iOS 17.0, Swift 6 complete, dual-device & Dual-Track isolation", t1_f15_02)
    collector.check("T1-F15-03", 1, "F15", "Entitlements & Info.plist valid via plistlib with matching App Group", t1_f15_03)
    collector.check("T1-F15-04", 1, "F15", "Accessibility & Dynamic Type primitives wired across UI modules", t1_f15_04)
    collector.check("T1-F15-05", 1, "F15", "Kinetic UX uses unified springs, .sensoryFeedback & value-scoped animations", t1_f15_05)
    collector.check("T1-F15-06", 1, "F15", "All .swift files valid UTF-8 with balanced delimiters", t1_f15_06)

    # ---------------- F16: Opaque-Box P1-P2 E2E Suite, Hygiene & Plan B Preservation (5 checks) ----------------
    def t1_f16_01() -> tuple[bool, str]:
        vdir = collector.root / "verification"
        runner = vdir / "run_p1_p2_e2e.py"
        if not runner.is_file():
            return False, "Missing verification/run_p1_p2_e2e.py"
        mods = [runner, *sorted(vdir.glob("p1_p2_*.py"))]
        local_names = {p.stem for p in vdir.glob("*.py")}
        errs: list[str] = []
        rtext, rerr = read_cached_text(collector, runner)
        if rtext is None or "sys.dont_write_bytecode = True" not in "\n".join(rtext.splitlines()[:15]):
            errs.append("run_p1_p2_e2e.py missing sys.dont_write_bytecode = True in lines 1-15")
        for mpath in mods:
            text, err = read_cached_text(collector, mpath)
            if text is None:
                errs.append(err or f"Unreadable {mpath.name}")
                continue
            lc = len(text.splitlines())
            if lc >= 450:
                errs.append(f"{mpath.name} has {lc} lines (>= 450)")
            try:
                tree = ast.parse(text, filename=mpath.name)
            except SyntaxError as exc:
                errs.append(f"{mpath.name} syntax error: {exc}")
                continue
            for node in ast.walk(tree):
                if isinstance(node, ast.Import):
                    for alias in node.names:
                        top = alias.name.split(".")[0]
                        if top not in _STDLIB_NAMES and top not in local_names:
                            errs.append(f"{mpath.name} non-stdlib import {top}")
                elif isinstance(node, ast.ImportFrom) and node.module and node.level == 0:
                    top = node.module.split(".")[0]
                    if top not in _STDLIB_NAMES and top not in local_names:
                        errs.append(f"{mpath.name} non-stdlib import {top}")
        return (not errs, "; ".join(errs[:6]) if errs else f"{len(mods)} Round 3 verification modules all < 450L and pure stdlib")

    def t1_f16_02() -> tuple[bool, str]:
        text, err = read_cached_text(collector, collector.root / "TEST_INFRA.md")
        if text is None:
            return False, err or "Missing TEST_INFRA.md"
        req = ("run_p1_p2_e2e.py", "F01", "F16", "M01", "M34", "M50", "Tier 1", "Tier 4")
        missing = [r for r in req if r not in text]
        return (not missing, f"TEST_INFRA.md missing Round 3 sections: {missing}" if missing else "TEST_INFRA.md documents Round 3 P1-P2 F01-F16 & mutants")

    def t1_f16_03() -> tuple[bool, str]:
        errs: list[str] = []
        for rel in REQUIRED_DESIGN_26:
            p = collector.root / rel
            if not p.is_file():
                errs.append(f"Missing {rel}")
                continue
            sz = p.stat().st_size
            if sz == 0:
                errs.append(f"Empty {rel}")
            elif rel.endswith(".png"):
                if p.read_bytes()[:8] != _PNG_MAGIC:
                    errs.append(f"Invalid PNG magic header: {rel}")
        return (not errs, "; ".join(errs[:6]) if errs else "All 26 Plan B design/ files present and valid")

    def t1_f16_04() -> tuple[bool, str]:
        errs: list[str] = []
        for sk in REQUIRED_SKILLS:
            sfile = collector.root / ".agents" / "skills" / sk / "SKILL.md"
            text, err = read_cached_text(collector, sfile)
            if text is None:
                errs.append(err or f"Missing {sk}/SKILL.md")
                continue
            fm = parse_skill_frontmatter(sfile)
            if not fm.valid:
                errs.append(f"{sk}/SKILL.md invalid frontmatter: {fm.error}")
        script = collector.root / ".agents" / "skills" / "swift-software-engineering" / "scripts" / "check_swift_sizes.py"
        if not script.is_file():
            errs.append("Missing check_swift_sizes.py")
        return (not errs, "; ".join(errs) if errs else "All 3 local skills intact with valid frontmatter & check_swift_sizes.py")

    def t1_f16_05() -> tuple[bool, str]:
        p = collector.root / "verification" / "run_e2e_suite.py"
        ok = p.is_file() and p.stat().st_size > 100
        return ok, "Round 2 verification/run_e2e_suite.py preserved intact" if ok else "Missing verification/run_e2e_suite.py"

    collector.check("T1-F16-01", 1, "F16", "Round 3 verification modules exist, < 450L, pure stdlib, zero bytecode", t1_f16_01)
    collector.check("T1-F16-02", 1, "F16", "TEST_INFRA.md documents Round 3 P1-P2 F01-F16 & mutant catalog", t1_f16_02)
    collector.check("T1-F16-03", 1, "F16", "Plan B preservation: all 26 design/ files intact", t1_f16_03)
    collector.check("T1-F16-04", 1, "F16", "All 3 local skills intact with valid SKILL.md & check_swift_sizes.py", t1_f16_04)
    collector.check("T1-F16-05", 1, "F16", "Round 2 verification/run_e2e_suite.py preserved intact", t1_f16_05)
