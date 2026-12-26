# E2E Test Infrastructure & 4-Tier Verification Plan (`TEST_INFRA.md` — Round 3: P1–P2)

## 1. Overview & Purpose
This document defines the requirement-driven, opaque-box End-to-End (E2E) verification architecture for **`agent_study` (`AgentStudy / 智能体研习社` — Round 3: P1–P2 SwiftUI 6 / iOS 17.0+ App Implementation, Complete 9-World / 63-Lesson JSON Corpus, Craft Vault, Interactive Labs & XCTests)**.

Because the verification host is Ubuntu Linux (without `swiftc`/`xcodebuild`), the Round 3 E2E suite verifies the workspace as an opaque black-box delivery against:
1. `/home/antigravity/agent_study/.agents/teamwork/ORIGINAL_REQUEST.md` (Apple Design Award 5-Dimension Quality Charter, iPad Pro 10.5" `iPadOS 17.7` + iPhone 17 `iOS 26.2` compatibility, Dual-Track Widget isolation, P1–P2 curriculum & feature scope, precision unambiguous Chinese copywriting, Plan B `design/` preservation, and repo hygiene).
2. `/home/antigravity/agent_study/PROJECT.md` (`F01–F16` Feature Inventory, One-Way Acyclic Module DAG, and `§ Interface Contracts` across `M1–M7` and `E2E-R3`).

> **Historical Note (Round 1 + Round 2)**: The original design-only Round 1 + Round 2 E2E runner (`/home/antigravity/agent_study/verification/run_e2e_suite.py` and its 31 companion modules, covering `F1–F28` and `M01–M79`) is preserved 100% untouched alongside the new Round 3 P1–P2 runner.

---

## 2. Runner Architecture & CLI Contract

- **Entrypoint**: `/home/antigravity/agent_study/verification/run_p1_p2_e2e.py` (`sys.dont_write_bytecode = True` set prior to local imports).
- **Modular Pure-Stdlib Suite Layout** (every Round 3 module strictly **`< 450` lines**, 100% Python 3 stdlib, reusing read-only primitives from `verification/models.py` without modifying any Round 2 file):
  - **Core, Static & Tier-5 Hardening Analyzers (13 modules)**:
    - `run_p1_p2_e2e.py` — CLI (`--root`, `--tier`, `--json`, `--self-test`), guarded tier dispatch, JSON/human output, exit `0` iff `total > 0 and failed == 0`.
    - `p1_p2_models.py` — Canonical constants (9 worlds, 63 chapters/cards, 9 tags, 5 archetypes, 13 required `evolutionTip` codes, 8 broken manifest keyword tokens, `.agents/skills/` allowed slash keyword, banned copy/medical-ambiguity `急诊/急诊室/急症室` regex & case-sensitive `TODO|FIXME|TBD` placeholder pattern, 26 Plan B `design/` paths, 3 skills, 38 colorsets).
    - `p1_p2_swift_lexer.py` — Stack-based Swift lexical stripper (`//`, nested `/* ... */`, `"..."`, `"""..."""`, `#"..."#`, `#/.../#`) preserving `\(...)` & `\#(...)` string interpolations with exact character/newline parity, balanced delimiter checker, `var body <= 80L` measurer.
    - `p1_p2_swift_init.py` + `p1_p2_swift_static.py` + `p1_p2_swift_rules.py` — Exact Swift 6 explicit `init(` checker (covering `public`, `internal`, `private`, and `fileprivate` `View`/`ViewModifier`/`ButtonStyle` structs with private property wrappers + non-defaulted stored params, constrained generics `<Content: View>`, semicolon-separated declarations, nested wrapper parens, and single-line computed properties), two-tier `#available(iOS 18/26)` brace-scope tracker (including iOS 18+ `.count(where:)`, `guard <closure>, #available(...)` & `(?<!\.)`) + per-site paired `.toolbar(.hidden)` fallback validator, and 32-rule `swiftui-pro` 11-dimension scan (`SW-01..SW-32`, including direct `Image(systemName:)` modifier-chain verification, `Date()` ban across `AgentStudy/` & `AgentStudyWidget/`, and balanced-paren multi-param `ForEach` checks).
    - `p1_p2_dag_isolation.py` + `p1_p2_project_yml.py` — 3-pass One-Way Acyclic Module DAG & Dual-Track Widget isolation analyzer, comment-stripping pure-stdlib indentation-aware `project.yml` target/deployment-target parser (guarding `IPHONEOS_DEPLOYMENT_TARGET`, `deploymentTarget`, and nested `options.deploymentTarget.iOS`), `plistlib` `.entitlements`/`Info.plist` audit, and cached `check_swift_sizes.py` runner (`--strict-all`, strict `<= 500L` redline, and `--diff --strict-all` via explicit `--repo-root` + `cwd`).
    - `p1_p2_display_p3_wcag.py` + `p1_p2_hardening_checks.py` — Tier-5 white-box hardening analyzers closing `GAP-01..GAP-06` (`E1..E5`): pure-stdlib Display P3 EOTF + CIE XYZ D65 WCAG 2.1 contrast gate across all 13 badge tones (`Light`/`Dark`, both gamma-encoded & linear-light compositing over opaque `SurfaceCard` at `<= 0.10` tint alpha), `RaycastSquircleIconView` `colorScheme`-aware Dark/Light icon foreground (`CanvasPrimary` on all 9 world accents `>= 3.0:1`), `WorldActSwitcherBarView` `act.shortBadge` (`inkPrimary`) & `worldPillBackground` (`surfaceCard` backdrop + `<= 0.10` tint), `InkSecondary` on `SurfaceInset`, and Terracotta CTA; direct `@Environment`/`@State`/`@FocusState`/`@ScaledMetric` ban on `ButtonStyle`/`ToggleStyle`/`LabelStyle` structs; `project.yml` `AgentStudyWidgetExtension` target symbol-closure guard; iOS 18+ `.count(where:)`, unisolated `withAnimation(..., completion:)` `@State` mutation & `@MainActor` `RaycastCommandBarView.onActivate` guards; retired `AppDestination.chapterPreview`, AX5 rigid literal `Image(systemName:).frame(width:/height:)` & full `Date()` ban (including `Tests/`); and `RegularSplitShellView` `.id(activeTab)`, pushed `.worldOverview` `hidesNavigationBar: false` & `AppStateStore` `activeLoadTask` / `vaultCards.isEmpty` serialization guards.
    - `p1_p2_swift_a11y_copy.py` — Accessibility (`accessibilityReduceMotion`, `44pt` targets, brace-matched icon-only `Button` + `.accessibilityLabel` checks, triple-channel `SemanticStatusBadgeView`), Anti-AI-Slop (`#000000`, 3–6pt left bars, Emoji UI icons, multiline `.font(.custom(` banned web fonts), P0 placeholder & `chapterPreview` retirement, and unambiguous Chinese copy scan (enforcing the global `复盘台`/`复盘` ban on `急诊`/`急诊室`/`急症室` in `AgentStudy/` & `AgentStudyWidget/` without touching Plan B `design/`).
    - `p1_p2_json_analyzer.py` + `p1_p2_json_lesson_validator.py` — Strict 11/11 JSON UTF-8 & unified World JSON Schema validator, manifest↔world 1:1 parity, clean manifest keyword audit, `flashcards.json` (`fc-harness-loop == "4.4"`, `<= 20 KB`, 9-world coverage), and unambiguous Chinese copy scan (enforcing `复盘台`/`复盘` hard ban on `急诊`/`急诊室`/`急症室` across all 11 Curriculum JSONs).
  - **Tier 1 Checkers (`90` checks, floor `>= 80`, `>= 5` per feature `F01–F16`)**: `p1_p2_tier1_core.py` (`F01–F05`), `p1_p2_tier1_curriculum.py` (`F06–F08`), `p1_p2_tier1_ui.py` (`F09–F13`), `p1_p2_tier1_quality.py` (`F14–F16`).
  - **Tier 2 Checkers (`95` checks, floor `>= 80`, `>= 5` per feature `F01–F16`)**: `p1_p2_tier2_core.py` (`F01–F05`), `p1_p2_tier2_curriculum.py` (`F06–F08`), `p1_p2_tier2_ui.py` (`F09–F13`), `p1_p2_tier2_quality.py` (`F14–F16`), `p1_p2_hardening_checks.py` (`T2-F15-11..13`, `T2-F04-06`, `T2-F13-07..08`).
  - **Tier 3 Cross-Feature Pairwise Integration (`24` checks, floor `>= 20`)**: `p1_p2_tier3_checks.py` (`T3-01..T3-24`).
  - **Tier 4 Real-World E2E Scenarios (`12` checks, floor `>= 10`)**: `p1_p2_tier4_checks.py` (`T4-01..T4-12`).
  - **Concurrency-Safe `--self-test` Harness & Mutants (`50` mutants, floor `>= 50`)**: `p1_p2_self_test.py`, `p1_p2_self_test_fixtures_json.py`, `p1_p2_self_test_fixtures_swift_core.py`, `p1_p2_self_test_fixtures_swift_services.py`, `p1_p2_self_test_fixtures_swift_ui.py`, `p1_p2_self_test_fixtures_swift_vault.py`, `p1_p2_self_test_fixtures_swift_app.py`, `p1_p2_self_test_mutants.py` (`M01–M50`).
- **Supported CLI Invocations**:
  - `PYTHONDONTWRITEBYTECODE=1 python3 -B /home/antigravity/agent_study/verification/run_p1_p2_e2e.py` — Evaluates all 4 tiers against `/home/antigravity/agent_study`. Exits `0` iff `total > 0 and failed == 0`.
  - `PYTHONDONTWRITEBYTECODE=1 python3 -B /home/antigravity/agent_study/verification/run_p1_p2_e2e.py --root <dir> --tier 1|2|3|4|all [--json]` — Evaluates selected tier(s) against `<dir>` with JSON schema matching `run_e2e_suite.py` (`root`, `selected_tier`, `summary: {total, passed, failed, pass_rate, by_tier}`, `results`).
  - `PYTHONDONTWRITEBYTECODE=1 python3 -B /home/antigravity/agent_study/verification/run_p1_p2_e2e.py --self-test [--json]` — Builds a complete compliant synthetic P1–P2 fixture inside an ephemeral `tempfile.TemporaryDirectory()` (including real Display P3 colorsets, real `check_swift_sizes.py`, and real `verification/` Round 3 modules), verifies **100% PASS (`221/221`)** + volume/per-feature floors, runs **50 reversible adversarial mutants (`M01–M50`)** asserting 100% catch rate on exact expected failing check prefixes, and verifies **100% post-restoration parity**.

---

## 3. Semantic Contract-Driven Assertion & Zero-False-Positive Policy

Because `M1–M6` implement in parallel strictly against `PROJECT.md § Interface Contracts`:
- **Contract-Exact Assertions**: Exact paths and schemas for all 11 curriculum JSONs, `project.yml`, entitlements (`group.com.michaelshu.agentstudy`), `Assets.xcassets` (38 colorsets), `Models/`/`Services/`/`DesignSystem/` protocols & types (`WorldCurriculumDocument`, `MicroLesson`, `StudyProgressSnapshot`, `ProgressPersistenceServing`, `CurriculumDataServing`, `AppStateStore`, `AppDestination`, `AvailabilityChromeModifiers`, `SemanticStatusBadgeView`, `AppDestinationRouterView`), 26 Plan B `design/` files, and 3 `.agents/skills/` directories.
- **Directory + Semantic Behavior for UI Modules**: Inside `InteractiveLabs/` and `Features/{PracticeLab,PathMap,MicroLesson,CraftDeck}/`, checks assert modular decomposition (`>= 4` / `>= 5` files) and semantic SwiftUI constructs without brittle private-helper name coupling.
- **Proven Zero-False-Positive Safeguards** (explicitly exercised in `--self-test` baseline fixtures):
  1. Stack-based Swift lexer strips `//`, nested `/* ... */`, and strings while preserving `\(...)` interpolations — doc comments mentioning `UIKit`/`Lottie` never false-positive, while `String(format:` inside `"\(...)"` IS caught (`M35`).
  2. `RaycastSquircleIconView` proportional `Image(systemName:)` `.font(.system(size: size * 0.44, ...))` passes `SW-32`, while hardcoded numeric text fonts like `Font.system(size: 24)` fail (`M27`).
  3. Paired `#available(iOS 18.0, *)` `.toolbarVisibility(.hidden, for: .navigationBar)` + `else` `.toolbar(.hidden, for: .navigationBar)` passes, while unguarded `.toolbar(.hidden)` or unguarded `.toolbarVisibility` fails (`M04`).
  4. Exact Swift 6 memberwise-init rule allows zero-stored-param internal/private Views with `@Environment(AppStateStore.self) private var appState`, while flagging private-state Views (including nested `private`/`fileprivate` Views like `PressedButtonBody`) that declare non-defaulted stored properties or `public` visibility without explicit non-`private` `init(` (`M05`, `M50`).
  5. Full `Date()` ban (`SW-27` + `T2-F13-07`) now enforces `Date.now` / `.now` across `AgentStudy/`, `AgentStudyWidget/`, AND `Tests/AgentStudyTests/` (closing `GAP-05` / `E4`).
  6. Literal protocol text `BRIEFING.md 🔒` and technical prose `"Todo List"` (case-sensitive uppercase `TODO|FIXME|TBD` only) and `".agents/skills/"` manifest keyword pass with zero false positives, while Emoji UI icons (`M19`), uppercase `TODO` (`M20`), and medical-ambiguity copy `急诊`/`急诊室`/`急症室` (`M38–M40`) fail across `AgentStudy/`, `AgentStudyWidget/`, and all 11 Curriculum JSONs (Plan B `design/` is NEVER flagged).
  7. One-way usage of `CoachingFeedbackSheetView` from `Features/MicroLesson/` to `Features/PracticeLab/` is explicitly permitted in the acyclic DAG checker while all reverse edges, cycles, and other cross-feature references fail (`M25`).
  8. Global **`复盘台` / `复盘` Copywriting Hard Gate** (`ORIGINAL_REQUEST.md` `2026-12-26T07:59:41Z` directive): enforces bottom-4 tabs `星图`/`手账`/`沙盒`/`复盘`, `PrimaryTab.reviewClinic` title `"复盘"` + `"闪卡复盘台"` accessibility label, `StudyActivityWorkflow.emergencyClinic30s` `compactTag == "复盘"` (`T1-F01-06`, `T4-09`), and zero `急诊`/`急诊室`/`急症室` across all `.swift` string literals (`AgentStudy/`, `AgentStudyWidget/`) and all 11 JSONs (`AgentStudy/Resources/Curriculum/`), while keeping Plan B `design/` untouched.
  9. **Tier-5 Hardening Gates (`GAP-01`..`GAP-06` / `E1`..`E5`)**: style-struct direct property wrapper ban allows nested `PressedButtonBody: View` inside `TactilePressButtonStyle` while catching direct `@Environment`/`@State`/`@FocusState`/`@ScaledMetric` (`M42`); Display P3 CIE XYZ WCAG 2.1 math verifies both gamma-encoded & linear-light compositing across all 13 tones (`M45`), `RaycastSquircleIconView` Dark Mode `CanvasPrimary`-on-world-accent contrast `>= 3.0:1` across all 9 worlds (`M49`), and `WorldActSwitcherBarView` `inkPrimary` `act.shortBadge` + `surfaceCard` `worldPillBackground`; balanced-paren `Image(systemName:)` walker flags rigid literal `.frame(width:/height:)` without false-positiving on container `.frame(width: size, height: size)` or `.resizable()`.

---

## 4. Complete Feature-to-Tier Traceability Matrix (`F01–F16`, 221 Total Checks)

| Feature | Area | Tier 1 (Happy Path) | Tier 2 (Boundary/Negative) | Tier 3 (Pairwise) | Tier 4 (Holistic E2E) |
|---|---|---:|---:|---|---|
| **F01** | Canonical Lesson, Vault, Progress & `复盘` Route Models | 6 (`T1-F01-01..06`) | 5 (`T2-F01-01..05`) | `T3-02, T3-07` | `T4-01, T4-09, T4-10` |
| **F02** | Offline Progress Persistence & App Group Sync | 5 (`T1-F02-01..05`) | 5 (`T2-F02-01..05`) | `T3-03, T3-05, T3-09, T3-10` | `T4-01, T4-02` |
| **F03** | Full-Curriculum Repository & Off-Main-Thread Indexing | 5 (`T1-F03-01..05`) | 5 (`T2-F03-01..05`) | `T3-08, T3-19` | `T4-01, T4-07` |
| **F04** | Progressive Dual-Device Chrome, Badges & Display P3 WCAG | 5 (`T1-F04-01..05`) | 6 (`T2-F04-01..06`) | `T3-06, T3-12, T3-13` | `T4-04, T4-08` |
| **F05** | P0 Hygiene & State-Guard Hardening | 5 (`T1-F05-01..05`) | 5 (`T2-F05-01..05`) | `T3-11` | `T4-01, T4-04` |
| **F06** | Act I Curriculum JSONs (Worlds 01–03) & Manifest/Flashcards | 6 (`T1-F06-01..06`) | 6 (`T2-F06-01..06`) | `T3-01, T3-03` | `T4-02, T4-03, T4-09` |
| **F07** | Act II Curriculum JSONs (Worlds 04–06) | 6 (`T1-F07-01..06`) | 6 (`T2-F07-01..06`) | `T3-01, T3-24` | `T4-03, T4-09` |
| **F08** | Act III Curriculum JSONs (Worlds 07–09) & 11-JSON Corpus | 6 (`T1-F08-01..06`) | 6 (`T2-F08-01..06`) | `T3-01, T3-02, T3-24` | `T4-03, T4-09` |
| **F09** | Deterministic Interactive Lab Engines & Practice Arena | 6 (`T1-F09-01..06`) | 5 (`T2-F09-01..05`) | `T3-14, T3-15` | `T4-05` |
| **F10** | 9-World 3-Act Learning Star Map (`Features/PathMap/`) | 6 (`T1-F10-01..06`) | 5 (`T2-F10-01..05`) | `T3-13, T3-16` | `T4-02, T4-08` |
| **F11** | Craft Tactile Brick Micro-Lesson Engine (`Features/MicroLesson/`) | 6 (`T1-F11-01..06`) | 5 (`T2-F11-01..05`) | `T3-12, T3-14, T3-17` | `T4-02, T4-08` |
| **F12** | Complete Craft Vault (`Features/CraftDeck/`) | 6 (`T1-F12-01..06`) | 5 (`T2-F12-01..05`) | `T3-18, T3-24` | `T4-06, T4-08` |
| **F13** | Adaptive Root Shells, Nav Identity, Cold-Start & `⌘K` Palette | 6 (`T1-F13-01..06`) | 8 (`T2-F13-01..08`) | `T3-11, T3-12, T3-19` | `T4-04, T4-07, T4-12` |
| **F14** | Comprehensive 7-Suite XCTest Unit Tests (`Tests/AgentStudyTests/`) | 5 (`T1-F14-01..05`) | 5 (`T2-F14-01..05`) | `T3-21` | `T4-11` |
| **F15** | ADA 5-Dim Quality, Swift 6 / Size / DAG / Widget Closure & Copy | 6 (`T1-F15-01..06`) | 13 (`T2-F15-01..13`) | `T3-04, T3-20, T3-22` | `T4-08, T4-09, T4-10` |
| **F16** | Opaque-Box P1–P2 E2E Suite, Repo Hygiene & Plan B Preservation | 5 (`T1-F16-01..05`) | 5 (`T2-F16-01..05`) | `T3-23` | `T4-12` |
| **TOTAL** | **All 16 Features (`>= 5` T1 & `>= 5` T2 per feature)** | **90** (floor `>= 80`) | **95** (floor `>= 80`) | **24** (floor `>= 20`) | **12** (floor `>= 10`) |

---

## 5. Detailed 4-Tier Verification Specification

- **Tier 1 — Happy-Path Feature Verification (`90` checks)**: Verifies positive contracts for all 16 features: Swift 6 models/protocols (`F01–F05`, including `T1-F01-06` enforcing bottom-4 tabs `星图`/`手账`/`沙盒`/`复盘`, `"闪卡复盘台"` accessibility label, and `StudyActivityWorkflow.emergencyClinic30s` `compactTag == "复盘"`), all 11 curriculum JSONs totaling 9 worlds × 7 lessons = 63 lessons, `#01–#63` vault cards, 13+ required `evolutionTip`s, clean manifest keywords, `fc-harness-loop == "4.4"` & `<= 20 KB` flashcards (`F06–F08`), modular `InteractiveLabs/`, `PracticeLab/`, `PathMap/`, `MicroLesson/`, `CraftDeck/`, and adaptive `App/` shells (`F09–F13`), all 7 XCTest files (`F14`), `check_swift_sizes.py`, `project.yml`, `plistlib` entitlements, kinetic UX/a11y (`F15`), and Round 3 suite/Plan B/skills preservation (`F16`).
- **Tier 2 — Boundary, Negative & Robustness Guards (`95` checks)**: Enforces all original 89 negative/boundary guards PLUS 6 Tier-5 white-box adversarial hardening gates (`T2-F15-11` style-struct direct `@Environment`/`@State`/`@FocusState`/`@ScaledMetric` ban, `T2-F15-12` `AgentStudyWidgetExtension` `project.yml` app-only symbol-closure guard, `T2-F15-13` iOS 18+ `.count(where:)` + Swift 6 `withAnimation(..., completion:)` `@State` mutation + `@MainActor` `RaycastCommandBarView.onActivate` guard, `T2-F04-06` Display P3 CIE XYZ WCAG 2.1 contrast gate across all 13 tones × Light/Dark × gamma/linear + `SemanticStatusBadgeView` + `RaycastSquircleIconView` Dark Mode `CanvasPrimary`-on-world-accent `>= 3.0:1` + `WorldActSwitcherBarView` `act.shortBadge` & `worldPillBackground` + `InkSecondary` + Terracotta CTA, `T2-F13-07` retired `AppDestination.chapterPreview` + AX5 rigid literal `Image(systemName:).frame(width:/height:)` + full `Date()` ban across `AgentStudy/`/`AgentStudyWidget/`/`Tests/`, and `T2-F13-08` `RegularSplitShellView` `.id(activeTab)` + pushed `.worldOverview` `hidesNavigationBar: false` + `AppStateStore` `activeLoadTask` / `vaultCards.isEmpty` cold-start serialization guard).
- **Tier 3 — Cross-Feature Pairwise Integration (`24` checks, `T3-01..T3-24`)**: Verifies 1:1 parity across manifest ↔ 9 world JSONs ↔ `PillarID.swift` ↔ `MicroLessonModels.swift` ↔ `flashcards.json` ↔ `WidgetAppIntents.swift`, `project.yml` ↔ filesystem, entitlements ↔ `WidgetSnapshotModels`, `Assets.xcassets` ↔ `SharedDesignTokens`, `CurriculumDataServing` / `ProgressPersistenceServing` / `AppGroupSnapshotBridge` ↔ `AppStateStore`, `AppDestinationRouterView` ↔ both shells, `AvailabilityChromeModifiers` & `SemanticStatusBadgeView` consumption, `PracticeAttemptEvaluator` & deep labs wiring, `PathMap`/`MicroLesson`/`CraftDeck`/`CommandPalette` handoffs, full 7-layer DAG, XCTest production symbol linkage, `check_swift_sizes.py`, Plan B preservation, and 13+ `evolutionTip`s ↔ `CraftDeck`.
- **Tier 4 — Real-World Holistic E2E Scenarios (`12` scenarios, `T4-01..T4-12`)**: Cold-Start Serialized Load & Offline Recovery (`T4-01`), P1 Micro-Lesson 1.1 → `#01` Unlock → Atomic Persist → App Group Sync (`T4-02`), 63/63 Full Curriculum & 13+ EvoTips Walkthrough (`T4-03`), Dual-Device iPad Pro 10.5" (`17.7`) + iPhone 17 (`26.2`) Compatibility + Nav Identity (`T4-04`), Interactive Protocol & Harness Sandbox (`T4-05`), Complete P2 Craft Vault Journey (`T4-06`), Raycast `⌘K` Cross-Entity Deep-Link (`T4-07`), ADA Editorial/Display P3 WCAG 2.1/Style-Struct/Kinetic/Accessibility Charter (`T4-08`), Precision Chinese Copywriting Zero-Ambiguity & `复盘台`/`复盘` Contract (`T4-09`), Swift 6 Compilation/Size/Init/Widget Closure/Concurrency/DAG/Isolation (`T4-10`), 7-Suite XCTest Readiness (`T4-11`), and Hygiene/P0 & `chapterPreview` Retirement/Plan B Preservation (`T4-12`).

---

## 6. Adversarial Mutant Catalog (`M01–M50`, 50 Mutants in `verification/p1_p2_self_test_mutants.py`)

| ID | Adversarial Regression Injected | Tier | Expected Failing Check Prefix(es) |
| :-: | :--- | :-: | :--- |
| `M01` | Delete `AgentStudy/Resources/Curriculum/a2a.json` | `all` | `T1-F06-01`, `T1-F08-06`, `T3-01`, `T4-03` |
| `M02` | Set `evolutionTip = null` on chapter `7.6` in `react-loop-langgraph.json` | `all` | `T1-F08-04`, `T2-F08-04`, `T3-24`, `T4-03` |
| `M03` | Inject unguarded `.glassEffect` in `PathMapScreenView.swift` | `2` | `T2-F04-01` |
| `M04` | Inject unguarded `.toolbarVisibility` in `CompactTabShellView.swift` | `2` | `T2-F04-02` |
| `M05` | Remove explicit `init(` from `ProtocolTraceDrawerView.swift` (private `@State` + stored `let`) | `all` | `T2-F15-03`, `T4-10` |
| `M06` | Inject `import UIKit` into `AgentStudyWidget/DailyFlashcardWidget.swift` | `all` | `T2-F15-04`, `T4-10` |
| `M07` | Inject `import Lottie` into `MicroLessonRunnerView.swift` | `all` | `T2-F15-05`, `T4-10` |
| `M08` | Inject `Binding(get:set:)` in `CompactTabShellView.swift` | `2` | `T2-F05-02`, `T2-F13-03` |
| `M09` | Pad `PathMapScreenView.swift` to `520` lines (`> 500L` soft redline) | `all` | `T2-F15-01`, `T3-22`, `T4-10` |
| `M10` | Expand `var body` in `VaultCardRowView.swift` to `88` lines (`> 80L`) | `all` | `T2-F15-02`, `T4-10` |
| `M11` | Re-inject broken keyword `"vs"` into `curriculum-manifest.json` | `all` | `T1-F06-05`, `T2-F06-01`, `T4-09` |
| `M12` | Revert `fc-harness-loop` `chapterCode` from `"4.4"` to `"4.2"` in `flashcards.json` | `all` | `T1-F06-06`, `T2-F06-03`, `T4-09` |
| `M13` | Inject hardcoded `% 12` into `WidgetAppIntents.swift` | `2` | `T2-F02-01` |
| `M14` | Inject hardcoded `streakDays: Int = 12` into `AppStateStore.swift` | `all` | `T1-F05-03`, `T2-F05-01`, `T4-01` |
| `M15` | Break curly brace balance in `CraftVaultStore.swift` | `all` | `T1-F15-06`, `T2-F15-10`, `T4-10` |
| `M16` | Inject `Color.black` (`#000000`) into `CraftVaultBrowserView.swift` | `all` | `T2-F12-04`, `T2-F15-07`, `T4-08` |
| `M17` | Inject `AnyView(` into `PracticeArenaHostView.swift` | `all` | `T2-F09-04`, `T2-F15-07`, `T4-08` |
| `M18` | Inject 4pt left accent bar `Rectangle().frame(width: 4)` into `CraftHookAndConceptView.swift` | `all` | `T2-F11-01`, `T2-F15-07`, `T4-08` |
| `M19` | Inject Emoji UI icon `Text("🔥")` into `SteppingStoneNodeView.swift` | `all` | `T2-F10-05`, `T2-F15-07`, `T4-08` |
| `M20` | Inject banned Chinese copy (`赋能`/`很遗憾`/`TODO`) into `mcp.json` | `all` | `T2-F06-06`, `T2-F15-09`, `T4-09` |
| `M21` | Inject stale Round 1 count `"36 节"` into `WorldHeaderBannerCardView.swift` | `all` | `T2-F15-09`, `T4-09` |
| `M22` | Re-create leftover `AgentStudy/App/P0StageCanvasView.swift` | `all` | `T2-F13-01`, `T4-12` |
| `M23` | Mutate chapter `1.1` `title` in `mcp.json` to break manifest parity | `all` | `T1-F06-03`, `T3-01`, `T4-03` |
| `M24` | Weaken `<= 16_384` payload cap to `65_536` in `WidgetSnapshotModels.swift` | `all` | `T2-F02-02`, `T3-10` |
| `M25` | Inject reverse DAG dependency (`import SwiftUI` + `PathMapScreenView`) into `Services/` | `all` | `T2-F03-04`, `T2-F15-06`, `T3-20`, `T4-10` |
| `M26` | Inject hardcoded `.padding(.bottom, 34)` into `MicroLessonRunnerView.swift` | `all` | `T2-F04-03`, `T4-04` |
| `M27` | Inject fixed `Font.system(size: 24)` into `VaultCardDetailView.swift` | `all` | `T2-F12-03`, `T2-F15-08`, `T4-08` |
| `M28` | Strip `accessibilityReduceMotion` from `PathMapScreenView.swift` | `all` | `T2-F10-03`, `T4-08` |
| `M29` | Drop stray `AgentStudy/__pycache__/leak.pyc` into workspace | `all` | `T2-F16-01`, `T4-12` |
| `M30` | Delete Plan B `design/style-arc-raycast.html` | `all` | `T1-F16-03`, `T2-F16-03`, `T3-23`, `T4-12` |
| `M31` | Bloat `flashcards.json` beyond `20_480` bytes | `all` | `T1-F06-06`, `T2-F06-04` |
| `M32` | Inject `quickCheck.correctIndex = 99` & unknown tag `"#不存在标签"` into `agent-harness.json` | `all` | `T2-F07-02`, `T2-F07-03` |
| `M33` | Introduce World 08 title drift `"极简与推理外骨骼岛"` in `pi-deepseek-harness.json` | `all` | `T1-F08-03`, `T2-F08-03`, `T3-02` |
| `M34` | Inject deprecated `.foregroundColor(.red)` into `VaultCardRowView.swift` | `2` | `T2-F05-04` |
| `M35` | Inject `String(format:)` INSIDE `"\(...)"` string interpolation in `CurriculumRepository.swift` | `all` | `T2-F03-01`, `T2-F15-10`, `T4-10` |
| `M36` | Inject unguarded Tier-2 `.glassEffect` INSIDE Tier-1 `#available(iOS 18.0, *)` branch | `2` | `T2-F04-01` |
| `M37` | Inject unguarded Tier-2 `ConcentricRectangle()` inside `guard #available(iOS 26.0, *) else { ... }` | `2` | `T2-F04-01` |
| `M38` | Revert `PrimaryTab.reviewClinic` to `"急诊"` & inject `"闪卡急诊室"` in `AppRoute.swift` | `all` | `T1-F01-06`, `T2-F15-09`, `T4-09` |
| `M39` | Inject banned medical term `"30 秒故障急诊"` into `career-interview-arena.json` | `all` | `T2-F08-05`, `T2-F15-09`, `T4-09` |
| `M40` | Revert `StudyActivityWorkflow.emergencyClinic30s` `compactTag` to `"急诊"` in `StudySessionAttributes.swift` | `all` | `T1-F01-06`, `T2-F15-09`, `T4-09` |
| `M41` | Drift `options.deploymentTarget.iOS` from `"17.0"` to `"18.0"` in `project.yml` | `all` | `T1-F15-02`, `T3-04`, `T4-04` |
| `M42` | Inject `@Environment(\.accessibilityReduceMotion)` directly on `TactilePressButtonStyle` (`GAP-01`) | `all` | `T2-F15-11`, `T4-08` |
| `M43` | Inject main-app-only type `AppStateStore` into `AgentStudyWidget/DailyFlashcardWidget.swift` (`GAP-02` / `E3`) | `all` | `T2-F15-12`, `T4-10` |
| `M44` | Inject unguarded iOS 18+ `.count(where:)` into `CraftVaultStore.swift` (`GAP-03` / `E2`) | `all` | `T2-F04-02`, `T2-F15-13`, `T4-04` |
| `M45` | Revert `SemanticStatusBadgeView.swift` to `tint` text without opaque `surfaceCard` backdrop (`GAP-04` / `E1`) | `all` | `T2-F04-06`, `T4-08` |
| `M46` | Re-introduce retired `case chapterPreview(ChapterIndexEntry)` in `AppRoute.swift` (`GAP-05` / `E4`) | `all` | `T2-F13-01`, `T2-F13-07`, `T4-12` |
| `M47` | Strip `.id(activeTab)` from `NavigationStack` in `RegularSplitShellView.swift` (`GAP-06` / `E5`) | `all` | `T2-F13-08`, `T4-04` |
| `M48` | Strip `activeLoadTask` & `vaultCards.isEmpty` cold-start guards from `AppStateStore.swift` (`GAP-06` / `E5`) | `all` | `T2-F13-08`, `T4-01` |
| `M49` | Revert `RaycastSquircleIconView.swift` to hardcoded `Color.white` foreground over Dark Mode accents (`DEFECT-C2`) | `all` | `T2-F04-06`, `T4-08` |
| `M50` | Remove explicit `init(configuration:)` from nested `private struct PressedButtonBody` in `TactilePressButtonStyle.swift` (`DEFECT-R2C-01`) | `all` | `T2-F15-03`, `T4-10` |
