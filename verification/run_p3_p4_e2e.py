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
from p1_p2_models import WORLD_SPECS  # noqa: E402
from p1_p2_swift_lexer import SwiftFileEntry, strip_swift_lexicals  # noqa: E402
from p3_p4_checks import (  # noqa: E402
    check_flashcards_stage2,
    check_paradigm_enum_coverage,
    check_radar_canvas_hygiene,
    check_review_desk_3d_a11y,
    check_stage2_copy_and_medical,
    check_stage2_swift_dates_and_rules,
    run_p3_p4_checks,
)
from run_p1_p2_e2e import execute_suite as execute_p1_p2_suite  # noqa: E402

DEFAULT_WORKSPACE_ROOT = "/home/antigravity/agent_study"


def _mem_entry(rel_path: str, src: str) -> SwiftFileEntry:
    return SwiftFileEntry(rel_path, Path(rel_path), src, None, strip_swift_lexicals(src), len(src.splitlines()))


def _valid_flashcards_json(count: int = 24, pad: str = "") -> str:
    cards: list[dict[str, str]] = []
    for i in range(count):
        w = WORLD_SPECS[i % len(WORLD_SPECS)]
        fid = "fc-harness-loop" if i == 0 else f"fc-s2-{i:02d}"
        pil = "agent-harness" if i == 0 else w.pillar
        code = "4.4" if i == 0 else f"{w.number}.1"
        hint = "Swarm handoff" if i == 1 else ("Copilot shared state" if i == 2 else "protocol")
        cards.append(
            {
                "id": fid,
                "pillar": pil,
                "chapterCode": code,
                "prompt": f"Card {i} {hint} {pad}",
                "takeaway": f"Takeaway {i} {hint}",
                "protocolHint": hint,
            }
        )
    return json.dumps(cards, ensure_ascii=False)


