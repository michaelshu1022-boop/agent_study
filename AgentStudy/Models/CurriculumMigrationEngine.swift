import Foundation

/// Lossless schema v2 -> v5, v3 -> v4 -> v5, and v4 -> v5 migration engine remapping all legacy chapters
/// (v2 `ch-01-01..ch-09-07`, v3/v4 `ch-01-01..ch-08-08`), card numbers (`1...63` / `1...64` -> `1...56`),
/// mastery states, FSRS states, capstones, attempt records, and personal notes onto the canonical
/// 7-unit × 8-lesson Plan A Agentic AI curriculum (`ch-01-01..ch-07-08`, 56 chapters, 56 flashcards).
public enum CurriculumMigrationEngine: Sendable {
    public static let totalUnitsV5 = 7
    public static let lessonsPerUnitV5 = 8
    public static let totalChaptersV5 = 56
    public static let totalFlashcardsV5 = 56

    public struct ChapterTarget: Hashable, Sendable {
        public let chapterID: String
        public let cardNumber: Int
        public let pillar: PillarID

        public init(unit: Int, lesson: Int) {
            let safeUnit = min(totalUnitsV5, max(1, unit))
            let safeLesson = min(lessonsPerUnitV5, max(1, lesson))
            self.chapterID = "ch-0\(safeUnit)-0\(safeLesson)"
            self.cardNumber = (safeUnit - 1) * lessonsPerUnitV5 + safeLesson
            self.pillar = PillarID.learningOrder[safeUnit - 1]
        }
    }

    public struct CapstoneCheckTarget: Hashable, Sendable {
        public let projectID: String
        public let checkID: String

        public init(projectID: String, checkID: String) {
            self.projectID = projectID
            self.checkID = checkID
        }
    }

    /// Complete 63-entry legacy v2 chapter mapping (`ch-01-01`..`ch-09-07` -> v5 `ch-01-01`..`ch-07-08`).
    public static let legacyChapterMap: [String: ChapterTarget] = [
        // Old Unit 01: mcp (#01..#07)
        "ch-01-01": .init(unit: 4, lesson: 7), "ch-01-02": .init(unit: 4, lesson: 7), "ch-01-03": .init(unit: 4, lesson: 7),
        "ch-01-04": .init(unit: 4, lesson: 7), "ch-01-05": .init(unit: 4, lesson: 7), "ch-01-06": .init(unit: 4, lesson: 7),
        "ch-01-07": .init(unit: 7, lesson: 4),
        // Old Unit 02: skills (#08..#14)
        "ch-02-01": .init(unit: 4, lesson: 8), "ch-02-02": .init(unit: 4, lesson: 8), "ch-02-03": .init(unit: 4, lesson: 8),
        "ch-02-04": .init(unit: 4, lesson: 8), "ch-02-05": .init(unit: 4, lesson: 8), "ch-02-06": .init(unit: 7, lesson: 2),
        "ch-02-07": .init(unit: 4, lesson: 8),
        // Old Unit 03: a2a (#15..#21)
        "ch-03-01": .init(unit: 6, lesson: 8), "ch-03-02": .init(unit: 6, lesson: 8), "ch-03-03": .init(unit: 6, lesson: 8),
        "ch-03-04": .init(unit: 6, lesson: 8), "ch-03-05": .init(unit: 6, lesson: 8), "ch-03-06": .init(unit: 6, lesson: 8),
        "ch-03-07": .init(unit: 6, lesson: 8),
        // Old Unit 04: agent-harness (#22..#28)
        "ch-04-01": .init(unit: 2, lesson: 3), "ch-04-02": .init(unit: 7, lesson: 2), "ch-04-03": .init(unit: 4, lesson: 6),
        "ch-04-04": .init(unit: 5, lesson: 5), "ch-04-05": .init(unit: 7, lesson: 3), "ch-04-06": .init(unit: 4, lesson: 6),
        "ch-04-07": .init(unit: 5, lesson: 3),
        // Old Unit 05: multi-agent (#29..#35)
        "ch-05-01": .init(unit: 6, lesson: 5), "ch-05-02": .init(unit: 6, lesson: 6), "ch-05-03": .init(unit: 6, lesson: 6),
        "ch-05-04": .init(unit: 6, lesson: 7), "ch-05-05": .init(unit: 6, lesson: 7), "ch-05-06": .init(unit: 6, lesson: 7),
        "ch-05-07": .init(unit: 6, lesson: 8),
        // Old Unit 06: frontier-topics (#36..#42)
        "ch-06-01": .init(unit: 2, lesson: 4), "ch-06-02": .init(unit: 3, lesson: 8), "ch-06-03": .init(unit: 1, lesson: 7),
        "ch-06-04": .init(unit: 5, lesson: 8), "ch-06-05": .init(unit: 5, lesson: 8), "ch-06-06": .init(unit: 7, lesson: 4),
        "ch-06-07": .init(unit: 7, lesson: 4),
        // Old Unit 07: react-loop-langgraph (#43..#49)
        "ch-07-01": .init(unit: 2, lesson: 1), "ch-07-02": .init(unit: 2, lesson: 5), "ch-07-03": .init(unit: 2, lesson: 7),
        "ch-07-04": .init(unit: 7, lesson: 1), "ch-07-05": .init(unit: 7, lesson: 3), "ch-07-06": .init(unit: 7, lesson: 3),
        "ch-07-07": .init(unit: 3, lesson: 1),
        // Old Unit 08: pi-deepseek-harness (legacy cards 50..56)
        "ch-08-01": .init(unit: 7, lesson: 6), "ch-08-02": .init(unit: 7, lesson: 2), "ch-08-03": .init(unit: 7, lesson: 5),
        "ch-08-04": .init(unit: 7, lesson: 6), "ch-08-05": .init(unit: 7, lesson: 6), "ch-08-06": .init(unit: 7, lesson: 5),
        "ch-08-07": .init(unit: 7, lesson: 6),
        // Old Unit 09: career-interview-arena (legacy cards 57..63)
        "ch-09-01": .init(unit: 7, lesson: 7), "ch-09-02": .init(unit: 7, lesson: 6), "ch-09-03": .init(unit: 5, lesson: 1),
        "ch-09-04": .init(unit: 5, lesson: 2), "ch-09-05": .init(unit: 7, lesson: 8), "ch-09-06": .init(unit: 7, lesson: 8),
        "ch-09-07": .init(unit: 7, lesson: 8)
    ]

