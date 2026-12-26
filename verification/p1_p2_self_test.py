from __future__ import annotations

import json
import os
from pathlib import Path
import tempfile
from typing import Any

from p1_p2_models import ALL_FEATURES
from p1_p2_self_test_fixtures_json import populate_non_swift_fixtures
from p1_p2_self_test_fixtures_swift_app import populate_swift_app_shells
from p1_p2_self_test_fixtures_swift_core import populate_swift_core_models
from p1_p2_self_test_fixtures_swift_services import populate_swift_services_and_tests
from p1_p2_self_test_fixtures_swift_ui import populate_swift_labs_and_pathmap
from p1_p2_self_test_fixtures_swift_vault import populate_swift_lesson_vault_app
from p1_p2_self_test_mutants import AdversarialMutant, build_mutants


def _build_fixture(root: Path) -> None:
    populate_non_swift_fixtures(root)
    populate_swift_core_models(root)
    populate_swift_services_and_tests(root)
    populate_swift_labs_and_pathmap(root)
    populate_swift_lesson_vault_app(root)
    populate_swift_app_shells(root)


def _check_volume_floors(results: list[Any], mutant_count: int) -> list[str]:
    errs: list[str] = []
    t1 = [r for r in results if r.tier == 1]
    t2 = [r for r in results if r.tier == 2]
    t3 = [r for r in results if r.tier == 3]
    t4 = [r for r in results if r.tier == 4]
    if len(t1) < 80:
        errs.append(f"Tier 1 volume {len(t1)} < 80")
    if len(t2) < 80:
        errs.append(f"Tier 2 volume {len(t2)} < 80")
    if len(t3) < 20:
        errs.append(f"Tier 3 volume {len(t3)} < 20")
    if len(t4) < 10:
        errs.append(f"Tier 4 volume {len(t4)} < 10")
    if mutant_count < 50:
        errs.append(f"Adversarial mutant count {mutant_count} < 50")
    for feat in ALL_FEATURES:
        c1 = sum(1 for r in t1 if r.feature == feat)
        c2 = sum(1 for r in t2 if r.feature == feat)
        if c1 < 5:
            errs.append(f"{feat} Tier 1 count {c1} < 5")
        if c2 < 5:
            errs.append(f"{feat} Tier 2 count {c2} < 5")
    return errs


def run_self_test(json_mode: bool = False) -> int:
    from run_p1_p2_e2e import execute_suite

    mutants: tuple[AdversarialMutant, ...] = build_mutants()
    mutant_ids = [m.id for m in mutants]
    if len(mutant_ids) != len(set(mutant_ids)):
        raise RuntimeError("Duplicate adversarial mutant ID detected")

    prefix = f"agent_study_r3_selftest_{os.getpid()}_"
    with tempfile.TemporaryDirectory(prefix=prefix) as tmp_dir:
        fixture_root = Path(tmp_dir).resolve()
        _build_fixture(fixture_root)

        # Phase 1: Baseline 100% PASS + Volume & Per-Feature Floors
        baseline_results = execute_suite(fixture_root, selected_tier="all")
        baseline_failed = [
            {"id": r.id, "tier": r.tier, "feature": r.feature, "detail": r.detail}
            for r in baseline_results
            if not r.passed
        ]
        floor_errors = _check_volume_floors(baseline_results, len(mutants))
        baseline_ok = len(baseline_results) > 0 and not baseline_failed and not floor_errors

        # Phase 2: Adversarial Mutants (100% catch rate on exact expected prefixes)
        mutant_reports: list[dict[str, Any]] = []
        all_mutants_caught = True
        for m in mutants:
            with m.mutator(fixture_root):
                m_results = execute_suite(fixture_root, selected_tier=m.target_tier)
            failed_ids = [r.id for r in m_results if not r.passed]
            matched_expected = [
                fid for fid in failed_ids if any(fid.startswith(p) for p in m.expected_fail_prefixes)
            ]
            missing_expected = [
                p for p in m.expected_fail_prefixes if not any(fid.startswith(p) for fid in failed_ids)
            ]
            caught = len(matched_expected) > 0 and len(missing_expected) == 0
            if not caught:
                all_mutants_caught = False
            mutant_reports.append(
                {
                    "id": m.id,
                    "description": m.description,
                    "target_tier": m.target_tier,
                    "expected_prefixes": list(m.expected_fail_prefixes),
                    "matched_failures": matched_expected,
                    "missing_expected": missing_expected,
                    "all_failures": failed_ids,
                    "caught": caught,
                }
            )

        # Phase 3: Post-Restoration Parity Check
        restored_results = execute_suite(fixture_root, selected_tier="all")
        restored_failed = [
            {"id": r.id, "tier": r.tier, "feature": r.feature, "detail": r.detail}
            for r in restored_results
            if not r.passed
        ]
        restored_ok = (
            len(restored_results) == len(baseline_results)
            and len(restored_failed) == 0
        )

    overall_ok = baseline_ok and all_mutants_caught and restored_ok
    by_tier = {
        str(t): sum(1 for r in baseline_results if r.tier == t) for t in (1, 2, 3, 4)
    }
    payload = {
        "mode": "self-test",
        "overall_passed": overall_ok,
        "phase1_baseline": {
            "passed": baseline_ok,
            "total_checks": len(baseline_results),
            "by_tier": by_tier,
            "failed": baseline_failed,
            "floor_errors": floor_errors,
        },
        "phase2_mutants": {
            "total": len(mutants),
            "caught": sum(1 for mr in mutant_reports if mr["caught"]),
            "all_caught": all_mutants_caught,
            "reports": mutant_reports,
        },
        "phase3_restored": {
            "passed": restored_ok,
            "total_checks": len(restored_results),
            "failed": restored_failed,
        },
    }

    if json_mode:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        print("=" * 78)
        print("AgentStudy Round 3 (P1-P2) Opaque-Box E2E Self-Test")
        print("=" * 78)
        print(
            f"Phase 1 Baseline : {'PASS' if baseline_ok else 'FAIL'} "
            f"({len(baseline_results) - len(baseline_failed)}/{len(baseline_results)} checks; "
            f"T1={by_tier['1']}, T2={by_tier['2']}, T3={by_tier['3']}, T4={by_tier['4']})"
        )
        for bf in baseline_failed:
            print(f"  [FAIL] {bf['id']} ({bf['feature']}): {bf['detail']}")
        for fe in floor_errors:
            print(f"  [FLOOR FAIL] {fe}")
        caught_n = payload["phase2_mutants"]["caught"]
        print(f"Phase 2 Mutants  : {'PASS' if all_mutants_caught else 'FAIL'} ({caught_n}/{len(mutants)} caught)")
        for mr in mutant_reports:
            badge = "[CAUGHT]" if mr["caught"] else "[MISSED]"
            print(f"  {badge} {mr['id']} ({mr['target_tier']}): {mr['description']}")
            if not mr["caught"]:
                print(
                    f"         expected={mr['expected_prefixes']} missing={mr['missing_expected']} got={mr['all_failures']}"
                )
        print(
            f"Phase 3 Restored : {'PASS' if restored_ok else 'FAIL'} "
            f"({len(restored_results) - len(restored_failed)}/{len(restored_results)} checks)"
        )
        for rf in restored_failed:
            print(f"  [FAIL] {rf['id']}: {rf['detail']}")
        print("=" * 78)

    return 0 if overall_ok else 1
