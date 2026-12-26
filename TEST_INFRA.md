# E2E Test Infrastructure & 4-Tier Verification Plan (`TEST_INFRA.md` — Round 1 + Round 2)

## 1. Overview & Purpose
This document defines the requirement-driven, opaque-box End-to-End (E2E) verification architecture for **`agent_study` (`AgentStudy / 智能体研习社` — Round 1 + Round 2 Design, Skills, External Prototypes & Verification)**.

Because both Round 1 and Round 2 are strictly **Design, Skill Adaptation, External Prototypes & Verification Only** (zero SwiftUI `.swift` app implementation, zero Xcode/SwiftPM targets, zero GitHub repo creation, zero push/deploy), the E2E suite verifies the workspace as an opaque black-box product delivery against:
1. `/home/antigravity/agent_study/.agents/teamwork/ORIGINAL_REQUEST.md` (Initial Round 1 request `P1–P16` & `N1–N9` plus Round 2 follow-ups `2026-12-26T00:52:49Z` and `2026-12-26T00:55:03Z`).
2. `/home/antigravity/agent_study/PROJECT.md` (`F1–F28` Feature Inventory, Dual-Device & Honest "一源双轨" Architecture, and `§ Interface Contracts` across `M1-R2`, `M2-R2`, `M3-R2`, `E2E-R2`, and `M4-R2`).

---

## 2. Runner Architecture & CLI Contract

- **Entrypoint**: `/home/antigravity/agent_study/verification/run_e2e_suite.py`
- **Modular Pure-Stdlib Suite Layout** (all under `/home/antigravity/agent_study/verification/`, every module strictly **`< 450` lines** and 100% pure Python 3 stdlib + optional `node --check` subprocess):
  - Core & Analyzers: `models.py`, `analyzers_docs.py` (9 monotonic curriculum pillars + F10/World 08 collision guard), `analyzers_design.py`, `analyzers_css_a11y.py`, `analyzers_js_svg.py`
  - Tier 1 Checkers (`158` checks): `tier1_skills_workspace.py`, `tier1_docs_a.py`, `tier1_docs_b.py`, `tier1_design.py`, `tier1_round2_platform.py`, `tier1_round2_curriculum.py`, `tier1_round2_design.py`
  - Tier 2 Checkers (`158` checks): `tier2_skills_workspace.py`, `tier2_skills_catalog.py`, `tier2_docs_a.py`, `tier2_docs_b.py`, `tier2_design.py`, `tier2_round2_platform.py`, `tier2_round2_curriculum.py`
  - Tier 3 Checkers (`36` checks): `tier3_checks.py` (`T3-01..T3-28`), `tier3_round2_checks.py` (`T3-29..T3-36`)
  - Tier 4 Scenarios (`11` checks): `tier4_checks.py` (`T4-01..T4-08`), `tier4_round2_checks.py` (`T4-09..T4-11`)
  - Concurrency-Safe Self-Test Harness & Mutants (`79` mutants): `self_test.py` (`M01–M28`), `self_test_mutants_extra.py` (`M29–M46`), `self_test_mutants_r2.py` (`M47–M79`), `self_test_fixtures_skills.py`, `self_test_fixtures_docs.py`, `self_test_fixtures_docs_r2.py`, `self_test_fixtures_design.py`, `self_test_fixtures_design_r2.py`
- **Supported CLI Invocations**:
  - `python3 -B /home/antigravity/agent_study/verification/run_e2e_suite.py` — Default `--root /home/antigravity/agent_study` and `--tier all`. Exits `0` iff 100% of executed checks pass.
  - `python3 -B /home/antigravity/agent_study/verification/run_e2e_suite.py --root <path>` — Evaluates selected tiers against `<path>` in read-only mode.
  - `python3 -B /home/antigravity/agent_study/verification/run_e2e_suite.py --tier 1|2|3|4|all` — Runs a specific tier or all tiers.
  - `python3 -B /home/antigravity/agent_study/verification/run_e2e_suite.py --json` — Emits structured UTF-8 JSON (`summary`, `by_tier`, `results`).
  - `python3 -B /home/antigravity/agent_study/verification/run_e2e_suite.py --self-test` — Inside an ephemeral `tempfile.TemporaryDirectory()`, builds a realistic Round 1 + Round 2 compliant fixture, enforces **100% PASS** with volume floors (`Tier 1 >= 140`, `Tier 2 >= 140`, `Tier 3 >= 35`, `Tier 4 >= 11`, `>= 76` floor / `79` active mutants, every `F1–F28` having `>= 5` Tier 1 and `>= 5` Tier 2 checks), runs **79 reversible adversarial mutants (`M01–M79`)** asserting 100% catch rate, and verifies post-restoration parity.