    /// Complete 64-entry v4 -> v5 chapter mapping (`ch-01-01`..`ch-08-08` -> `ch-01-01`..`ch-07-08`).
    public static let v4ToV5ChapterMap: [String: ChapterTarget] = {
        var map: [String: ChapterTarget] = [:]
        map.reserveCapacity(64)
        for unit in 1...8 {
            for lesson in 1...8 {
                map["ch-0\(unit)-0\(lesson)"] = v4ChapterTarget(unit: unit, lesson: lesson)
            }
        }
        return map
    }()

    /// Complete 63-entry legacy v2 card number mapping (`1...63` -> `1...56`), derived from `legacyChapterMap`.
    public static let legacyCardNumberMap: [Int: Int] = {
        var map: [Int: Int] = [:]
        map.reserveCapacity(63)
        for unit in 1...9 {
            for lesson in 1...7 {
                if let target = legacyChapterMap["ch-0\(unit)-0\(lesson)"] {
                    map[(unit - 1) * 7 + lesson] = target.cardNumber
                }
            }
        }
        return map
    }()

    /// Maps all legacy v2 (9-unit) and v3/v4 (8-unit) capstone IDs onto the 7 canonical Plan A capstone IDs.
    public static let legacyCapstoneMap: [String: String] = [
        "capstone-llm-foundations": "capstone-llm-foundations",
        "capstone-agent-core": "capstone-agentic-workflows",
        "capstone-agentic-workflow": "capstone-reflection-pattern",
        "capstone-react-langgraph": "capstone-reflection-pattern",
        "capstone-tools-env": "capstone-tool-use-mcp",
        "capstone-mcp-2026": "capstone-tool-use-mcp",
        "capstone-agent-skills": "capstone-tool-use-mcp",
        "capstone-eval-reliability": "capstone-evals-error-analysis",
        "capstone-otel-evals": "capstone-evals-error-analysis",
        "capstone-multi-agent": "capstone-planning-multi-agent",
        "capstone-a2a-agui": "capstone-planning-multi-agent",
        "capstone-memory-context": "capstone-production-eng",
        "capstone-production-eng": "capstone-production-eng",
        "capstone-production-engineering": "capstone-production-eng",
        "capstone-agent-harness": "capstone-production-eng",
        "capstone-frontier-security": "capstone-production-eng",
        "capstone-pi-deepseek": "capstone-production-eng"
    ]