def run_smoke_test(json_mode: bool = False) -> int:
    """Compact 6-case in-memory smoke test proving key Stage 2 checkers catch real violations."""
    rc_src = (
        "import SwiftUI\npublic struct RaycastCommandBarView: View {\n"
        "public let onActivate: @MainActor () -> Void\n"
        "public init(onActivate: @escaping @MainActor () -> Void) { self.onActivate = onActivate }\n"
        "public var body: some View { EmptyView() }\n}\n"
    )
    clean_paradigm = (
        "public enum AgentParadigmKind: String, CaseIterable, Sendable {\n"
        "case routerWorkflow, copilot, autopilot, orchestratorWorker, swarm\n"
        "public var title: String { \"Router Copilot Autopilot Orchestrator-Worker Swarm\" }\n}\n"
    )
    bad_paradigm = clean_paradigm.replace(", swarm", "")
    clean_rd = {
        "AgentStudy/Features/ReviewDesk/ReviewDeskStore.swift": _mem_entry(
            "AgentStudy/Features/ReviewDesk/ReviewDeskStore.swift", "public final class ReviewDeskStore {}\n"
        ),
        "AgentStudy/Features/ReviewDesk/Flashcard3DStageView.swift": _mem_entry(
            "AgentStudy/Features/ReviewDesk/Flashcard3DStageView.swift",
            "struct Flashcard3DStageView: View {\n@Environment(\\.accessibilityReduceMotion) private var reduceMotion\n"
            "var body: some View { Text(\"A\").rotation3DEffect(.degrees(reduceMotion ? 0 : 180), axis: (0, 1, 0)).keyboardShortcut(.space, modifiers: []) }\n}\n",
        ),
        "AgentStudy/Features/ReviewDesk/ReviewDeskSettingsSheetView.swift": _mem_entry(
            "AgentStudy/Features/ReviewDesk/ReviewDeskSettingsSheetView.swift", "struct ReviewDeskSettingsSheetView: View { var body: some View { EmptyView() } }\n"
        ),
        "AgentStudy/Features/ReviewDesk/ReviewDeskScreenView.swift": _mem_entry(
            "AgentStudy/Features/ReviewDesk/ReviewDeskScreenView.swift",
            "struct ReviewDeskScreenView: View { var body: some View { EmptyView().sheet(isPresented: .constant(false)) { EmptyView() } } }\n",
        ),
    }
    bad_rd = dict(clean_rd)
    bad_rd["AgentStudy/Features/ReviewDesk/Flashcard3DStageView.swift"] = _mem_entry(
        "AgentStudy/Features/ReviewDesk/Flashcard3DStageView.swift",
        "struct Flashcard3DStageView: View {\nvar body: some View { Text(\"A\").rotation3DEffect(.degrees(180), axis: (0, 1, 0)).keyboardShortcut(.space, modifiers: []) }\n}\n",
    )
    clean_radar = (
        "import SwiftUI\npublic struct CompetencyRadarCanvasView: View {\n"
        "public var body: some View { Canvas { ctx, _ in var p = Path(); ctx.stroke(p, with: .color(.accentColor)) }.accessibilityLabel(\"能力雷达\") }\n}\n"
    )
    bad_radar = clean_radar.replace("Canvas {", "GeometryReader { _ in Canvas {") + "}\n"

    cases: list[tuple[str, tuple[bool, str], tuple[bool, str]]] = [
        (
            "SMK-01 Medical term in Swift literal (S2-HR-06)",
            check_stage2_copy_and_medical({"AgentStudy/A.swift": _mem_entry("AgentStudy/A.swift", 'let t = "闪卡复盘台"\n')}),
            check_stage2_copy_and_medical({"AgentStudy/A.swift": _mem_entry("AgentStudy/A.swift", 'let t = "闪卡急诊室"\n')}),
        ),
        (
            "SMK-02 Oversized flashcards.json > 20,480B (S2-P4-04)",
            check_flashcards_stage2(_valid_flashcards_json(24)),
            check_flashcards_stage2(_valid_flashcards_json(24, pad="x" * 950)),
        ),
        (
            "SMK-03 Missing accessibilityReduceMotion on .rotation3DEffect (S2-P4-03)",
            check_review_desk_3d_a11y(clean_rd),
            check_review_desk_3d_a11y(bad_rd),
        ),
        (
            "SMK-04 Legacy Date() usage in Swift (S2-HR-03)",
            check_stage2_swift_dates_and_rules(
                {
                    "AgentStudy/DesignSystem/RaycastCommandBarView.swift": _mem_entry("AgentStudy/DesignSystem/RaycastCommandBarView.swift", rc_src),
                    "AgentStudy/Models/Clock.swift": _mem_entry("AgentStudy/Models/Clock.swift", "let now = Date.now\n"),
                }
            ),
            check_stage2_swift_dates_and_rules(
                {
                    "AgentStudy/DesignSystem/RaycastCommandBarView.swift": _mem_entry("AgentStudy/DesignSystem/RaycastCommandBarView.swift", rc_src),
                    "AgentStudy/Models/Clock.swift": _mem_entry("AgentStudy/Models/Clock.swift", "let now = Date()\n"),
                }
            ),
        ),
        (
            "SMK-05 Missing .swarm case in AgentParadigmKind (S2-P3-01)",
            check_paradigm_enum_coverage({"AgentStudy/InteractiveLabs/AgentParadigmSimModels.swift": _mem_entry("AgentStudy/InteractiveLabs/AgentParadigmSimModels.swift", clean_paradigm)}),
            check_paradigm_enum_coverage({"AgentStudy/InteractiveLabs/AgentParadigmSimModels.swift": _mem_entry("AgentStudy/InteractiveLabs/AgentParadigmSimModels.swift", bad_paradigm)}),
        ),
        (
            "SMK-06 GeometryReader inside CompetencyRadarCanvasView (S2-CR-02)",
            check_radar_canvas_hygiene({"AgentStudy/Features/CareerArena/CompetencyRadarCanvasView.swift": _mem_entry("AgentStudy/Features/CareerArena/CompetencyRadarCanvasView.swift", clean_radar)}),
            check_radar_canvas_hygiene({"AgentStudy/Features/CareerArena/CompetencyRadarCanvasView.swift": _mem_entry("AgentStudy/Features/CareerArena/CompetencyRadarCanvasView.swift", bad_radar)}),
        ),
    ]

    report: list[dict[str, Any]] = []
    all_ok = True
    for name, (clean_ok, clean_msg), (bad_ok, bad_msg) in cases:
        ok = clean_ok and (not bad_ok)
        all_ok = all_ok and ok
        report.append({"case": name, "passed": ok, "clean_ok": clean_ok, "clean_detail": clean_msg, "mutant_caught": not bad_ok, "mutant_detail": bad_msg})

    if json_mode:
        print(json.dumps({"smoke_test": True, "passed": all_ok, "total": len(report), "results": report}, ensure_ascii=False, indent=2))
    else:
        print("=" * 72)
        print("AgentStudy Stage 2 (P3-P4) In-Memory Smoke Test (6 cases)")
        print("=" * 72)
        for item in report:
            badge = "[PASS]" if item["passed"] else "[FAIL]"
            print(f"{badge} {item['case']}")
            if not item["passed"]:
                print(f"       clean={item['clean_ok']} ({item['clean_detail']}) | caught={item['mutant_caught']} ({item['mutant_detail']})")
        print("-" * 72)
        print(f"SMOKE TEST: {sum(1 for r in report if r['passed'])}/{len(report)} passed")
        print("=" * 72)
    return 0 if all_ok else 1


