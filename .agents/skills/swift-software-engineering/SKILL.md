---
name: swift-software-engineering
description: "Enforces Swift and SwiftUI software engineering discipline, one-way module boundaries (SharedDesignTokens, main-app-only LottieMotionKit, AgentStudyWidget + AgentStudyLiveActivity), greenfield zero-monolith file-size caps, 9-pillar JSON curriculum separation, and iOS 17.0 / iPadOS 17.0+ (iPad Pro 10.5-inch & iPhone 17) / Swift 6 maintainability guardrails with #available(iOS 18.0/26.0) progressive gating for /home/antigravity/agent_study. Agents MUST activate this skill when planning, writing, reviewing, or refactoring SwiftUI architecture or code."
---

# Swift & SwiftUI Software Engineering Guardrails (`AgentStudy`)

**Mandatory activation:** Every agent designing, writing, reviewing, or refactoring Swift/SwiftUI features, UX flows, interactive protocol labs, custom motion, widgets, Live Activities, bug fixes, or tests for `AgentStudy/`, `AgentStudyWidget/`, or `AgentStudyLiveActivity` inside `/home/antigravity/agent_study` **MUST** activate and follow this skill alongside `swiftui-design-skill` and `swiftui-pro`. One-way module boundaries, file-length caps, JSON curriculum separation, extension isolation, and pre-commit verification gates are hard engineering requirements—never optional suggestions.

- **Provenance:** Adapted for `/home/antigravity/agent_study` (`AgentStudy` & `AgentStudyWidget`) from `/home/box/haskell-learning-iphone/.agents/skills/swift-software-engineering` (verified remote mirror `https://github.com/michaelshu1022-boop/haskell-learning-iphone` path `.agents/skills/swift-software-engineering` @ commit `b7ca60ee21068f68314ceae5898fa09bd0d05c1f`), removing all upstream target, domain, and legacy-monolith coupling while preserving its battle-tested Swift/SwiftUI modularity and compiler guardrails.
- **Project design & governance specs:** `PROJECT.md`, `docs/DESIGN_PLAN_ZH.md`, `docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md`
- **Module dependency matrix, dual-device compatibility, greenfield decomposition blueprints & Bad-vs-Good Swift checklist:** [references/module-boundaries.md](./references/module-boundaries.md)
- **Automated Swift file-size & growth guardrail CLI:** [scripts/check_swift_sizes.py](./scripts/check_swift_sizes.py)

---

## 1. Before Creating or Editing Any Swift File (4-Step Triage)

**Design-Phase Guard (Rounds 1 & 2):** Both Round 1 and Round 2 of `/home/antigravity/agent_study` are **strictly design, skills, external prototypes & verification only**—zero `.swift`, `*.xcodeproj`, `*.xcworkspace`, or `Package.swift` files are permitted until an authorized implementation round begins. Once Swift implementation starts, classify every change before writing code so logic lands in a focused single-responsibility file:

1. **Check workspace & target file size bands** via `wc -l` or `python3 -B .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py`.
2. **Assign exactly one architectural layer & role suffix** using the one-way DAG in Section 2 (`SharedDesignTokens`, `DesignSystem`, `LottieMotionKit`, `InteractiveLabs`, `Features/<Domain>`, `Services`, `Models`, or `AgentStudyWidget`; suffixes `*View`, `*CardView`, `*SheetView`, `*RowView`, `*StageView`, `*Store`/`*Coordinator`/`*ViewModel`, `*Engine`/`*Evaluator`/`*Builder`/`*Cache`, `*Models`, `*Widget`, `*Intent`).
3. **One primary type per `.swift` file (`150–400`L target):** Never pack multiple feature screens, sheets, view models, and simulation engines into one file. Split before crossing `400–500` lines; extract child `View` structs into sibling `.swift` files rather than growing a host file.
4. **Keep curriculum prose & quiz data out of Swift source:** Store all 9 pillars / 63 finely split micro-chapters, plain-language / wild-tone companion copy, protocol trace fixtures, and quiz items in `Resources/Curriculum/*.json` (11 JSON files)—never as giant Swift string literals.

---

## 2. Dual-Device `iOS 17.0+` Baseline, One-Way DAG & "一源双轨" Layer Contracts