    /// Legacy v2 and v4 capstone checklist mapping aligned 100% with Plan A `CapstoneProjectCatalog` check IDs.
    public static let legacyCapstoneCheckMap: [String: CapstoneCheckTarget] = [
        // Legacy v2 + v4 -> Unit 1 / 2 / 3
        "lg-structured-schema": .init(projectID: "capstone-llm-foundations", checkID: "llm-strict-schema"),
        "pi-strict-schema-dsml": .init(projectID: "capstone-llm-foundations", checkID: "llm-strict-schema"),
        "lg-loop-breaker": .init(projectID: "capstone-agentic-workflows", checkID: "wf-structured-routing-persist"),
        "core-four-breakers": .init(projectID: "capstone-agentic-workflows", checkID: "wf-structured-routing-persist"),
        "core-tool-result-recovery": .init(projectID: "capstone-agentic-workflows", checkID: "wf-task-decomposition"),
        "core-plan-strategy-eval": .init(projectID: "capstone-agentic-workflows", checkID: "wf-autonomy-spectrum"),
        "wf-routing-evaluator": .init(projectID: "capstone-reflection-pattern", checkID: "ref-verify-v2-gt-v1"),
        // Legacy v2 + v4 -> Unit 4 (tool-use-mcp)
        "mcp-stateless-sep2243": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-mcp-server-std"),
        "tools-mcp-stateless-sep2243": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-mcp-server-std"),
        "mcp-stderr-isolation": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-mcp-server-std"),
        "tools-stdio-elicitation": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-mcp-server-std"),
        "mcp-elicitation-form": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-email-hitl-gate"),
        "ma-copilot-approval": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-email-hitl-gate"),
        "mcp-oauth-cimd": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-prompt-injection-guard"),
        "tools-oauth-cimd": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-prompt-injection-guard"),
        "mcp-schema-hash-guard": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-prompt-injection-guard"),
        "skills-metadata-budget": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        "skills-progressive-load": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        "tools-skill-progressive-load": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        "skills-cross-host-check": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        "skills-runtime-boundary": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-sandbox-code-exec"),
        "tools-fs-path-guard": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-sandbox-code-exec"),
        "skills-deterministic-script": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-sandbox-code-exec"),
        "harness-sandbox-egress": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-sandbox-code-exec"),
        "pi-minimal-core": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        "core-pi-minimal-tools": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        "pi-extension-hook": .init(projectID: "capstone-tool-use-mcp", checkID: "tool-docstring-audit"),
        // Legacy v2 + v4 -> Unit 5 (evals-error-analysis)
        "eval-otel-genai-spans": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-trace-spreadsheet"),
        "eval-golden-trajectory": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-2x2-suite"),
        "eval-golden-60-trajectory": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-2x2-suite"),
        "eval-pass-k-reliability": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-passk-ci-gate"),
        "eval-pass-k-ci-gate": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-passk-ci-gate"),
        "eval-2026-benchmarks": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-search-component-f1"),
        "eval-readonly-anti-hack": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-search-component-f1"),
        "eval-cost-ci-gate": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-latency-cost-profile"),
        "eval-fallback-barge-in": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-latency-cost-profile"),
        "a2a-timeout-retry": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-latency-cost-profile"),
        "sec-voice-barge-in": .init(projectID: "capstone-evals-error-analysis", checkID: "eval-latency-cost-profile"),
        // Legacy v2 + v4 -> Unit 6 (planning-multi-agent)
        "a2a-agent-card": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-a2a-hop-guard"),
        "ma-a2a-card-jws": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-a2a-hop-guard"),
        "a2a-task-state-machine": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-a2a-hop-guard"),
        "ma-a2a-task-ssrf": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-a2a-hop-guard"),
        "a2a-blackbox-artifacts": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-a2a-hop-guard"),
        "a2a-agui-shared-state": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-marketing-team"),
        "wf-agui-state-delta": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-marketing-team"),
        "ma-role-handoff-contract": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-topology-compound-rate"),
        "ma-hop-loop-guard": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-a2a-hop-guard"),
        "ma-swarm-hop-contract": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-topology-compound-rate"),
        "ma-subagent-isolation": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-marketing-team"),
        "ma-worktree-isolation": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-marketing-team"),
        "ma-baseline-benchmark": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-json-vs-codeact"),
        "ma-single-vs-multi-cost": .init(projectID: "capstone-planning-multi-agent", checkID: "plan-json-vs-codeact"),
        // Legacy v2 + v4 -> Unit 7 (production-engineering)
        "lg-checkpointer-resume": .init(projectID: "capstone-production-eng", checkID: "prod-langgraph-idempotent"),
        "wf-checkpointer-resume": .init(projectID: "capstone-production-eng", checkID: "prod-langgraph-idempotent"),
        "lg-interrupt-approval": .init(projectID: "capstone-production-eng", checkID: "prod-langgraph-idempotent"),
        "wf-idempotent-interrupt": .init(projectID: "capstone-production-eng", checkID: "prod-langgraph-idempotent"),
        "lg-time-travel": .init(projectID: "capstone-production-eng", checkID: "prod-langgraph-idempotent"),
        "wf-time-travel-branch": .init(projectID: "capstone-production-eng", checkID: "prod-langgraph-idempotent"),
        "harness-four-tier-memory": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "mem-four-tier-loop": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "harness-kv-cache-prefix": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "mem-kv-cache-prefix": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "harness-compaction-errors": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "mem-compaction-keep-errors": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "pi-disk-cache-stability": .init(projectID: "capstone-production-eng", checkID: "prod-memory-kv-cache"),
        "pi-deepseek-reasoning-replay": .init(projectID: "capstone-production-eng", checkID: "prod-otel-concurrency"),
        "core-deepseek-reasoning": .init(projectID: "capstone-production-eng", checkID: "prod-otel-concurrency"),
        "prod-concurrency-cache-budget": .init(projectID: "capstone-production-eng", checkID: "prod-otel-concurrency"),
        "harness-secret-proxy": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "prod-sandbox-proxy-swap": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "sec-owasp-asi-redteam": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "prod-owasp-asi-redteam": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "sec-camel-dual-plane": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "sec-taint-policy-gate": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "sec-gui-visual-guard": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel"),
        "prod-camel-taint-gate": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-owasp-camel")
    ]

