# Project: agent_study (AgentStudy / 智能体研习社 — Round 3: P1–P2 Implementation)

## Architecture
- **Project Identity & Workspace Boundary**:
  - Project Name: `agent_study` (App product codename: **AgentStudy / 智能体研习社**)
  - Workspace Root: `/home/antigravity/agent_study` (STRICTLY work only inside this directory; NEVER modify any other project)
  - Baseline HEAD: `ace997e` on `origin/main` (P0 Swift 6 / iOS 17.0+ foundation, 30 `.swift` files / 2,288L, 38 Display P3 color sets, `curriculum-manifest.json`, `flashcards.json`, `AgentStudyWidgetExtension` baseline)
  - **Round 3 Scope (`P1 + P2`)**: Deliver the complete Apple Design Award world-class studio P1–P2 experience:
    - **P1**: 9-World 3-Act Learning Star Map (`Features/PathMap/`) + Craft Tactile Brick Micro-Lesson Engine (`Features/MicroLesson/`) + Interactive Challenge Engines (`InteractiveLabs/` + `Features/PracticeLab/`) + Worlds 01–03 complete JSONs (`mcp.json`, `skills.json`, `a2a.json`, 21 lessons, `#01–#21`) + Offline Local Progress Persistence (`ProgressPersistenceService`) & App Group Snapshot Sync (`AppGroupSnapshotBridge`).
    - **P2**: Worlds 04–09 complete JSONs (`agent-harness.json`, `multi-agent.json`, `frontier-topics.json`, `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json`, 42 lessons, `#22–#63` — totaling all **63 micro-lessons** & **`#01–#63` Craft Vault cards** across **11/11 JSON files**) + Complete **Craft Vault (`Features/CraftDeck/`)** + Root Shell Integration (`App/`) + Comprehensive `Tests/AgentStudyTests/` XCTest suites + Clean commit & push to `origin/main`.
- **Locked Visual, Platform & Isolation Architecture**:
  - **Visual Style**: Style A · **`Arc 流体画框 × Raycast 极客命令台`** — 9 calibrated Light/Dark Display P3 World Space bezels (`SharedDesignTokens.spacePalette`), warm rice-paper / warm-charcoal surfaces (`#F7F5F0`/`#161618`, zero `#000000`), Signal Terracotta `#D95D39`/`#E87452` single brand accent, 8pt rhythm, concentric radii (`8/12/20/26pt`), `1pt` `BorderHairline` (zero 4pt left bars, zero Emoji UI icons), `New York` serif + `SF Pro` + `SF Mono`, `⌘K` global Command Palette.
  - **Dual-Device Compatibility**: `IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `TARGETED_DEVICE_FAMILY = "1,2"`, `SWIFT_VERSION = 6.0`, `SWIFT_STRICT_CONCURRENCY = complete`.
    - **iPad Pro 10.5" (2017 · A10X / 4GB RAM · `iPadOS 17.7`)**: Touch ID `0pt` bottom inset (never hardcode `34pt`), Split View / Slide Over state hoisting above `if horizontalSizeClass == .regular`, hardware keyboard `⌘K` / `⌘1–⌘4`.
    - **iPhone 17 (2025 · A19 / 8GB RAM · `iOS 26.2`)**: 120Hz ProMotion, Dynamic Island, Always-On, two-tier `#available(iOS 18.0, *)` (`Tab`, `.toolbarVisibility`) & `#available(iOS 26.0, *)` (`.tabBarMinimizeBehavior(.onScrollDown)`, `.glassEffect`, `.safeAreaBar`, `ConcentricRectangle`) progressive enhancement with full iOS 17 Craft fallbacks.
  - **One-Way Module Dependency DAG (Acyclic, Strict)**:
    ```text
    App
     └──> Features/{PathMap, MicroLesson, PracticeLab, CraftDeck}
           └──> { InteractiveLabs, DesignSystem, Services, Models, SharedDesignTokens }
    InteractiveLabs ──> { DesignSystem, Models, SharedDesignTokens }
    DesignSystem    ──> { SharedDesignTokens, Models (PillarID only) }
    Services        ──> { Models }
    Models          ──> { Foundation, Observation, ActivityKit?, WidgetKit?, AppIntents }
    SharedDesignTokens ──> { SwiftUI, Assets.xcassets }
    AgentStudyWidgetExtension ──> { SharedDesignTokens, Models/{PillarID,FlashcardItem,StudySessionAttributes,WidgetSnapshotModels,WidgetAppIntents}, flashcards.json }
    ```
  - **Single-Source Dual-Track Isolation**: `Lottie` (`airbnb/lottie-spm`) is strictly banned outside `AgentStudy/LottieMotionKit/` (P5) and strictly banned in `AgentStudyWidgetExtension` (`APPLICATION_EXTENSION_API_ONLY = YES`, zero `UIKit`/`UIColor`/`Lottie`).
  - **Apple Design Award 5-Dimension Quality Charter**: Stability (Swift 6 strict, zero force-unwraps, resilient fallbacks), 120Hz Fluidity (off-main-thread decoding/search, leaf-localized gesture state, constant-shape `ForEach`, 0% idle CPU, zero `AnyView`, zero `Binding(get:set:)` in `body`), Editorial & Spatial Craft (`>= 8/10` target, 0 Anti-AI-Slop), Kinetic UX Polish (`.spring`, `matchedGeometryEffect`, `.sensoryFeedback`, full `accessibilityReduceMotion` degradation), Precision Chinese Copywriting (wild human tone + zero technical/semantic ambiguity), Full Accessibility (`>= 44×44pt`, Dynamic Type `AX5`, VoiceOver, triple-channel status).
  - **Preservation Guarantee (Plan B)**: All files under `design/` and `.agents/skills/` remain 100% preserved untouched.

