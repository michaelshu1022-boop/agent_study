#!/usr/bin/env python3
from __future__ import annotations

import argparse
import json
from pathlib import Path
import plistlib
import sys
from typing import Any

sys.dont_write_bytecode = True

VERIFICATION_DIR = Path(__file__).resolve().parent
if str(VERIFICATION_DIR) not in sys.path:
    sys.path.insert(0, str(VERIFICATION_DIR))

from models import CheckResult, SuiteCollector  # noqa: E402
from p1_p2_swift_lexer import SwiftFileEntry, strip_swift_lexicals  # noqa: E402
from p5_p6_checks import (  # noqa: E402
    check_lottie_isolation_and_policy,
    check_lottie_json_assets,
    check_project_yml_lottie_mount,
    check_studio_views_and_pad_capsule,
    check_wave2_app_wiring,
    check_widget_first_principles_and_isolation,
    run_p5_p6_checks,
)
from run_p3_p4_e2e import execute_stage2_suite  # noqa: E402

DEFAULT_WORKSPACE_ROOT = "/home/antigravity/agent_study"


def _mem_entry(rel_path: str, src: str) -> SwiftFileEntry:
    return SwiftFileEntry(rel_path, Path(rel_path), src, None, strip_swift_lexicals(src), len(src.splitlines()))


def _valid_lottie_json(name: str, extra_asset: list[dict[str, str]] | None = None) -> str:
    payload: dict[str, Any] = {
        "v": "5.12.2",
        "fr": 60,
        "ip": 0,
        "op": 60,
        "w": 120,
        "h": 120,
        "nm": name,
        "assets": extra_asset if extra_asset is not None else [],
        "markers": [{"cm": "reducedMotion", "tm": 59, "dr": 1}],
        "layers": [
            {
                "ty": 4,
                "nm": "Badge",
                "shapes": [
                    {
                        "ty": "gr",
                        "nm": "AccentGroup",
                        "it": [{"ty": "fl", "nm": "AccentFill", "c": {"a": 0, "k": [0.85, 0.35, 0.2, 1]}}],
                    }
                ],
            }
        ],
    }
    return json.dumps(payload, ensure_ascii=False)


def _clean_lottie_entries() -> dict[str, SwiftFileEntry]:
    return {
        "AgentStudy/LottieMotionKit/LottieMotionCatalog.swift": _mem_entry(
            "AgentStudy/LottieMotionKit/LottieMotionCatalog.swift",
            "import Foundation\npublic enum LottieMotionAsset: String, CaseIterable, Sendable { case masteryStamp }\n",
        ),
        "AgentStudy/LottieMotionKit/LottieMotionPolicy.swift": _mem_entry(
            "AgentStudy/LottieMotionKit/LottieMotionPolicy.swift",
            "import Foundation\nimport Lottie\npublic enum LottieMotionPolicy: Sendable {\n"
            "public static let maxCacheEntries: Int = 12\n"
            "public static func configure() { DefaultAnimationCache.sharedCache.cacheSize = maxCacheEntries }\n"
            "public static func isLowPower() -> Bool { ProcessInfo.processInfo.isLowPowerModeEnabled }\n}\n",
        ),
        "AgentStudy/LottieMotionKit/LottieMotionView.swift": _mem_entry(
            "AgentStudy/LottieMotionKit/LottieMotionView.swift",
            "import SwiftUI\nimport Lottie\npublic struct LottieMotionView: View {\n"
            "@Environment(\\.accessibilityReduceMotion) private var reduceMotion\n"
            "@Environment(\\.self) private var env\n"
            "public var body: some View { let _ = LottieConfiguration(renderingEngine: .coreAnimation)\n"
            "let _ = Color.accentColor.resolve(in: env)\nreturn EmptyView() }\n}\n",
        ),
        "AgentStudy/LottieMotionKit/LottieFallbackGraphicView.swift": _mem_entry(
            "AgentStudy/LottieMotionKit/LottieFallbackGraphicView.swift",
            "import SwiftUI\npublic struct LottieFallbackGraphicView: View { public var body: some View { EmptyView() } }\n",
        ),
    }