    public static func v4ChapterTarget(unit: Int, lesson: Int) -> ChapterTarget {
        let safeLesson = min(8, max(1, lesson))
        switch unit {
        case 1: return ChapterTarget(unit: 1, lesson: safeLesson)
        case 2: return ChapterTarget(unit: 2, lesson: safeLesson)
        case 3: return ChapterTarget(unit: 4, lesson: safeLesson)
        case 4: return ChapterTarget(unit: 7, lesson: safeLesson <= 4 ? 1 : 2)
        case 5: return ChapterTarget(unit: 3, lesson: safeLesson)
        case 6: return ChapterTarget(unit: 6, lesson: safeLesson)
        case 7: return ChapterTarget(unit: 5, lesson: safeLesson)
        default: return ChapterTarget(unit: 7, lesson: safeLesson)
        }
    }

    public static func migrateChapterID(_ legacyID: String) -> String { legacyChapterMap[legacyID]?.chapterID ?? migrateV4ChapterIDToV5(legacyID) }
    public static func migrateV4ChapterIDToV5(_ v4ID: String) -> String { v4ToV5ChapterMap[v4ID]?.chapterID ?? v4ID }
    public static func migrateCardNumber(_ legacyNumber: Int) -> Int { legacyCardNumberMap[legacyNumber] ?? min(totalChaptersV5, max(1, legacyNumber)) }
    public static func migrateChapterIDs(_ ids: Set<String>) -> Set<String> { Set(ids.map(migrateChapterID)) }
    public static func migrateV4ChapterIDsToV5(_ ids: Set<String>) -> Set<String> { Set(ids.map(migrateV4ChapterIDToV5)) }
    public static func migrateCardNumbers(_ numbers: Set<Int>) -> Set<Int> { Set(numbers.filter { $0 > 0 }.map(migrateCardNumber)) }

    /// Lossless bijection remapping R8 v3 card numbers (`1...56`, 7/unit) onto R9 v4 (`1...64`, 8/unit).
    public static func migrateV3CardNumberToV4(_ v3Card: Int) -> Int {
        guard (1...56).contains(v3Card) else { return min(64, max(1, v3Card)) }
        return ((v3Card - 1) / 7) * 8 + ((v3Card - 1) % 7) + 1
    }

