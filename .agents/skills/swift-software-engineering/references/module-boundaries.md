# Module Boundaries, Dual-Device Compatibility, Greenfield Blueprints & Cross-Skill Swift Checklist

Reference manual for the `swift-software-engineering` skill in `/home/antigravity/agent_study` (`AgentStudy`, `AgentStudyWidget`, and `AgentStudyLiveActivity`). Consult this guide when enforcing the **`iOS 17.0 / iPadOS 17.0+`** dual-device baseline (`iPad Pro 10.5"` @ iPadOS 17.7 + `iPhone 17` @ iOS 26), placing new files into the one-way module DAG (`SharedDesignTokens`, main-app-only `LottieMotionKit`, and zero-Lottie `AgentStudyWidget`), decomposing Duolingo × Craft features into `150–400`-line single-type files, separating the 9-pillar / 11-JSON curriculum from Swift code, and avoiding cross-file Swift 6 / SwiftUI compiler, extension, and accessibility traps.

- **Provenance:** Adapted from `/home/box/haskell-learning-iphone/.agents/skills/swift-software-engineering/references/module-boundaries.md` (`https://github.com/michaelshu1022-boop/haskell-learning-iphone` @ commit `b7ca60ee21068f68314ceae5898fa09bd0d05c1f`) for greenfield `agent_study`, replacing legacy monolith freeze tables with proactive zero-monolith decomposition blueprints and reconciling rules across `swift-software-engineering`, `swiftui-design-skill`, and `swiftui-pro`.
- **Design-Phase Note (Rounds 1–2):** Both Round 1 and Round 2 of `agent_study` are **strictly design, skills, external prototypes & verification only**—all Swift snippets in Section 4 are documentation examples inside Markdown fences; **never** create `.swift`, `*.xcodeproj`, `*.xcworkspace`, or `Package.swift` files until the post-design implementation phase begins.

---

## 1. Platform Baseline, Dual-Device Hardware Matrix & One-Way Module DAG