def _clean_wiring_entries() -> dict[str, SwiftFileEntry]:
    return {
        "AgentStudy/App/AppDestinationRouterView.swift": _mem_entry(
            "AgentStudy/App/AppDestinationRouterView.swift",
            "struct AppDestinationRouterView { func route() { switch d { case .customizationStudio: CustomizationStudioScreenView() } } }\n",
        ),
        "AgentStudy/App/RegularSplitShellView.swift": _mem_entry(
            "AgentStudy/App/RegularSplitShellView.swift",
            "struct RegularSplitShellView { func go() { push(.customizationStudio) } }\n",
        ),
        "AgentStudy/App/CommandPaletteSheetView.swift": _mem_entry(
            "AgentStudy/App/CommandPaletteSheetView.swift",
            "struct CommandPaletteSheetView { func go() { push(.customizationStudio) } }\n",
        ),
        "AgentStudy/App/AgentStudyApp.swift": _mem_entry(
            "AgentStudy/App/AgentStudyApp.swift",
            "struct AgentStudyApp { func go() { push(.customizationStudio) } }\n",
        ),
        "AgentStudy/App/RootAdaptiveShellView.swift": _mem_entry(
            "AgentStudy/App/RootAdaptiveShellView.swift",
            "struct RootAdaptiveShellView { var body: some View { FloatingStudyCapsuleView().onOpenURL { _ in } } }\n",
        ),
        "AgentStudy/Models/AppRoute.swift": _mem_entry(
            "AgentStudy/Models/AppRoute.swift",
            "public enum AppDeepLink: Sendable { case customizationStudio\npublic static func parse(_ url: URL) -> AppDeepLink? { nil } }\n",
        ),
        "AgentStudy/Models/AppStateStore.swift": _mem_entry(
            "AgentStudy/Models/AppStateStore.swift",
            "public final class AppStateStore { public func handleDeepLink(_ url: URL) -> Bool { true } }\n",
        ),
    }