    public static func migrateV3CardNumbersToV4(_ numbers: Set<Int>) -> Set<Int> {
        Set(numbers.filter { $0 > 0 }.map(migrateV3CardNumberToV4))
    }

    /// Maps R9 v4 card numbers (`1...64`, 8 units × 8 lessons) cleanly onto Plan A v5 (`1...56`, 7 units × 8 lessons).
    public static func migrateV4CardNumberToV5(_ v4Card: Int) -> Int {
        guard (1...64).contains(v4Card) else { return min(totalChaptersV5, max(1, v4Card)) }
        return v4ChapterTarget(unit: (v4Card - 1) / 8 + 1, lesson: (v4Card - 1) % 8 + 1).cardNumber
    }

    public static func migrateV4CardNumbersToV5(_ numbers: Set<Int>) -> Set<Int> {
        Set(numbers.filter { $0 > 0 }.map(migrateV4CardNumberToV5))
    }

    public static func migrateUnitExamScores(_ rawScores: [String: Int]) -> [PillarID: Int] {
        var merged: [PillarID: Int] = [:]
        for (rawKey, rawScore) in rawScores {
            guard let pillar = PillarID.migrating(rawValue: rawKey) else { continue }
            merged[pillar] = max(merged[pillar] ?? 0, min(100, max(0, rawScore)))
        }
        return merged
    }

    public static func migrateDiagnosticScores(_ rawScores: [String: Double]) -> [PillarID: Double] {
        var merged: [PillarID: Double] = [:]
        for (rawKey, rawScore) in rawScores where rawScore.isFinite {
            guard let pillar = PillarID.migrating(rawValue: rawKey) else { continue }
            merged[pillar] = max(merged[pillar] ?? 0.0, min(1.0, max(0.0, rawScore)))
        }
        return merged
    }

    public static func migrateSkillMasteryStates(_ states: [String: SkillMasteryState]) -> [String: SkillMasteryState] { remapSkillMasteryStates(states, chapterMap: legacyChapterMap) }
    public static func migrateV4SkillMasteryStatesToV5(_ states: [String: SkillMasteryState]) -> [String: SkillMasteryState] { remapSkillMasteryStates(states, chapterMap: v4ToV5ChapterMap) }
    public static func migrateFSRSCardStates(_ states: [String: FSRSCardState]) -> [String: FSRSCardState] { remapFSRSCardStates(states, chapterMap: legacyChapterMap) }
    public static func migrateV4FSRSCardStatesToV5(_ states: [String: FSRSCardState]) -> [String: FSRSCardState] { remapFSRSCardStates(states, chapterMap: v4ToV5ChapterMap) }
    public static func migrateDailyReviewLedger(_ ledger: DailyReviewLedger?) -> DailyReviewLedger? { remapDailyReviewLedger(ledger, chapterMap: legacyChapterMap) }
    public static func migrateV4DailyReviewLedgerToV5(_ ledger: DailyReviewLedger?) -> DailyReviewLedger? { remapDailyReviewLedger(ledger, chapterMap: v4ToV5ChapterMap) }
    public static func migrateAttemptRecords(_ records: [LearningAttemptRecord]) -> [LearningAttemptRecord] { remapAttemptRecords(records, chapterMap: legacyChapterMap) }
    public static func migrateV4AttemptRecordsToV5(_ records: [LearningAttemptRecord]) -> [LearningAttemptRecord] { remapAttemptRecords(records, chapterMap: v4ToV5ChapterMap) }
    public static func migratePersonalNotesSnapshot(_ snapshot: PersonalNotesSnapshot) -> PersonalNotesSnapshot { remapPersonalNotes(snapshot, chapterMap: legacyChapterMap, cardTransform: migrateCardNumber) }
    public static func migrateV2PersonalNotesToV3(_ snapshot: PersonalNotesSnapshot) -> PersonalNotesSnapshot { remapPersonalNotes(snapshot, chapterMap: v4ToV5ChapterMap) { migrateV4CardNumberToV5(migrateV3CardNumberToV4($0)) } }
    public static func migrateV4PersonalNotesToV5(_ snapshot: PersonalNotesSnapshot) -> PersonalNotesSnapshot { remapPersonalNotes(snapshot, chapterMap: v4ToV5ChapterMap, cardTransform: migrateV4CardNumberToV5) }

