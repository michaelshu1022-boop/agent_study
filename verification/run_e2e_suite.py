#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path
import sys
from typing import Any

sys.dont_write_bytecode = True

VERIFICATION_DIR = Path(__file__).resolve().parent
if str(VERIFICATION_DIR) not in sys.path:
    sys.path.insert(0, str(VERIFICATION_DIR))

from models import CheckResult, SuiteCollector  # noqa: E402
from tier1_design import run_tier1_design  # noqa: E402
from tier1_docs_a import run_tier1_docs_a  # noqa: E402
from tier1_docs_b import run_tier1_docs_b  # noqa: E402
from tier1_round2_curriculum import run_tier1_round2_curriculum  # noqa: E402
from tier1_round2_design import run_tier1_round2_design  # noqa: E402
from tier1_round2_platform import run_tier1_round2_platform  # noqa: E402
from tier1_skills_workspace import run_tier1_skills_workspace  # noqa: E402
from tier2_design import run_tier2_design  # noqa: E402
from tier2_docs_a import run_tier2_docs_a  # noqa: E402
from tier2_docs_b import run_tier2_docs_b  # noqa: E402
from tier2_round2_curriculum import run_tier2_round2_curriculum  # noqa: E402
from tier2_round2_platform import run_tier2_round2_platform  # noqa: E402
from tier2_skills_workspace import run_tier2_skills_workspace  # noqa: E402
from tier3_checks import run_tier3_checks  # noqa: E402
from tier3_round2_checks import run_tier3_round2_checks  # noqa: E402
from tier4_checks import run_tier4_checks  # noqa: E402
from tier4_round2_checks import run_tier4_round2_checks  # noqa: E402

DEFAULT_WORKSPACE_ROOT = "/home/antigravity/agent_study"


def _run_guarded(
    collector: SuiteCollector, tier_num: int, fallback_id: str, fn: Any
) -> None:
    try:
        fn(collector)
    except Exception as exc:
        collector.results.append(
            CheckResult(
                id=fallback_id,
                tier=tier_num,
                feature="F1",
                title=f"Tier {tier_num} runner execution guard ({fn.__name__})",
                passed=False,
                detail=f"Unhandled {type(exc).__name__}: {exc}",
            )
        )


def execute_suite(root: Path, selected_tier: str = "all") -> list[CheckResult]:
    """Run selected tier(s) ('1', '2', '3', '4', or 'all') against root."""
    collector = SuiteCollector(root)
    if selected_tier in ("1", "all"):
        _run_guarded(collector, 1, "T1-F01-99", run_tier1_skills_workspace)
        _run_guarded(collector, 1, "T1-F05-99", run_tier1_docs_a)
        _run_guarded(collector, 1, "T1-F10-99", run_tier1_docs_b)
        _run_guarded(collector, 1, "T1-F16-99", run_tier1_design)
        _run_guarded(collector, 1, "T1-F22-99", run_tier1_round2_platform)
        _run_guarded(collector, 1, "T1-F24-99", run_tier1_round2_curriculum)
        _run_guarded(collector, 1, "T1-F27-99", run_tier1_round2_design)
    if selected_tier in ("2", "all"):
        _run_guarded(collector, 2, "T2-F01-99", run_tier2_skills_workspace)
        _run_guarded(collector, 2, "T2-F05-99", run_tier2_docs_a)
        _run_guarded(collector, 2, "T2-F10-99", run_tier2_docs_b)
        _run_guarded(collector, 2, "T2-F16-99", run_tier2_design)
        _run_guarded(collector, 2, "T2-F22-99", run_tier2_round2_platform)
        _run_guarded(collector, 2, "T2-F24-99", run_tier2_round2_curriculum)
    if selected_tier in ("3", "all"):
        _run_guarded(collector, 3, "T3-99", run_tier3_checks)
        _run_guarded(collector, 3, "T3-98", run_tier3_round2_checks)
    if selected_tier in ("4", "all"):
        _run_guarded(collector, 4, "T4-99", run_tier4_checks)
        _run_guarded(collector, 4, "T4-98", run_tier4_round2_checks)
    return collector.results


def build_json_payload(
    root: Path, selected_tier: str, results: list[CheckResult]
) -> dict[str, Any]:
    total = len(results)
    passed = sum(1 for r in results if r.passed)
    failed = total - passed
    by_tier: dict[str, dict[str, int]] = {}
    for t in (1, 2, 3, 4):
        t_res = [r for r in results if r.tier == t]
        if t_res or selected_tier == "all" or selected_tier == str(t):
            tp = sum(1 for r in t_res if r.passed)
            by_tier[str(t)] = {
                "total": len(t_res),
                "passed": tp,
                "failed": len(t_res) - tp,
            }
    return {
        "root": str(root),
        "selected_tier": selected_tier,
        "summary": {
            "total": total,
            "passed": passed,
            "failed": failed,
            "pass_rate": round(passed / total, 6) if total > 0 else 0.0,
            "by_tier": by_tier,
        },
        "results": [
            {
                "id": r.id,
                "tier": r.tier,
                "feature": r.feature,
                "title": r.title,
                "passed": r.passed,
                "detail": r.detail,
            }
            for r in results
        ],
    }


def print_human_report(payload: dict[str, Any]) -> None:
    summary = payload["summary"]
    print("=" * 78)
    print(f"AgentStudy Opaque-Box E2E Suite | root={payload['root']} | tier={payload['selected_tier']}")
    print("=" * 78)
    for item in payload["results"]:
        badge = "[PASS]" if item["passed"] else "[FAIL]"
        print(f"{badge} {item['id']} ({item['feature']}) {item['title']}")
        if not item["passed"]:
            print(f"       -> {item['detail']}")
    print("-" * 78)
    for t_key, t_stat in summary["by_tier"].items():
        print(
            f"  Tier {t_key}: {t_stat['passed']}/{t_stat['total']} passed "
            f"({t_stat['failed']} failed)"
        )
    print(
        f"TOTAL: {summary['passed']}/{summary['total']} passed "
        f"({summary['failed']} failed, pass_rate={summary['pass_rate'] * 100:.2f}%)"
    )
    print("=" * 78)


def build_arg_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(
        description="Opaque-box 4-Tier E2E Verification Suite for agent_study (Round 1 + Round 2, F1-F28)."
    )
    parser.add_argument(
        "--root",
        default=DEFAULT_WORKSPACE_ROOT,
        help=f"Target workspace root directory (default: {DEFAULT_WORKSPACE_ROOT})",
    )
    parser.add_argument(
        "--tier",
        choices=("1", "2", "3", "4", "all"),
        default="all",
        help="Run a specific verification tier (1, 2, 3, 4) or all tiers (default: all)",
    )
    parser.add_argument(
        "--json",
        action="store_true",
        help="Emit machine-readable UTF-8 JSON report to stdout",
    )
    parser.add_argument(
        "--self-test",
        action="store_true",
        help="Run concurrency-safe self-test against ephemeral compliant fixture + adversarial mutants",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    if args.self_test:
        from self_test import run_self_test
        return run_self_test(json_mode=bool(args.json))

    raw_target = Path(args.root).expanduser()
    try:
        target_root = raw_target.resolve()
    except OSError:
        target_root = raw_target
    results = execute_suite(target_root, selected_tier=args.tier)
    payload = build_json_payload(target_root, args.tier, results)

    if args.json:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        print_human_report(payload)

    total = payload["summary"]["total"]
    failed = payload["summary"]["failed"]
    return 0 if (total > 0 and failed == 0) else 1


if __name__ == "__main__":
    sys.exit(main())
