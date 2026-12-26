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
from p1_p2_tier1_core import run_tier1_core  # noqa: E402
from p1_p2_tier1_curriculum import run_tier1_curriculum  # noqa: E402
from p1_p2_tier1_quality import run_tier1_quality  # noqa: E402
from p1_p2_tier1_ui import run_tier1_ui  # noqa: E402
from p1_p2_hardening_checks import run_tier2_hardening  # noqa: E402
from p1_p2_tier2_core import run_tier2_core  # noqa: E402
from p1_p2_tier2_curriculum import run_tier2_curriculum  # noqa: E402
from p1_p2_tier2_quality import run_tier2_quality  # noqa: E402
from p1_p2_tier2_ui import run_tier2_ui  # noqa: E402
from p1_p2_tier3_checks import run_tier3_checks  # noqa: E402
from p1_p2_tier4_checks import run_tier4_checks  # noqa: E402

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
                feature="F16",
                title=f"Tier {tier_num} runner execution guard ({fn.__name__})",
                passed=False,
                detail=f"Unhandled {type(exc).__name__}: {exc}",
            )
        )


def execute_suite(root: Path, selected_tier: str = "all") -> list[CheckResult]:
    """Run selected tier(s) ('1', '2', '3', '4', or 'all') against root."""
    collector = SuiteCollector(root)
    if selected_tier in ("1", "all"):
        _run_guarded(collector, 1, "T1-F01-99", run_tier1_core)
        _run_guarded(collector, 1, "T1-F06-99", run_tier1_curriculum)
        _run_guarded(collector, 1, "T1-F09-99", run_tier1_ui)
        _run_guarded(collector, 1, "T1-F14-99", run_tier1_quality)
    if selected_tier in ("2", "all"):
        _run_guarded(collector, 2, "T2-F01-99", run_tier2_core)
        _run_guarded(collector, 2, "T2-F06-99", run_tier2_curriculum)
        _run_guarded(collector, 2, "T2-F09-99", run_tier2_ui)
        _run_guarded(collector, 2, "T2-F14-99", run_tier2_quality)
        _run_guarded(collector, 2, "T2-F15-99", run_tier2_hardening)
    if selected_tier in ("3", "all"):
        _run_guarded(collector, 3, "T3-99", run_tier3_checks)
    if selected_tier in ("4", "all"):
        _run_guarded(collector, 4, "T4-99", run_tier4_checks)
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
    print(
        f"AgentStudy Round 3 (P1-P2) Opaque-Box E2E Suite | "
        f"root={payload['root']} | tier={payload['selected_tier']}"
    )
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
        description="Opaque-box 4-Tier E2E Verification Suite for agent_study Round 3 (P1-P2, F01-F16)."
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
        help="Run concurrency-safe self-test against ephemeral compliant P1-P2 fixture + 50 adversarial mutants",
    )
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_arg_parser()
    args = parser.parse_args(argv)

    if args.self_test:
        from p1_p2_self_test import run_self_test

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