    public static func migrateCapstoneChecks(_ raw: [String: Set<String>]) -> [String: Set<String>] {
        var merged: [String: Set<String>] = [:]
        for (rawID, checks) in raw {
            let fallbackProjectID = legacyCapstoneMap[rawID] ?? rawID
            for checkID in checks {
                if let target = legacyCapstoneCheckMap[checkID] {
                    merged[target.projectID, default: []].insert(target.checkID)
                } else {
                    merged[fallbackProjectID, default: []].insert(checkID)
                }
            }
        }
        return merged
    }

    /// Lossless schema v3 -> v4 progress migration prior to chaining `migrateV4ProgressSnapshotToV5`.
    public static func migrateV3ProgressSnapshotToV4(_ snapshot: StudyProgressSnapshot) -> StudyProgressSnapshot {
        StudyProgressSnapshot(
            schemaVersion: 4, completedChapterIDs: snapshot.completedChapterIDs,
            unlockedCardNumbers: migrateV3CardNumbersToV4(snapshot.unlockedCardNumbers),
            favoriteCardNumbers: migrateV3CardNumbersToV4(snapshot.favoriteCardNumbers),
            masteredCardNumbers: migrateV3CardNumbersToV4(snapshot.masteredCardNumbers),
            streakDays: snapshot.streakDays, freezeShields: snapshot.freezeShields,
            activePillar: snapshot.activePillar, lastStudiedChapterID: snapshot.lastStudiedChapterID,
            lastStudyDayKey: snapshot.lastStudyDayKey, lastShieldConsumedDayKey: snapshot.lastShieldConsumedDayKey,
            previousStreakBeforeBreak: snapshot.previousStreakBeforeBreak, updatedAt: snapshot.updatedAt,
            fsrsCardStates: snapshot.fsrsCardStates, dailyReviewLedger: snapshot.dailyReviewLedger,
            weekendShieldSnooze: snapshot.weekendShieldSnooze, careerSelfAuditIDs: snapshot.careerSelfAuditIDs,
            learnerProfile: snapshot.learnerProfile, skillMasteryStates: snapshot.skillMasteryStates,
            attemptRecords: snapshot.attemptRecords, skippedUnitPillars: snapshot.skippedUnitPillars,
            unitExamScores: snapshot.unitExamScores, completedCapstoneChecks: snapshot.completedCapstoneChecks,
            completedLabIDs: snapshot.completedLabIDs
        )
    }

    /// Lossless schema v4 -> v5 progress migration remapping 8-unit (`ch-01-01..ch-08-08`, cards `1...64`)
    /// onto Plan A 7-unit (`ch-01-01..ch-07-08`, cards `1...56`).
    public static func migrateV4ProgressSnapshotToV5(_ snapshot: StudyProgressSnapshot) -> StudyProgressSnapshot {
        StudyProgressSnapshot(
            schemaVersion: StudyProgressSnapshot.currentSchemaVersion,
            completedChapterIDs: migrateV4ChapterIDsToV5(snapshot.completedChapterIDs),
            unlockedCardNumbers: migrateV4CardNumbersToV5(snapshot.unlockedCardNumbers),
            favoriteCardNumbers: migrateV4CardNumbersToV5(snapshot.favoriteCardNumbers),
            masteredCardNumbers: migrateV4CardNumbersToV5(snapshot.masteredCardNumbers),
            streakDays: snapshot.streakDays, freezeShields: snapshot.freezeShields, activePillar: snapshot.activePillar,
            lastStudiedChapterID: snapshot.lastStudiedChapterID.map(migrateV4ChapterIDToV5),
            lastStudyDayKey: snapshot.lastStudyDayKey, lastShieldConsumedDayKey: snapshot.lastShieldConsumedDayKey,
            previousStreakBeforeBreak: snapshot.previousStreakBeforeBreak, updatedAt: snapshot.updatedAt,
            fsrsCardStates: migrateV4FSRSCardStatesToV5(snapshot.fsrsCardStates),
            dailyReviewLedger: migrateV4DailyReviewLedgerToV5(snapshot.dailyReviewLedger),
            weekendShieldSnooze: snapshot.weekendShieldSnooze, careerSelfAuditIDs: snapshot.careerSelfAuditIDs,
            learnerProfile: snapshot.learnerProfile,
            skillMasteryStates: migrateV4SkillMasteryStatesToV5(snapshot.skillMasteryStates),
            attemptRecords: migrateV4AttemptRecordsToV5(snapshot.attemptRecords),
            skippedUnitPillars: snapshot.skippedUnitPillars, unitExamScores: snapshot.unitExamScores,
            completedCapstoneChecks: migrateCapstoneChecks(snapshot.completedCapstoneChecks),
            completedLabIDs: snapshot.completedLabIDs
        )
    }