def run_smoke_test(json_mode: bool = False) -> int:
    """Compact 6-case in-memory smoke test proving Stage 3 checkers catch real violations."""
    clean_lt = _clean_lottie_entries()
    bad_lt = dict(clean_lt)
    bad_lt["AgentStudy/Features/PathMap/Leak.swift"] = _mem_entry(
        "AgentStudy/Features/PathMap/Leak.swift", "import SwiftUI\nimport Lottie\nstruct Leak {}\n"
    )

    asset_names = (
        "mastery_stamp.json",
        "streak_flame.json",
        "shield_crystallize.json",
        "packet_flow.json",
        "clinic_diagnosis.json",
    )
    clean_assets = {n: _valid_lottie_json(n) for n in asset_names}
    bad_assets = dict(clean_assets)
    bad_assets["packet_flow.json"] = _valid_lottie_json("packet_flow", extra_asset=[{"id": "img_0", "p": "data:image/png;base64,AAA"}])

    clean_yml = (
        "targets:\n"
        "  AgentStudy:\n"
        "    sources:\n"
        "      - path: AgentStudy/Resources/Lottie\n"
        "  AgentStudyWidgetExtension:\n"
        "    sources:\n"
        "      - path: AgentStudyWidget\n"
    )
    bad_yml = clean_yml + "      - path: AgentStudy/Resources/Lottie\n"

    clean_wid = {
        "AgentStudyWidget/DailyFlashcardWidget.swift": _mem_entry(
            "AgentStudyWidget/DailyFlashcardWidget.swift",
            "import SwiftUI\nstruct DailyFlashcardWidgetView: View { var body: some View { Text(entry.card.prompt) } }\n",
        ),
        "AgentStudyWidget/QuickFocusLockScreenWidget.swift": _mem_entry(
            "AgentStudyWidget/QuickFocusLockScreenWidget.swift",
            "import SwiftUI\nstruct QuickFocusLockScreenWidget: View { var body: some View { Text(entry.snapshot.nextChapterCode) } }\n",
        ),
    }
    bad_wid = dict(clean_wid)
    bad_wid["AgentStudyWidget/DailyFlashcardWidget.swift"] = _mem_entry(
        "AgentStudyWidget/DailyFlashcardWidget.swift",
        "import SwiftUI\nstruct DailyFlashcardWidgetView: View { var body: some View {\n"
        "LazyVGrid(columns: []) { Text(\"\\(s.freezeShields) \\(s.streakDays) \\(s.completedChapters)\") } } }\n",
    )

    clean_studio = {
        "AgentStudy/Features/CustomizationStudio/CustomizationStudioStore.swift": _mem_entry(
            "AgentStudy/Features/CustomizationStudio/CustomizationStudioStore.swift",
            "@MainActor @Observable public final class CustomizationStudioStore {}\n",
        ),
        "AgentStudy/Features/CustomizationStudio/CustomizationStudioScreenView.swift": _mem_entry(
            "AgentStudy/Features/CustomizationStudio/CustomizationStudioScreenView.swift",
            "import SwiftUI\nstruct CustomizationStudioScreenView: View { var body: some View {\n"
            "LottieMotionView().adaptiveBottomActionBar { EmptyView() }.sheet(isPresented: .constant(false)) { EmptyView() } } }\n",
        ),
        "AgentStudy/Features/CustomizationStudio/FloatingStudyCapsuleView.swift": _mem_entry(
            "AgentStudy/Features/CustomizationStudio/FloatingStudyCapsuleView.swift",
            "import SwiftUI\nstruct FloatingStudyCapsuleView: View {\n"
            "@Environment(\\.accessibilityReduceMotion) private var reduceMotion\n"
            "var body: some View { EmptyView().adaptiveFloatingChrome(cornerRadius: 20) } }\n",
        ),
    }
    bad_studio = dict(clean_studio)
    bad_studio["AgentStudy/Features/CustomizationStudio/FloatingStudyCapsuleView.swift"] = _mem_entry(
        "AgentStudy/Features/CustomizationStudio/FloatingStudyCapsuleView.swift",
        "import SwiftUI\nstruct FloatingStudyCapsuleView: View {\n"
        "var body: some View { let _ = UIDevice.current; return EmptyView().padding(.bottom, 34) } }\n",
    )

    clean_plist = plistlib.dumps({"CFBundleURLTypes": [{"CFBundleURLSchemes": ["agentstudy"]}]})
    bad_plist = plistlib.dumps({"CFBundleURLTypes": []})
    clean_wire = _clean_wiring_entries()

    cases: list[tuple[str, tuple[bool, str], tuple[bool, str]]] = [
        ("SMK-S3-01 Lottie import leak outside LottieMotionKit (S3-LT-01)", check_lottie_isolation_and_policy(clean_lt), check_lottie_isolation_and_policy(bad_lt)),
        ("SMK-S3-02 Embedded base64/bitmap in Lottie JSON asset (S3-LT-02)", check_lottie_json_assets(clean_assets), check_lottie_json_assets(bad_assets)),
        ("SMK-S3-03 project.yml leaks Resources/Lottie into Widget target (S3-LT-03)", check_project_yml_lottie_mount(clean_yml), check_project_yml_lottie_mount(bad_yml)),
        ("SMK-S3-04 Widget anti-bloat LazyVGrid + triple vanity metrics (S3-WD-02)", check_widget_first_principles_and_isolation(clean_wid), check_widget_first_principles_and_isolation(bad_wid)),
        ("SMK-S3-05 FloatingStudyCapsuleView UIDevice.current & .padding(.bottom, 34) (S3-ST-02)", check_studio_views_and_pad_capsule(clean_studio), check_studio_views_and_pad_capsule(bad_studio)),
        ("SMK-S3-06 Missing agentstudy URL scheme in Info.plist (S3-ST-03)", check_wave2_app_wiring(clean_wire, clean_plist), check_wave2_app_wiring(clean_wire, bad_plist)),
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
        print("=" * 74)
        print("AgentStudy Stage 3 (P5-P6) In-Memory Smoke Test (6 cases)")
        print("=" * 74)
        for item in report:
            badge = "[PASS]" if item["passed"] else "[FAIL]"
            print(f"{badge} {item['case']}")
            if not item["passed"]:
                print(f"       clean={item['clean_ok']} ({item['clean_detail']}) | caught={item['mutant_caught']} ({item['mutant_detail']})")
        print("-" * 74)
        print(f"SMOKE TEST: {sum(1 for r in report if r['passed'])}/{len(report)} passed")
        print("=" * 74)
    return 0 if all_ok else 1


def execute_stage3_suite(root: Path, skip_prior: bool = False) -> list[CheckResult]:
    results: list[CheckResult] = []
    if not skip_prior:
        results.extend(execute_stage2_suite(root, skip_p1_p2=False))
    collector = SuiteCollector(root)
    run_p5_p6_checks(collector)
    results.extend(collector.results)
    return results


def build_payload(root: Path, skip_prior: bool, results: list[CheckResult]) -> dict[str, Any]:
    total = len(results)
    passed = sum(1 for r in results if r.passed)
    s3 = [r for r in results if r.id.startswith("S3-")]
    s3_passed = sum(1 for r in s3 if r.passed)
    return {
        "root": str(root),
        "skip_prior": skip_prior,
        "summary": {
            "total": total,
            "passed": passed,
            "failed": total - passed,
            "stage3_total": len(s3),
            "stage3_passed": s3_passed,
            "stage3_failed": len(s3) - s3_passed,
        },
        "results": [
            {"id": r.id, "tier": r.tier, "feature": r.feature, "title": r.title, "passed": r.passed, "detail": r.detail}
            for r in results
        ],
    }


def print_report(payload: dict[str, Any]) -> None:
    s = payload["summary"]
    print("=" * 78)
    print(f"AgentStudy Stage 3 (P5-P6) E2E Suite | root={payload['root']} | skip_prior={payload['skip_prior']}")
    print("=" * 78)
    for item in payload["results"]:
        if payload["skip_prior"] or item["id"].startswith("S3-") or not item["passed"]:
            badge = "[PASS]" if item["passed"] else "[FAIL]"
            print(f"{badge} {item['id']} ({item['feature']}) {item['title']}")
            if not item["passed"]:
                print(f"       -> {item['detail']}")
    print("-" * 78)
    print(f"STAGE 3: {s['stage3_passed']}/{s['stage3_total']} passed ({s['stage3_failed']} failed)")
    print(f"TOTAL  : {s['passed']}/{s['total']} passed ({s['failed']} failed)")
    print("=" * 78)


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Stage 3 (P5-P6) E2E verification suite for agent_study.")
    parser.add_argument("--root", default=DEFAULT_WORKSPACE_ROOT, help="Workspace root directory")
    parser.add_argument("--json", action="store_true", help="Emit machine-readable JSON output")
    parser.add_argument("--skip-prior", action="store_true", help="Skip Stage 1+2 (P1-P4) regression checks")
    parser.add_argument("--smoke-test", action="store_true", help="Run 6-case in-memory smoke test")
    args = parser.parse_args(argv)

    if args.smoke_test:
        return run_smoke_test(json_mode=bool(args.json))

    target = Path(args.root).expanduser()
    try:
        target = target.resolve()
    except OSError:
        pass
    results = execute_stage3_suite(target, skip_prior=bool(args.skip_prior))
    payload = build_payload(target, bool(args.skip_prior), results)
    if args.json:
        print(json.dumps(payload, ensure_ascii=False, indent=2))
    else:
        print_report(payload)
    return 0 if payload["summary"]["total"] > 0 and payload["summary"]["failed"] == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