In post-design implementation, `/home/antigravity/agent_study` compiles two **`iOS 17.0 / iPadOS 17.0+`** targets (`IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `TARGETED_DEVICE_FAMILY = "1,2"`, **Swift 6 strict concurrency**, with a progressive two-tier `#available(iOS 18.0, *)` and `#available(iOS 26.0, *)` ladder):

- **`AgentStudy`** *(Track A — Main App)* — Adaptive iPhone & iPad SwiftUI learning application hosting custom page UI, interactive labs, and `LottieMotionKit` rich vector motion.
- **`AgentStudyWidget`** *(Track B — Extension hosting `AgentStudyLiveActivity`)* — WidgetKit + Live Activity extension (`APPLICATION_EXTENSION_API_ONLY = YES`, Swift 6.0 strict concurrency; **ZERO Lottie / ZERO `UIViewRepresentable` / ZERO `UIKit`**, `~30 MB` Jetsam RAM cap; phone-specific Dynamic Island on iPhone + Lock Screen & unlocked alert banner on iPadOS 17.7).

### Dual-Device Hardware & OS Compatibility Envelope

| Target Device | SoC & Memory | Display & Safe-Area Ergonomics | OS Support & Architectural Implications |
| :--- | :--- | :--- | :--- |
| **Older Target: iPad Pro 10.5" (2017)** | Apple **A10X Fusion**, **4 GB RAM** | `2224×1668` `@2x` (`1112×834 pt` landscape / `834×1112 pt` portrait), 120Hz ProMotion, physical **Touch ID Home Button** (`0pt` bottom inset) | Capped at **iPadOS 17.7.x**; supports Split View & Slide Over (must hoist navigation/lesson state above `horizontalSizeClass == .regular` so `.compact` transitions never drop active progress); **NO Stage Manager**; **NO Dynamic Island** (Live Activity renders on Lock Screen + unlocked alert banner, paired with **In-App Floating Live Study Pill**); keep `LottieMotionKit` `LRUAnimationCache <= 12` |
| **Modern Flagship: iPhone 17 (2025)** | Apple **A19**, **8 GB RAM** | 6.3" OLED `2622×1206` `@3x` (`402×874 pt`), 1–120Hz ProMotion **Always-On Display**, **Dynamic Island**, Action Button, Camera Control | Shipping **iOS 26**; full phone-specific **Dynamic Island** (4 surfaces × 4 study workflows), progressive `#available(iOS 18.0, *)` (`Tab`, `ControlWidget`, `MeshGradient`, Tinted widgets) and `#available(iOS 26.0, *)` (`.glassEffect`, `GlassEffectContainer`, `.safeAreaBar`, `ConcentricRectangle`, `.tabBarMinimizeBehavior`) enhancements; honor `@Environment(\.isLuminanceReduced)` on Always-On Display |

### Exact One-Way Dependency DAG ("一源双轨")

```text
App --> Features/<Domain> --> { DesignSystem, LottieMotionKit, InteractiveLabs, Services, Models }
DesignSystem --> { SharedDesignTokens, Models }
LottieMotionKit --> { Lottie (airbnb/lottie-spm >= 4.6.1), SharedDesignTokens }   # MAIN APP ONLY — STRICTLY BANNED in AgentStudyWidget!
InteractiveLabs --> { DesignSystem, LottieMotionKit, Models }
Services --> Models
AgentStudyWidget --> { SharedDesignTokens, StudySessionAttributes.swift, WidgetSnapshotModels.swift,
                       WidgetAppIntents.swift, Resources/Curriculum/flashcards.json }   # ZERO Lottie, ZERO UIKit!
```

| Source Layer | Canonical Folder (& Doc Alias) | May Depend On | Must NOT Depend On |
| :--- | :--- | :--- | :--- |
| **App Shell** | `AgentStudy/App/` | `Features/*`, `DesignSystem`, `LottieMotionKit`, `InteractiveLabs`, `Services`, `Models`, SwiftUI | Inline curriculum JSON decoding, FSRS scheduling math, protocol simulation state machines, direct `import Lottie` |
| **Feature Domains** | `AgentStudy/Features/<Domain>/` | Same-domain siblings, `DesignSystem`, `LottieMotionKit`, `InteractiveLabs`, `Services`, `Models` | `App/` root shells; `internal`/`private` types of another `Features/<Domain>/` folder; direct `import Lottie` |
| **Interactive Labs** | `AgentStudy/InteractiveLabs/` *(alias `InteractiveEngine`)* | `DesignSystem`, `LottieMotionKit`, `Models`, SwiftUI, Observation | `App/`, `Features/*`, `Services/`, direct `import Lottie` (pass decoded models in; emit pure actions out) |
| **Design System** | `AgentStudy/DesignSystem/` *(alias `Theme`)* | `SharedDesignTokens`, `Models` (lightweight token/pillar enums only), SwiftUI, Symbols | `App/`, `Features/*`, `InteractiveLabs/`, `LottieMotionKit/`, `Services/`, `UIColor` bridges |
| **Shared Design Tokens** | `AgentStudy/SharedDesignTokens/` *(extension-safe `APPLICATION_EXTENSION_API_ONLY = YES`)* | SwiftUI, Asset Catalog (`Assets.xcassets`), Foundation (pure SwiftUI `Color`, 8pt spacing, radii, Dynamic Type helpers) | `App/`, `Features/*`, `DesignSystem/`, `LottieMotionKit/`, `Lottie`, `Services/`, `UIKit`, `UIColor`, `UIDevice.current`, `UIScreen.main` |
| **Lottie Motion Kit** | `AgentStudy/LottieMotionKit/` *(Track A — **MAIN APP ONLY**)* | `Lottie` (`airbnb/lottie-spm >= 4.6.1`), `SharedDesignTokens`, SwiftUI (`Color.resolve(in:)`, `accessibilityReduceMotion`) | `App/`, `Features/*`, `Services/`, `AgentStudyWidget/` (**STRICTLY BANNED in extension targets**), `UIKit` color bridges |
| **Services** | `AgentStudy/Services/` | `Models`, Foundation, Observation, OSLog, SwiftData, ActivityKit (`#if canImport`), WidgetKit (`WidgetCenter`) | `App/`, `Features/*`, `DesignSystem/`, `LottieMotionKit/`, `InteractiveLabs/`, any SwiftUI `View` |
| **Models** | `AgentStudy/Models/` | Foundation, Observation, AppIntents (`WidgetAppIntents.swift`), ActivityKit (`#if canImport` in `StudySessionAttributes.swift`) | `App/`, `Features/*`, `DesignSystem/`, `LottieMotionKit/`, `InteractiveLabs/`, `Services/`, `UIKit` |
| **Curriculum Data** | `AgentStudy/Resources/Curriculum/` | Pure UTF-8 JSON schema contracts (`11` `*.json` files) | Zero Swift code; loaded lazily/async by `Services/CurriculumRepository` (only `flashcards.json` bundled with `AgentStudyWidget`) |
| **Widget Target** | `AgentStudyWidget/` *(hosting `AgentStudyLiveActivity`; Track B)* | `SharedDesignTokens`, `StudySessionAttributes.swift`, `WidgetSnapshotModels.swift`, `WidgetAppIntents.swift`, `Resources/Curriculum/flashcards.json`, App Group JSON (`<= 16 KB`), WidgetKit, ActivityKit, AppIntents, SwiftUI, Symbols | **`Lottie`**, **`LottieMotionKit`**, **`UIViewRepresentable`**, **`UIKit`**, **`UIDevice.current`**, **`UIScreen.main`**, `DispatchQueue`, `AppStateStore`, `CurriculumRepository`, `DesignSystem/` (main-app chrome), `InteractiveLabs/`, `Services/` |

### Allowed Frameworks (First-Party Apple + Single Vetted Lottie Exception)

- **First-Party Apple Frameworks:** `ActivityKit`, `AppIntents`, `Charts`, `CoreGraphics`, `Foundation`, `Observation`, `OSLog`, `SwiftData`, `SwiftUI`, `Symbols`, `TipKit`, `UniformTypeIdentifiers`, `WidgetKit`. Ban `UIKit` in SwiftUI presentation layers, ban `UIDevice.current` / `UIScreen.main`, and ban GCD (`DispatchQueue`) in favor of Swift 6 structured concurrency.
- **Single Vetted Third-Party Exception (`LottieMotionKit` Main App ONLY):** `https://github.com/airbnb/lottie-spm.git` (`>= 4.6.1`, Apache-2.0, signed XCFramework + Privacy Manifest, `.lottie` v2 dotLottie container, Swift 6 `Sendable` safe). Strictly quarantined inside `AgentStudy/LottieMotionKit/` and **STRICTLY BANNED** from `AgentStudyWidget` / `AgentStudyLiveActivity`. Zero other third-party SwiftPM/CocoaPods dependencies are permitted.

### Canonical Feature Domains & Dual-Alias Mapping (`Features/<Domain>/`)

To keep engineering modules, product design plans (`docs/DESIGN_PLAN_ZH.md`), governance docs (`docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md`), and verification suites 100% aligned, `AgentStudy` standardizes **6 feature domains** spanning all **9 curriculum pillars / 63 finely split micro-chapters (`#01–#63`)** (`MCP`, `Skills`, `A2A`, `AgentHarness`, `MultiAgent`, `FrontierTopics`, `ReActLoopLangGraph`, `PiDeepSeekHarness`, `CareerInterviewArena`):

| Canonical Folder | Design / Product Alias(es) | Core Responsibility |
| :--- | :--- | :--- |
| `Features/PathMap/` | `HomeQuest` | Winding **9-world (`World 01–09`)** Duolingo-style skill tree (63 stepping stones), streak & freeze-shield header, daily quest entry |
| `Features/MicroLesson/` | `CraftReader` | 3–5 min micro-lesson runner, 3–5 nested Craft blocks, progressive disclosure drawers, `` `[人类视角 UI]` `` ↔ `` `[模型视角 JSON]` `` switch, wild-tone human callouts |
| `Features/PracticeLab/` | `PracticeArena` | Interactive protocol/harness/framework challenges (MCP toxic-schema audit, A2A 8-state lifecycle, Harness trace scrubber, ReAct/LangGraph cycle & `interrupt()` replay, Loop Engineering stop-contracts, PiAgent 4-tool / DeepSeek `reasoning_content` & DSML drills, Junior-to-Mid live coding) + witty bottom-sheet coaching |
| `Features/CraftDeck/` | Vault / `CurriculumAtlas` | Searchable Craft Knowledge Vault, 63 collectible takeaway cards (`#01–#63`), finely split 9-pillar micro-chapter atlas & filters |
| `Features/ReviewStreak/` | `SpacedReview` & `MasteryProfile` | FSRS (`1d → 3d → 7d → 21d`) flashcard review deck, 30s Emergency Agent Clinic, **9-pillar mastery & `L0–L3` Agent Engineer capability radar**, rhythm history *(may split into peer `SpacedReview/` and `MasteryProfile/` folders if file count exceeds 8)* |
| `Features/CustomizationStudio/` | `WidgetIslandStudio` / `MotionStudio` | In-app **Widget & Dynamic Island Live Preview Studio** (custom card skin picker, 6 widget families + 4 Dynamic Island surfaces interactive preview powered by `LottieMotionKit`, App Group JSON sync via `WidgetCenter.shared.reloadAllTimelines()`) + **In-App Floating Live Study Pill** (graceful iPadOS 17.7 fallback for iPad Pro 10.5") |

### Role Suffix Convention Inside Every Layer

Every `.swift` file must contain **one primary type** (`swiftui-pro/references/views.md`) whose filename suffix declares its architectural role:

- `*View.swift` — Focused SwiftUI screen or structural container (`var body <= 80`L).
- `*CardView.swift` / `*SheetView.swift` / `*RowView.swift` / `*BannerView.swift` / `*StageView.swift` — Extracted leaf SwiftUI views or motion stages with explicit diffing boundaries.
- `*Store.swift` / `*Coordinator.swift` / `*ViewModel.swift` — `@MainActor @Observable` state owner, user-intent handler, or navigation coordinator.
- `*Engine.swift` / `*Evaluator.swift` / `*Builder.swift` / `*Cache.swift` — Pure `Sendable` computation, protocol state-machine transitioner, FSRS math, or pre-indexed search engine (off-main-thread safe).
- `*Models.swift` / `*Widget.swift` / `*Intent.swift` — Domain-local `Codable` / `Hashable` / `Equatable` / `Sendable` value structs, WidgetKit entries, or `AppIntent` / `LiveActivityIntent` triggers.

---

## 2. Greenfield File-Size Budgets & Curriculum JSON Separation

### 2.1 Quantitative Size Thresholds (`scripts/check_swift_sizes.py`)

`AgentStudy` enforces a **proactive zero-monolith policy** from day one (`SCAN_DIRS = ("AgentStudy", "AgentStudyWidget", "Sources", "Packages", "Tests")`):

| Metric / Threshold | Default Flag | Stricter Greenfield Profile | Engineering Rule |
| :--- | :--- | :--- | :--- |
| **Target File Size** | `150–400` lines | `120–350` lines | Ideal size for a single SwiftUI `View`, `@Observable` store, or `Sendable` engine. |
| **Soft Limit (`[WARN]`)** | `--soft-limit 500` | `--soft-limit 400` | File enters Watch Zone (`> 500`L). Extract child views or helpers before adding features. |
| **Hard Limit (`[FAIL]`)** | `--hard-limit 650` | `--hard-limit 550` | Newly added or modified files exceeding this cap fail CI/pre-commit (`exit 1`). |
| **Oversized Freeze** | `--freeze-threshold 800` | `--freeze-threshold 600` | **`0` files permitted** in `AgentStudy`. Enforced across the full tree via `--strict-all`. |
| **SwiftUI `var body`** | `<= 80` lines | `<= 60` lines | Extract child `View` structs (never giant computed `some View` properties). |

### 2.2 Mandatory 9-Pillar / 11-JSON Curriculum Data Separation Contract (`Resources/Curriculum/*.json`)

A major cause of `3,000–5,000`L Swift monoliths in educational apps is hardcoding lesson prose, code samples, and quiz banks inside `.swift` files. In `AgentStudy`, **all 9 pillars / 63 micro-chapters (`#01–#63`, 7 chapters per pillar) are strictly data-driven across 11 JSON files**:

```text
AgentStudy/Resources/Curriculum/
├── curriculum-manifest.json      # 9-world metadata, 63-chapter ordering, prerequisite DAG
├── mcp.json                      # World 01 (1.1–1.7): MCP micro-chapters, JSON-RPC payloads & toxic-schema quizzes
├── skills.json                   # World 02 (2.1–2.7): Agent Skills micro-chapters, YAML frontmatter drills & 3-tier disclosure
├── a2a.json                      # World 03 (3.1–3.7): A2A Protocol micro-chapters, Agent Card & 8-state Task lifecycle
├── agent-harness.json            # World 04 (4.1–4.7): Agent Harness micro-chapters, 6-step trajectory traces & anti-reward-hacking
├── multi-agent.json              # World 05 (5.1–5.7): Multi-Agent Collaboration micro-chapters, 5-role pipeline & handoffs
├── frontier-topics.json          # World 06 (6.1–6.7): Frontier micro-chapters (GUI Set-of-Marks, duplex voice, CaMeL security)
├── react-loop-langgraph.json     # World 07 (7.1–7.7): ReAct, Loop Engineering, LangGraph v1.x (StateGraph, PostgresSaver, interrupt())
├── pi-deepseek-harness.json      # World 08 (8.1–8.7): PiAgent (4-tool core, /tree, TS Extensions) & DeepSeek Harness (V3.2->V4, KV cache, DSML)
├── career-interview-arena.json   # World 09 (9.1–9.7): Junior-to-Mid Agent Engineer L0-L3 radar, evals, 3 capstones, 4 live coding drills, SCORE+STAR
└── flashcards.json               # Compact Sendable FSRS flashcard deck shared with AgentStudyWidget (doc alias daily_flashcards.json)
```

- **Hard rule:** `.swift` files may define `Codable` schema structs (`MicroChapter`, `CraftBlock`, `WildToneCallout`, `QuizChallenge`) and short preview fixtures (`<= 25` lines inside `#Preview`), **never** full chapter text or multi-item quiz arrays.
- **Lottie asset separation (`AgentStudy/Resources/Lottie/*.lottie` — Main App Target ONLY):** Store the 5 pure-vector `.lottie` v2 packs (`mastery_stamp.lottie <= 45 KB`, `streak_flame.lottie <= 25 KB`, `shield_crystallize.lottie <= 30 KB`, `packet_flow.lottie <= 35 KB`, `clinic_diagnosis.lottie <= 30 KB`; 0 embedded PNGs) strictly in the main app bundle—**never** add `.lottie` files to `AgentStudyWidget`'s Copy Bundle Resources phase.

---

## 3. Greenfield Decomposition Blueprints (How to Keep Every File `150–400`L)

Use these reference file decompositions during post-design implementation so no feature ever approaches the `500`L warning band:

### 3.1 `Features/MicroLesson/` (alias `CraftReader`)
Decompose into 6 focused sibling files (`140–280`L each):
- `MicroLessonRunnerView.swift` — Top-level progress pill bar, scroll container, and bottom sticky CTA bar (`body <= 55`L).
- `CraftContentBlockCardView.swift` — Tactile Craft paper block renderer (`concept`, `analogy`, `protocolPayload`, `diagram`).
- `DualPerspectivePayloadCardView.swift` — Signature `` `[人类视角 UI]` `` ↔ `` `[模型视角 JSON]` `` animated toggle card.
- `ProgressiveDisclosureDrawerView.swift` — Collapsible "深入底层规范 (RFC / SEP)" technical detail drawer.
- `MicroLessonTakeawaySheetView.swift` — End-of-node celebration (`LottieMotionStageView(.masteryStamp)`) & collectible Craft Vault card unlock sheet.
- `MicroLessonSessionStore.swift` — `@MainActor @Observable` step progression, block read state, and haptic triggers.

### 3.2 `Features/PathMap/` (alias `HomeQuest`)
- `PathMapScreenView.swift` — World switcher header + vertical winding path scroll container (`horizontalSizeClass`-adaptive).
- `WorldHeaderBannerCardView.swift` — Current pillar summary (`World 01 MCP` .. `World 09 CareerInterviewArena`, 9 pillars), chapter completion count, and quick jump.
- `SteppingStoneNodeView.swift` — Tactile 44×44pt+ lesson node button (locked / current active pulse / mastered gold ring).
- `StreakMomentumBarView.swift` — Daily rhythm pill, low-anxiety streak freeze shield badge (`LottieMotionStageView(.streakFlame)` / `.shieldCrystallize`), and quick review badge.
- `PathMapStore.swift` — `@MainActor @Observable` active world filter, scroll-to-current anchor state, and route dispatch.

### 3.3 `Features/PracticeLab/` (alias `PracticeArena`) & `InteractiveLabs/`
Keep domain quiz orchestration in `Features/PracticeLab/` and reusable protocol/framework visualizers in `InteractiveLabs/` (consuming `LottieMotionKit` without importing `Lottie` directly):
- `Features/PracticeLab/PracticeArenaHostView.swift` — Challenge prompt header, interactive stage slot, and submit/continue bar.
- `Features/PracticeLab/CoachingFeedbackSheetView.swift` — Bottom `.presentationDetents([.fraction(0.38), .medium])` drawer delivering plain-language + wild-tone corrective coaching with SF Symbol + semantic token styling.
- `Features/PracticeLab/PracticeAttemptEvaluator.swift` — Pure `Sendable` answer grader and partial-credit hint selector.
- `InteractiveLabs/ToxicSchemaAuditorLabView.swift` — Tap-to-neutralize MCP `Tool` JSON description poisoning lab (Direction A).
- `InteractiveLabs/A2ATaskLifecycleSimView.swift` — Interactive 8-state A2A `Task` transition & illegal post-terminal message lab (Direction B).
- `InteractiveLabs/HarnessTraceScrubberLabView.swift` — 6-step Agent Harness trajectory scrubber + 3 guard toggle switches (Direction C).
- `InteractiveLabs/ReActLangGraphTraceLabView.swift` — ReAct / Loop Engineering / LangGraph `interrupt()` replay / PiAgent / DeepSeek `reasoning_content` trace debugger (`LottieMotionStageView(.packetFlow)`).
- `InteractiveLabs/ProtocolSimModels.swift` — Pure `Sendable`, `Equatable` state structs driving the interactive simulators.

### 3.4 `Features/CraftDeck/` (Vault / `CurriculumAtlas`) & `Features/ReviewStreak/` (`SpacedReview` & `MasteryProfile`)
- `Features/CraftDeck/CraftVaultBrowserView.swift` — 9-pillar filter chips + searchable unlocked Craft cards & 63 micro-chapter atlas (`#01–#63`, `ContentUnavailableView.search` for zero matches).
- `Features/CraftDeck/VaultCardDetailView.swift` — Expanded Craft knowledge card with related protocol/framework cross-links.
- `Features/ReviewStreak/FlashcardDeckReviewView.swift` — Tactile 3D/opacity-flip FSRS spaced-repetition card stage (`1d / 3d / 7d / 21d` rating buttons).
- `Features/ReviewStreak/EmergencyAgentClinicView.swift` — 30-second clinical triage challenge ("30 秒抢救暴走 Agent", Direction D, `LottieMotionStageView(.clinicDiagnosis)`).
- `Features/ReviewStreak/PillarMasteryRadarCardView.swift` — 9-pillar mastery & Junior-to-Mid `L0–L3` capability radar + weekly rhythm summary.
- `Features/ReviewStreak/ReviewSessionStore.swift` — `@MainActor @Observable` review queue & clinic countdown timer (`Task.sleep(for:)`).

### 3.5 `Features/CustomizationStudio/` (aliases `WidgetIslandStudio`, `MotionStudio`)
- `WidgetIslandCustomizerView.swift` — Card skin selector (`WarmPaper`, `CraftInk`, `TerracottaStamp`, `TintedPreview`), 6-family Widget gallery, and App Group sync trigger (`WidgetCenter.shared.reloadAllTimelines()`).
- `DynamicIslandLivePreviewCardView.swift` — Interactive simulator for all 4 Dynamic Island surfaces (Compact Leading/Trailing, Minimal, Expanded, Lock Screen & StandBy) × 4 workflows (`microLessonPomodoro`, `emergencyClinic30s`, `traceDebugRunner`, `dailyStreakRescue`) with live Track A Lottie vs Track B WidgetKit budget inspector.
- `FloatingLiveStudyPillView.swift` — In-App Floating Live Study Pill providing active-session parity on **iPad Pro 10.5" (iPadOS 17.7)** where Dynamic Island hardware does not exist.
- `CustomizationStudioStore.swift` — `@MainActor @Observable` theme skin preference, active workflow preview state, and lightweight App Group JSON snapshot writer (`<= 16 KB`).

### 3.6 `SharedDesignTokens/`, `DesignSystem/` & `LottieMotionKit/`
- `SharedDesignTokens/SharedDesignTokens.swift` — Extension-safe (`APPLICATION_EXTENSION_API_ONLY = YES`) Asset-Catalog `Color` tokens (`AgentStudyTokens` / `DesignTokens` compatibility aliases), 8pt spacing scale (`4, 8, 12, 16, 24, 32, 48, 64`), corner radii (`8, 12, 20`), and spring constants.
- `SharedDesignTokens/SharedTypography.swift` — Dynamic Type semantic New York `.serif` display, SF Pro body, and SF Mono protocol styles shared across main app and widgets.
- `DesignSystem/WildCompanionBannerView.swift`, `TactileActionButtonStyle.swift`, `AvailabilityChromeModifiers.swift` — Main-app Craft/Duolingo UI chrome and two-tier `#available(iOS 18.0/26.0, *)` visual modifiers.
- `LottieMotionKit/LottieMotionStageView.swift` & `LottieAssetCatalog.swift` — **Main App ONLY** adapter wrapping `airbnb/lottie-spm >= 4.6.1`, `RenderingEngineOption.automatic`, `color.resolve(in:)` solid `ColorValueProvider`, `accessibilityReduceMotion` static fallback, and A10X `LRUAnimationCache <= 12`.

### 3.7 `AgentStudyWidget/` & `AgentStudyLiveActivity` (Track B — ZERO Lottie, ZERO UIKit)
- `AgentStudyWidget/AgentStudyWidgetBundle.swift` — Registers all 6 Widget families (`systemSmall`, `systemMedium`, `systemLarge`, `accessoryCircular`, `accessoryRectangular`, `accessoryInline`), `AgentStudyLiveActivity`, and `#available(iOS 18.0, *)` `ControlWidget`.
- `AgentStudyWidget/DailyAgentCardWidgetView.swift`, `FSRSFlashcardWidgetView.swift`, `EngineerMissionWidgetView.swift`, `LockScreenStudyAccessoryViews.swift` — Small (`100–240`L) pure SwiftUI interactive Widget views (`Button(intent:)`, `.invalidatableContent()`, `.containerBackground(for: .widget)`, `#available(iOS 18.0, *)` `.widgetAccentedRenderingMode(_:)`).
- `AgentStudyWidget/StudySessionLiveActivityView.swift` — Phone-specific Dynamic Island (Compact Leading/Trailing, Minimal, Expanded) + Lock Screen & StandBy Live Activity (`<= 160 pt` height, SpringBoard-driven `Text/ProgressView(timerInterval:)`, `@Environment(\.isLuminanceReduced)` Always-On dimming, and iPadOS 17.7 Lock Screen + unlocked alert banner parity). Shares **only** `SharedDesignTokens`, `StudySessionAttributes.swift`, `WidgetSnapshotModels.swift`, `WidgetAppIntents.swift`, `Resources/Curriculum/flashcards.json`, and App Group JSON (`<= 16 KB`).

---

## 4. Cross-File Swift Compiler & Cross-Skill Reconciliation Checklist (Bad vs. Good)

Apply all **10 rules** whenever writing or reviewing Swift/SwiftUI code in `AgentStudy` (post-design implementation):

### 4.1 Explicit `init` on Extracted `View` Structs with `private @State` / `private @Environment` / `@ScaledMetric`

Any `private` stored wrapper (`@State private var`, `@Environment(...) private var`, `@ScaledMetric private var`) causes Swift to synthesize a **`private` memberwise initializer**, breaking callsites in sibling files with `'init' is inaccessible due to 'private' protection level`.

```swift
// BAD — compiles in the same file, fails across files because synthesized init is private
struct CraftTakeawayCardView: View {
    let title: String
    let wildSummary: String
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View { EmptyView() }
}

// GOOD — explicit internal init exposes external inputs while keeping @State/@Environment private
struct CraftTakeawayCardView: View {
    let title: String
    let wildSummary: String
    @State private var isExpanded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(title: String, wildSummary: String) {
        self.title = title
        self.wildSummary = wildSummary
    }

    var body: some View { EmptyView() }
}
```

### 4.2 Access Control Promotion & One Primary Type Per File (`swiftui-pro`)

- Keep **one primary `struct`, `class`, or `enum` per `.swift` file** (`150–400`L).
- When extracting a helper type used by its sibling host file, promote it from `private` to `internal` (Swift's default)—use `public` only when crossing a shared module/target boundary (`SharedDesignTokens`, `LottieMotionKit`, `StudySessionAttributes`).
- Keep small file-exclusive value helpers `private` inside the extracted file.

### 4.3 `@ViewBuilder` on Multi-Statement Helpers & Child `View` Struct Extraction

```swift
// BAD — compile error (missing return in non-@ViewBuilder) AND hides diffing boundary if stateful
private func pillarBadge(for pillar: PillarID) -> some View {
    let title = pillar.shortLabel
    Text(title)
        .font(.caption.bold())
}

// GOOD (stateless micro-helper) — annotated with @ViewBuilder
@ViewBuilder
private func pillarBadge(for pillar: PillarID) -> some View {
    let title = pillar.shortLabel
    Text(title)
        .font(.caption.bold())
}

// BEST (when owning state, @Observable reads, or animation) — dedicated child View struct in sibling file
struct PillarBadgeView: View {
    let pillar: PillarID
    var body: some View {
        Text(pillar.shortLabel)
            .font(.caption.bold())
    }
}
```

### 4.4 `@MainActor @Observable`, Deduplicated Navigation Writes & iPad Split View State Hoisting

Reconciles `swift-software-engineering` navigation stability with `swiftui-pro/references/data.md` and **iPad Pro 10.5" Split View / Slide Over** transitions:
- Always hoist `@MainActor @Observable` stores and navigation routers **above** `if horizontalSizeClass == .regular` branches so resizing from `.regular` to `.compact` in Split View / Slide Over never destroys an active lesson or practice trace.
- Always check `horizontalSizeClass == .regular` (never `!= .compact`, which misclassifies `.unspecified`).

```swift
// BAD — legacy ObservableObject, unguarded duplicate route writes, or state owned inside size-class branch
final class LegacyLessonVM: ObservableObject {
    @Published var selectedPillar: PillarID = .mcp
}

// GOOD — hoisted @MainActor @Observable store + guarded deduplicated selection/route mutation
@MainActor
@Observable
final class PathMapStore {
    private(set) var selectedPillar: PillarID = .mcp
    var navigationPath: [LessonRoute] = []

    func selectPillar(_ target: PillarID) {
        guard selectedPillar != target else { return }
        selectedPillar = target
    }

    func pushRoute(_ route: LessonRoute) {
        guard navigationPath.last != route else { return }
        navigationPath.append(route)
    }
}
```

### 4.5 `iOS 17.0 / iPadOS 17.0+` Baseline & Two-Tier `#available(iOS 18.0 / iOS 26.0, *)` Ladder (Reconciling Edge Case #6)

`AgentStudy` sets **`IPHONEOS_DEPLOYMENT_TARGET = 17.0`** so **iPad Pro 10.5" (iPadOS 17.7.x)** and **iPhone 17 (iOS 26)** run from one clean codebase. Per **`swiftui-pro/SKILL.md:38`** (*"Check the project's deployment target before applying version-specific advice. Use newer runtime APIs only when the target supports them or within an appropriate `#available` check."*), **never** call iOS 18 or iOS 26 APIs unguarded:

| Availability Tier | SwiftUI / WidgetKit / ActivityKit APIs | Fallback on Earlier OS |
| :--- | :--- | :--- |
| **`iOS 17.0` Baseline** *(iPadOS 17.7 + iOS 26)* | `@Observable`, `NavigationStack`, `NavigationSplitView`, `TabView` + `.tabItem`, `.toolbar(_:for:)`, `SwiftData`, `TipKit`, `PhaseAnimator`, `KeyframeAnimator`, `.symbolEffect`, `.contentTransition(.numericText())`, `.sensoryFeedback`, `containerRelativeFrame`, `Color.resolve(in:)`, `@Entry` *(Xcode 16+ back-deploys to iOS 13+)*, Interactive `WidgetKit` (`Button(intent:)`, `Toggle(isOn:intent:)`, `.invalidatableContent()`, `.containerBackground(for: .widget)`), `ActivityKit` Live Activities | Baseline — no `#available` guard needed |
| **`#available(iOS 18.0, *)`** | `Tab`, `TabSection`, `.tabViewStyle(.sidebarAdaptable)`, `ControlWidget`, `MeshGradient`, `.navigationTransition(.zoom)`, `Image.widgetAccentedRenderingMode(_:)`, `.toolbarVisibility(_:for:)`, `@Environment(\.isActivityFullscreen)` | `TabView` + `.tabItem` / `NavigationSplitView`, standard `LinearGradient`/Craft surface, default navigation push, `.toolbar(_:for:)`, omit `isActivityFullscreen` on iOS 17 (avoids Xcode 16 / iOS 17 crash) |
| **`#available(iOS 26.0, *)`** | `.glassEffect(_:in:)`, `GlassEffectContainer`, `.safeAreaBar()`, `ConcentricRectangle()`, `.tabBarMinimizeBehavior(.onScrollDown)`, `.font(.body.scaled(by:))`, direct `ForEach(items.enumerated(), ...)` | Craft `SharedDesignTokens.surfaceCard`, `.safeAreaInset()`, `.clipShape(.rect(cornerRadius:))`, `@ScaledMetric`, `ForEach(Array(items.enumerated()), id: \.offset)` |

```swift
// BAD — unguarded iOS 18 Tab API & iOS 26 .glassEffect() fail compilation on IPHONEOS_DEPLOYMENT_TARGET = 17.0
struct BrokenRootView: View {
    var body: some View {
        TabView {
            Tab("路线图", systemImage: "map") { Text("Path") }
        }
        .tabViewStyle(.sidebarAdaptable)
        .glassEffect()
    }
}

// GOOD (1/2) — Hoisted navigation state + iOS 17.0 baseline shell with #available(iOS 18.0, *) progressive upgrade
struct RootAdaptiveShellView: View {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var router = AppNavigationRouter()

    var body: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $router.selectedTab) {
                Tab("路线图", systemImage: "map", value: AppTab.pathMap) { PathMapScreenView(router: router) }
                Tab("演练室", systemImage: "wrench.and.screwdriver", value: AppTab.practiceLab) { PracticeArenaHostView(router: router) }
                Tab("卡片库", systemImage: "books.vertical", value: AppTab.craftDeck) { CraftVaultBrowserView(router: router) }
                Tab("组件工坊", systemImage: "sparkles.rectangle.stack", value: AppTab.studio) { WidgetIslandCustomizerView(router: router) }
            }
            .tabViewStyle(.sidebarAdaptable)
        } else if sizeClass == .regular {
            NavigationSplitView {
                SidebarNavigationListView(router: router)
            } detail: {
                ActiveTabDetailHostView(router: router)
            }
        } else {
            TabView(selection: $router.selectedTab) {
                PathMapScreenView(router: router)
                    .tabItem { Label("路线图", systemImage: "map") }
                    .tag(AppTab.pathMap)
                PracticeArenaHostView(router: router)
                    .tabItem { Label("演练室", systemImage: "wrench.and.screwdriver") }
                    .tag(AppTab.practiceLab)
                CraftVaultBrowserView(router: router)
                    .tabItem { Label("卡片库", systemImage: "books.vertical") }
                    .tag(AppTab.craftDeck)
                WidgetIslandCustomizerView(router: router)
                    .tabItem { Label("组件工坊", systemImage: "sparkles.rectangle.stack") }
                    .tag(AppTab.studio)
            }
        }
    }
}

// GOOD (2/2) — Two-tier #available(iOS 26.0 / iOS 18.0, *) floating chrome with iOS 17 Craft paper fallback
struct FloatingStudyChrome<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            content
                .padding(12)
                .glassEffect(.regular, in: ConcentricRectangle())
                .toolbarVisibility(.visible, for: .navigationBar)
        } else if #available(iOS 18.0, *) {
            content
                .padding(12)
                .background(SharedDesignTokens.surfaceCard, in: .rect(cornerRadius: 16))
                .toolbarVisibility(.visible, for: .navigationBar)
        } else {
            content
                .padding(12)
                .background(SharedDesignTokens.surfaceCard, in: .rect(cornerRadius: 16))
                .toolbar(.visible, for: .navigationBar)
        }
    }
}
```

### 4.6 Dynamic Type Semantic Serif Typography + `@ScaledMetric` (Reconciling Edge Case #5)

`swiftui-design-skill` recommends New York `.serif` display titles paired with SF Pro body text, while `swiftui-pro` (`accessibility.md`) bans fixed `Font.system(size:)` that breaks Dynamic Type scaling up to `200%+` accessibility sizes. Use `@ScaledMetric` on the `iOS 17.0` baseline (gating `.font(.body.scaled(by:))` behind `#available(iOS 26.0, *)`):

```swift
// BAD — fixed point size ignores user Dynamic Type accessibility settings
Text("为什么 stdio 绝对不能往 stdout 打日志？")
    .font(.system(size: 26, weight: .bold, design: .serif))

// GOOD — editorial New York serif aesthetic WITH full Dynamic Type scaling & @ScaledMetric icon sizing
struct LessonHeroHeaderView: View {
    let title: String
    @ScaledMetric(relativeTo: .title2) private var badgeSize: CGFloat = 28

    init(title: String) {
        self.title = title
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Image(systemName: "bolt.shield.fill")
                .frame(width: badgeSize, height: badgeSize)
                .foregroundStyle(SharedDesignTokens.accentTerracotta)
            Text(title)
                .font(.system(.title2, design: .serif).bold())
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
    }
}
```

### 4.7 Pure SwiftUI Extension-Safe `SharedDesignTokens` (`Color.resolve(in:)`, Zero `UIColor`) (Reconciling Edge Case #7)

`swiftui-design-skill` bans `#000000` pure black and purple-blue neon gradients in favor of warm paper/charcoal surfaces, while `swiftui-pro` (`design.md`) bans `UIColor` inside SwiftUI code. Expose pure SwiftUI Asset-Catalog tokens on extension-safe `SharedDesignTokens` so `DesignSystem`, `LottieMotionKit`, and `AgentStudyWidget` stay 100% visually synchronized:

```swift
// BAD — UIKit UIColor bridge in SwiftUI code, or banned pure #000000 / neon purple gradient
let badBg = Color(UIColor { $0.userInterfaceStyle == .dark ? .black : .white })

// GOOD — extension-safe pure SwiftUI Asset Catalog tokens matching PROJECT.md & tokens.css Light / Dark hex contract
public enum SharedDesignTokens {
    public static let canvasPaper      = Color("CanvasPaper")      // Light #F7F5F0 | Dark #161618 (never #000000)
    public static let surfaceCard      = Color("SurfaceCard")      // Light #FFFFFF | Dark #1F1F24
    public static let surfaceInsetWell = Color("SurfaceInsetWell") // Light #EFECE6 | Dark #2A2A32
    public static let borderSubtle     = Color("BorderSubtle")     // Light #E2DDD5 | Dark #32323C
    public static let accentTerracotta = Color("AccentTerracotta") // Light #D95D39 | Dark #E87452 (single interactive accent)
    public static let statusVerified   = Color("StatusVerified")   // Light #1F7A5C | Dark #3CC495
    public static let statusWarning    = Color("StatusWarning")    // Light #B86E00 | Dark #F0A432
    public static let statusFault      = Color("StatusFault")      // Light #C93B3B | Dark #F26B6B
    public static let inkPrimary       = Color("InkPrimary")       // Light #18181B | Dark #F4F4F6
    public static let inkSecondary     = Color("InkSecondary")     // Light #5C5C66 | Dark #A1A1AA
}

// Pure SwiftUI Light/Dark color resolution for LottieMotionKit ColorValueProvider (iOS 17.0+, zero UIColor):
// let resolved = SharedDesignTokens.accentTerracotta.resolve(in: environment)
```

### 4.8 Reduced Motion, Always-On Display, 44×44pt Touch Targets & Non-Color-Only Semantic Feedback

- Honor `@Environment(\.accessibilityReduceMotion)` across both SwiftUI transitions (opacity crossfade `0.15s`) and `LottieMotionKit` (snap to static `"reducedMotion"` keyframe; `0%` idle animation CPU).
- Honor `@Environment(\.isLuminanceReduced)` inside `AgentStudyWidget` / `AgentStudyLiveActivity` on iPhone 17 Always-On Display (replace vivid fills with muted outlines and pause secondary chrome).
- Rely on automatic SwiftUI safe-area insets—never hardcode `34pt` bottom padding that misaligns on iPad Pro 10.5" Touch ID (`0pt` bottom inset).

```swift
// BAD — icon-only button without VoiceOver title, color-only error state, unconditional 3D flip motion
Button(action: flipCard) {
    Image(systemName: "arrow.triangle.2.circlepath")
}
.rotation3DEffect(.degrees(isFlipped ? 180 : 0), axis: (x: 0, y: 1, z: 0))

// GOOD — accessible title, >= 44x44pt hit area, Reduce Motion opacity fallback, icon + copy + color
struct FlashcardFlipButton: View {
    let isFlipped: Bool
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(isFlipped: Bool, action: @escaping () -> Void) {
        self.isFlipped = isFlipped
        self.action = action
    }

    var body: some View {
        Button("翻转记忆卡片", systemImage: "arrow.triangle.2.circlepath", action: action)
            .frame(minWidth: 44, minHeight: 44)
            .sensoryFeedback(.impact(flexibility: .soft), trigger: isFlipped)
            .animation(reduceMotion ? .easeInOut(duration: 0.15) : .bouncy(duration: 0.38), value: isFlipped)
    }
}
```

### 4.9 Swift 6 Strict Concurrency, `AgentStudyWidget` & `AgentStudyLiveActivity` Extension Boundary

`AgentStudyWidget` (hosting `AgentStudyLiveActivity`) runs in SpringBoard under `APPLICATION_EXTENSION_API_ONLY = YES` and Swift 6.0 strict concurrency:
- **Allowed shared inputs ONLY:** `SharedDesignTokens`, `StudySessionAttributes.swift`, `WidgetSnapshotModels.swift`, `WidgetAppIntents.swift`, `Resources/Curriculum/flashcards.json`, and App Group lightweight JSON (`<= 16 KB`).
- **Strictly BANNED:** `Lottie`, `LottieMotionKit`, `UIViewRepresentable`, `UIKit`, `UIDevice.current`, `UIScreen.main`, `DispatchQueue`, `AppStateStore`, `CurriculumRepository`, and `DesignSystem/` (main-app chrome).
- **Hard Apple Runtime Budgets & Device Surfaces:**
  - **Memory cap:** `~30 MB` Jetsam hard ceiling (`EXC_RESOURCE limit=30 MB`; target `< 24 MB` peak, pre-size images to presentation dimensions).
  - **ActivityKit payload cap:** `<= 2.5 KB` safe target (`4 KB` hard system rejection ceiling for combined `Attributes + ContentState`).
  - **Lock Screen height & lifetime:** `<= 160 pt` max height; `8h` active session (`12h` max remaining on Lock Screen).
  - **WidgetKit refresh & animation limits:** `40–70/day` system timeline budget (`AppIntent` / `LiveActivityIntent` taps are exempt and guarantee reload); `<= 2s` system-sanctioned transitions only (`Text/ProgressView(timerInterval:)`, `.contentTransition(.numericText())`, `.symbolEffect`, `.invalidatableContent()`).
  - **6 Widget families:** `systemSmall`, `systemMedium`, `systemLarge`, `accessoryCircular`, `accessoryRectangular`, `accessoryInline` (+ `#available(iOS 18.0, *)` `ControlWidget` & `.widgetAccentedRenderingMode(_:)`).
  - **4 Phone-Specific Dynamic Island surfaces × 4 study workflows:** Compact Leading/Trailing, Minimal, Expanded, and Lock Screen & StandBy across `microLessonPomodoro`, `emergencyClinic30s`, `traceDebugRunner`, and `dailyStreakRescue`.
  - **iPad Pro 10.5" (iPadOS 17.7) graceful degradation:** Dynamic Island is iPhone-only; on iPadOS 17.7, `AgentStudyLiveActivity` renders on the Lock Screen + unlocked alert banner (`AlertConfiguration`) while active foreground study mirrors state in the **In-App Floating Live Study Pill** (`Features/CustomizationStudio/`).

```swift
import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

public enum StudyWorkflowKind: String, Codable, Hashable, Sendable {
    case microLessonPomodoro
    case emergencyClinic30s
    case traceDebugRunner
    case dailyStreakRescue
}

public struct StudySessionGoalSnapshot: Codable, Hashable, Sendable {
    public let workflowKind: StudyWorkflowKind
    public let pillarSlug: String
    public let chapterTitle: String
    public let completedBlocks: Int
    public let totalBlocks: Int
    public let streakDays: Int
    public let targetEndDate: Date? // SpringBoard-driven countdown via Text(timerInterval:) — 0 app wakeups

    public init(
        workflowKind: StudyWorkflowKind,
        pillarSlug: String,
        chapterTitle: String,
        completedBlocks: Int,
        totalBlocks: Int,
        streakDays: Int,
        targetEndDate: Date? = nil
    ) {
        self.workflowKind = workflowKind
        self.pillarSlug = pillarSlug
        self.chapterTitle = chapterTitle
        self.completedBlocks = completedBlocks
        self.totalBlocks = totalBlocks
        self.streakDays = streakDays
        self.targetEndDate = targetEndDate
    }
}

#if canImport(ActivityKit)
public struct StudySessionAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = StudySessionGoalSnapshot
    public let sessionID: String

    public init(sessionID: String) {
        self.sessionID = sessionID
    }
}
#endif
```

### 4.10 "一源双轨" `LottieMotionKit` Quarantine & A10X Performance Budget (Main App ONLY)

All rich custom vector animations live exclusively inside `AgentStudy/LottieMotionKit/` (Track A), while `AgentStudyWidget` / `AgentStudyLiveActivity` (Track B) consume exported vector emblems + `SharedDesignTokens` + Apple-sanctioned transitions:
- **Dependency quarantine:** Only `AgentStudy/LottieMotionKit/` may `import Lottie` (`https://github.com/airbnb/lottie-spm.git >= 4.6.1`, Apache-2.0, Privacy Manifest). **NEVER** link `Lottie` into `AgentStudyWidget` (`UIViewRepresentable` fails SpringBoard archival and blows the `~30 MB` Jetsam limit).
- **Asset & engine budgets:** `.lottie` v2 pure vector packs `<= 40–45 KB`, `0` embedded PNGs, `LottieConfiguration(renderingEngine: .automatic)` (CoreAnimation render-server first), `LRUAnimationCache` cap `<= 12` for iPad Pro 10.5" A10X (4 GB RAM) stability.
- **Dynamic Light/Dark & Reduce Motion:** Recolor strokes/fills via `SharedDesignTokens.*.resolve(in: environment)` + solid `ColorValueProvider` (avoid mismatched `GradientValueProvider` stops), and freeze at the `"reducedMotion"` keyframe marker whenever `@Environment(\.accessibilityReduceMotion)` is `true` (`0%` idle CPU).

```swift
// BAD — importing Lottie inside Features/ or AgentStudyWidget/, ignoring Reduce Motion & A10X cache limits
// import Lottie  // FORBIDDEN outside LottieMotionKit/ and STRICTLY BANNED in AgentStudyWidget!

// GOOD — quarantined Main-App-Only adapter inside AgentStudy/LottieMotionKit/LottieMotionStageView.swift
import SwiftUI
import Lottie
import SharedDesignTokens

public enum LottieMotionAsset: String, Sendable {
    case masteryStamp = "mastery_stamp"         // <= 45 KB pure vector .lottie v2
    case streakFlame = "streak_flame"           // <= 25 KB
    case shieldCrystallize = "shield_crystallize" // <= 30 KB
    case packetFlow = "packet_flow"             // <= 35 KB
    case clinicDiagnosis = "clinic_diagnosis"   // <= 30 KB
}

public struct LottieMotionStageView: View {
    private let asset: LottieMotionAsset
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.self) private var environment

    public init(asset: LottieMotionAsset) {
        self.asset = asset
    }

    public var body: some View {
        let accent = SharedDesignTokens.accentTerracotta.resolve(in: environment)
        let config = LottieConfiguration(renderingEngine: .automatic) // CoreAnimation-first
        LottieView {
            try await DotLottieFile.named(asset.rawValue)
        }
        .configuration(config)
        .valueProvider(
            ColorValueProvider(LottieColor(r: Double(accent.red), g: Double(accent.green), b: Double(accent.blue), a: Double(accent.opacity))),
            for: AnimationKeypath(keypath: "**.AccentFill.Color")
        )
        .playbackMode(
            reduceMotion
                ? .paused(at: .marker("reducedMotion"))
                : .playing(.fromProgress(0, toProgress: 1, loopMode: .playOnce))
        )
        .resizable()
        .accessibilityHidden(true)
    }
}
```

---

## 5. Post-Edit Verification Gate Summary

1. **Run size & zero-monolith verifier:**
   - `python3 -B .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py --strict-all`
   - `python3 -B .agents/skills/swift-software-engineering/scripts/check_swift_sizes.py --diff`
2. **Confirm curriculum & Lottie asset separation:** Verify all 9 pillars / 63 micro-chapters reside across the **11 JSON files** under `AgentStudy/Resources/Curriculum/*.json`, and all 5 `.lottie` v2 files (`<= 40–45 KB`, 0 PNGs) belong strictly to the main app bundle (`AgentStudy/Resources/Lottie/`).
3. **Dual-device `iOS 17.0` & extension isolation gate (implementation rounds):** Build both `AgentStudy` and `AgentStudyWidget` under `IPHONEOS_DEPLOYMENT_TARGET = 17.0` + Swift 6 strict concurrency; confirm zero unguarded iOS 18/26 APIs, zero `Lottie`/`LottieMotionKit`/`UIKit` linkage in `AgentStudyWidget`, `< 24 MB` peak widget RAM (`30 MB` Jetsam cap), `<= 2.5 KB` ActivityKit payloads, and intact iPad Pro 10.5" Split View `.compact` state hoisting.
4. **Run cross-skill UI & SwiftUI review:**
   - `swiftui-design-skill`: 0 AI-slop violations; all 5 Design Review dimensions `>= 7/10`.
   - `swiftui-pro`: `@MainActor @Observable`, Dynamic Type semantic styles, pure SwiftUI `Color`, VoiceOver button labels, constant-shape `ForEach` rows, Swift 6 structured concurrency, and `swiftui-pro/SKILL.md:38` deployment-target precedence (`iOS 17.0+`).
