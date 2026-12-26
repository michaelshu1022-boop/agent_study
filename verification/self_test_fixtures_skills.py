from __future__ import annotations

import json
from pathlib import Path
import shutil
import struct
import zlib

from models import VERIFICATION_DIR
from tier1_skills_workspace import DESIGN_SIGN_SKILL_REFS, SWIFTUI_PRO_REFS

MIT_LICENSE_TEXT = (
    "MIT License\n\nCopyright (c) 2026 Contributors\n\n"
    "Permission is hereby granted, free of charge, to any person obtaining a copy "
    "of this software and associated documentation files (the \"Software\"), to deal "
    "in the Software without restriction, including without limitation the rights "
    "to use, copy, modify, merge, publish, distribute, sublicense, and/or sell "
    "copies of the Software, and to permit persons to whom the Software is "
    "furnished to do so, subject to the following conditions:\n\n"
    "The above copyright notice and this permission notice shall be included in all "
    "copies or substantial portions of the Software.\n\n"
    "THE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR "
    "IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, "
    "FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.\n"
)

SYNTHETIC_CHECK_SWIFT_SIZES = '''#!/usr/bin/env python3
"""Swift file-size guardrail adapted from HaskellLearning / haskell-learning-iphone for AgentStudy."""
from __future__ import annotations
import argparse
from pathlib import Path
import subprocess
import sys

DEFAULT_SCAN_DIRS: tuple[str, ...] = ("AgentStudy", "AgentStudyWidget", "Sources", "Packages", "Tests")
SCAN_DIRS: tuple[str, ...] = DEFAULT_SCAN_DIRS


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Enforce AgentStudy Swift file-size boundaries.")
    p.add_argument("--root", default=None, help="Workspace root directory")
    p.add_argument("--repo-root", default=None, help="Alias for workspace root directory")
    p.add_argument("--scan-dirs", nargs="*", default=None, help="Override scan dirs")
    p.add_argument("--diff", action="store_true", help="Evaluate changed/new Swift files")
    p.add_argument("--strict-all", action="store_true", help="Fail inventory on oversized files")
    p.add_argument("--soft-limit", type=int, default=500)
    p.add_argument("--hard-limit", type=int, default=650)
    p.add_argument("--freeze-threshold", type=int, default=800)
    return p.parse_args()


def main() -> int:
    args = parse_args()
    raw_root = args.repo_root or args.root
    root = Path(raw_root).resolve() if raw_root else Path.cwd().resolve()
    dirs = tuple(args.scan_dirs) if args.scan_dirs else SCAN_DIRS

    swift_files: list[Path] = []
    if args.diff and (root / ".git").exists():
        existing = [d for d in dirs if (root / d).is_dir()]
        if existing:
            tracked = subprocess.run(
                ["git", "-C", str(root), "diff", "--name-only", "HEAD", "--", *existing],
                capture_output=True, text=True, check=False,
            ).stdout.splitlines()
            untracked = subprocess.run(
                ["git", "-C", str(root), "ls-files", "--others", "--exclude-standard", "--", *existing],
                capture_output=True, text=True, check=False,
            ).stdout.splitlines()
            seen: set[Path] = set()
            for rel_s in tracked + untracked:
                cand = root / rel_s.strip()
                if cand.suffix == ".swift" and cand.is_file() and cand not in seen:
                    seen.add(cand)
                    swift_files.append(cand)
    else:
        for d in dirs:
            dp = root / d
            if dp.is_dir():
                swift_files.extend(sorted(dp.rglob("*.swift")))

    if not swift_files:
        print(f"[PASS] 0 Swift files found under {root} (design-only workspace clean).")
        return 0

    warns = 0
    fails = 0
    for sf in swift_files:
        lc = len(sf.read_text(encoding="utf-8", errors="replace").splitlines())
        rel = sf.relative_to(root)
        if lc >= args.freeze_threshold or lc > args.hard_limit:
            print(f"[FAIL] {rel}: {lc} lines exceeds hard/freeze cap ({args.hard_limit}/{args.freeze_threshold})")
            fails += 1
        elif lc > args.soft_limit:
            print(f"[WARN] {rel}: {lc} lines exceeds soft limit ({args.soft_limit})")
            warns += 1
        else:
            print(f"[PASS] {rel}: {lc} lines")

    if fails > 0 and (args.diff or args.strict_all):
        return 1
    if fails == 0 and warns == 0:
        print(f"[PASS] Checked {len(swift_files)} Swift file(s).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
'''