---

## 3. Semantic Contract-Driven Assertion Policy (Anti-Brittleness)
Because `M1-R2`, `M2-R2`, and `M3-R2` evolve in parallel strictly against `ORIGINAL_REQUEST.md` and `PROJECT.md § Interface Contracts`:
- **Exact paths & hard contract tokens** ARE checked strictly: 3 skill directories & pinned upstream SHAs (`b7ca60ee`, `2c82638e`, `f2920b63`), `iOS 17.0 / iPadOS 17.0+` (`IPHONEOS_DEPLOYMENT_TARGET = 17.0`), `iPad Pro 10.5"` (`17.7`, `834×1112`), `iPhone 17` (`iOS 26`, `402×874`), `393×852` preserved baseline, `SharedDesignTokens`, `LottieMotionKit` (`airbnb/lottie-spm`), `AgentStudyWidget` / `AgentStudyLiveActivity` zero-Lottie + `30 MB` / `4 KB` bounds, 11 `Resources/Curriculum/*.json` filenames, all 12 `design/` files (`index.html`, `styles/tokens.css`, `direction-a..e` HTML, `assets/direction-a..e-board.svg`), locked brand hex palette (`#F7F5F0`, `#161618`, `#D95D39`, `#E87452`, `#1F7A5C`, `#B86E00`, `#C93B3B`), and banned tokens (`#000000`, `Inter`, `Roboto`, `.swift`, `Package.swift`, nested `.git`, `AGENTS.md`, `GEMINI.md`).
- **Prose, curriculum & anti-hardcoding assertions** use semantic bilingual (`Chinese | English`) regex families and per-line/sentence scoping:
  - `T2-F22-01` strips `[#@]available(...)` spans per line before matching `iOS 18.0+` min-target regressions (including `部署基线`/`deployment baseline`, Markdown tables `| Deployment Target | iPadOS 18.0 |`, and split `iOS 17.0 / iPadOS 18.0`) without exempting lines merely mentioning `progressive enhancement`/`渐进增强`, scopes generic negations (`不再/而非/...`) to version/baseline contexts, and allows Skill #1's YAML frontmatter `description` to cite `iOS 18.0+` only when paired with `iOS 17.0+` and explicit `#available`/gating/downgrade wording (`T3-29` also scans `IPHONEOS_DEPLOYMENT_TARGET = 18` across Skill #1, `DESIGN_PLAN_ZH.md`, and `SKILL_GOVERNANCE_AND_TOKENS_ZH.md`).
  - `T2-F23-01`, `T2-F23-06`, `T2-F27-07`, and `T4-10` share a centralized `LOTTIE_TERM_PAT` (`LottieMotionKit`, `LottieAnimationView`, `LottieAnimation`, `LottieConfiguration`, `DotLottieFile`, `LottieView`, `lottie-spm`, `lottie-ios`, `\bLottie\b`, `UIViewRepresentable`), normalize inline Markdown formatting per segment, recognize symmetric bilingual prohibitions while ignoring `门禁`, and catch unprohibited Chinese/English prescriptions (including 3rd-person singular `-s` forms and `播放`/`导入`/`展示`) across `AgentStudyWidget`, `AgentStudyLiveActivity`, `WidgetKit`, and `Dynamic Island` / `灵动岛`.
  - `T2-F16-04` also enforces an active (non-commented) `[hidden] { display: none !important; }` rule in `design/styles/tokens.css` so native HTML `hidden` panels can never be visually bypassed by author `display: grid`/`flex` rules.
  - `T1-F27-04` and `T4-10` verify the 6 WidgetKit families against `visible_text + inline JS` (excluding `<style>` CSS and HTML attributes) with hyphen-aware boundaries so CSS `max-inline-size` / `inline-flex` can never spoof `accessoryInline`.
  - `T2-F22-03` and `T3-36` scan all upstream text files (`.md`, `.json`, `.yaml`, `.yml`, `.txt`, `LICENSE`) for local leaks and scan all `swiftui-pro/**/*.md` files for unauthorized iOS 17 / `#available(iOS 18)` patches.
  - `analyzers_docs.py` slices 9 pillars in strict monotonic order (`3.1–3.9`) with explicit anti-collision exclusions (`F10_EXCLUDE_WORLD08_RE`, `F8_EXCLUDE_WORLD09_RE`) so `DeepSeek Harness` (`World 08`) can never masquerade as `World 04` (`Agent Harness`).