def execute_stage2_suite(root: Path, skip_p1_p2: bool = False) -> list[CheckResult]:
    results: list[CheckResult] = []
    if not skip_p1_p2:
        results.extend(execute_p1_p2_suite(root, selected_tier="all"))
    collector = SuiteCollector(root)
    run_p3_p4_checks(collector)
    results.extend(collector.results)
    return results


def build_payload(root: Path, skip_p1_p2: bool, results: list[CheckResult]) -> dict[str, Any]:
    total = len(results)
    passed = sum(1 for r in results if r.passed)
    s2 = [r for r in results if r.id.startswith("S2-")]
    s2_passed = sum(1 for r in s2 if r.passed)
    return {
        "root": str(root),
        "skip_p1_p2": skip_p1_p2,
        "summary": {
            "total": total,
            "passed": passed,
            "failed": total - passed,
            "stage2_total": len(s2),
            "stage2_passed": s2_passed,
            "stage2_failed": len(s2) - s2_passed,
        },
        "results": [
            {"id": r.id, "tier": r.tier, "feature": r.feature, "title": r.title, "passed": r.passed, "detail": r.detail}
            for r in results
        ],
    }


def print_report(payload: dict[str, Any]) -> None:
    s = payload["summary"]
    print("=" * 78)
    print(f"AgentStudy Stage 2 (P3-P4) E2E Suite | root={payload['root']} | skip_p1_p2={payload['skip_p1_p2']}")
    print("=" * 78)
    for item in payload["results"]:
        if payload["skip_p1_p2"] or item["id"].startswith("S2-") or not item["passed"]:
            badge = "[PASS]" if item["passed"] else "[FAIL]"
            print(f"{badge} {item['id']} ({item['feature']}) {item['title']}")
            if not item["passed"]:
                print(f"       -> {item['detail']}")
    print("-" * 78)
    print(f"STAGE 2: {s['stage2_passed']}/{s['stage2_total']} passed ({s['stage2_failed']} failed)")
    print(f"TOTAL  : {s['passed']}/{s['total']} passed ({s['failed']} failed)")
    print("=" * 78)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Lean Stage 2 (P3-P4) E2E verification suite for agent_study.")
    parser.add_argument("--root", default=DEFAULT_WORKSPACE_ROOT, help="Workspace root directory")
    parser.add_argument("--json", action="store_true", help="Emit machine-readable JSON output")
    parser.add_argument("--skip-p1-p2", action="store_true", help="Skip Stage 1 P1-P2 regression checks")
    parser.add_argument("--smoke-test", action="store_true", help="Run 6-case in-memory smoke test")
    args = parser.parse_args(argv)

    if args.smoke_test:
        return run_smoke_test(json_mode=bool(args.json))

    target = Path(args.root).expanduser()
    try:
        target = target.resolve()
    except OSError:
        pass
    results = execute_stage2_suite(target, skip_p1_p2=bool(args.skip_p1_p2))
    payload = build_payload(target, bool(args.skip_p1_p2), results)
    if args.json:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        print_report(payload)
    return 0 if payload["summary"]["total"] > 0 and payload["summary"]["failed"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