`agent_study` targets **`iOS 17.0 / iPadOS 17.0+`** (`IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `TARGETED_DEVICE_FAMILY = "1,2"`, **Swift 6 strict concurrency**) across two targets—main app `AgentStudy` (Track A: rich custom page UI + `LottieMotionKit`) and embedded WidgetKit / Live Activity extension `AgentStudyWidget` hosting `AgentStudyLiveActivity` (`APPLICATION_EXTENSION_API_ONLY = YES`, Track B: pure SwiftUI + system-sanctioned motion, **ZERO Lottie / ZERO UIKit**):

| Target Device | Hardware & Viewport Envelope | OS Ceiling & Platform Constraints |
| :--- | :--- | :--- |
| **iPad Pro 10.5" (2017)** | Apple A10X Fusion, `4 GB RAM`, `1112×834 pt` landscape / `834×1112 pt` portrait (`@2x`, 120Hz ProMotion), physical Touch ID Home Button (`0pt` bottom inset) | Capped at **iPadOS 17.7.x**; Split View / Slide Over (hoist navigation/lesson state above `horizontalSizeClass == .regular` so `.compact` transitions never drop state); **NO Stage Manager**; **NO Dynamic Island** (degrade Live Activity to Lock Screen + unlocked banner + In-App Floating Live Study Pill) |
| **iPhone 17 (2025)** | Apple A19, `8 GB RAM`, `402×874 pt` (`@3x`, 6.3" OLED), 1–120Hz ProMotion Always-On Display, Dynamic Island, Action Button, Camera Control | Shipping **iOS 26**; full phone-specific Dynamic Island (4 surfaces × 4 workflows) + progressive `#available(iOS 18.0, *)` (`ControlWidget`, `Tab`, Tinted widgets) and `#available(iOS 26.0, *)` (`.glassEffect`, `.safeAreaBar`, `ConcentricRectangle`) enhancements |

```text
App --> Features/<Domain> --> { DesignSystem, LottieMotionKit, InteractiveLabs, Services, Models }
DesignSystem --> { SharedDesignTokens, Models }
LottieMotionKit --> { Lottie (airbnb/lottie-spm >= 4.6.1), SharedDesignTokens }   # MAIN APP ONLY — STRICTLY BANNED in AgentStudyWidget!
InteractiveLabs --> { DesignSystem, LottieMotionKit, Models }
Services --> Models
AgentStudyWidget --> { SharedDesignTokens, StudySessionAttributes.swift, WidgetSnapshotModels.swift, WidgetAppIntents.swift, Resources/Curriculum/flashcards.json }   # ZERO Lottie, ZERO UIKit
```

### Layer Contracts

- **`AgentStudy/App/`** (`AgentStudyApp.swift`, `RootAdaptiveShellView.swift`, `AppNavigationRouter.swift`):
  App lifecycle, hoisted scene-level navigation state (above `horizontalSizeClass == .regular` so iPad Pro 10.5" Split View `.compact` never resets active sessions), adaptive iPhone Compact (`TabView` + `.tabItem` baseline; `#available(iOS 18.0, *)` `Tab` / `TabSection` / `.tabViewStyle(.sidebarAdaptable)`) and iPad Regular (`NavigationSplitView`) root shells **only**. Zero curriculum parsing, FSRS math, or simulation logic.
- **`AgentStudy/Features/<Domain>/`** — 6 cohesive Duolingo × Craft product domains spanning all **9 curriculum pillars / 63 micro-chapters (`#01–#63`)** (`MCP`, `Skills`, `A2A`, `AgentHarness`, `MultiAgent`, `FrontierTopics`, `ReActLoopLangGraph`, `PiDeepSeekHarness`, `CareerInterviewArena`):
  - `PathMap/` *(alias `HomeQuest`)*: Winding 9-world stepping-stone progression map (`World 01–09`), daily rhythm/streak header, freeze shields, and lesson node launcher.
  - `MicroLesson/` *(alias `CraftReader`)*: 3–5 min bite-sized lesson runner rendering 3–5 tactile Craft blocks, progressive disclosure drawers, `` `[人类视角 UI]` `` ↔ `` `[模型视角 JSON]` `` toggles, and plain-language / slightly wild human companion callouts.
  - `PracticeLab/` *(alias `PracticeArena`)*: Active micro-challenges (MCP JSON-RPC & toxic-schema auditing, A2A routing, Harness trace debugging, ReAct/LangGraph cycle & `interrupt()` replay, PiAgent 4-tool / DeepSeek `reasoning_content` & DSML drills, Junior-to-Mid live coding) + bottom-sheet corrective coaching.
  - `CraftDeck/` *(Vault / alias `CurriculumAtlas`)*: Searchable Craft Knowledge Vault, collectible takeaway cards (`#01–#63`), and finely split 63-chapter atlas across all 9 pillars.
  - `ReviewStreak/` *(aliases `SpacedReview` & `MasteryProfile`)*: FSRS (`1d → 3d → 7d → 21d`) flashcard review deck, 30-second Emergency Agent Clinic ("30 秒抢救暴走 Agent"), 9-pillar mastery & `L0–L3` capability radar, and low-anxiety rhythm stats.
  - `CustomizationStudio/` *(aliases `WidgetIslandStudio`, `MotionStudio`)*: In-app **Widget & Dynamic Island Live Preview Studio** (custom card skins, 6 widget families + 4 Dynamic Island surfaces interactive preview via `LottieMotionKit`, App Group sync + `WidgetCenter.shared.reloadAllTimelines()`) and the **In-App Floating Live Study Pill** (graceful iPadOS 17.7 fallback for iPad Pro 10.5").
  - **Horizontal isolation rule:** Feature domains must **never** import `App/` shells or reach into `internal`/`private` types of another `Features/<Domain>/` folder; cross-feature navigation routes strictly through value-typed destinations in `Models/`.
- **`AgentStudy/SharedDesignTokens/`** *(extension-safe token layer; `APPLICATION_EXTENSION_API_ONLY = YES`)*:
  Single source of truth for Asset-Catalog-backed pure SwiftUI `Color` tokens (`#F7F5F0`/`#161618` canvas, `#FFFFFF`/`#1F1F24` card, `#EFECE6`/`#2A2A32` inset, `#D95D39`/`#E87452` Signal Terracotta accent, semantic status tokens), 8pt grid spacing, corner radii, and Dynamic Type typography helpers—shared safely by `DesignSystem`, `LottieMotionKit`, and `AgentStudyWidget`. Zero `UIColor`, `UIKit`, `Lottie`, or feature imports.
- **`AgentStudy/DesignSystem/`** *(main-app UI chrome layer; alias `Theme`)*:
  Consumes `SharedDesignTokens` and `Models` to provide reusable Craft paper cards, Duolingo tactile buttons, `WildCompanionBannerView` callouts, and two-tier `#available(iOS 18.0/26.0, *)` adaptive chrome modifiers. Zero business logic or service calls; **never** imported by `AgentStudyWidget`.
- **`AgentStudy/LottieMotionKit/`** *(Track A — **MAIN APP ONLY — STRICTLY BANNED in `AgentStudyWidget`**)*:
  Quarantines the single vetted third-party dependency `https://github.com/airbnb/lottie-spm.git` (`>= 4.6.1`, Apache-2.0, signed XCFramework + Privacy Manifest; zero other third-party packages). Consumes `Lottie` and `SharedDesignTokens` behind `LottieMotionStageView` (`Features/*` and `InteractiveLabs/*` must **never** `import Lottie` directly). Enforces `.lottie` v2 pure-vector packs `<= 40–45 KB` (0 embedded PNGs), `RenderingEngineOption.automatic` (CoreAnimation-first), Light/Dark theming via `color.resolve(in:)` + solid `ColorValueProvider`, `@Environment(\.accessibilityReduceMotion)` static `"reducedMotion"` keyframe fallback (0% idle CPU), A10X `LRUAnimationCache` cap `<= 12`, and 5 core assets (`mastery_stamp`, `streak_flame`, `shield_crystallize`, `packet_flow`, `clinic_diagnosis`).
- **`AgentStudy/InteractiveLabs/`** *(reusable simulation primitives; alias `InteractiveEngine`)*:
  Deterministic SwiftUI visualizers and pure `Sendable` state machines (MCP Toxic Schema Auditor, A2A 8-State Task Simulator, Harness 6-Step Trajectory Scrubber, ReAct/LangGraph/PiAgent/DeepSeek Trace Runner). Depends **only** on `DesignSystem`, `LottieMotionKit`, and `Models`—never on `Services` or `Features/*`.
- **`AgentStudy/Services/`**:
  `CurriculumRepository` (offline 11-JSON decoding & search indexing), `FSRSSchedulerService`, `ProgressPersistenceService` (`SwiftData`/local store), and `StudySessionActivityController` (ActivityKit lifecycle + App Group snapshot writer `<= 16 KB`). Pure Swift / structured concurrency (`actor` / `@MainActor`); zero SwiftUI `View` types.
- **`AgentStudy/Models/`**:
  Pure `Codable`, `Hashable`, `Equatable`, `Sendable` schemas (`PillarID`, `MicroChapter`, `CraftBlock`, `PracticeChallenge`, `FlashcardItem`, `MasterySnapshot`), root `@MainActor @Observable` `AppStateStore`, plus extension-shared `StudySessionAttributes.swift`, `WidgetSnapshotModels.swift`, and `WidgetAppIntents.swift`. Zero SwiftUI views.
- **`AgentStudyWidget/`** *(hosting `AgentStudyLiveActivity`; Track B — **ZERO Lottie, ZERO UIKit**)*:
  Swift 6.0 strict-concurrency WidgetKit + Live Activity extension (`APPLICATION_EXTENSION_API_ONLY = YES`). **ONLY** shares `SharedDesignTokens`, `StudySessionAttributes.swift`, `WidgetSnapshotModels.swift`, `WidgetAppIntents.swift`, `Resources/Curriculum/flashcards.json`, and App Group lightweight JSON (`<= 16 KB`). **STRICTLY BANS** `Lottie`, `LottieMotionKit`, `UIViewRepresentable`, `UIKit`, `UIDevice.current`, `UIScreen.main`, `DispatchQueue`, `AppStateStore`, `CurriculumRepository`, and `DesignSystem/`. Enforces hard Apple runtime budgets: **`~30 MB` Jetsam RAM cap**, **`<= 2.5 KB` safe / `4 KB` hard ActivityKit payload**, **`<= 160 pt` Lock Screen height**, **`8h` active / `12h` max Lock Screen**, **`40–70/day` timeline refresh budget** (`AppIntent` taps exempt), and **`<= 2s` system-sanctioned transitions** (`Text/ProgressView(timerInterval:)`, `.contentTransition(.numericText())`, `.symbolEffect`, `.invalidatableContent()`). Supports 6 Widget families + iPhone-only Dynamic Island (**4 surfaces**: Compact Leading/Trailing, Minimal, Expanded, Lock Screen & StandBy × **4 workflows**: `microLessonPomodoro`, `emergencyClinic30s`, `traceDebugRunner`, `dailyStreakRescue`), gracefully degrading on iPad Pro 10.5" (iPadOS 17.7) to Lock Screen Live Activity + unlocked alert banner + In-App Floating Live Study Pill.

---

## 3. Greenfield File, `body` & 9-Pillar Curriculum Separation Limits

Unlike legacy codebases burdened with multi-thousand-line freeze lists, `AgentStudy` starts greenfield: **0 files `>= 800` lines are permitted at any point in the project's lifetime**.

| Band | Line Range | Greenfield Policy & Mandatory Action | `check_swift_sizes.py` Gate |
| :--- | :--- | :--- | :--- |
| **Healthy Target** | `150–400`L (`<= 500`L OK) | **One primary type per `.swift` file** (`swiftui-pro` alignment). Cohesive, scannable responsibility. | `[PASS]` (or configurable `--soft-limit 400`) |
| **Watch / Soft Warn** | `501–650`L | Stop appending types or subviews. Carve out child `View` structs, `*Store`, or `*Engine` into sibling files immediately. | `> 500`L = **`[WARN]`** (stricter `--soft-limit 400`) |
| **Hard Fail Cap** | `> 650`L | Unacceptable for any newly created or modified `.swift` file. Refactor into `150–400`L siblings before commit. | `> 650`L = **`[FAIL]`** (exit `1`; stricter `--hard-limit 550`) |
| **Oversized Freeze** | `>= 800`L | **Zero tolerance in greenfield `AgentStudy`.** Enforced repository-wide via `--strict-all`. | `>= 800`L = **`[FAIL]`** under `--strict-all` (stricter `--freeze-threshold 600`) |

### SwiftUI `var body: some View` & 9-Pillar / 11-JSON Separation Rules

- **`var body: some View` cap (`<= 80` lines):** Keep every `body` declarative and under `80` lines (aim for `25–60` lines). Extract dedicated child `View` structs into sibling `.swift` files—**never** giant computed `some View` properties—whenever a subtree owns `@State`, reads fine-grained `@Observable` properties, or defines an animation boundary.
- **9-Pillar / 63-Micro-Chapter / 11-JSON Curriculum Layout:** All 63 finely split `3–5 min` micro-chapters (`#01–#63`), plain-language & slightly wild Chinese explanations, coaching blurbs, and protocol traces **MUST** live in `AgentStudy/Resources/Curriculum/` across **11 UTF-8 JSON files**—never inside `.swift` string literals:
  `curriculum-manifest.json`, `mcp.json`, `skills.json`, `a2a.json`, `agent-harness.json`, `multi-agent.json`, `frontier-topics.json`, `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json`, `flashcards.json`.
- **Off-main-thread heavy work:** Keep JSON decoding, search indexing, trace tokenization, and FSRS batch scoring in `Sendable` `*Engine` / `*Builder` / `actor` types off the main thread.

---

## 4. Cross-File Swift Compiler, Two-Tier `#available` Ladder & Cross-Skill Rules

Prevent cross-file build failures and reconcile `swift-software-engineering`, `swiftui-design-skill`, and `swiftui-pro` on every Swift file:

1. **Cross-file `struct` private memberwise `init` trap:** Adding `@State private var`, `@Environment(...) private var`, or `@ScaledMetric private var` makes Swift synthesize a **`private` memberwise `init`**. Always write an explicit `internal` (or `public`) `init(...)` on every extracted `View` struct.
2. **Access control & one-type-per-file:** Promote extracted sibling helpers from `private` to `internal` (use `public` only across SwiftPM / shared target boundaries such as `SharedDesignTokens` and `StudySessionAttributes`), keep file-local helpers `private`, and keep one primary type per file.
3. **`@ViewBuilder` on multi-statement `-> some View` helpers:** Any helper returning `some View` with local `let` / `guard` / `if` statements **must** be annotated `@ViewBuilder` (and stateful subtrees should become dedicated child `View` structs).
4. **Zero state mutation in `body`, deduplicated navigation writes & iPad Split View state hoisting:** Use `@MainActor @Observable` stores (never `ObservableObject`/`@StateObject` or inline `Binding(get:set:)` in `body`). Guard `NavigationStack` path/tab writes (`guard selection != target else { return }`), and **hoist navigation/lesson state above `horizontalSizeClass == .regular`** so resizing iPad Pro 10.5" into Split View / Slide Over `.compact` never destroys active progress.
5. **Two-Tier Progressive `#available` Ladder (honoring `swiftui-pro/SKILL.md:38` deployment-target override):** Never ship unguarded iOS 18 or iOS 26 APIs under `IPHONEOS_DEPLOYMENT_TARGET = 17.0`:
   - **`iOS 17.0` baseline (always available on iPad Pro 10.5" @ iPadOS 17.7 & iPhone 17):** `@Observable`, `NavigationStack`, `NavigationSplitView`, `TabView` + `.tabItem`, `.toolbar(_:for:)`, `SwiftData`, `TipKit`, `PhaseAnimator`, `KeyframeAnimator`, `.symbolEffect`, `.contentTransition(.numericText())`, `.sensoryFeedback`, `containerRelativeFrame`, `Color.resolve(in:)`, `@Entry` (Xcode 16+ back-deploys to iOS 13+), Interactive `WidgetKit` (`Button(intent:)`, `Toggle(isOn:intent:)`, `.invalidatableContent()`, `.containerBackground(for: .widget)`), `ActivityKit` Live Activities.
   - **`#available(iOS 18.0, *)` gate:** `Tab`, `TabSection`, `.tabViewStyle(.sidebarAdaptable)`, `ControlWidget`, `MeshGradient`, `.navigationTransition(.zoom)`, `Image.widgetAccentedRenderingMode(_:)`, `.toolbarVisibility(_:for:)`.
   - **`#available(iOS 26.0, *)` gate:** `.glassEffect(_:in:)`, `GlassEffectContainer`, `.safeAreaBar()`, `ConcentricRectangle()`, `.tabBarMinimizeBehavior(.onScrollDown)`, `.font(.body.scaled(by:))` (fall back to Craft `SurfaceCard`, `.safeAreaInset()`, `.clipShape(.rect(cornerRadius:))`, and `@ScaledMetric`).
6. **Dynamic Type semantic serif typography:** Never hardcode fixed `Font.system(size:)` for user-facing copy. Pair editorial New York serif display styles with full Dynamic Type scaling via `Font.system(.largeTitle, design: .serif).bold()`, `Font.system(.title2, design: .serif).bold()`, `.font(.body)`, `.font(.callout.monospaced())`, `@ScaledMetric` (iOS 17.0 baseline), and `ViewThatFits`.
7. **Pure SwiftUI Asset Catalog `Color` tokens (`SharedDesignTokens`):** Never use `UIColor` inside SwiftUI code, and never use `#000000` pure black or purple-blue neon gradients. Expose Asset-Catalog-backed Light/Dark Display P3 colors (`#F7F5F0`/`#161618`, `#FFFFFF`/`#1F1F24`, `#D95D39`/`#E87452`) on `SharedDesignTokens`, resolving dynamic colors inside `LottieMotionKit` via `color.resolve(in:)` + solid `ColorValueProvider`.
8. **Reduced motion, Always-On Display, 44×44pt ergonomics & Touch ID/Face ID safe areas:** Honor `@Environment(\.accessibilityReduceMotion)` (snap Lottie to static `"reducedMotion"` keyframe and crossfade card flips; 0% idle CPU) and `@Environment(\.isLuminanceReduced)` (dim iPhone 17 Always-On widgets/Live Activities), enforce `>= 44×44pt` hit targets with explicit accessible labels, pair feedback colors with SF Symbols + human copy, and rely on automatic SwiftUI safe-area insets (never hardcode `34pt` home-indicator bottom padding that breaks iPad Pro 10.5" Touch ID `0pt` inset).
9. **Swift 6 strict concurrency & Track A / Track B extension isolation:** Use `async`/`await`, `.task`, actors, and `Task.sleep(for:)` (zero `DispatchQueue`). Keep `StudySessionAttributes.swift`, `WidgetSnapshotModels.swift`, and `WidgetAppIntents.swift` strictly `Sendable` / `Codable` / `Hashable` (`#if canImport(ActivityKit)`), `<= 2.5 KB` safe (`4 KB` hard) payload, and **zero** `Lottie`, `LottieMotionKit`, `UIViewRepresentable`, `UIKit`, or `UIScreen.main` in `AgentStudyWidget`.

See [references/module-boundaries.md](./references/module-boundaries.md) for the full dual-device matrix, 10-row layer table, decomposition blueprints, and Bad-vs-Good Swift examples.

---

## 5. Mandatory Verification Workflow

Run these checks from `/home/antigravity/agent_study` before completing any task:

1. **Enforce file-size & zero-monolith guardrails** via [scripts/check_swift_sizes.py](./scripts/check_swift_sizes.py):
   ```bash
   # Full workspace inventory + strict zero-oversized enforcement (exits 0 in design-only Rounds 1 & 2; 0 .swift files)
   python3 -B .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py --strict-all

   # Diff growth & new-file guardrail (works both with and without a local .git worktree)
   python3 -B .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py --diff

   # Optional stricter greenfield profile (400L warn / 550L fail / 600L freeze)
   python3 -B .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py \
     --soft-limit 400 --hard-limit 550 --freeze-threshold 600 --strict-all
   ```
   If any `[FAIL]` appears, split cohesive sibling `.swift` files (`150–400`L) or move embedded lesson prose to `Resources/Curriculum/*.json` and re-run until `[PASS]`.
2. **Design & UI quality cross-check (with `swiftui-design-skill` & `swiftui-pro`):**
   - Audit every new or modified screen against `swiftui-design-skill`'s 10 Anti-AI-Slop rules and 5-Dimension Design Review (`>= 7/10` on all 5 dimensions).
   - Audit SwiftUI code against `swiftui-pro` (honoring `swiftui-pro/SKILL.md:38` deployment-target override for `iOS 17.0+`), `@MainActor @Observable`, Dynamic Type, VoiceOver, and constant-shape `ForEach` performance rules.
3. **Build, dual-device & curriculum schema gates (post-design implementation rounds):**
   - Verify clean Xcode / SwiftPM build and unit tests across `AgentStudy` and `AgentStudyWidget` under `IPHONEOS_DEPLOYMENT_TARGET = 17.0` + Swift 6 strict concurrency, confirming zero `Lottie`/`UIKit` linkage in `AgentStudyWidget`, `< 24 MB` widget RAM (`30 MB` Jetsam cap), `<= 2.5 KB` ActivityKit payloads, all 11 `Resources/Curriculum/*.json` schemas, and A10X (iPadOS 17.7 Split View) + A19 (iOS 26 Dynamic Island) verification.