---

## 4. Complete Feature-to-Tier Traceability Matrix (`F1–F28` & `N1–N9`)

### 4.1 Positive Feature Matrix (`F1–F28`)
| Feature ID | Scope & Round | Feature Area | Tier 1 (Happy Path) | Tier 2 (Boundary & Negative) | Tier 3 (Cross-Deliverable) | Tier 4 (Holistic Scenario) |
|---|---|---|---|---|---|---|
| **F1** | R1+R2 (`N1–N9`) | Workspace Isolation & Negative Constraints | 6 (`T1-F01-01..06`) | 6 (`T2-F01-01..06`) | `T3-01, T3-25` | `T4-01, T4-08` |
| **F2** | R1+R2 | Skill #1: Adapted `swift-software-engineering` (`iOS 17+`, Dual-Track, 11 JSONs) & `check_swift_sizes.py` | 6 (`T1-F02-01..06`) | 6 (`T2-F02-01..06`) | `T3-02, T3-03, T3-19, T3-29..31` | `T4-02, T4-07, T4-09..11` |
| **F3** | R1+R2 | Skill #2: `swiftui-design-skill` Upstream Pin Integrity | 5 (`T1-F03-01..05`) | 5 (`T2-F03-01..05`) | `T3-04, T3-05, T3-26, T3-36` | `T4-02, T4-08` |
| **F4** | R1+R2 | Skill #3: `swiftui-pro` Upstream Pin Integrity | 5 (`T1-F04-01..05`) | 5 (`T2-F04-01..05`) | `T3-06, T3-07, T3-36` | `T4-02, T4-08` |
| **F5** | R1+R2 | Chinese Design Plan — Product Goal, Dual-Device & Career Audience | 5 (`T1-F05-01..05`) | 5 (`T2-F05-01..05`) | `T3-08` | `T4-03, T4-08, T4-11` |
| **F6** | R1+R2 | Duolingo × Craft Loop & 9-World / `>=63` Micro-Lesson Sizing | 5 (`T1-F06-01..05`) | 5 (`T2-F06-01..05`) | `T3-09, T3-10` | `T4-03, T4-11` |
| **F7** | R1 (Preserved) | Pillar 1 (`World 01`) — MCP (`>=6`/`7` Micro-Chapters) | 6 (`T1-F07-01..06`) | 6 (`T2-F07-01..06`) | `T3-11, T3-15` | `T4-03, T4-04` |
| **F8** | R1 (Preserved) | Pillar 2 (`World 02`) — Agent Skills (`>=6`/`7` Micro-Chapters) | 5 (`T1-F08-01..05`) | 5 (`T2-F08-01..05`) | `T3-12, T3-18` | `T4-03, T4-06` |
| **F9** | R1 (Preserved) | Pillar 3 (`World 03`) — A2A Protocol (`>=6`/`7` Micro-Chapters) | 5 (`T1-F09-01..05`) | 5 (`T2-F09-01..05`) | `T3-13` | `T4-03, T4-04` |
| **F10** | R1 (Preserved) | Pillar 4 (`World 04`) — Agent Harness (`>=6`/`7` Micro-Chapters) | 5 (`T1-F10-01..05`) | 5 (`T2-F10-01..05`) | `T3-14` | `T4-03, T4-05` |
| **F11** | R1 (Preserved) | Pillar 5 (`World 05`) — Multi-Agent Collaboration (`>=6`/`7` Micro-Chapters) | 5 (`T1-F11-01..05`) | 5 (`T2-F11-01..05`) | `T3-16` | `T4-03, T4-05` |
| **F12** | R1 (Preserved) | Pillar 6 (`World 06`) — Frontier Agent Topics (`>=6`/`7` Micro-Chapters) | 6 (`T1-F12-01..06`) | 6 (`T2-F12-01..06`) | `T3-15, T3-17` | `T4-03, T4-06` |
| **F13** | R1+R2 | Practice, Instant Feedback, Mastery Map, Vault & FSRS Review | 5 (`T1-F13-01..05`) | 5 (`T2-F13-01..05`) | `T3-17, T3-20` | `T4-04, T4-06, T4-11` |
| **F14** | R1+R2 | Visual & Interaction System + Wild-Human Tone Guide (`>=20` Examples) | 6 (`T1-F14-01..06`) | 6 (`T2-F14-01..06`) | `T3-05, T3-21, T3-26, T3-27` | `T4-03, T4-08, T4-11` |
| **F15** | R1+R2 | Three-Skill Governance & 6-Conflict Reconciliation (`DESIGN_PLAN_ZH` & `SKILL_GOVERNANCE`) | 6 (`T1-F15-01..06`) | 6 (`T2-F15-01..06`) | `T3-02..07, T3-19, T3-29, T3-30, T3-36` | `T4-07, T4-08, T4-09, T4-10` |
| **F16** | R1+R2 | Reference Hub (`design/index.html` 3-Device Switcher & 5 Directions) + `tokens.css` | 6 (`T1-F16-01..06`) | 6 (`T2-F16-01..06`) | `T3-21..23, T3-26, T3-28, T3-35` | `T4-01, T4-04` |
| **F17** | R1+R2 | Direction A — Craft Notebook + `.site-nav` to Direction E | 6 (`T1-F17-01..06`) | 6 (`T2-F17-01..06`) | `T3-11, T3-22, T3-24, T3-27, T3-28, T3-35` | `T4-04` |
| **F18** | R1+R2 | Direction B — Duolingo Quest & A2A Simulator + `.site-nav` to Direction E | 6 (`T1-F18-01..06`) | 6 (`T2-F18-01..06`) | `T3-13, T3-22, T3-24, T3-27, T3-28, T3-35` | `T4-04` |
| **F19** | R1+R2 | Direction C — Bento Harness Lab + `.site-nav` to Direction E | 6 (`T1-F19-01..06`) | 6 (`T2-F19-01..06`) | `T3-14, T3-22, T3-24, T3-27, T3-28, T3-35` | `T4-05` |
| **F20** | R1+R2 | Direction D — FSRS Flash-Deck & 30s Clinic + `.site-nav` to Direction E | 6 (`T1-F20-01..06`) | 6 (`T2-F20-01..06`) | `T3-15, T3-22, T3-24, T3-27, T3-28, T3-35` | `T4-06` |
| **F21** | R1+R2 | Core E2E Suite Integrity, Pure-Stdlib, Read-Only & Delivery Readiness | 5 (`T1-F21-01..05`) | 5 (`T2-F21-01..05`) | `T3-25` | `T4-07, T4-08` |
| **F22** | **R2 NEW** | Dual-Device OS Compatibility (`iPad Pro 10.5" @ 17.7` + `iPhone 17 @ iOS 26`, `#available` Ladder) | 6 (`T1-F22-01..06`) | 6 (`T2-F22-01..06`) | `T3-29, T3-32, T3-36` | `T4-09` |
| **F23** | **R2 NEW** | Honest "一源双轨" Custom UI, Lottie Motion, Custom Widgets & Phone-Specific Dynamic Island | 6 (`T1-F23-01..06`) | 6 (`T2-F23-01..06`) | `T3-30, T3-32, T3-33, T3-36` | `T4-10` |
| **F24** | **R2 NEW** | Pillar 7 (`World 07`) — ReAct, Loop Engineering & LangGraph v1.x (`>=7` Micro-Chapters) | 6 (`T1-F24-01..06`) | 6 (`T2-F24-01..06`) | `T3-31, T3-34` | `T4-03, T4-11` |
| **F25** | **R2 NEW** | Pillar 8 (`World 08`) — PiAgent & DeepSeek Harness (`>=7` Micro-Chapters) | 6 (`T1-F25-01..06`) | 6 (`T2-F25-01..06`) | `T3-31, T3-34` | `T4-03, T4-11` |
| **F26** | **R2 NEW** | Pillar 9 (`World 09`) — Junior-to-Mid Agent Engineer Career & Interview Arena (`>=7` Micro-Chapters) | 6 (`T1-F26-01..06`) | 6 (`T2-F26-01..06`) | `T3-31, T3-34` | `T4-03, T4-11` |
| **F27** | **R2 NEW** | Direction E Interactive Mockup & SVG Board (`direction-e-widgets-island-lottie.html` + SVG) & 5-Direction Hub | 7 (`T1-F27-01..07`) | 7 (`T2-F27-01..07`) | `T3-22..24, T3-27, T3-28, T3-32..35` | `T4-01, T4-08, T4-09, T4-10` |
| **F28** | **R2 NEW** | Round 2 E2E Suite Expansion, Volume Floors, Mutant Integrity & Hygiene | 5 (`T1-F28-01..05`) | 5 (`T2-F28-01..05`) | `T3-25` | `T4-08` |