    private static func remapPersonalNotes(
        _ snapshot: PersonalNotesSnapshot, chapterMap: [String: ChapterTarget], cardTransform: (Int) -> Int
    ) -> PersonalNotesSnapshot {
        let migratedNotes = snapshot.notes.map { note -> PersonalNote in
            var copy = note
            if let oldChapter = note.linkedChapterID, let target = chapterMap[oldChapter] {
                copy.linkedChapterID = target.chapterID; copy.linkedPillar = target.pillar
            }
            if let oldCard = note.linkedCardNumber, oldCard > 0 {
                let migratedCard = cardTransform(oldCard)
                copy.linkedCardNumber = migratedCard
                if note.linkedChapterID == nil {
                    let unitIndex = (migratedCard - 1) / lessonsPerUnitV5
                    if PillarID.learningOrder.indices.contains(unitIndex) { copy.linkedPillar = PillarID.learningOrder[unitIndex] }
                }
            }
            return copy
        }
        var migratedCollections: [Int: Set<UUID>] = [:]
        for (cardNumber, collectionIDs) in snapshot.savedCardCollections where cardNumber > 0 && !collectionIDs.isEmpty {
            migratedCollections[cardTransform(cardNumber), default: []].formUnion(collectionIDs)
        }
        var migratedChecklists: [Int: Set<Int>] = [:]
        for (cardNumber, indices) in snapshot.cardChecklistProgress where cardNumber > 0 && !indices.isEmpty {
            migratedChecklists[cardTransform(cardNumber), default: []].formUnion(indices)
        }
        return PersonalNotesSnapshot(
            schemaVersion: PersonalNotesSnapshot.currentSchemaVersion,
            notes: migratedNotes, collections: snapshot.collections,
            savedCardCollections: migratedCollections,
            cardChecklistProgress: migratedChecklists, updatedAt: snapshot.updatedAt
        )
    }

    private static func remapFSRSCardID(_ rawID: String, chapterMap: [String: ChapterTarget]) -> String {
        guard rawID.hasPrefix("fsrs-"), let target = chapterMap["ch-\(rawID.dropFirst(5))"] else { return rawID }
        return target.chapterID.hasPrefix("ch-") ? "fsrs-\(target.chapterID.dropFirst(3))" : rawID
    }

    private static func remapFSRSCardStates(_ states: [String: FSRSCardState], chapterMap: [String: ChapterTarget]) -> [String: FSRSCardState] {
        var merged: [String: FSRSCardState] = [:]
        for (rawKey, state) in states {
            let targetID = remapFSRSCardID(rawKey, chapterMap: chapterMap)
            let remapped = FSRSCardState(
                cardID: targetID, stabilityDays: state.stabilityDays, intervalDays: state.intervalDays,
                repetitions: state.repetitions, lapses: state.lapses, dueAt: state.dueAt,
                lastReviewedAt: state.lastReviewedAt, needsLessonReview: state.needsLessonReview,
                consecutiveMisses: state.consecutiveMisses, recentOutcomes: state.recentOutcomes, difficulty: state.difficulty
            )
            merged[targetID] = merged[targetID].map { mergeFSRSStates($0, remapped) } ?? remapped
        }
        return merged
    }

    private static func remapDailyReviewLedger(_ ledger: DailyReviewLedger?, chapterMap: [String: ChapterTarget]) -> DailyReviewLedger? {
        guard let ledger else { return nil }
        return DailyReviewLedger(
            dayKey: ledger.dayKey,
            completedFlashcardIDs: Set(ledger.completedFlashcardIDs.map { remapFSRSCardID($0, chapterMap: chapterMap) }),
            completedDrillCount: ledger.completedDrillCount
        )
    }