## Code Layout (Exclusive Write Ownership)
```text
/home/antigravity/agent_study/
├── PROJECT.md                                        # Owner: Project Orchestrator
├── TEST_INFRA.md                                     # Owner: E2E-R3 (sub_orch_r3_e2e)
├── TEST_READY.md                                     # Owner: E2E-R3 (sub_orch_r3_e2e)
├── project.yml                                       # Shared config (auto-globs AgentStudy/ & Resources/Curriculum/ folder; keep AgentStudyWidgetExtension allowlist intact)
├── AgentStudy/
│   ├── SharedDesignTokens/                           # Read-only in R3 (pure SwiftUI extension-safe tokens)
│   ├── Models/                                       # Exclusive Write Owner: M1
│   │   ├── AppRoute.swift                            # UPDATE: add .microLesson, .vaultCardDetail
│   │   ├── AppStateStore.swift                       # UPDATE: persistence, App Group sync, subscript(pathFor:), equality guards, truthful defaults
│   │   ├── CurriculumModels.swift                    # UPDATE: extend CurriculumDataServing & CommandSearchResult
│   │   ├── MicroLessonModels.swift                   # NEW: WorldCurriculumDocument, MicroLesson, Craft blocks, Challenge, VaultCard, EvolutionTip, FSRSSeed
│   │   ├── StudyProgressSnapshot.swift               # NEW: persisted progress model & ProgressPersistenceServing protocol
│   │   ├── PillarID.swift                            # UPDATE: remove String(format:), align World 08 title
│   │   ├── FlashcardItem.swift                       # Existing (shared with Widget)
│   │   ├── StudySessionAttributes.swift              # Existing (shared with Widget)
│   │   ├── WidgetSnapshotModels.swift                # UPDATE: Date.now, totalFlashcards field, truthful fallback
│   │   └── WidgetAppIntents.swift                    # UPDATE: eliminate hardcoded % 12 modulo
│   ├── Services/                                     # Exclusive Write Owner: M1
│   │   ├── ProgressPersistenceService.swift          # NEW: actor atomic UTF-8 JSON persistence + corrupt-file recovery
│   │   ├── CurriculumRepository.swift                # UPDATE: lazy 9-world loader, loadLesson, loadAllVaultCards, localizedStandardContains search
│   │   └── AppGroupSnapshotBridge.swift              # UPDATE: Date.now, makeSnapshot helper, throttled publish
│   ├── DesignSystem/                                 # Exclusive Write Owner: M1
│   │   ├── ArcSpaceFrameView.swift                   # Existing
│   │   ├── CraftSurfaceCardView.swift                # Existing
│   │   ├── RaycastCommandBarView.swift               # Existing
│   │   ├── RaycastSquircleIconView.swift             # Existing
│   │   ├── TactilePressButtonStyle.swift             # Existing
│   │   ├── AvailabilityChromeModifiers.swift         # NEW: #available(iOS 18/26) toolbar/glass/bottomBar + iOS 17 Craft fallback
│   │   └── SemanticStatusBadgeView.swift             # NEW: triple-channel SF Symbol + Chinese label + semantic color badge
│   ├── Resources/Curriculum/                         # 11/11 JSON files (partitioned by Act — ZERO overlap)
│   │   ├── curriculum-manifest.json                  # Exclusive Write Owner: M2 (clean 22 noisy keywords)
│   │   ├── flashcards.json                           # Exclusive Write Owner: M2 (fix fc-harness-loop 4.2->4.4, cover all 9 worlds, <= 20 KB)
│   │   ├── mcp.json                                  # Exclusive Write Owner: M2 (World 01, ch-01-01..07, #01-#07, Evo: 1.4, 1.6)
│   │   ├── skills.json                               # Exclusive Write Owner: M2 (World 02, ch-02-01..07, #08-#14)
│   │   ├── a2a.json                                  # Exclusive Write Owner: M2 (World 03, ch-03-01..07, #15-#21, Evo: 3.2)
│   │   ├── agent-harness.json                        # Exclusive Write Owner: M3 (World 04, ch-04-01..07, #22-#28)
│   │   ├── multi-agent.json                          # Exclusive Write Owner: M3 (World 05, ch-05-01..07, #29-#35)
│   │   ├── frontier-topics.json                      # Exclusive Write Owner: M3 (World 06, ch-06-01..07, #36-#42, Evo: 6.6, 6.7)
│   │   ├── react-loop-langgraph.json                 # Exclusive Write Owner: M4 (World 07, ch-07-01..07, #43-#49, Evo: 7.1, 7.5, 7.6, 7.7)
│   │   ├── pi-deepseek-harness.json                  # Exclusive Write Owner: M4 (World 08, ch-08-01..07, #50-#56, Evo: 8.1, 8.3, 8.5, 8.7)
│   │   └── career-interview-arena.json               # Exclusive Write Owner: M4 (World 09, ch-09-01..07, #57-#63)
│   ├── InteractiveLabs/                              # Exclusive Write Owner: M5 (M5a)
│   │   ├── ProtocolSimModels.swift                   # NEW: A2A 8-state & Harness 6-step/3-guardrail Sendable models
│   │   ├── PracticeAttemptEvaluator.swift            # NEW: deterministic Sendable evaluator for all 5 challenge archetypes
│   │   ├── ToxicSchemaAuditorLabView.swift           # NEW: leaf-state poisoned line / diff hunter
│   │   ├── PacketCapsuleAssemblerView.swift          # NEW: leaf-state ordered protocol capsule assembler
│   │   ├── A2ATaskLifecycleSimView.swift             # NEW: A2A 8-state stepper + terminal-is-final + contextId continuation
│   │   └── HarnessTraceScrubberLabView.swift         # NEW: 6-step trajectory scrubber + 3 guard switches (8-combo table)
│   ├── Features/
│   │   ├── PracticeLab/                              # Exclusive Write Owner: M5 (M5a)
│   │   │   ├── CoachingFeedbackSheetView.swift       # NEW: zero-heart-penalty half-sheet 3-part veteran coaching
│   │   │   └── PracticeArenaHostView.swift           # NEW: dedicated 沙盒 tab hosting interactive labs
│   │   ├── PathMap/                                  # Exclusive Write Owner: M5 (M5b)
│   │   │   ├── PathMapScreenView.swift               # NEW: 3-Act 9-World Star Map canvas
│   │   │   ├── WorldActSwitcherBarView.swift         # NEW: compact 3-Act / 9-World selector with matchedGeometryEffect
│   │   │   ├── WorldHeaderBannerCardView.swift       # NEW: active world progress & quick-launch CTA
│   │   │   ├── WindingSkillPathView.swift            # NEW: custom Canvas sinusoidal dashed path + stepping stones
│   │   │   ├── SteppingStoneNodeView.swift           # NEW: constant-shape ForEach node (Completed / Current / Preview)
│   │   │   └── StreakMomentumBarView.swift           # NEW: low-anxiety streak & auto freeze-shield HUD + popover
│   │   ├── MicroLesson/                              # Exclusive Write Owner: M5 (M5c)
│   │   │   ├── MicroLessonSessionStore.swift         # NEW: @MainActor @Observable lesson runner state
│   │   │   ├── MicroLessonRunnerView.swift           # NEW: 6-segment progress bar + editorial stack + sticky thumb CTA + sheets
│   │   │   ├── CraftHookAndConceptView.swift         # NEW: Wild Hook Callout (inset well, 0 left bar) + 20s Quick Check
│   │   │   ├── DualPerspectiveCardView.swift         # NEW: signature [人类视角 UI] <-> [模型视角 JSON] X-Ray switcher
│   │   │   ├── ProtocolTraceDrawerView.swift         # NEW: default-collapsed SF Mono protocol packet drawer + annotations
│   │   │   ├── MicroLessonChallengeView.swift        # NEW: data-driven thumb-zone challenge supporting all 5 archetypes
│   │   │   └── MicroLessonTakeawaySheetView.swift    # NEW: collectible #01-#63 Vault Card unlock celebration + Evolution Tip
│   │   └── CraftDeck/                                # Exclusive Write Owner: M6
│   │       ├── CraftVaultStore.swift                 # NEW: @MainActor @Observable multi-dim filter & search state
│   │       ├── CraftVaultBrowserView.swift           # NEW: 9-world/status/tag/evolution filters, live search, adaptive grid, ContentUnavailableView.search
│   │       ├── VaultCardRowView.swift                # NEW: constant-shape card tile with #XX, status, EVO badge, favorite toggle
│   │       ├── VaultCardDetailView.swift             # NEW: [极简人话版] <-> [标准协议报文版] flip, bookmark/mastery, Markdown ShareLink, jump-to-lesson
│   │       └── EvolutionTipCardView.swift            # NEW: dedicated Cross-Version Evolution Tip Card component
│   └── App/                                          # Exclusive Write Owner: M6
│       ├── AgentStudyApp.swift                       # Existing (keep ⌘K / ⌘1-⌘4 commands)
│       ├── RootAdaptiveShellView.swift               # UPDATE if needed for clean state hoisting
│       ├── AppDestinationRouterView.swift            # NEW: deduplicated destination router shared by Compact & Regular shells
│       ├── CompactTabShellView.swift                 # UPDATE: wire real tabs, $bindableState[pathFor:], #available toolbarVisibility
│       ├── RegularSplitShellView.swift               # UPDATE: wire real tabs, $bindableState[pathFor:], 3-Act completion counts
│       ├── CommandPaletteSheetView.swift             # UPDATE: 44x44pt iconOnly clear button, ContentUnavailableView.search, vault card & lesson deep-links
│       └── (RETIRE P0StageCanvasView.swift & ChapterPreviewDetailView.swift cleanly once replaced)
├── AgentStudyWidget/                                 # Read-only in R3 (Track B zero-Lottie/UIKit extension)
├── Tests/AgentStudyTests/
│   ├── ActivityPayloadBudgetTests.swift              # Existing
│   ├── CurriculumManifestTests.swift                 # Existing (kept passing)
│   ├── PillarSpaceTokenTests.swift                   # Owner: M1 (keep passing + test AppStateStore persistence/guards)
│   ├── ProgressPersistenceTests.swift                # Owner: M1 (atomic save/load, corrupt recovery, idempotency, App Group <=16KB)
│   ├── InteractiveLabEngineTests.swift               # Owner: M5 (5 challenge archetypes, A2A 8-state & terminal-is-final, Harness 8-combo truth table)
│   ├── AllCurriculumDecodingTests.swift              # Owner: M6 (all 11 JSONs, 63/63 lessons, #01-#63 unique cards, 13+ evolution tips, manifest parity)
│   └── CraftVaultSearchTests.swift                   # Owner: M6 (9-world/tag/status/evo filtering, localizedStandardContains search, ⌘K accuracy)
├── design/                                           # READ-ONLY (Plan B 100% preserved)
├── docs/                                             # READ-ONLY reference blueprints
├── .agents/skills/                                   # READ-ONLY local skills
└── verification/                                     # Exclusive Write Owner: E2E-R3
    ├── run_e2e_suite.py                              # Preserved Round 2 history
    └── run_p1_p2_e2e.py (+ modular p1_p2_* checkers) # NEW Round 3 P1-P2 opaque-box 4-tier E2E suite + --self-test mutants
```
*(In M7 Final Milestone, the M7 Worker is granted cross-module fix ownership across `AgentStudy/`, `Tests/`, and `verification/` strictly after M1–M6 and E2E-R3 complete.)*