### 4.2 Negative Constraints Matrix (`N1–N9`)
| ID | Negative Constraint | Enforcing Checks | Catching Mutants |
|---|---|---|---|
| **N1** | Zero `.swift`, `*.xcodeproj`, `*.xcworkspace`, or `Package.swift` app source | `T2-F01-01`, `T2-F01-02`, `T3-25`, `T4-08` | `M01`, `M02` |
| **N2** | Zero edits outside `/home/antigravity/agent_study` & zero leftover `HaskellLearning` active targets | `T2-F01-06`, `T2-F02-01`, `T2-F15-04` | `M07`, `M08`, `M43` |
| **N3** | Zero push, deploy, CI/CD workflow, or hosting configs (`vercel.json`, `Dockerfile`, `.github/workflows`) | `T2-F01-03` | `M04` |
| **N4** | Zero GitHub repo creation, git remotes, or nested `.git` inside `.agents/skills/` | `T2-F01-03`, `T2-F03-05`, `T2-F04-05`, `T4-08` | `M03`, `M39` |
| **N5** | 100% offline `design/` prototypes (zero external `http://`/`https://` CDN URLs) & zero AI slop (`#000000`, `Inter`, purple neon) | `T2-F16-01..03`, `T2-F17..20-01..02`, `T2-F27-01..02` | `M22–M25`, `M32–M35`, `M61`, `M62` |
| **N6** | Zero non-`.md` or deliverable files inside `.agents/teamwork/`; zero `AGENTS.md`/`GEMINI.md` | `T2-F01-04`, `T2-F01-05`, `T3-01`, `T4-08` | `M05`, `M06`, `M39` |
| **N7** | Zero dry jargon-only docs, unfinished placeholders, or unprohibited `#000000`/`Inter` | `T2-F05-03`, `T2-F14-01..05`, `T2-F21-04` | `M14`, `M19`, `M20`, `M29` |
| **N8** | Strict `agentskills.io` frontmatter & unmodified upstream pins (`swiftui-design-skill`, `swiftui-pro`) | `T2-F03-01..05`, `T2-F04-01..05`, `T2-F22-03`, `T3-36` | `M10–M12`, `M37`, `M38`, `M41`, `M42`, `M46` |
| **N9** | Zero escaping/broken symlinks, zero hardcoded `/tmp/` paths, zero Lottie in `AgentStudyWidget`/Dynamic Island | `T2-F01-06`, `T2-F22-01`, `T2-F23-01`, `T2-F27-07`, `T2-F28-05` | `M07`, `M43`, `M47`, `M50` |

