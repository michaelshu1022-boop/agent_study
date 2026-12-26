# Project: agent_study (AgentStudy / 智能体研习社 — Round 2 Design, Skills & Verification Evolution)

## Architecture
- **Project Identity & Workspace Boundary**:
  - Project Name: `agent_study` (App product codename: **AgentStudy / 智能体研习社**)
  - Workspace Root: `/home/antigravity/agent_study`
  - **Round 2 Mode**: **DESIGN, SKILLS, EXTERNAL PROTOTYPES & VERIFICATION ONLY** — strictly **ZERO SwiftUI application source code** (`*.swift`, `*.xcodeproj`, `*.xcworkspace`, `Package.swift`), **ZERO GitHub repository creation**, **ZERO pushes/deployments/publishes**, and **ZERO modifications outside `/home/antigravity/agent_study`** (`haskell-learning`, `haskell-learning-iphone`, `agent-harness-learning`, `agent-orchestration-lab`, etc. remain untouched).
- **Round 2 Dual-Device & "一源双轨" (Single-Source Dual-Track) Platform Architecture**:
  - **Deployment Target Baseline**: Lowered from Round 1's `iOS 18.0+` to **`iOS 17.0 / iPadOS 17.0+`** (`TARGETED_DEVICE_FAMILY = "1,2"`, Swift 6 strict concurrency) to simultaneously support:
    1. **Older Device Target — iPad Pro 10.5-inch (2017)** (`A10X Fusion`, `4 GB RAM`, `2224×1668` @2x = `1112×834 pt` landscape / `834×1112 pt` portrait, 120Hz ProMotion, Touch ID Home Button / `0pt` bottom inset, Split View & Slide Over, NO Stage Manager, NO Dynamic Island, capped at **iPadOS 17.7.x**).
    2. **Modern Flagship Target — iPhone 17 (2025)** (`A19`, `8 GB RAM`, 6.3" OLED `2622×1206` @3x = `402×874 pt`, 1–120Hz ProMotion Always-On Display, Dynamic Island, Action Button, Camera Control, shipping **iOS 26**).
  - **Two-Tier Progressive `#available` Ladder**:
    - `iOS 17.0` baseline: `@Observable`, `NavigationStack`, `NavigationSplitView`, `TabView` + `.tabItem`, `SwiftData`, `TipKit`, `PhaseAnimator`, `KeyframeAnimator`, `.symbolEffect`, `.contentTransition(.numericText())`, `Color.resolve(in:)`, `@Entry` (Xcode 16+ back-deploys to iOS 13+), Interactive `WidgetKit` (`Button(intent:)`, `.invalidatableContent()`), `ActivityKit` Live Activities (iPhone Dynamic Island + Lock Screen; iPadOS 17.7 Lock Screen + unlocked alert banner).
    - `#available(iOS 18.0, *)`: `Tab`/`TabSection`/`.tabViewStyle(.sidebarAdaptable)`, `ControlWidget` (Action Button / Control Center), `MeshGradient`, `.navigationTransition(.zoom)`, `Image.widgetAccentedRenderingMode(_:)`, `.toolbarVisibility(_:for:)`.
    - `#available(iOS 26.0, *)`: `.glassEffect(_:in:)`, `GlassEffectContainer`, `.safeAreaBar()`, `ConcentricRectangle()`, `.tabBarMinimizeBehavior(.onScrollDown)`, `.font(.body.scaled(by:))`.
  - **Honest "一源双轨" (Single-Source Dual-Track) Custom UI & Motion Architecture**:
    - **Shared Source**: Extension-safe `SharedDesignTokens` + single vector master artwork.
    - **Track A — In-App Custom Page UI & Lottie (`LottieMotionKit`, main app ONLY)**: Single vetted third-party dependency `https://github.com/airbnb/lottie-spm.git` (`>= 4.6.1`, Apache-2.0, `.lottie` v2 pure vectors `<= 40–45 KB`, 0 embedded PNGs, `RenderingEngineOption.automatic` CoreAnimation-first, `ColorValueProvider` with `color.resolve(in:)` Light/Dark binding, `accessibilityReduceMotion` static keyframe fallback, A10X cache cap `<= 12`) powering custom page motion (`mastery_stamp`, `streak_flame`, `shield_crystallize`, `packet_flow`, `clinic_diagnosis`) + in-app **Widget & Dynamic Island Customizer / Live Preview Studio**.
    - **Track B — System Extensions (`AgentStudyWidget` + `AgentStudyLiveActivity`, ZERO Lottie / ZERO `UIViewRepresentable`)**: Pure SwiftUI custom cards + exported vector keyframe emblems + Apple-sanctioned motion (`<= 2s` data-update transitions, `AppIntent`/`LiveActivityIntent`, SpringBoard-driven `Text/ProgressView(timerInterval:)`, `.contentTransition(.numericText())`, `.symbolEffect`, `.invalidatableContent()`), strictly respecting Apple's `~30 MB` Jetsam RAM cap, `4 KB` (`<= 2.5 KB` safe target) ActivityKit payload cap, `<= 160 pt` Lock Screen height, `8h` active (`12h` max Lock Screen), and `40–70/day` timeline budget. Phone-only Dynamic Island (4 surfaces × 4 study workflows) gracefully degrades on iPad Pro 10.5" (iPadOS 17.7) to Lock Screen Live Activity + unlocked banner + **In-App Floating Live Study Pill**.
- **Deliverable Module Boundaries**:
  1. **Project-Local SwiftUI Skill Layer (`.agents/skills/`)**:
     - `swift-software-engineering`: Adapted locally from `michaelshu1022-boop/haskell-learning-iphone` (`b7ca60ee21068f68314ceae5898fa09bd0d05c1f`) and upgraded in Round 2 for `iOS 17.0 / iPadOS 17.0+` baseline, `SharedDesignTokens`, main-app-only `LottieMotionKit`, 9-pillar JSON curriculum layout, and `AgentStudyWidget` + `AgentStudyLiveActivity` constraints (`scripts/check_swift_sizes.py` preserved intact).
     - `swiftui-design-skill`: Installed unmodified from `https://github.com/Wholiver/swiftui-design-skill` @ `2c82638ebd3c801d9d2d12b5f2d6c20495939995` (v1.0.0, MIT).
     - `swiftui-pro`: Installed unmodified from `https://github.com/twostraws/SwiftUI-Agent-Skill` (`swiftui-pro/`) @ `f2920b63995263f57b3e198674e89a602efba6d2` (v2.0.0, MIT).
  2. **Master Chinese Design Plan Layer (`docs/`)**:
     - `docs/DESIGN_PLAN_ZH.md`: Complete Round 2 self-contained Chinese design blueprint covering dual-device compatibility (`iPad Pro 10.5" @ iPadOS 17.7` + `iPhone 17 @ iOS 26`), **9 Pillars × 7 = 63 finely split 3–5 min micro-chapters** (`World 01–06` preserved intact + `World 07` ReAct / Loop Engineering / LangGraph + `World 08` PiAgent / DeepSeek Harness + `World 09` Junior-to-Mid Agent Engineer Career & Interview Arena), Custom Page UI + Lottie Motion + Custom Widgets + Phone-Specific Dynamic Island specs, plain-language & slightly wild human tone guide (`>= 24` examples including Round 2 topics), and 3-skill governance mapping.
     - `docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md`: Deep-dive 3-skill governance, `SharedDesignTokens` + `LottieMotionKit` boundary spec, 6-conflict reconciliation matrix (updating Conflict #3 to `iOS 17.0+` and adding Conflict #6 for Lottie vs WidgetKit/Dynamic Island), and 12-file external prototype mapping.
  3. **Multi-Direction External UI/UX Reference Interactions Layer (`design/`)**:
     - Standalone 100% offline HTML5/CSS3/JS prototypes + vector SVG boards strictly outside application source: upgraded `design/index.html` (3-device switcher: `iPhone 17 · 402×874`, `iPhone 基准 · 393×852`, `iPad Pro 10.5" · 834×1112 · iPadOS 17.7`), `design/styles/tokens.css`, Round 1 `direction-a..d` HTML + SVG (preserved with updated `.site-nav`), AND new focused Round 2 showcase **`design/direction-e-widgets-island-lottie.html`** + **`design/assets/direction-e-board.svg`** covering Phone-Specific Dynamic Island (Compact / Minimal / Expanded / Lock Screen+StandBy + iPadOS 17.7 fallback), Custom Home & Lock Screen Widgets (6 families + custom skins + iOS 18+ Tinted toggle), and Custom Page UI / Lottie Motion Choreographer.
  4. **Opaque-Box E2E Verification Layer (`verification/`, `TEST_INFRA.md`, `TEST_READY.md`)**:
     - Pure Python 3 stdlib + `node --check` 4-tier E2E suite verifying ALL Round 1 + Round 2 deliverables (`F1–F28`, `N1–N9`) plus expanded `--self-test` adversarial mutants (`M01–M60+`), followed by Final Milestone Tiers 1–4 pass and Tier 5 Challenger adversarial hardening.

## Code Layout
```text
/home/antigravity/agent_study/
├── PROJECT.md                                        # Owner: Project Orchestrator
├── TEST_INFRA.md                                     # Owner: E2E Testing Orchestrator (E2E-R2)
├── TEST_READY.md                                     # Owner: E2E Testing Orchestrator (E2E-R2)
├── .agents/
│   ├── skills/
│   │   ├── swift-software-engineering/               # Exclusive Write Owner: M1-R2 (sub_orch_r2_m1_skills)
│   │   │   ├── SKILL.md                              # Updated for iOS 17.0+, SharedDesignTokens, LottieMotionKit, 9-pillar JSON
│   │   │   ├── references/
│   │   │   │   └── module-boundaries.md              # Updated DAG, #available(iOS 18/26) ladder, WidgetKit/Dynamic Island/Lottie bounds
│   │   │   └── scripts/
│   │   │       └── check_swift_sizes.py              # Preserved intact (verified clean)
│   │   ├── swiftui-design-skill/                     # READ-ONLY upstream pin (2c82638ebd3c801d9d2d12b5f2d6c20495939995)
│   │   └── swiftui-pro/                              # READ-ONLY upstream pin (f2920b63995263f57b3e198674e89a602efba6d2)
│   └── teamwork/                                     # Agent coordination metadata ONLY (never deliverables/tests)
│       ├── ORIGINAL_REQUEST.md
│       └── <agent_state_folders>/
├── docs/                                             # Exclusive Write Owner: M2-R2 (sub_orch_r2_m2_docs)
│   ├── DESIGN_PLAN_ZH.md                             # Self-contained Round 2 Master Chinese Design Plan (9 Pillars × 7 = 63 lessons)
│   └── SKILL_GOVERNANCE_AND_TOKENS_ZH.md             # Deep-dive Round 2 Governance, iOS 17–26 Matrix, Lottie & WidgetKit/Dynamic Island Spec
├── design/                                           # Exclusive Write Owner: M3-R2 (sub_orch_r2_m3_design) — OUTSIDE app source
│   ├── index.html                                    # Upgraded 5-direction hub + 3-device switcher (iPhone 17 / 393×852 / iPad Pro 10.5")
│   ├── styles/
│   │   └── tokens.css                                # Shared Duolingo × Craft Light/Dark CSS design tokens
│   ├── direction-a-craft-notebook.html               # Direction A (preserved + nav updated to link Direction E)
│   ├── direction-b-duolingo-quest.html               # Direction B (preserved + nav updated to link Direction E)
│   ├── direction-c-bento-harness-lab.html            # Direction C (preserved + nav updated to link Direction E)
│   ├── direction-d-flash-clinic.html                 # Direction D (preserved + nav updated to link Direction E)
│   ├── direction-e-widgets-island-lottie.html        # NEW Round 2 Direction E: Custom Widgets + Phone-Specific Dynamic Island + Lottie Studio
│   └── assets/
│       ├── direction-a-board.svg                     # Direction A static SVG board (preserved)
│       ├── direction-b-board.svg                     # Direction B static SVG board (preserved)
│       ├── direction-c-board.svg                     # Direction C static SVG board (preserved)
│       ├── direction-d-board.svg                     # Direction D static SVG board (preserved)
│       └── direction-e-board.svg                     # NEW Round 2 Direction E static SVG board (Dynamic Island + Widgets + Lottie Dual-Track)
└── verification/                                     # Exclusive Write Owner: E2E-R2 (sub_orch_r2_e2e_testing)
    └── run_e2e_suite.py (+ modular checker files)    # Upgraded opaque-box E2E verifier covering F1–F28, Tiers 1–4, & --self-test mutants
```
*(Note: In M4-R2 Final Milestone, the M4-R2 Worker is granted cross-module fix ownership across `.agents/skills/swift-software-engineering/`, `docs/`, `design/`, and `verification/` only after M1-R2, M2-R2, M3-R2, and E2E-R2 complete.)*

## Feature Inventory
Every Round 1 and Round 2 Survey feature is assigned a milestone (zero unassigned features).

| # | Feature | Description | Milestone | Source |
|---|---------|-------------|-----------|--------|
| F1 | Workspace Isolation & Negative Constraints Guard | Operate exclusively inside `/home/antigravity/agent_study`; zero `.swift`/Xcode/SwiftPM app source code; zero modifications to external projects; zero GitHub repo creation, git remotes, pushes, or deployments; zero non-metadata files in `.agents/teamwork/`; zero `AGENTS.md`/`GEMINI.md` | M1-R2, M2-R2, M3-R2, M4-R2 | Round 1 & Round 2 `ORIGINAL_REQUEST.md` |
| F2 | Skill #1: Adapted `swift-software-engineering` (Round 2 iOS 17+ & Dual-Track Upgrade) | Maintain local adaptation of `michaelshu1022-boop/haskell-learning-iphone` (`b7ca60ee21068f68314ceae5898fa09bd0d05c1f`); upgrade `SKILL.md` (<500L, catalog <=3500 chars) & `references/module-boundaries.md` to `iOS 17.0 / iPadOS 17.0+` baseline (iPad Pro 10.5" @ iPadOS 17.7 + iPhone 17 @ iOS 26), two-tier `#available(iOS 18/26)` ladder, extension-safe `SharedDesignTokens`, main-app-only `LottieMotionKit` (`airbnb/lottie-spm` 4.6.1, banned in `AgentStudyWidget`), 9-pillar JSON layout, and `AgentStudyWidget` + `AgentStudyLiveActivity` bounds; keep `scripts/check_swift_sizes.py` intact | M1-R2 | R2 Survey 1 & 2 |
| F3 | Skill #2: `swiftui-design-skill` Upstream Integrity | Preserve unmodified upstream `https://github.com/Wholiver/swiftui-design-skill` @ `2c82638ebd3c801d9d2d12b5f2d6c20495939995` (reconciled via `SKILL_GOVERNANCE_AND_TOKENS_ZH.md`) | M1-R2 (verify), M4-R2 | R1 + R2 Survey 1 |
| F4 | Skill #3: `swiftui-pro` Upstream Integrity | Preserve unmodified upstream `https://github.com/twostraws/SwiftUI-Agent-Skill` (`swiftui-pro/`) @ `f2920b63995263f57b3e198674e89a602efba6d2` (reconciled via `swift-software-engineering` + `SKILL_GOVERNANCE_AND_TOKENS_ZH.md` per `SKILL.md:38`) | M1-R2 (verify), M4-R2 | R1 + R2 Survey 1 & 2 |
| F5 | Chinese Design Plan — Product Goal, Positioning & Career-Calibrated Audience | Preserve Round 1 vision & personas + explicitly integrate **Junior-to-Mid Agent Development Engineer (初中级 Agent 开发工程师)** learner outcome & dual-device (`iPad Pro 10.5"` + `iPhone 17`) positioning | M2-R2 | R1 + R2 Survey 1 & 3 |
| F6 | Chinese Design Plan — Duolingo × Craft Loop & 9-World Micro-Lesson Sizing | Preserve 3–5 min micro-lesson anatomy, Craft blocks, progressive disclosure drawers, and Vault cards, expanded cleanly to **9 Worlds × 7 = 63 atomic micro-chapters (`#01–#63`, ~255 min)** | M2-R2 | R1 + R2 Survey 3 |
| F7 | Curriculum Pillar 1 (`World 01`) — MCP (7 Micro-Chapters, `1.1–1.7`) | Preserved 100% intact from Round 1 | M2-R2 (preserve) | R1 |
| F8 | Curriculum Pillar 2 (`World 02`) — Agent Skills (7 Micro-Chapters, `2.1–2.7`) | Preserved 100% intact from Round 1 | M2-R2 (preserve) | R1 |
| F9 | Curriculum Pillar 3 (`World 03`) — A2A Protocol (7 Micro-Chapters, `3.1–3.7`) | Preserved 100% intact from Round 1 | M2-R2 (preserve) | R1 |
| F10 | Curriculum Pillar 4 (`World 04`) — Agent Harness (7 Micro-Chapters, `4.1–4.7`) | Preserved 100% intact in document position `3.4` (before `3.7–3.9`) | M2-R2 (preserve) | R1 + R2 Survey 1 |
| F11 | Curriculum Pillar 5 (`World 05`) — Multi-Agent Collaboration (7 Micro-Chapters, `5.1–5.7`) | Preserved 100% intact from Round 1 | M2-R2 (preserve) | R1 |
| F12 | Curriculum Pillar 6 (`World 06`) — Frontier Agent Topics (7 Micro-Chapters, `6.1–6.7`) | Preserved 100% intact from Round 1 | M2-R2 (preserve) | R1 |
| F13 | Practice, Instant Feedback, Progress & FSRS Spaced Review | Preserved + expanded mastery radar & FSRS flashcards covering new frameworks (`ReAct`, `LangGraph`, `Loop Engineering`, `PiAgent`, `DeepSeek Harness`, Career Drills) | M2-R2 | R1 + R2 Survey 3 |
| F14 | Visual & Interaction System + Plain-Language "Wild & Human" Tone Guide | Preserved calibrated Light/Dark tokens (`#F7F5F0`, `#161618`, `#D95D39`, `#E87452`) + expanded verbatim Chinese wild-human copy examples (`>= 24`, including ReAct/LangGraph/Loop/PiAgent/DeepSeek/Career examples) | M2-R2 | R1 + R2 Survey 3 |
| F15 | Three-Skill Governance & Conflict Reconciliation (`DESIGN_PLAN_ZH.md` & `SKILL_GOVERNANCE_AND_TOKENS_ZH.md`) | Updated Conflict #3 (`iOS 17.0 / iPadOS 17.0+` + `#available(iOS 18/26)` ladder) + new Conflict #6 (`lottie-ios` governed main-app-only exception vs zero-Lottie WidgetKit/Dynamic Island boundary) + 9-pillar / 12-design-file mapping | M2-R2 | R2 Survey 1 & 2 |
| F16 | Reference UI Direction Hub (`design/index.html`) & Shared Tokens (`design/styles/tokens.css`) | Preserved shared tokens; upgraded `index.html` with 5-direction navigation/tabs/overview/rubric + **3-device viewport switcher (`iPhone 17 · 402×874`, `iPhone 基准 · 393×852`, `iPad Pro 10.5" · 834×1112 · iPadOS 17.7` with Touch ID bezel & no Dynamic Island)** | M3-R2 | R2 Survey 1 & 2 |
| F17 | Reference UI Direction A (`direction-a-craft-notebook.html` + SVG) | Preserved 100% intact + `.site-nav` updated to link Direction E | M3-R2 | R1 + R2 Survey 1 |
| F18 | Reference UI Direction B (`direction-b-duolingo-quest.html` + SVG) | Preserved 100% intact + `.site-nav` updated to link Direction E | M3-R2 | R1 + R2 Survey 1 |
| F19 | Reference UI Direction C (`direction-c-bento-harness-lab.html` + SVG) | Preserved 100% intact + `.site-nav` updated to link Direction E | M3-R2 | R1 + R2 Survey 1 |
| F20 | Reference UI Direction D (`direction-d-flash-clinic.html` + SVG) | Preserved 100% intact + `.site-nav` updated to link Direction E | M3-R2 | R1 + R2 Survey 1 |
| F21 | End-to-End Requirement Verification & Adversarial Hardening | Pass 100% of Round 2 opaque-box E2E tests (Tiers 1–4) + expanded `--self-test` mutants + Tier 5 Challenger adversarial hardening + whole-project Forensic Audit | E2E-R2, M4-R2 | Project Pattern |
| F22 | Dual-Device OS Compatibility Spec (`iPad Pro 10.5" @ iPadOS 17.7` + `iPhone 17 @ iOS 26`) | Detailed hardware/OS matrix, `iOS 17.0` deployment target, iOS 17/18/26 SwiftUI API availability table, A10X 4GB RAM & Split View `.compact` state-hoisting resilience, Touch ID vs Face ID safe areas, and iPhone 17 ProMotion/Always-On/Action Button enhancements | M1-R2, M2-R2 | R2 Survey 2 |
| F23 | Honest "一源双轨" Custom Page UI, Lottie Motion, Custom Widgets & Phone-Specific Dynamic Island Spec | Complete spec in `DESIGN_PLAN_ZH.md` & `SKILL_GOVERNANCE_AND_TOKENS_ZH.md`: Track A `LottieMotionKit` (`airbnb/lottie-spm` 4.6.1, `.lottie <= 40–45KB`, CoreAnimation-first, `color.resolve(in:)`, `Reduce Motion` fallback, 5 core assets + Customizer Studio); Track B `AgentStudyWidget` (6 families + `AppIntent` + iOS 18+ Tinted/StandBy) & `AgentStudyLiveActivity` (4 Dynamic Island surfaces × 4 study workflows, `~30 MB` RAM cap, `<= 2.5KB`/`4KB` payload, `<= 2s` transitions, zero Lottie in extensions, iPadOS 17.7 Lock Screen + In-App Floating Study Pill degradation) | M1-R2, M2-R2 | R2 Survey 2 |
| F24 | Curriculum Pillar 7 (`World 07 · 循环与图引擎岛`, `3.7`, 7 Micro-Chapters `7.1–7.7`) | Finely split `3–5 min` lessons covering **ReAct** (`Thought->Action->Observation`, stop-sequence hallucination trap, ReWOO/Plan-and-Execute/Reflexion), **Loop Engineering** (4 stop contracts, doom-loop breaker, Manus KV-cache prefix stability, Ralph Wiggum fresh-context outer loop), and **LangGraph v1.x** (`StateGraph`, `add_messages`/`Overwrite`/`RemoveMessage`, `create_agent` vs `StateGraph`, `PostgresSaver` time-travel, `interrupt()` replay hazard + `Command(resume=...)`, `Send`, 7 stream modes, Functional API, v1.1 `recursion_limit=10007` trap) | M2-R2 | R2 Survey 3 |
| F25 | Curriculum Pillar 8 (`World 08 · 极简与推理外骨骼岛`, `3.8`, 7 Micro-Chapters `8.1–8.7`) | Finely split `3–5 min` lessons covering **PiAgent** (`badlogic/pi-mono`→`earendil-works/pi` 1.0, `<1000`-token 4-tool core `read`/`write`/`edit`/`bash`, modular stack & `Pi Durable`, JSONL `/tree` branching, in-process TypeScript Extensions & Codemode MCP, OpenClaw SDK embedding & multi-tenant security caveats, Pi vs LangGraph tradeoff) and **DeepSeek Harness** (V3.2→V4 `reasoning_content` HTTP 400 lifecycle rule, Context Caching on Disk + Sliding Window prefix-unit rule + `defer_loading`, `strict: true` schema limits, DSML raw-leakage fallback repair, 1,800+ synthetic training harnesses) | M2-R2 | R2 Survey 3 |
| F26 | Curriculum Pillar 9 (`World 09 · 就业实战演武场`, `3.9`, 7 Micro-Chapters `9.1–9.7`) | Calibrated to **Junior-to-Mid Agent Development Engineer (初中级 Agent 开发人员, 0–3 yr)**: L0–L3 Capability Radar, 5-Way Framework Decision Tree, Production Observability & Token/Cache Cost Accounting, Golden Dataset + Deterministic/LLM-as-Judge Evals, 3 Progressive Resume-Ready Capstones (Zero-Framework Debugger / LangGraph HITL Ops Agent / Pi SDK Extensible Harness), 4 Junior-to-Mid Live Coding Drills, and SCORE + STAR Interview Arena | M2-R2 | R2 Survey 3 |
| F27 | Reference UI Direction E — Custom Widgets, Phone-Specific Dynamic Island & Lottie Motion Studio (`design/direction-e-widgets-island-lottie.html` + `design/assets/direction-e-board.svg`) | Focused Round 2 interactive offline mockup + crisp vector SVG board showcasing: (1) iPhone 17 Dynamic Island interactive switcher (**Compact Leading/Trailing**, **Minimal**, **Expanded**, **Lock Screen & StandBy**) across all 4 study workflows (`microLessonPomodoro`, `emergencyClinic30s`, `traceDebugRunner` [ReAct/LangGraph/PiAgent/DeepSeek], `dailyStreakRescue`) + side-by-side **iPad Pro 10.5" (iPadOS 17.7) Graceful Degradation** view (Lock Screen card + In-App Floating Study Pill); (2) **Custom Home & Lock Screen Widgets Gallery** (Small/Medium/Large/Circular/Rectangular/Inline) with interactive card flip, skin customizer, and iOS 18+ Tinted/Accented preview toggle; (3) **Custom Page UI & Lottie Motion Choreographer** with play/pause, timeline scrubber, speed control, `Reduce Motion` static-frame fallback toggle, and live "一源双轨" Lottie vs WidgetKit budget inspector | M3-R2 | R2 Survey 1 & 2 |
| F28 | Round 2 E2E Suite & Anti-Vacuous Mutant Expansion (`verification/`, `TEST_INFRA.md`, `TEST_READY.md`) | Upgrade `TEST_INFRA.md` and `verification/` to assert F1–F27 across Tiers 1–4 without regressing Round 1 checks, add Round 2 self-test fixtures and `>= 14` new adversarial mutants (`M47–M60+`), verify 100% self-test pass, and publish `TEST_READY.md` | E2E-R2 | R2 Survey 1, 2 & 3 |

## Milestones
| # | Name | Scope | Dependencies | Status |
|---|------|-------|-------------|--------|
| M1-R2 | Round 2 Skill Adaptation (`sub_orch_r2_m1_skills`) | Update `.agents/skills/swift-software-engineering/{SKILL.md,references/module-boundaries.md}` for `iOS 17.0+`, `SharedDesignTokens`, `LottieMotionKit`, `AgentStudyWidget` + `AgentStudyLiveActivity`, and 9-pillar curriculum JSON layout; verify `swiftui-design-skill` & `swiftui-pro` untouched and `check_swift_sizes.py` green | none | DONE (Iter 2 5/5 Gate PASS, Auditor CLEAN; `SKILL.md` 137L, `module-boundaries.md` 588L, catalog 1,188/3,500 chars, 30/30 upstream SHA-256 untouched, 44/44 `check_swift_sizes.py` probes PASS) |
| M2-R2 | Round 2 Master Chinese Design Plan & Governance (`sub_orch_r2_m2_docs`) | Update `docs/DESIGN_PLAN_ZH.md` and `docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md` for `iPad Pro 10.5" (iPadOS 17.7)` + `iPhone 17 (iOS 26)`, honest "一源双轨" Custom Page UI / Lottie / Widgets / Dynamic Island specs, 9 Pillars × 7 = 63 micro-chapters (`ReAct`, `LangGraph`, `Loop Engineering`, `PiAgent`, `DeepSeek Harness`, Junior-to-Mid Career Track), tone examples, and 12-file prototype map | none | DONE (Iter 2 5/5 Gate PASS, Auditor CLEAN; `DESIGN_PLAN_ZH.md` 1,463L/328KB, `SKILL_GOVERNANCE_AND_TOKENS_ZH.md` 504L/71KB, 9 Pillars × 7 = 63 lessons, 34 tone examples, 363/363 E2E PASS) |
| M3-R2 | Round 2 External UI/UX Prototypes — Widgets, Dynamic Island & Lottie (`sub_orch_r2_m3_design`) | Author `design/direction-e-widgets-island-lottie.html` and `design/assets/direction-e-board.svg`; upgrade `design/index.html` (Direction E integration + 3-device switcher preserving `393×852` alongside `iPhone 17 402×874` and `iPad Pro 10.5" 834×1112 iPadOS 17.7`); update `.site-nav` across `direction-a..d` | none | DONE (Iter 3 5/5 Gate PASS, Auditor CLEAN; 12 files in `design/`, `direction-e-widgets-island-lottie.html` 120.8KB, `direction-e-board.svg` 24.3KB, 150/150 Playwright matrix & 2,176/2,176 WCAG AA PASS, 363/363 E2E PASS) |
| E2E-R2 | Round 2 Opaque-Box E2E Suite (`sub_orch_r2_e2e_testing`) | Update `TEST_INFRA.md` and `verification/` (`run_e2e_suite.py` + modules) covering F1–F28 & N1–N9 across Tiers 1–4, add Round 2 `--self-test` fixtures & mutants (`M47–M60+`), verify `--self-test` 100% pass, and publish `TEST_READY.md` | none | DONE (Iter 5 5/5 Gate PASS, Auditor CLEAN; 363 checks [T1:158, T2:158, T3:36, T4:11], 76/76 mutants `M01–M76`, 32 stdlib `.py` `<450L`, 363/363 live pass, `TEST_READY.md` published) |
| M4-R2 | Final Integration, E2E Pass & Tier-5 Hardening (`sub_orch_r2_m4_final`) | Phase 1: Pass 100% of `TEST_READY.md` E2E tests sequentially across Tiers 1–4 on live `/home/antigravity/agent_study`; Phase 2: Dedicated Tier-5 Challenger adversarial hardening + whole-project Forensic Audit | M1-R2, M2-R2, M3-R2, E2E-R2 | DONE (Unanimous 5/5 Post-Option-B Gate PASS, Whole-Project Forensic Auditor CLEAN; 7 real Tier-5 defects fixed; 363/363 live E2E PASS, 79/79 mutants `M01–M79` CAUGHT, 160/160 Lock Screen geometry & 5,344/5,344 WCAG 2.2 AA PASS, 12 core + 8 Option B `design/` assets 100% preserved) |

## Interface Contracts

### M1-R2 (`.agents/skills/`) ↔ M2-R2 (`docs/`) & E2E-R2 (`verification/`)
- Exact skill directory paths and required frontmatter `name` fields:
  1. `/home/antigravity/agent_study/.agents/skills/swift-software-engineering/SKILL.md` (`name: swift-software-engineering`, `< 500` lines; combined 3-skill catalog `name+description <= 3500` chars).
     - Deployment target contract: **`iOS 17.0+ / iPadOS 17.0+`** (`IPHONEOS_DEPLOYMENT_TARGET = 17.0`, `TARGETED_DEVICE_FAMILY = "1,2"`, Swift 6 strict concurrency), explicitly naming **iPad Pro 10.5" (iPadOS 17.7)** and **iPhone 17 (iOS 26)**, with `#available(iOS 18.0, *)` (`Tab`, `ControlWidget`, `MeshGradient`, `.navigationTransition(.zoom)`, `Image.widgetAccentedRenderingMode`, `.toolbarVisibility`) and `#available(iOS 26.0, *)` (`.glassEffect`, `.safeAreaBar`, `ConcentricRectangle`) gates.
     - Module DAG contract:
       - `App --> Features/<Domain> --> { DesignSystem, LottieMotionKit, InteractiveLabs, Services, Models }`
       - `DesignSystem --> { SharedDesignTokens, Models }`
       - `LottieMotionKit --> { Lottie (airbnb/lottie-spm >= 4.6.1), SharedDesignTokens }` *(MAIN APP ONLY — BANNED in `AgentStudyWidget`!)*
       - `InteractiveLabs --> { DesignSystem, LottieMotionKit, Models }`
       - `Services --> Models`
       - `AgentStudyWidget --> { SharedDesignTokens, StudySessionAttributes.swift, WidgetSnapshotModels.swift, WidgetAppIntents.swift, Resources/Curriculum/flashcards.json }` *(ZERO Lottie, ZERO UIKit, `~30 MB` RAM cap, `<= 2.5 KB` / `4 KB` ActivityKit payload cap)*
     - Curriculum JSON layout contract: 11 JSON files under `Resources/Curriculum/` (`curriculum-manifest.json`, `mcp.json`, `skills.json`, `a2a.json`, `agent-harness.json`, `multi-agent.json`, `frontier-topics.json`, `react-loop-langgraph.json`, `pi-deepseek-harness.json`, `career-interview-arena.json`, `flashcards.json`).
     - CLI contract: `scripts/check_swift_sizes.py` untouched, exits `0` on design-only root and `--diff`, enforces `500/650/800` limits on temporary `.swift` fixtures.
  2. `/home/antigravity/agent_study/.agents/skills/swiftui-design-skill/` — READ-ONLY upstream pin (`2c82638ebd3c801d9d2d12b5f2d6c20495939995`).
  3. `/home/antigravity/agent_study/.agents/skills/swiftui-pro/` — READ-ONLY upstream pin (`f2920b63995263f57b3e198674e89a602efba6d2`).
- Forbidden inside `.agents/skills/`: nested `.git`, `AGENTS.md`, `GEMINI.md`, or `.swift` source files.

### M2-R2 (`docs/`) ↔ M3-R2 (`design/`) & E2E-R2 (`verification/`)
- Primary design document: `/home/antigravity/agent_study/docs/DESIGN_PLAN_ZH.md` (UTF-8 Chinese Markdown, self-contained).
- Companion governance document: `/home/antigravity/agent_study/docs/SKILL_GOVERNANCE_AND_TOKENS_ZH.md`.
- Curriculum numbering & ordering contract (CRITICAL for non-regression with `analyzers_docs.py`):
  - Preserve `3.1` (`World 01` MCP, `1.1–1.7`) through `3.6` (`World 06` Frontier, `6.1–6.7`) in exact monotonic order (`3.4` stays `World 04 · Harness`).
  - Append **after `3.6`**:
    - `3.7` **`World 07 · 循环与图引擎岛`** (`7.1–7.7`, `#43–#49`): ReAct, Loop Engineering, LangGraph v1.x.
    - `3.8` **`World 08 · 极简与推理外骨骼岛`** (`8.1–8.7`, `#50–#56`): PiAgent (`pi-mono` / `earendil-works/pi` 1.0), DeepSeek Harness (V3.2→V4 `reasoning_content`, Disk KV Cache, `defer_loading`, `strict`, DSML).
    - `3.9` **`World 09 · 就业实战演武场`** (`9.1–9.7`, `#57–#63`): Junior-to-Mid Agent Development Engineer (初中级 Agent 开发工程师) career matrix (`L0–L3`), 5-way framework decision tree, observability/evals, 3 capstones, 4 live coding drills, SCORE+STAR interview arena.
  - Total: **9 Pillars × 7 = 63 atomic micro-chapters** (`3–5 min` each, 63 Craft Vault Cards `#01–#63`).
- Exact file-reference contract: `DESIGN_PLAN_ZH.md` MUST explicitly reference all 3 skill paths under `/home/antigravity/agent_study/.agents/skills/...` AND all **12 files** under `/home/antigravity/agent_study/design/...` (`index.html`, `styles/tokens.css`, `direction-a..e` HTML, `assets/direction-a..e-board.svg`).
- Shared brand & design token contract (unchanged from Round 1):
  - Light canvas `#F7F5F0` / Dark canvas `#161618` (NEVER `#000000`), Light card `#FFFFFF` / Dark card `#1F1F24`, Inset well `#EFECE6` / `#2A2A32`.
  - Primary accent: Signal Terracotta `#D95D39` (Light) / `#E87452` (Dark) — NEVER purple-blue neon gradients.
  - Semantic feedback: Verified `#1F7A5C` / `#3CC495`, Warning `#B86E00` / `#F0A432`, Fault `#C93B3B` / `#F26B6B`.
  - Typography: New York serif + SF Pro / PingFang SC + SF Mono (NEVER `Inter` or `Roboto`).

### M3-R2 (`design/`) ↔ E2E-R2 (`verification/`)
- Exact required **12 files** under `/home/antigravity/agent_study/design/`:
  - `/home/antigravity/agent_study/design/index.html`
  - `/home/antigravity/agent_study/design/styles/tokens.css`
  - `/home/antigravity/agent_study/design/direction-a-craft-notebook.html` + `assets/direction-a-board.svg`
  - `/home/antigravity/agent_study/design/direction-b-duolingo-quest.html` + `assets/direction-b-board.svg`
  - `/home/antigravity/agent_study/design/direction-c-bento-harness-lab.html` + `assets/direction-c-board.svg`
  - `/home/antigravity/agent_study/design/direction-d-flash-clinic.html` + `assets/direction-d-board.svg`
  - `/home/antigravity/agent_study/design/direction-e-widgets-island-lottie.html` + `assets/direction-e-board.svg` *(NEW Round 2)*
- `design/index.html` viewport preset contract: MUST support **`iPhone 17` (`402×874`)**, **`iPhone 基准` (`393×852`, preserved for Round 1 parity)**, and **`iPad Pro 10.5"` (`834×1112` · iPadOS 17.7, Touch ID classic bezel, NO Dynamic Island)**, and link all 5 directions (`a..e`) + all 5 SVG boards (`a..e`) cleanly.
- Every HTML mockup (`index.html`, `direction-a..e`) MUST be 100% offline self-contained, zero external HTTP/HTTPS assets, zero `#000000`, zero `Inter`/`Roboto`, zero `<div onclick`/`<span onclick`, valid JS syntax (`node --check`), valid SVG XML, Light/Dark theme sync (`data-theme` + `postMessage`), `:focus-visible`, `@media (prefers-reduced-motion: reduce)`, and `aria-live="polite"`.

### E2E-R2 (`verification/`) ↔ M4-R2 (`m4_final`)
- Test Runner Command: `python3 /home/antigravity/agent_study/verification/run_e2e_suite.py` (exit `0` when all Tiers 1–4 pass; supports `--root <dir>`, `--tier 1|2|3|4|all`, `--json`, `--self-test`).
- Completion Signal: `/home/antigravity/agent_study/TEST_READY.md` created only after `run_e2e_suite.py --self-test` passes 100% (including all Round 1 + Round 2 mutants `M01–M60+`) and the E2E-R2 Verification Wave (2 Reviewers + 2 Challengers + 1 Forensic Auditor) passes strictly.