## Feature Inventory
Every Round 3 Survey feature (from Explorers 1–3, `ORIGINAL_REQUEST.md`, `DEV_EXECUTION_PLAN_ZH.md`, `DESIGN_PLAN_ZH.md`, and `SKILL_GOVERNANCE_AND_TOKENS_ZH.md`) is assigned a milestone (ZERO unassigned features):

| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| F01 | Canonical Lesson, Vault & Progress Swift Models | Pure `Codable, Hashable, Sendable` models (`WorldCurriculumDocument`, `MicroLesson`, Craft blocks, `LessonChallenge`, `VaultCardPayload`, `EvolutionTip`, `FSRSSeedCard`, `StudyProgressSnapshot`) aligned 1:1 with `curriculum-manifest.json` | M1 | Survey 1, 2, 3 |
| F02 | Offline Progress Persistence & App Group Sync | Actor-isolated atomic UTF-8 JSON `ProgressPersistenceService` (cold-start/offline restore, corrupt-file recovery, injectable test dir) wired into `AppStateStore` + throttled `AppGroupSnapshotBridge` (`<= 16 KB` `WidgetStudySnapshot`, dynamic flashcard count removing `% 12`) | M1 | `ORIGINAL_REQUEST.md:37`, Survey 1, 2 |
| F03 | Full-Curriculum Repository & Off-Main-Thread Indexing | Lazy cached 9-world JSON decoding, `loadLesson`, `loadAllVaultCards`, multi-token `localizedStandardContains` search across worlds/lessons/vault cards/flashcards, zero `String(format:)` | M1 | Survey 1, 2, 3 |
| F04 | Progressive Dual-Device Chrome & Triple-Channel Badges | `AvailabilityChromeModifiers` (`#available(iOS 18.0, *)` `.toolbarVisibility`, `#available(iOS 26.0, *)` `.glassEffect`/`.safeAreaBar`/`ConcentricRectangle` + iOS 17 Craft fallbacks) & `SemanticStatusBadgeView` (SF Symbol + Chinese label + semantic token) | M1 | Survey 2, 3 |
| F05 | P0 Hygiene & State-Guard Hardening | Remove hardcoded `streakDays=12`/`freezeShields=2`, add equality guards on `AppStateStore` mutations, add `subscript(pathFor:)` eliminating `Binding(get:set:)`, align World 08 title (`极简与推理外骨骼`), `Date.now` everywhere | M1 | Survey 1, 2, 3 |
| F06 | Act I Curriculum JSONs (P1: Worlds 01–03, 21 Lessons, `#01–#21`) | Complete `mcp.json`, `skills.json`, `a2a.json` (21 lessons, 5 challenge archetypes, `#01–#21` vault cards, FSRS seeds, Evolution Tips `1.4`/`1.6`/`3.2`) + clean 22 noisy keywords in `curriculum-manifest.json` + fix `fc-harness-loop` (`4.4`) & expand `flashcards.json` (`<= 20 KB`) | M2 | `ORIGINAL_REQUEST.md:37`, Survey 3 |
| F07 | Act II Curriculum JSONs (P2: Worlds 04–06, 21 Lessons, `#22–#42`) | Complete `agent-harness.json`, `multi-agent.json`, `frontier-topics.json` (21 lessons, `#22–#42` vault cards, FSRS seeds, Evolution Tips `6.6`/`6.7`) adhering to 8-rule unambiguous Chinese copy rubric | M3 | `ORIGINAL_REQUEST.md:38`, Survey 3 |
| F08 | Act III Curriculum JSONs (P2: Worlds 07–09, 21 Lessons, `#43–#63`) | Complete `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json` (21 lessons, `#43–#63` vault cards, FSRS seeds, Evolution Tips `7.1`/`7.5`/`7.6`/`7.7`/`8.1`/`8.3`/`8.5`/`8.7`) adhering to 8-rule unambiguous Chinese copy rubric | M4 | `ORIGINAL_REQUEST.md:38`, Survey 3 |
| F09 | Deterministic Interactive Lab Engines & Practice Arena (`InteractiveLabs/` + `PracticeLab/`) | Pure `Sendable` `PracticeAttemptEvaluator` (all 5 archetypes), A2A 8-state simulator (`terminal-is-final` bounce + `contextId` continuation), Harness 6-step trajectory scrubber (3 guard switches = 8-combo table, leaf `@State`), Toxic Schema line hunter, Packet Capsule assembler, `CoachingFeedbackSheetView` (zero-heart-penalty 3-part half-sheet), `PracticeArenaHostView` | M5 | Survey 2, 3 |
| F10 | 9-World 3-Act Learning Star Map (`Features/PathMap/`) | 3-Act world switcher (`matchedGeometryEffect`), `ArcSpaceFrameView` animated bezel sync, active world banner + quick-launch CTA, custom SwiftUI `Canvas` sinusoidal dashed winding path, constant-shape `SteppingStoneNodeView` (Completed/Current/Preview triple-encoded, `>= 44×44pt`), low-anxiety `StreakMomentumBarView` + freeze-shield popover | M5 | `ORIGINAL_REQUEST.md:37`, Survey 2, 3 |
| F11 | Craft Tactile Brick Micro-Lesson Engine (`Features/MicroLesson/`) | 6-segment progress bar, Wild Hook Callout (sandstone `SurfaceInset`, zero 4pt left bar), Dual-Perspective X-Ray (`[人类视角 UI]` ↔ `[模型视角 JSON]`, leaf `@State`), 20s Intuition Quick Check, collapsible `SF Mono` Protocol Trace Drawer + annotations, sticky thumb-zone Challenge + half-sheet veteran coaching, Collectible `#01–#63` Vault Card Unlock Celebration + Evolution Tip | M5 | `ORIGINAL_REQUEST.md:37`, Survey 2, 3 |
| F12 | Complete Craft Vault (`Features/CraftDeck/`) | All 63 `#01–#63` collectible cards: 9-world filter strip, status filter (`全部`/`已解锁`/`已收藏`/`已掌握`/`含版本演进`), 9 semantic tag chips, instant off-main-thread search (`ContentUnavailableView.search`), adaptive 1-col/2-col grid, `VaultCardDetailView` (`[极简人话版]` ↔ `[标准协议报文版]` flip, favorite/mastery persistence, `EvolutionTipCardView`, Markdown `ShareLink`, deep-link back to micro-lesson) | M6 | `ORIGINAL_REQUEST.md:38`, Survey 2, 3 |
| F13 | Dual-Device Adaptive Root Shells & `⌘K` Command Palette (`App/`) | Deduplicated `AppDestinationRouterView`, upgraded `CompactTabShellView` (iPhone 17 iOS 26.2 + iOS 17 fallback) & `RegularSplitShellView` (iPad Pro 10.5" iPadOS 17.7 Split View state hoisting, `⌘K`/`⌘1–⌘4`), upgraded `CommandPaletteSheetView` (`44×44pt` clear button, deep-links to worlds/lessons/vault cards/flashcards), clean retirement of P0 placeholders | M6 | Survey 1, 2, 3 |
| F14 | Comprehensive XCTest Unit Test Suites (`Tests/AgentStudyTests/`) | Full decoding tests for all 11 JSONs (`63/63` lessons, `#01–#63` cards, `13+` evo tips, manifest parity), persistence round-trip & corrupt-file recovery, interactive lab evaluator & A2A/Harness truth tables, Craft Vault filtering & bilingual search | M1, M5, M6 | `ORIGINAL_REQUEST.md:43`, Survey 2 |
| F15 | Apple Design Award 5-Dim Quality, Swift 6 / Size / DAG / Isolation & Unambiguous Chinese Copy Gates | `check_swift_sizes.py --strict-all` & `--diff` (target 150–400L, hard < 500L, `var body <= 80L`, 1 type/file), Swift 6 strict concurrency & `swiftui-pro` 11-dim static scan, explicit `init` on private-state Views, two-tier `#available(18/26)`, zero `UIKit`/`Lottie` leaks, Anti-AI-Slop (`>= 8/10`), Accessibility (`Reduce Motion`, `AX5`, `>= 44pt`, VoiceOver), zero-ambiguity Chinese copy audit | M1–M7, E2E-R3 | `ORIGINAL_REQUEST.md:22,40-44`, Survey 2, 3 |
| F16 | Opaque-Box P1–P2 E2E Suite, Tier 5 Adversarial Hardening & Clean Git Push | Independent 4-tier Python E2E verification suite (`verification/run_p1_p2_e2e.py` + `--self-test` mutants) publishing `TEST_READY.md`, 100% Tiers 1–4 pass, Tier 5 white-box adversarial hardening, Plan B `design/` preservation, zero `__pycache__`/temp files, commit & push to `origin/main` | E2E-R3, M7 | Project Pattern, `ORIGINAL_REQUEST.md:43-44` |

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| M1 | Core Data Schemas, Persistence, Services & DesignSystem (`sub_orch_r3_m1_core`) | `Models/`, `Services/`, `DesignSystem/`, `ProgressPersistenceTests.swift`, `PillarSpaceTokenTests.swift` | none | DONE (Gate 2 PASS 5/5, Auditor CLEAN; 15 files `<=333L`, `36/36` Swift files pass `check_swift_sizes.py`, 11/11 JSON Codable parity) |
| M2 | Act I Curriculum JSONs & Manifest/Flashcard Cleanup (`sub_orch_r3_m2_act1_json`) | `curriculum-manifest.json`, `flashcards.json`, `mcp.json`, `skills.json`, `a2a.json` (21 lessons, `#01–#21`) | none | DONE (Gate 2 PASS 5/5, Auditor CLEAN; 5/5 JSONs verified, 21 lessons `#01–#21`, 3 evo tips, 18 flashcards 8.8KB, 22+ noisy keywords cleaned) |
| M3 | Act II Curriculum JSONs (`sub_orch_r3_m3_act2_json`) | `agent-harness.json`, `multi-agent.json`, `frontier-topics.json` (21 lessons, `#22–#42`) | none | DONE (Gate 3 PASS 5/5, Auditor CLEAN; 3/3 JSONs verified, 21 lessons `#22–#42`, 2 evo tips, 63/63 cross-act uniqueness verified) |
| M4 | Act III Curriculum JSONs (`sub_orch_r3_m4_act3_json`) | `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json` (21 lessons, `#43–#63`) | none | DONE (Gate 2 PASS 5/5, Auditor CLEAN; 3/3 JSONs verified, 21 lessons `#43–#63`, 8/8 evo tips, blind-solved 21/21 QC & challenges) |
| E2E-R3 | Round 3 P1–P2 Opaque-Box E2E Suite (`sub_orch_r3_e2e`) | Update `TEST_INFRA.md`, build `verification/run_p1_p2_e2e.py` (Tiers 1–4 + `--self-test` mutants), publish Round 3 `TEST_READY.md` | none | DONE (Gate 3 PASS 5/5, Auditor CLEAN; 215 checks [T1:90, T2:89, T3:24, T4:12], 41/41 mutants `M01–M41` incl. `复盘台`, `TEST_READY.md` published) |
| M5 | P1 Core Learning Experience & Interactive Labs (`sub_orch_r3_m5_p1_ui`) | Compound milestone: `InteractiveLabs/` + `Features/PracticeLab/`, `Features/PathMap/`, `Features/MicroLesson/`, `InteractiveLabEngineTests.swift` | M1 | DONE (Integration Gate 2 PASS 5/5, Auditor CLEAN, ADA 9.3/10; 22 Swift files `<=387L`, `var body <=51L`, 0 medical terms, 58/58 `<=400L`) |
| M6 | P2 Craft Vault, Adaptive Shell Integration & Full XCTests (`sub_orch_r3_m6_vault_shell`) | `Features/CraftDeck/`, `App/` root shell wiring & P0 cleanup, `AllCurriculumDecodingTests.swift`, `CraftVaultSearchTests.swift` | M1, M2, M3, M4, M5 | DONE (Gate 3 PASS 5/5, Auditor CLEAN, ADA 9.44/10; 14 files + 2 P0 deletions, `65/65 <=400L`, `209/215` E2E PASS, Tier 3 `24/24`) |
| M7 | Final Milestone — E2E Pass, Tier-5 Hardening & Git Push (`sub_orch_r3_m7_final`) | Phase 1: 100% pass on Round 3 `TEST_READY.md` Tiers 1–4 + global `复盘台` sweep; Phase 2: Tier-5 white-box adversarial hardening + Whole-Project Forensic Audit; clean repo hygiene, commit & push to `origin/main` | M6, E2E-R3 | IN_PROGRESS (`d9f2e47c47074ec323669837685e5cc2`) |

## Interface Contracts

### 1. Canonical Unified World JSON Schema (`AgentStudy/Resources/Curriculum/<pillar>.json`)
Locked across M1 (`MicroLessonModels.swift`), M2–M4 (9 World JSONs), M5–M6 (UI/Tests), and E2E-R3 (Schema Validator):
```json
{
  "schemaVersion": 1,
  "pillar": "mcp",
  "worldNumber": 1,
  "worldTitle": "MCP 插排岛",
  "worldBadgeTitle": "插排防炸与反投毒鉴毒师",
  "lessons": [
    {
      "id": "ch-01-01",
      "pillar": "mcp",
      "code": "1.1",
      "slug": "mcp-1-1-triangle-sovereignty",
      "title": "<EXACT match to curriculum-manifest.json chapter.title>",
      "estimatedMinutes": 4,
      "tags": ["#协议抓包", "#架构选型"],
      "hookBlock": {
        "kickerMono": "MCP · LESSON 1.1",
        "sfSymbol": "powerplug.fill",
        "headline": "<Punchy unambiguous Chinese headline>",
        "body": "<40-120 char wild-yet-clear human hook>"
      },
      "conceptBlock": {
        "sectionTitle": "<Section heading>",
        "plainExplanation": "<Clear plain-language mental model with exact actors & protocol terms>",
        "humanViewLabel": "人类视角 UI",
        "humanViewSummary": "<What human sees in UI / product surface>",
        "modelViewLabel": "模型视角 JSON",
        "modelViewMono": "<Exact raw JSON/YAML/wire trace shown in SF Mono>",
        "keyPoints": ["<Point 1>", "<Point 2>", "<Point 3>"]
      },
      "quickCheck": {
        "prompt": "<20-second intuition quick check question>",
        "options": ["<Opt A>", "<Opt B>", "<Opt C>"],
        "correctIndex": 1,
        "explanation": "<1-2 sentence calm unambiguous explanation>"
      },
      "protocolDrawer": {
        "drawerTitle": "掀开引擎盖 · <Specific Protocol/RFC Topic>",
        "protocolLabel": "<e.g. JSON-RPC 2.0 · initialize>",
        "monoPayload": "<Multi-line protocol packet / code / trace>",
        "annotations": [
          { "marker": "01", "label": "<Short anchor>", "detail": "<Exact technical explanation>" }
        ]
      },
      "challenge": {
        "archetype": "packet_assembly | toxic_line_hunt | protocol_routing_stepper | guard_switch_replay | clinic_triage",
        "instruction": "<Actionable single-meaning Chinese instruction>",
        "items": [
          { "id": "item-1", "label": "<Tappable capsule / code line / switch / option>", "detail": "<Optional short helper or null>" }
        ],
        "correctItemIDs": ["item-1"],
        "requiresExactOrder": true,
        "successCelebration": "<Wild-human celebratory feedback>",
        "coaching": {
          "whatHit": "<① 刚才哪步踩雷了>",
          "prodBlast": "<② 放进生产环境会怎么炸>",
          "mantra": "<③ 一句话保命口诀>"
        }
      },
      "vaultCard": {
        "number": 1,
        "title": "<EXACT match to curriculum-manifest.json chapter.vaultCardTitle>",
        "oneLineMantra": "<Crisp single-sentence takeaway>",
        "plainSummary": "<Plain-language summary for [极简人话版]>",
        "protocolTemplate": "<Exact SF Mono snippet for [标准协议报文版]>",
        "productionChecklist": ["<Actionable check 1>", "<Actionable check 2>", "<Actionable check 3>"],
        "tags": ["#协议抓包"]
      },
      "evolutionTip": null,
      "fsrsSeed": {
        "cardId": "fsrs-01-01",
        "frontPrompt": "<Active recall question>",
        "backAnswer": "<Concise authoritative answer>",
        "protocolHint": "<Short monospace protocol anchor>",
        "initialIntervalsDays": [1, 3, 7, 21]
      }
    }
  ]
}
```
- When `evolutionTip` is non-null (REQUIRED on at least chapters `1.4`, `1.6`, `3.2`, `6.6`, `6.7`, `7.1`, `7.5`, `7.6`, `7.7`, `8.1`, `8.3`, `8.5`, `8.7`), it has exact keys: `badgeMono`, `title`, `legacyBehavior`, `modernStandard`, `migrationAction`.
- Canonical `tags` vocabulary (every lesson & vaultCard tag MUST come from these 9 tags): `#协议抓包`, `#安全防毒`, `#状态机铁律`, `#架构选型`, `#循环工程`, `#状态图排雷`, `#极简外骨骼`, `#推理缓存`, `#求职面试`.
- Canonical `worldTitle` for World 08 (`pi-deepseek-harness`): **`极简与推理外骨骼`** (matching `PillarID.shortTitle` and `curriculum-manifest.json`).

### 2. M1 (`Models/`, `Services/`, `DesignSystem/`) ↔ M5 & M6 (`InteractiveLabs/`, `Features/`, `App/`)
- **`CurriculumDataServing`** (`Sendable`):
  - `func loadManifest() async throws -> CurriculumManifest`
  - `func loadFlashcards() async throws -> [FlashcardItem]`
  - `func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument`
  - `func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson`
  - `func loadAllVaultCards() async throws -> [VaultCardCatalogEntry]`
  - `func search(query: String) async -> [CommandSearchResult]`
- **`ProgressPersistenceServing`** (`Sendable`):
  - `func loadProgress() async -> StudyProgressSnapshot`
  - `func saveProgress(_ snapshot: StudyProgressSnapshot) async throws`
- **`AppDestination`** (`Hashable, Sendable`):
  - `.worldOverview(PillarID)`, `.microLesson(ChapterIndexEntry)`, `.vaultCardDetail(Int)`, `.customizationStudio` (plus temporary `.chapterPreview(ChapterIndexEntry)` during M1–M5 transition, removed cleanly in M6).
- **`AppStateStore`** (`@MainActor @Observable final class`):
  - Backward-compatible default-argument `init(dataService:progressService:snapshotBridge:)`.
  - `subscript(pathFor tab: PrimaryTab) -> [AppDestination]` (eliminates `Binding(get:set:)` in shells).
  - Equality-guarded `selectTab(_:)`, `selectPillar(_:)`, `setPath(_:for:)`, `push(_:on:)`.
  - Truthful persisted properties: `completedChapterIDs`, `unlockedCardNumbers`, `favoriteCardNumbers`, `masteredCardNumbers`, `streakDays`, `freezeShields`, `lastStudyDayKey`, `vaultCards`.
  - Async mutations: `completeLesson(_:)`, `toggleFavorite(cardNumber:)`, `toggleMastery(cardNumber:)`, `loadLesson(for:)` — all persisting atomically & publishing `WidgetStudySnapshot` (`<= 16 KB`) to `AppGroupSnapshotBridge`.
- **`AvailabilityChromeModifiers`** (`DesignSystem/`):
  - `.adaptiveNavigationBarHidden()` (`#available(iOS 18.0, *)` `.toolbarVisibility(.hidden, for: .navigationBar)` / iOS 17 `.toolbar(.hidden, for: .navigationBar)`)
  - `.adaptiveBottomActionBar { ... }` (`#available(iOS 26.0, *)` `.safeAreaBar(edge: .bottom)` / iOS 17 `.safeAreaInset(edge: .bottom)`)
  - `.adaptiveFloatingChrome(cornerRadius:)` (`#available(iOS 26.0, *)` `.glassEffect(.regular, in: ...)` / iOS 17 `SurfaceCard` + `1pt BorderHairline`)

### 3. E2E-R3 (`verification/`) ↔ M7 (`sub_orch_r3_m7_final`)
- Round 3 P1–P2 E2E Runner Command: `PYTHONDONTWRITEBYTECODE=1 python3 -B /home/antigravity/agent_study/verification/run_p1_p2_e2e.py` (exit `0` when all Tiers 1–4 pass; supports `--root <dir>`, `--tier 1|2|3|4|all`, `--json`, `--self-test`).
- Completion Signal: `/home/antigravity/agent_study/TEST_READY.md` updated for **Round 3 (P1–P2)** only after `--self-test` passes 100% and E2E-R3's 5-agent Verification Wave passes strictly (including Forensic Auditor CLEAN).

### 4. Global User Copywriting Rename Contract (`2026-12-26T07:59:41Z` Directive)
- Eliminate **ALL** user-facing Chinese occurrences of `急症室`, `急诊室`, and `急诊` across `AgentStudy/`, `AgentStudyWidget/`, `AgentStudy/Resources/Curriculum/`, and `Tests/AgentStudyTests/` (leaving `design/` untouched per Plan B).
- Bottom 4 primary navigation tabs: **`星图` / `手账` / `沙盒` / `复盘`** (`PrimaryTab.reviewClinic.title = "复盘"`, `accessibilityLabel = "闪卡复盘台，间隔复习与故障复盘"`).
- Full module name: **`闪卡复盘台`**. Live Activity `StudyActivityWorkflow.emergencyClinic30s.compactTag = "复盘"`.
- Replace clinical/medical phrasing (`急诊开方`, `故障急诊`, `30 秒急诊`, `面试急诊室`) with unambiguous engineering copy (`故障复盘`, `排障复盘`, `30 秒闪卡复盘`, `手撕代码面试复盘台`, etc.). Enforced by Tier-2 hard gate & anti-vacuous mutant in `verification/run_p1_p2_e2e.py`.

---

# Stage 2 (P3–P4): Interactive Labs, Agent Paradigms, FSRS Review Desk & Career Arena

- **Baseline Commit**: `781ccdd3deaeabe9978a131f357094aa673acbf7` (Stage 1 P1–P2 `VICTORY CONFIRMED`; `221/221` P1–P2 E2E PASS; `65/65` Swift files `<= 500L`)
- **Execution Mode**: Flat Max Parallel Fan-Out — 4 disjoint Wave 1 Tracks → Wave 2 App Shell Integration → Single High-Intensity Verification Wave (2R + 2C + 1A) → Bundled Fix (if needed) → Clean Commit & Push.

## Stage 2 Milestones & Exclusive Write Ownership
| Track | Scope | Exclusive Write Paths | Status |
|---|---|---|---|
| **Track 1 (P3)** | 5+ Interactive Labs + **Agent 范式演练台** (`Swarm / Copilot / Autopilot / Orchestrator-Worker / Router`) + **30 秒故障复盘台** + Framework Drills + Single-Visual-Focus `PracticeArenaHostView` | `AgentStudy/InteractiveLabs/{AgentParadigmSimModels,AgentParadigmLabView,IncidentReplayModels,IncidentReplayLabView,PracticeLabScenarios}.swift`, `AgentStudy/InteractiveLabs/ProtocolSimModels.swift` (`<= 385L`), `AgentStudy/Features/PracticeLab/{PracticeArenaHostView,PracticeLabPickerSheetView}.swift` | DONE (Iter 2 Gate 5/5 PASS, Auditor CLEAN) |
| **Track 2 (P4)** | FSRS Engine (`1d→3d→7d→21d→60d`, `5+1` cap, shield) + Backward-Compatible Persistence + **闪卡复盘台 (`ReviewDesk`)** 3D Flip + Expanded `flashcards.json` (`28` cards, `13,988B <= 16.3 KB <= 20 KB`) | `AgentStudy/Models/{FSRSModels,StudyProgressSnapshot,AppStateStore}.swift` (`AppStateStore 365L <= 395L`), `AgentStudy/Services/FSRSSchedulerService.swift`, `AgentStudy/Features/ReviewDesk/{ReviewDeskStore,Flashcard3DStageView,ReviewDeskSettingsSheetView,ReviewDeskScreenView}.swift`, `AgentStudy/Resources/Curriculum/flashcards.json` | DONE (Iter 2 Gate 5/5 PASS, Auditor CLEAN) |
| **Track 3 (P4)** | **就业实战演武场 (`CareerArena`)** (`L0–L3` 9-Axis Canvas Radar, 5-Dim Framework/Paradigm Decision Tree, SCORE/STAR Debrief) + Non-Breaking Paradigm Enrichment (`Worlds 05/07/09`, manifest `keywords`, `docs/DESIGN_PLAN_ZH.md`) | `AgentStudy/Models/CareerArenaModels.swift`, `AgentStudy/Features/CareerArena/{CareerArenaStore,CompetencyRadarCanvasView,FrameworkDecisionTreeView,InterviewDebriefDrillView,CareerArenaScreenView}.swift`, `AgentStudy/Resources/Curriculum/{multi-agent,react-loop-langgraph,career-interview-arena,curriculum-manifest}.json`, `docs/DESIGN_PLAN_ZH.md` | DONE (Iter 2 Gate 5/5 PASS, Auditor CLEAN) |
| **Track 4 (QA)** | Lean 2-File P3–P4 Verification (`run_p3_p4_e2e.py` 243L + `p3_p4_checks.py` 444L, `< 450L` each) + 3 Substantive XCTests | `verification/{run_p3_p4_e2e,p3_p4_checks}.py`, `Tests/AgentStudyTests/{FSRSSchedulerTests,AgentParadigmLabTests,CareerArenaTests}.swift` | DONE (Iter 2 Gate 5/5 PASS, `247/247` E2E, `6/6` smoke, `11/11` mutants caught) |
| **Wave 2 (Int)** | Root Shell Wiring (`App/*`, `AppRoute.swift`, `PathMapScreenView.swift`), Retire `ReviewDeskPreviewView.swift`, Align `AllCurriculumDecodingTests.swift`, Bundled Fix Pass | `AgentStudy/Models/AppRoute.swift`, `AgentStudy/App/{CompactTabShellView,RegularSplitShellView,AppDestinationRouterView,CommandPaletteSheetView}.swift`, `AgentStudy/Features/PathMap/PathMapScreenView.swift`, DELETE `AgentStudy/App/ReviewDeskPreviewView.swift`, `Tests/AgentStudyTests/AllCurriculumDecodingTests.swift` | DONE (Iter 2 Gate 5/5 PASS, ADA `9.54/10`, Auditor CLEAN) |

## Stage 2 Locked Swift 6 Public API Contracts
1. **Track 1 (`InteractiveLabs/`)**:
   - `PracticeLabKind`: preserves `.toxicSchemaAuditor`, `.packetCapsuleAssembler`, `.a2aTaskLifecycle`, `.harnessTraceScrubber`; adds `.agentParadigmLab`, `.incidentReplayDesk` (`allCases.count == 6`).
   - `AgentParadigmKind: String, CaseIterable, Codable, Hashable, Identifiable, Sendable`: `.routerWorkflow`, `.copilot`, `.autopilot`, `.orchestratorWorker`, `.swarm` (`id`, `chineseTitle`, `shortTag`, `controlOwnerLabel`, `contextTransferMode`, `bestForSummary`, `primaryFailureMode`, `guardrails`, `sfSymbol`).
   - `AgentParadigmScenario`, `SwarmHandoffAudit`, `CopilotTurnAudit`, `AgentParadigmEngine: Sendable` (`scenarios`, `evaluateSelection(scenario:chosen:)`, `simulateSwarmHandoff(route:maxHops:preserveSummaryPayload:)`, `simulateCopilotTurn(humanEditedSharedState:initialStateVersion:isAutopilotMode:)`).
   - `ProductionFrameworkGuardEngine: Sendable` (`frameworkToxicScenarios`, `frameworkCapsuleScenarios`, `validateLangGraphInterruptReplay(hasSideEffectBeforeInterrupt:wrappedInTaskNode:)`, `validateDeepSeekToolReplay(includesPriorReasoningContent:hasWellFormedDSMLTags:)`).
   - `IncidentTicket`, `IncidentReplayEngine: Sendable` (`tickets` [8 tickets], `evaluate(ticket:selectedOptionID:)`).
2. **Track 2 (`Models/FSRSModels.swift`, `Services/FSRSSchedulerService.swift`, `Features/ReviewDesk/`)**:
   - `FSRSReviewRating: String, CaseIterable, Codable, Hashable, Identifiable, Sendable`: `.again10m`, `.good3d`, `.easy14d` (`id`, `title`, `subtitle`, `systemImage`).
   - `FSRSCardState: Codable, Hashable, Sendable` (`cardID`, `stabilityDays`, `intervalDays`, `repetitions`, `lapses`, `dueAt`, `lastReviewedAt`, `needsLessonReview`).
   - `DailyReviewLedger: Codable, Hashable, Sendable` (`dayKey`, `completedFlashcardIDs`, `completedDrillCount`, `maxDailyFlashcards = 5`, `maxDailyDrills = 1`, `remainingFlashcardQuota`, `remainingDrillQuota`, `isDailyGoalComplete`).
   - `FSRSShieldOutcome: Hashable, Sendable` (`preservedStreak`, `consumedShields`, `remainingShields`, `updatedStreakDays`).
   - `FSRSSchedulerService: Sendable` (`intervalLadderDays = [1, 3, 7, 21, 60]`, `init()`, `schedule(cardID:current:rating:now:)`, `buildDailyQueue(cards:states:ledger:now:calendar:)`, `dueCount(cards:states:now:)`, `evaluateShieldProtection(streakDays:lastStudyDayKey:freezeShields:weekendSnoozeEnabled:now:calendar:)`).
   - `StudyProgressSnapshot`: keeps `currentSchemaVersion = 1` and backward-compatible `decodeIfPresent` for `fsrsCardStates`, `dailyReviewLedger`, `weekendShieldSnooze`, `careerSelfAuditIDs`.
   - `AppStateStore` (`<= 395L`): adds `fsrsCardStates`, `dailyReviewLedger`, `weekendShieldSnooze`, `careerSelfAuditIDs`, `recordFSRSReview(cardID:rating:vaultCardNumber:reviewedAt:calendar:)`, `recordFaultDrillCompletion(completedAt:calendar:)`, `setWeekendShieldSnooze(_:)`, `toggleCareerSelfAudit(_:)`; preserves `makeWidgetSnapshot` fallback when `fsrsCardStates.isEmpty`.
   - `ReviewDeskStore` (`@MainActor @Observable public final class`), `ReviewDeskScreenView(appState:onLaunchFaultDrill:onOpenCareerArena:)`.
3. **Track 3 (`Models/CareerArenaModels.swift`, `Features/CareerArena/`)**:
   - `CareerReadinessLevel: String, CaseIterable, Codable, Hashable, Comparable, Sendable`: `.l0Explorer`, `.l1JuniorBuilder`, `.l2ProductionEngineer`, `.l3SystemArchitect` (`code`, `chineseTitle`, `roleSummary`, `nextMilestoneHint`).
   - `CareerAxisScore`, `CareerReadinessReport`, `CareerReadinessEngine: Sendable` (`evaluate(completedByPillar:masteredByPillar:totalLessonsPerPillar:selfAuditCompletedCount:selfAuditTotalCount:)` — 9 axes in `PillarID.allCases` order; `l3SystemArchitect` requires `overallScore >= 0.85` AND min axis `>= 0.55`).
   - `FrameworkDecisionInput`, `FrameworkRecommendation`, `FrameworkDecisionEngine: Sendable` (`recommend(for:)`).
   - `ScoreStarScenario`, `ScoreStarAuditResult`, `ScoreStarRubricEvaluator: Sendable` (`scenarios`, `evaluate(selectedCheckIDs:requiredCheckIDs:)`).
   - `CareerArenaStore` (`@MainActor @Observable public final class`), `CareerArenaScreenView(appState:onJumpToPillar:onOpenParadigmLab:)`.

## Stage 2 Non-Negotiable Hard Redlines
- **Single Visual Focus / Anti-Page-Clutter**: 1 Primary CTA per screen, collapsible lab/settings/rubric sheets, zero flat multi-dashboard dumps.
- **Swift 6 & Maintainability**: Every `.swift` file `<= 400L` (hard `<= 500L` incl. `Tests/`), `var body <= 80L`, explicit `public init` on private-state views, `@MainActor @Observable public final class`, ZERO `Date()` repo-wide (use `Date.now` / `Date(timeIntervalSince1970:)`), ZERO unguarded `.count(where:)`, ZERO `Timer.publish`/`Timer.scheduledTimer`/`.repeatForever`/`Task.sleep(nanoseconds:)`, `.rotation3DEffect` MUST check `accessibilityReduceMotion`, ZERO `AppStateStore` in `InteractiveLabs/`, ZERO cross-feature references (`Features:A -> Features:B`), ZERO `SwiftUI`/`UIKit` in `Models/` & `Services/`, ZERO `UIKit`/`Lottie` in `AgentStudyWidgetExtension`.
- **WCAG & Copy**: Terracotta foreground = `colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary`; ZERO `急诊`/`急诊室`/`急症`/`急症室`; ZERO `"mock"` string literals in Swift; ZERO `赋能`/`抓手`/`很遗憾`/`值得注意的是`/`释放潜能`/`闭环生态`; `flashcards.json <= 20_480B` (target `<= 16_384B`, 28 cards, valid manifest `(pillar, chapterCode)`, `fc-harness-loop == "4.4"`); exact `63` lessons (`#01–#63`, `9` canonical tags only, 1:1 manifest parity).