---

## 5. Detailed 4-Tier Verification Specification

- **Tier 1 — Happy-Path Feature Coverage (`158` checks across `F1–F28`, floor `>= 140`, `>= 5` per feature)**:
  - Preserves all 116 Round 1 checks (`F1–F21`) with Round 2 compatibility upgrades (`T1-F06-02` validates 9 Worlds & `>= 63` micro-chapters; `T1-F14-04` & `T1-F21-04` validate all 12 `design/` files; `T1-F16-04..05` validate all 5 directions, 5 SVGs, and 3 device presets `402×874` / `393×852` / `834×1112`).
  - Adds 42 Round 2 checks across `F22` (6 checks: `iOS 17.0+`, `iPad Pro 10.5"` `17.7`, `iPhone 17` `iOS 26`, `#available(iOS 18/26)`, baseline APIs, Split View & A10X budget), `F23` (6 checks: `SharedDesignTokens` + `LottieMotionKit`, `airbnb/lottie-spm` CoreAnimation/Light-Dark/Reduce Motion, 5 Lottie assets + Studio, 6 Widget families + `AppIntent` + Tinted/StandBy, 4 Dynamic Island surfaces × 4 workflows, iPadOS 17.7 Floating Study Pill fallback), `F24` (6 checks: World 07 `>= 7` micro-chapters, ReAct + ReWOO/Plan-and-Execute/Reflexion, Loop Engineering + doom-loop + Ralph Wiggum, Manus KV-Cache, LangGraph `StateGraph`/reducers, `PostgresSaver`/`interrupt()`/`Command`/`Send`/streams), `F25` (6 checks: World 08 `>= 7` micro-chapters, PiAgent `<1000`-token 4-tool core, JSONL `/tree` + TS Extensions + Codemode + OpenClaw, DeepSeek `reasoning_content` HTTP 400, Disk Context Caching + sliding window + `defer_loading`, `strict` + `DSML` + 1,800+ harnesses), `F26` (6 checks: World 09 `>= 7` micro-chapters, Junior-to-Mid L0–L3 radar, 5-way decision tree, observability/cost/Golden+Judge evals, 3 resume capstones, live coding + SCORE/STAR interview arena), `F27` (7 checks: Direction E HTML+SVG, Dynamic Island 4×4 + Round 2 traces, iPadOS 17.7 degradation, 6 Widgets + Tinted, Lottie Choreographer + Reduce Motion + Dual-Track budget inspector, `direction-e-board.svg` XML, upgraded `index.html`), and `F28` (5 checks: `TEST_INFRA.md` Round 2 traceability, static AST 28-feature 5x audit, `>= 60` mutants, 9-pillar monotonic analyzer + collision guard, 12 `REQUIRED_DESIGN_FILES`).