    private static func remapAttemptRecords(_ records: [LearningAttemptRecord], chapterMap: [String: ChapterTarget]) -> [LearningAttemptRecord] {
        records.map { record in
            let target = record.chapterID.flatMap { chapterMap[$0] }
            return LearningAttemptRecord(
                id: record.id, timestamp: record.timestamp, pillar: target?.pillar ?? record.pillar,
                chapterID: target?.chapterID ?? record.chapterID,
                objectiveID: remapObjectiveID(record.objectiveID, fallbackTarget: target, chapterMap: chapterMap),
                source: record.source, isCorrect: record.isCorrect,
                matchedCount: record.matchedCount, expectedCount: record.expectedCount, mistakeTag: record.mistakeTag
            )
        }
    }

    private static func remapSkillMasteryStates(_ states: [String: SkillMasteryState], chapterMap: [String: ChapterTarget]) -> [String: SkillMasteryState] {
        var merged: [String: SkillMasteryState] = [:]
        for (rawKey, state) in states {
            let oldChapter = state.chapterID ?? (rawKey.hasPrefix("obj-ch-") ? String(rawKey.dropFirst(4)) : nil)
            let target = oldChapter.flatMap { chapterMap[$0] }
            let remapped = SkillMasteryState(
                objectiveID: remapObjectiveID(rawKey, fallbackTarget: target, chapterMap: chapterMap),
                pillar: target?.pillar ?? state.pillar, chapterID: target?.chapterID ?? state.chapterID,
                masteryScore: state.masteryScore, attemptCount: state.attemptCount, correctCount: state.correctCount,
                consecutiveMisses: state.consecutiveMisses, lastAttemptAt: state.lastAttemptAt,
                needsRemediation: state.needsRemediation, remediationCompletedAt: state.remediationCompletedAt
            )
            merged[remapped.objectiveID] = merged[remapped.objectiveID].map { mergeMasteryStates($0, remapped) } ?? remapped
        }
        return merged
    }

    private static func remapObjectiveID(_ rawID: String, fallbackTarget: ChapterTarget?, chapterMap: [String: ChapterTarget]) -> String {
        if rawID.hasPrefix("obj-ch-"), let target = chapterMap[String(rawID.dropFirst(4))] { return "obj-\(target.chapterID)" }
        if rawID.hasPrefix("obj-unit-"), let migrated = PillarID.migrating(rawValue: String(rawID.dropFirst(9))) { return "obj-unit-\(migrated.rawValue)" }
        return fallbackTarget.map { "obj-\($0.chapterID)" } ?? rawID
    }

    private static func mergeMasteryStates(_ lhs: SkillMasteryState, _ rhs: SkillMasteryState) -> SkillMasteryState {
        let newer = (rhs.lastAttemptAt ?? .distantPast) >= (lhs.lastAttemptAt ?? .distantPast) ? rhs : lhs
        let latestRemediation = [lhs.remediationCompletedAt, rhs.remediationCompletedAt].compactMap { $0 }.max()
        return SkillMasteryState(
            objectiveID: lhs.objectiveID, pillar: lhs.pillar, chapterID: lhs.chapterID ?? rhs.chapterID,
            masteryScore: max(lhs.masteryScore, rhs.masteryScore),
            attemptCount: lhs.attemptCount + rhs.attemptCount, correctCount: lhs.correctCount + rhs.correctCount,
            consecutiveMisses: newer.consecutiveMisses, lastAttemptAt: newer.lastAttemptAt,
            needsRemediation: newer.needsRemediation, remediationCompletedAt: latestRemediation
        )
    }

    private static func mergeFSRSStates(_ lhs: FSRSCardState, _ rhs: FSRSCardState) -> FSRSCardState {
        let newer = rhs.lastReviewedAt >= lhs.lastReviewedAt ? rhs : lhs
        return FSRSCardState(
            cardID: lhs.cardID, stabilityDays: max(lhs.stabilityDays, rhs.stabilityDays),
            intervalDays: max(lhs.intervalDays, rhs.intervalDays),
            repetitions: lhs.repetitions + rhs.repetitions, lapses: lhs.lapses + rhs.lapses,
            dueAt: min(lhs.dueAt, rhs.dueAt), lastReviewedAt: newer.lastReviewedAt,
            needsLessonReview: lhs.needsLessonReview || rhs.needsLessonReview,
            consecutiveMisses: newer.consecutiveMisses, recentOutcomes: newer.recentOutcomes, difficulty: newer.difficulty
        )
    }
}