def _make_valid_png(width: int = 32, height: int = 32) -> bytes:
    def chunk(tag: bytes, payload: bytes) -> bytes:
        crc = zlib.crc32(tag + payload) & 0xFFFFFFFF
        return struct.pack(">I", len(payload)) + tag + payload + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", width, height, 8, 2, 0, 0, 0)
    row = b"\x00" + (b"\xd9\x5d\x39" * width)
    idat = zlib.compress(row * height)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b"")


def build_skills_and_root_fixture(fixture_root: Path) -> None:
    fixture_root.mkdir(parents=True, exist_ok=True)

    # Copy genuine verification/*.py modules into fixture_root/verification/ (zero __pycache__)
    v_dst = fixture_root / "verification"
    v_dst.mkdir(parents=True, exist_ok=True)
    shutil.rmtree(v_dst / "__pycache__", ignore_errors=True)
    for py_file in sorted(VERIFICATION_DIR.glob("*.py")):
        shutil.copy2(py_file, v_dst / py_file.name)

    # Root PROJECT.md & TEST_INFRA.md + .agents/teamwork/*.md
    (fixture_root / "PROJECT.md").write_text(
        "# Project: agent_study (AgentStudy / 智能体研习社 — Round 2)\n\n"
        "- Workspace Root: `/home/antigravity/agent_study` (Design, Skills, External Prototypes & Verification Only, zero `.swift`).\n"
        "- Dual-Device Baseline: `iOS 17.0 / iPadOS 17.0+` (`IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `TARGETED_DEVICE_FAMILY = \"1,2\"`), supporting `iPad Pro 10.5\"` (`iPadOS 17.7`) & `iPhone 17` (`iOS 26`, `402×874`) with `#available(iOS 18.0, *)` & `#available(iOS 26.0, *)`.\n"
        "- Honest Single-Source Dual-Track: `SharedDesignTokens` + main-app-only `LottieMotionKit` (`airbnb/lottie-spm >= 4.6.1`, ZERO Lottie in `AgentStudyWidget`/`AgentStudyLiveActivity`, `30 MB` RAM / `4 KB` payload caps).\n"
        "- Features: `F1`–`F28`, `N1`–`N9`; 9 Pillars × 7 = 63 micro-chapters (`World 01–09`).\n"
        "- Skills:\n"
        "  1. `.agents/skills/swift-software-engineering` adapted from `michaelshu1022-boop/haskell-learning-iphone` "
        "@ `b7ca60ee21068f68314ceae5898fa09bd0d05c1f` (`/home/box/haskell-learning-iphone/.agents/skills/swift-software-engineering`).\n"
        "  2. `.agents/skills/swiftui-design-skill` from `https://github.com/Wholiver/swiftui-design-skill` "
        "@ `2c82638ebd3c801d9d2d12b5f2d6c20495939995`.\n"
        "  3. `.agents/skills/swiftui-pro` from `https://github.com/twostraws/SwiftUI-Agent-Skill` (`swiftui-pro/`) "
        "@ `f2920b63995263f57b3e198674e89a602efba6d2`.\n"
        "- Design Docs: `docs/DESIGN_PLAN_ZH.md`, `docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md`.\n"
        "- UI Mockups (12 files): `design/index.html`, `design/styles/tokens.css`, `direction-a..e` (incl. `direction-e-widgets-island-lottie.html`), `assets/direction-a..e-board.svg`.\n"
        + ("- Architecture invariant line for substantive project specification.\n" * 10),
        encoding="utf-8",
    )

    (fixture_root / "TEST_INFRA.md").write_text(
        "# E2E Test Infrastructure (`TEST_INFRA.md` — Round 1 + Round 2)\n\n"
        "Runner: `verification/run_e2e_suite.py` (`--root`, `--tier`, `--json`, `--self-test`).\n"
        "Covers Tier 1, Tier 2, Tier 3, and Tier 4 across `F1` through `F28` (`F21`, `F22`, `F23`, `F24`, `F25`, `F26`, `F27`, `F28`) and `N1`–`N9`.\n"
        "Self-test executes 76 adversarial mutants (`M01`–`M46` Round 1 + `M47`–`M76` Round 2).\n"
        "Enforces zero `TODO` / `TBD` / `Lorem ipsum` placeholders in deliverables.\n"
        + ("- Detailed Round 2 verification traceability matrix entry for opaque-box contract validation.\n" * 30),
        encoding="utf-8",
    )

    tw_dir = fixture_root / ".agents" / "teamwork"
    (tw_dir / "worker_1").mkdir(parents=True, exist_ok=True)
    (tw_dir / "ORIGINAL_REQUEST.md").write_text("# Original Request\nagent_study design only.\n", encoding="utf-8")
    (tw_dir / "worker_1" / "analysis_notes.md").write_text("# Coordination Notes\nClean markdown metadata.\n", encoding="utf-8")

    # Skill 1: swift-software-engineering (Round 2 upgraded)
    s1 = fixture_root / ".agents" / "skills" / "swift-software-engineering"
    (s1 / "references").mkdir(parents=True, exist_ok=True)
    (s1 / "scripts").mkdir(parents=True, exist_ok=True)
    s1_lines = [
        "---",
        "name: swift-software-engineering # adapted for agent_study",
        "description: >-",
        "  Enforce modular iOS 17+ SwiftUI architecture, dual-track Lottie/WidgetKit boundaries,",
        "  and file-length caps for AgentStudy (agent_study) and AgentStudyWidget.",
        "",
        "# Round-2 guardrail skill metadata",
        "license: MIT",
        "# Upstream commit b7ca60ee21068f68314ceae5898fa09bd0d05c1f",
        "---",
        "# Swift Software Engineering for AgentStudy (`agent_study`)",
        "",
        "Adapted from `haskell-learning-iphone` (`b7ca60ee21068f68314ceae5898fa09bd0d05c1f`).",
        "## Dual-Device Target & Progressive `#available` Ladder",
        "- Deployment Target: `IPHONEOS_DEPLOYMENT_TARGET = 17.0` (`iOS 17.0 / iPadOS 17.0+`), `TARGETED_DEVICE_FAMILY = \"1,2\"`, Swift 6 strict concurrency.",
        "- Older device: **iPad Pro 10.5\"** (`iPadOS 17.7`, A10X Fusion, 4 GB RAM, `834×1112 / 1112×834 pt`, Touch ID `0pt` inset, Split View `.compact` state hoisting, NO Stage Manager, NO Dynamic Island).",
        "- Flagship device: **iPhone 17** (`iOS 26`, A19, 8 GB RAM, `402×874 pt`, 1-120Hz ProMotion Always-On, Dynamic Island, Action Button).",
        "- `#available(iOS 18.0, *)`: `Tab`, `TabSection`, `.tabViewStyle(.sidebarAdaptable)`, `ControlWidget`, `MeshGradient`, `.navigationTransition(.zoom)`, `Image.widgetAccentedRenderingMode(_:)`, `.toolbarVisibility(_:for:)`.",
        "- `#available(iOS 26.0, *)`: `.glassEffect(_:in:)`, `GlassEffectContainer`, `.safeAreaBar()`, `ConcentricRectangle()`, `.tabBarMinimizeBehavior(.onScrollDown)`.",
        "## Honest Single-Source Dual-Track (一源双轨) & Extension Caps",
        "- `SharedDesignTokens`: extension-safe pure SwiftUI tokens shared by main app and extensions.",
        "- `LottieMotionKit` (**MAIN APP ONLY**): single vetted SPM `https://github.com/airbnb/lottie-spm.git` (`>= 4.6.1`), `.lottie` v2 `<= 45 KB`, 0 embedded PNGs, `RenderingEngineOption.automatic` (CoreAnimation-first), `ColorValueProvider` + `color.resolve(in:)`, `accessibilityReduceMotion` static keyframe fallback, A10X cache cap `<= 12`.",
        "- **HARD EXTENSION BAN**: NEVER import `Lottie`, `LottieView`, `LottieMotionKit`, or `UIViewRepresentable` inside `AgentStudyWidget` or `AgentStudyLiveActivity` (ZERO Lottie, ZERO UIKit). Respect `~30 MB` Jetsam RAM cap, `4 KB` (`<= 2.5 KB` safe target) ActivityKit payload cap, `<= 160 pt` Lock Screen height, `8h`/`12h`, `40-70/day` timeline budget.",
        "## Pre-Edit 4-Step Triage, File-Size Thresholds & 11 Curriculum JSONs",
        "- Target file range: `150-400` lines; Soft warning: `> 500` lines (`[WARN]`); Hard cap: `> 650` lines (`[FAIL]`); Freeze cap: `0` files `>= 800` lines.",
        "- SwiftUI `var body` must remain `<= 80` lines; extract subviews with `@ViewBuilder`.",
        "- Store all 9 curriculum pillars in `Resources/Curriculum/` (11 JSONs): `curriculum-manifest.json`, `mcp.json`, `skills.json`, `a2a.json`, `agent-harness.json`, `multi-agent.json`, `frontier-topics.json`, `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json`, `flashcards.json`.",
        "- Cross-file checklist: declare explicit `init` when extracting `@State` views, use `@Observable`, and require `Sendable` across `AgentStudyWidget` and `ActivityKit` `StudySessionAttributes` boundaries.",
        "- Reference manual: [module-boundaries.md](references/module-boundaries.md)",
        "- Size gate script: [check_swift_sizes.py](scripts/check_swift_sizes.py)",
        "- Inline closure dispatch example: `let out = dispatchers[slot](request)`",
        "```swift",
        "let result = handlers[idx](payload)",
        "```",
    ] + [f"- Rule {i}: Keep single-responsibility SwiftUI views modular and testable." for i in range(1, 25)]
    (s1 / "SKILL.md").write_text("\n".join(s1_lines) + "\n", encoding="utf-8")

    (s1 / "references" / "module-boundaries.md").write_text(
        "# Module Boundaries — AgentStudy, LottieMotionKit & AgentStudyWidget\n\n"
        "Deployment baseline: `IPHONEOS_DEPLOYMENT_TARGET = 17.0` (`iOS 17.0 / iPadOS 17.0+`, `TARGETED_DEVICE_FAMILY = \"1,2\"`) covering **iPad Pro 10.5\"** (`iPadOS 17.7`, A10X `4 GB` RAM, Split View `horizontalSizeClass` `.compact` state hoisting) and **iPhone 17** (`iOS 26`, `402×874`, Dynamic Island) via `#available(iOS 18.0, *)` and `#available(iOS 26.0, *)`.\n\n"
        "## Single-Source Dual-Track (一源双轨) One-Way DAG\n"
        "- `App --> Features/<Domain> --> { DesignSystem, LottieMotionKit, InteractiveLabs, Services, Models }`\n"
        "- `DesignSystem --> { SharedDesignTokens, Models }`\n"
        "- `LottieMotionKit --> { Lottie (airbnb/lottie-spm >= 4.6.1), SharedDesignTokens }` *(MAIN APP ONLY — BANNED in `AgentStudyWidget` and `AgentStudyLiveActivity`!)*\n"
        "- `InteractiveLabs --> { DesignSystem, LottieMotionKit, Models }`\n"
        "- `Services --> Models`\n"
        "- `AgentStudyWidget --> { SharedDesignTokens, StudySessionAttributes.swift, WidgetSnapshotModels.swift, WidgetAppIntents.swift, Resources/Curriculum/flashcards.json }` *(ZERO Lottie, ZERO UIKit, `~30 MB` Jetsam RAM cap, `<= 2.5 KB` / `4 KB` ActivityKit payload cap, `AppIntent` / `LiveActivityIntent`)*\n\n"
        "## File Caps & 11-File Curriculum JSON Layout\n"
        "- Limits: `400`L target, `500`L soft warn, `650`L hard fail, `800`L freeze, `body <= 80`L.\n"
        "- `Resources/Curriculum/`: `curriculum-manifest.json`, `mcp.json`, `skills.json`, `a2a.json`, `agent-harness.json`, `multi-agent.json`, `frontier-topics.json`, `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json`, `flashcards.json`.\n"
        "- Cross-file Swift compiler checklist: explicit `init`, `@ViewBuilder`, `@Observable`, `Sendable`, `SwiftData`, `PhaseAnimator`, `Color.resolve(in:)`, `@Entry`.\n"
        + ("- Strict acyclic dependency enforcement between Features and Services.\n" * 8),
        encoding="utf-8",
    )
    script_p = s1 / "scripts" / "check_swift_sizes.py"
    script_p.write_text(SYNTHETIC_CHECK_SWIFT_SIZES, encoding="utf-8")
    script_p.chmod(0o755)

    # Skill 2: swiftui-design-skill
    s2 = fixture_root / ".agents" / "skills" / "swiftui-design-skill"
    (s2 / "references").mkdir(parents=True, exist_ok=True)
    (s2 / "templates").mkdir(parents=True, exist_ok=True)
    (s2 / "LICENSE").write_text(MIT_LICENSE_TEXT, encoding="utf-8")
    (s2 / "metadata.json").write_text(
        json.dumps(
            {
                "version": "1.0.0",
                "author": "wholiver",
                "date": "April 2026",
                "abstract": "SwiftUI Front-End Design Skill against AI slop with 5-dimension review.",
                "references": ["https://developer.apple.com/design/human-interface-guidelines/"],
            },
            indent=2,
        ) + "\n",
        encoding="utf-8",
    )
    s2_refs_links = [f"- [{fn}](references/{fn})" for fn in DESIGN_SIGN_SKILL_REFS]
    s2_lines = [
        "---",
        "name: swiftui-design-skill",
        "description: SwiftUI design system skill enforcing anti-AI-slop rules, 5 design schools, brand-spec tokens, and 5-dimension >= 7/10 UI review.",
        "license: MIT",
        "metadata:",
        "  author: wholiver # upstream author",
        '  version: "1.0.0"',
        "---",
        "# SwiftUI Design Skill",
        "",
        "Design schools: `Warm Minimal`, `Editorial`, `Expressive`, `Functional`, `Informational`.",
        "Anti-slop bans: NEVER pure `#000000`, NEVER `Inter` font, NEVER purple neon gradient or emoji icons.",
        "Five-dimension review gate: every dimension must score `>= 7/10`.",
        "- Brand template: [brand-spec.md](templates/brand-spec.md)",
        *s2_refs_links,
    ] + [f"- Design guideline {i}: Calibrate spacing on an 8pt grid with tactile surfaces." for i in range(1, 52)]
    (s2 / "SKILL.md").write_text("\n".join(s2_lines) + "\n", encoding="utf-8")
    for fn in DESIGN_SIGN_SKILL_REFS:
        (s2 / "references" / fn).write_text(
            f"# Reference: {fn}\n\nEnforces Warm Minimal / Expressive / Functional / Editorial craft, "
            "bans purple neon gradient, emoji icons, and Inter font, and applies the 5-dimension 7/10 rubric.\n"
            + ("- Detailed SwiftUI visual calibration rule and contrast invariant.\n" * 8),
            encoding="utf-8",
        )
    (s2 / "templates" / "brand-spec.md").write_text(
        "# Brand Token Specification Template\n\n"
        "- Light Mode & Dark Mode Surfaces\n- Typography & Font Scale\n- 8pt Spacing & Corner Radius\n"
        + ("- Token row placeholder for semantic color calibration.\n" * 8),
        encoding="utf-8",
    )

    # Skill 3: swiftui-pro
    s3 = fixture_root / ".agents" / "skills" / "swiftui-pro"
    (s3 / "agents").mkdir(parents=True, exist_ok=True)
    (s3 / "assets").mkdir(parents=True, exist_ok=True)
    (s3 / "references").mkdir(parents=True, exist_ok=True)
    (s3 / "LICENSE").write_text(MIT_LICENSE_TEXT, encoding="utf-8")
    (s3 / "agents" / "openai.yaml").write_text(
        'interface:\n  display_name: "SwiftUI Pro"\n  icon_small: "./assets/swiftui-pro-icon.svg"\n'
        '  icon_large: "./assets/swiftui-pro-icon.png"\npolicy:\n  allow_implicit_invocation: true\n',
        encoding="utf-8",
    )
    (s3 / "assets" / "swiftui-pro-icon.png").write_bytes(_make_valid_png(32, 32))
    (s3 / "assets" / "swiftui-pro-icon.svg").write_text(
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64">'
        '<rect width="64" height="64" rx="14" fill="#D95D39"/>'
        '<path d="M18 34 L30 46 L48 20" stroke="#F7F5F0" stroke-width="6" fill="none"/></svg>\n',
        encoding="utf-8",
    )
    s3_links = [f"- [{fn}](references/{fn})" for fn in SWIFTUI_PRO_REFS]
    s3_lines = [
        "---",
        "name: swiftui-pro",
        "description: Authoritative SwiftUI and Swift 6+ review skill covering @Observable, NavigationStack, foregroundStyle, Dynamic Type, VoiceOver, and async/await concurrency.",
        "license: MIT",
        "---",
        "# SwiftUI Pro (`twostraws/SwiftUI-Agent-Skill`)",
        "",
        "Use `@Observable`, `NavigationStack`, `foregroundStyle`, Dynamic Type, VoiceOver labels, and Swift 6 `async`/`await`.",
        *s3_links,
    ] + [f"- SwiftUI audit rule {i}: Prefer modern declarative APIs over legacy UIKit wrappers." for i in range(1, 32)]
    (s3 / "SKILL.md").write_text("\n".join(s3_lines) + "\n", encoding="utf-8")
    for fn in SWIFTUI_PRO_REFS:
        (s3 / "references" / fn).write_text(
            f"# SwiftUI Pro Reference: {fn}\n\n"
            "Mandates `@Observable`, `NavigationStack`, `foregroundStyle`, `clipShape`, Dynamic Type, "
            "VoiceOver accessibility labels, and strict Swift 6 `async`/`await` concurrency without GCD.\n"
            + ("- Production SwiftUI implementation rule and anti-pattern check.\n" * 8),
            encoding="utf-8",
        )