- **Tier 2 — Boundary, Negative & Robustness Guards (`158` checks across `F1–F28`, floor `>= 140`, `>= 5` per feature)**:
  - Preserves all 116 Round 1 checks (`F1–F21`) including `check_swift_sizes.py` 300/520/700/850-line probes, `T2-F12-01` scoped to `ROUND1_PILLAR_KEYS` (`>= 36`), and `T2-F14-06` verifying all 12 `design/` citations.
  - Adds 42 Round 2 boundary checks: `T2-F22-01` anti-hardcoding guard rejecting `iOS 18.0+` min-target regressions while allowing historical downgrade prose & `#available(iOS 18)`, `T2-F22-02` hardware honesty (no false Stage Manager/Dynamic Island on iPad Pro 10.5"), `T2-F22-03` upstream skill immutability, `T2-F23-01` **strict ZERO-Lottie extension honesty guard** (requires explicit prohibition AND catches unprohibited DAG/prose Lottie injection in `AgentStudyWidget`/`Dynamic Island`), `T2-F23-02..06` Apple `30 MB`/`4 KB`/`<= 2s`/`<= 160pt`/`8h-12h`/`40-70/day`/`.lottie <= 45 KB`/Conflict #6 guards, `T2-F24-01..06` (depth `>= 1400`, stop-sequence hallucination trap, `interrupt()` replay hazard, `recursion_limit=10007` trap), `T2-F25-01..06` (depth `>= 1400`, disjoint non-collision proof with `F10_HARNESS`, multi-tenant `bash` security, `reasoning_content` retain-vs-strip, `strict`/DSML fallback, Pi vs LangGraph tradeoff), `T2-F26-01..06` (global 9-world `>= 63` floor, career realism, eval rigor, 11-JSON Skill #1 alignment, `>= 20` tone examples incl. Round 2 topics), `T2-F27-01..07` (Direction E offline, anti-slop, semantic DOM `>= 6` buttons, a11y+theme, `node --check`, strict SVG XML, zero-Lottie extension honesty + `postMessage` sync + zero stubs), and `T2-F28-01..05` (static volume floors, mutant uniqueness, zero `__pycache__`, `--tier 2 --json` subprobe, `TemporaryDirectory` isolation).
- **Tier 3 — Cross-Deliverable Coherence (`36` checks, `T3-01..T3-36`, floor `>= 35`)**:
  - Expands `T3-22..28` to all 12 `design/` files (6 HTMLs + 5 SVGs + `tokens.css`).
  - Adds `T3-29..T3-36`: `T3-29` (`iOS 17.0+` / dual devices / `#available(18/26)` parity across Skill #1 ↔ Docs), `T3-30` (Honest Dual-Track parity across Skill #1 ↔ Docs), `T3-31` (11-JSON curriculum layout parity across Skill #1 ↔ Docs), `T3-32` (dual-device presets & iPadOS 17.7 Floating Study Pill parity across Docs ↔ `index.html` ↔ Direction E), `T3-33` (Lottie assets, 6 Widgets & Dynamic Island parity across Docs ↔ Direction E HTML & SVG), `T3-34` (Worlds 07–09 frameworks parity across Docs ↔ Direction E), `T3-35` (all 6 HTMLs zero broken local links & `.site-nav` links to Direction E), and `T3-36` (Conflict #3 & Conflict #6 governance + upstream skill pin integrity).
- **Tier 4 — Real-World End-to-End Holistic Scenarios (`11` scenarios, `T4-01..T4-11`, floor `>= 11`)**:
  - Upgrades `T4-01` (3 presets, 6 HTMLs, 5 SVGs), `T4-03` (9 monotonic worlds `>= 63` micro-chapters), `T4-07` (Round 2 Swift module tree with `SharedDesignTokens`, `LottieMotionKit`, `LiveStudyActivityView`), and `T4-08` (all 12 `design/` files).
  - Adds **Scenario 9 (`T4-09`)**: Dual-Device `iPad Pro 10.5" @ iPadOS 17.7` + `iPhone 17 @ iOS 26` Compatibility & Availability Ladder Audit; **Scenario 10 (`T4-10`)**: Honest "一源双轨" Direction E Widgets + Phone-Specific Dynamic Island + Lottie Studio Walkthrough; **Scenario 11 (`T4-11`)**: 9-World / 63-Lesson Junior-to-Mid Agent Engineer Career Track Progression.

---

## 6. Adversarial Mutant Catalog (`M01–M79`, 79 Mutants)

### 6.1 Preserved Round 1 Mutants (`M01–M46`)
- **`M01–M07`, `M39`, `M43`**: Workspace isolation & negative constraints (`.swift`, `Package.swift`, nested `.git`, `vercel.json`, `AGENTS.md`, `.agents/teamwork/*.html` & misplaced `PROJECT.md`, escaping/broken symlinks, `[REMOTE]` git config).
- **`M08–M09`, `M40`, `M44`**: `check_swift_sizes.py` adaptation (`HaskellLearning` leak, neutered exit 0, dropped `Tests` scan dir, untracked `--diff` bypass).
- **`M10–M12`, `M37–M38`, `M41–M42`, `M46`**: Skills #1–#3 frontmatter, `<500L` budget, broken/escaping links, PNG header, `openai.yaml` icon paths.
- **`M13–M21`, `M29`, `M36`**: Docs UTF-8, placeholders, dropped pillars, `<6` micro-chapters, 1-line & 65-char zero-body stubs, incomplete A2A states, stripped tone examples, unprohibited `#000000`/`Inter` (including hidden inside long Markdown tables), missing companion governance doc.
- **`M22–M28`, `M30–M35`, `M45`**: Design `#000000`, `Inter`, purple neon gradient, external CDN `<script>`, `<div onclick>`, broken JS (`node --check`), malformed SVG XML, broken local links, stripped `aria-live` / `:focus-visible`, corrupt UTF-8 CSS, extra linked CSS.

### 6.2 New Round 2 Adversarial Mutants (`M47–M79`, 33 Mutants in `verification/self_test_mutants_r2.py`)
| ID | Regression Tested | Target Tier | Expected Failing Check Prefixes |
|---|---|---|---|
| **M47** | `iOS 18.0+` min-target regression in Skill #1 (`SKILL.md` & `module-boundaries.md`) | `all` | `T1-F22-01`, `T2-F22-01`, `T3-29`, `T4-09` |
| **M48** | `iPad Pro 10.5"` / `iPadOS 17.7` stripped across Skill #1 & Docs | `all` | `T1-F22-02`, `T3-29`, `T4-09` |
| **M49** | `iPhone 17` & `402×874` flagship profile stripped across Skill #1 & Docs | `all` | `T1-F22-03`, `T3-29`, `T4-09` |
| **M50** | Lottie ban in `AgentStudyWidget` removed & replaced with active `UIViewRepresentable` extension prescription | `all` | `T2-F23-01`, `T3-30`, `T4-10` |
| **M51** | `ReAct` paradigm & stop-sequence trap removed from `DESIGN_PLAN_ZH.md` | `all` | `T1-F24-02`, `T2-F24-02`, `T4-11` |
| **M52** | `LangGraph` (`StateGraph`, `PostgresSaver`, `interrupt()`, `recursion_limit`) removed from `DESIGN_PLAN_ZH.md` | `all` | `T1-F24-05`, `T1-F24-06`, `T2-F24-03`, `T2-F24-04`, `T4-11` |
| **M53** | `Loop Engineering`, doom-loop breaker, Manus KV-Cache & Ralph Wiggum removed | `all` | `T1-F24-03`, `T1-F24-04`, `T4-11` |
| **M54** | `PiAgent` 4-tool core, `/tree`, Extensions & OpenClaw removed from `DESIGN_PLAN_ZH.md` | `all` | `T1-F25-02`, `T1-F25-03`, `T4-11` |
| **M55** | `DeepSeek Harness` (`reasoning_content`, Disk Context Caching, `defer_loading`, `DSML`) removed | `all` | `T1-F25-04`, `T1-F25-05`, `T1-F25-06`, `T2-F25-04`, `T4-11` |
| **M56** | `World 09` Junior-to-Mid career track stripped from `DESIGN_PLAN_ZH.md` | `all` | `T1-F26-01`, `T2-F26-01`, `T2-F26-02`, `T4-11` |
| **M57** | `design/direction-e-widgets-island-lottie.html` deleted | `all` | `T1-F27-01`, `T2-F27-01`, `T3-22`, `T3-24`, `T3-25`, `T4-01`, `T4-10` |
| **M58** | Malformed XML injected into `design/assets/direction-e-board.svg` | `all` | `T1-F27-06`, `T2-F27-06`, `T3-28`, `T4-01`, `T4-10` |
| **M59** | `design/index.html` loses `iPad Pro 10.5"` (`834×1112`) & `iPhone 17` (`402×874`) presets (preserving `393×852`) | `all` | `T1-F16-05`, `T1-F27-07`, `T3-32`, `T4-01`, `T4-09` |
| **M60** | Broken JS syntax injected into Direction E (caught by `node --check`) | `2` | `T2-F27-05` |
| **M61** | External `https://cdn...` `<script src>` injected into Direction E | `2` | `T2-F27-01` |
| **M62** | Pure black `#000000` CSS & `<div onclick>` injected into Direction E | `2` | `T2-F27-02`, `T2-F27-03` |
| **M63** | Direction E `.site-nav` link removed from Direction A HTML in isolation | `3` | `T3-35` |
| **M64** | World 07 truncated below 7 micro-chapters & World 08 collapsed to 1-line stubs (`<63` total) | `all` | `T1-F06-02`, `T1-F24-01`, `T2-F24-01`, `T1-F25-01`, `T2-F25-01`, `T2-F26-01`, `T4-11` |
| **M65** | `TEST_INFRA.md` reverted to Round 1 (missing `F22–F28` & `M47–M79`) | `1` | `T1-F28-01` |
| **M66** | `design/assets/direction-e-board.svg` deleted cleanly (`lambda _: None`) | `all` | `T1-F27-01`, `T1-F27-06`, `T3-22`, `T3-25` |
| **M67** | `SKILL.md` `Deployment Target: iOS 18.0` adjacent to `#available` heading + YAML `description: ... iOS 18.0+` | `2` | `T2-F22-01` |
| **M68** | `DESIGN_PLAN_ZH.md` drops extension Lottie bans (keeping `门禁`) + adds `推荐在灵动岛中嵌入LottieView` | `all` | `T2-F23-01`, `T3-30`, `T4-10` |
| **M69** | `module-boundaries.md` drops `30 MB` & `4 KB` hard caps while keeping `2.5 KB` only | `all` | `T2-F23-02`, `T3-30` |
| **M70** | `swiftui-pro/SKILL.md` receives unauthorized local `iOS 17.0+` / `#available(iOS 18.0, *)` override | `all` | `T2-F22-03`, `T3-36` |
| **M71** | `World 09` strips `L0–L3` capability levels while keeping bare `能力雷达` | `all` | `T1-F26-02`, `T4-11` |
| **M72** | `SKILL_GOVERNANCE_AND_TOKENS_ZH.md` injects backticked `` `LottieAnimationView` `` + `播放` verb extension prescription | `all` | `T2-F23-01`, `T4-10` |
| **M73** | Direction E removes `accessoryInline`/`行内`/`Inline` widget label while retaining CSS `max-inline-size` / `inline-flex` | `all` | `T1-F27-04`, `T4-10` |
| **M74** | `DESIGN_PLAN_ZH.md` injects Markdown table `\| Deployment Target \| iPadOS 18.0 \|`, split `iOS 17.0 / iPadOS 18.0` & unrelated `不再` | `2` | `T2-F22-01` |
| **M75** | Upstream `swiftui-pro/references/api.md` `#available(iOS 18)` patch + `swiftui-design-skill/metadata.json` `AgentStudy` patch | `all` | `T2-F22-03`, `T3-36` |
| **M76** | `DESIGN_PLAN_ZH.md` injects 3rd-person singular English extension Lottie prescriptions (`renders`/`plays`) | `all` | `T2-F23-01`, `T4-10` |
| **M77** | `DESIGN_PLAN_ZH.md` injects `iOS 18.0 / iPadOS 18.0+` `部署基线` on a line also mentioning `渐进增强` (`L02` blind-spot guard) | `2` | `T2-F22-01` |
| **M78** | `DESIGN_PLAN_ZH.md` prescribes `DotLottieFile` directly inside `AgentStudyWidget` (`L28` blind-spot guard) | `all` | `T2-F23-01`, `T4-10` |
| **M79** | `design/styles/tokens.css` strips `[hidden] { display: none !important; }` CSS guard | `2` | `T2-F16-04` |
