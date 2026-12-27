import Foundation

/// Lossless schema v2 -> v4 and v3 -> v4 migration engine remapping all 63 legacy chapters (`ch-01-01..ch-09-07`),
/// card numbers (`1...63` / v3 `1...56` -> `1...64`), mastery states, FSRS seeds, capstones, and personal notes
/// onto the canonical 8-unit × 8-lesson Agent Engineering Roadmap (`AgentStudy` target only).
public enum CurriculumMigrationEngine: Sendable {
    public struct ChapterTarget: Hashable, Sendable {
        public let chapterID: String
        public let cardNumber: Int
        public let pillar: PillarID

        public init(unit: Int, lesson: Int) {
            let safeUnit = min(8, max(1, unit))
            let safeLesson = min(8, max(1, lesson))
            self.chapterID = "ch-0\(safeUnit)-0\(safeLesson)"
            self.cardNumber = (safeUnit - 1) * 8 + safeLesson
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

    /// Complete 63-entry legacy chapter mapping (`ch-01-01`..`ch-09-07` -> `ch-01-01`..`ch-08-07`).
    public static let legacyChapterMap: [String: ChapterTarget] = [
        // Old Unit 01: mcp (#01..#07)
        "ch-01-01": .init(unit: 3, lesson: 2), "ch-01-02": .init(unit: 3, lesson: 2), "ch-01-03": .init(unit: 3, lesson: 3),
        "ch-01-04": .init(unit: 3, lesson: 4), "ch-01-05": .init(unit: 3, lesson: 3), "ch-01-06": .init(unit: 3, lesson: 4),
        "ch-01-07": .init(unit: 8, lesson: 2),
        // Old Unit 02: skills (#08..#14)
        "ch-02-01": .init(unit: 3, lesson: 5), "ch-02-02": .init(unit: 3, lesson: 5), "ch-02-03": .init(unit: 3, lesson: 5),
        "ch-02-04": .init(unit: 3, lesson: 5), "ch-02-05": .init(unit: 3, lesson: 5), "ch-02-06": .init(unit: 4, lesson: 3),
        "ch-02-07": .init(unit: 3, lesson: 5),
        // Old Unit 03: a2a (#15..#21)
        "ch-03-01": .init(unit: 6, lesson: 4), "ch-03-02": .init(unit: 6, lesson: 4), "ch-03-03": .init(unit: 6, lesson: 4),
        "ch-03-04": .init(unit: 6, lesson: 4), "ch-03-05": .init(unit: 6, lesson: 5), "ch-03-06": .init(unit: 6, lesson: 5),
        "ch-03-07": .init(unit: 6, lesson: 5),
        // Old Unit 04: agent-harness (#22..#28)
        "ch-04-01": .init(unit: 2, lesson: 3), "ch-04-02": .init(unit: 4, lesson: 6), "ch-04-03": .init(unit: 8, lesson: 1),
        "ch-04-04": .init(unit: 7, lesson: 5), "ch-04-05": .init(unit: 5, lesson: 5), "ch-04-06": .init(unit: 3, lesson: 6),
        "ch-04-07": .init(unit: 7, lesson: 3),
        // Old Unit 05: multi-agent (#29..#35)
        "ch-05-01": .init(unit: 6, lesson: 1), "ch-05-02": .init(unit: 6, lesson: 3), "ch-05-03": .init(unit: 6, lesson: 2),
        "ch-05-04": .init(unit: 6, lesson: 6), "ch-05-05": .init(unit: 6, lesson: 6), "ch-05-06": .init(unit: 6, lesson: 7),
        "ch-05-07": .init(unit: 6, lesson: 7),
        // Old Unit 06: frontier-topics (#36..#42)
        "ch-06-01": .init(unit: 3, lesson: 7), "ch-06-02": .init(unit: 5, lesson: 7), "ch-06-03": .init(unit: 1, lesson: 6),
        "ch-06-04": .init(unit: 7, lesson: 6), "ch-06-05": .init(unit: 7, lesson: 7), "ch-06-06": .init(unit: 8, lesson: 3),
        "ch-06-07": .init(unit: 8, lesson: 3),
        // Old Unit 07: react-loop-langgraph (#43..#49)
        "ch-07-01": .init(unit: 2, lesson: 1), "ch-07-02": .init(unit: 2, lesson: 4), "ch-07-03": .init(unit: 2, lesson: 3),
        "ch-07-04": .init(unit: 4, lesson: 2), "ch-07-05": .init(unit: 5, lesson: 4), "ch-07-06": .init(unit: 5, lesson: 5),
        "ch-07-07": .init(unit: 5, lesson: 4),
        // Old Unit 08: pi-deepseek-harness (legacy cards 50..56)
        "ch-08-01": .init(unit: 2, lesson: 6), "ch-08-02": .init(unit: 4, lesson: 6), "ch-08-03": .init(unit: 8, lesson: 4),
        "ch-08-04": .init(unit: 8, lesson: 6), "ch-08-05": .init(unit: 2, lesson: 7), "ch-08-06": .init(unit: 8, lesson: 5),
        "ch-08-07": .init(unit: 2, lesson: 7),
        // Old Unit 09: career-interview-arena (legacy cards 57..63)
        "ch-09-01": .init(unit: 8, lesson: 7), "ch-09-02": .init(unit: 8, lesson: 6), "ch-09-03": .init(unit: 7, lesson: 1),
        "ch-09-04": .init(unit: 7, lesson: 2), "ch-09-05": .init(unit: 8, lesson: 7), "ch-09-06": .init(unit: 8, lesson: 7),
        "ch-09-07": .init(unit: 8, lesson: 7)
    ]

    /// Complete 63-entry legacy card number mapping (`1...63` -> `1...64`), derived from `legacyChapterMap`.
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

    /// Maps all 9 legacy capstone IDs to the 8 canonical capstone IDs.
    public static let legacyCapstoneMap: [String: String] = [
        "capstone-mcp-2026": "capstone-tools-env",
        "capstone-agent-skills": "capstone-tools-env",
        "capstone-a2a-agui": "capstone-multi-agent",
        "capstone-agent-harness": "capstone-memory-context",
        "capstone-multi-agent": "capstone-multi-agent",
        "capstone-frontier-security": "capstone-production-eng",
        "capstone-react-langgraph": "capstone-agentic-workflow",
        "capstone-pi-deepseek": "capstone-production-eng",
        "capstone-otel-evals": "capstone-eval-reliability"
    ]

    /// Complete 45-entry legacy capstone checklist mapping (`e81c15b` -> canonical 8-unit v3 capstones).
    public static let legacyCapstoneCheckMap: [String: CapstoneCheckTarget] = [
        // Legacy capstone-react-langgraph (5)
        "lg-checkpointer-resume": .init(projectID: "capstone-agentic-workflow", checkID: "wf-checkpointer-resume"),
        "lg-interrupt-approval": .init(projectID: "capstone-agentic-workflow", checkID: "wf-idempotent-interrupt"),
        "lg-loop-breaker": .init(projectID: "capstone-agent-core", checkID: "core-four-breakers"),
        "lg-time-travel": .init(projectID: "capstone-agentic-workflow", checkID: "wf-time-travel-branch"),
        "lg-structured-schema": .init(projectID: "capstone-agentic-workflow", checkID: "wf-routing-evaluator"),
        // Legacy capstone-mcp-2026 (5)
        "mcp-stateless-sep2243": .init(projectID: "capstone-tools-env", checkID: "tools-mcp-stateless-sep2243"),
        "mcp-stderr-isolation": .init(projectID: "capstone-tools-env", checkID: "tools-stdio-elicitation"),
        "mcp-elicitation-form": .init(projectID: "capstone-tools-env", checkID: "tools-stdio-elicitation"),
        "mcp-oauth-cimd": .init(projectID: "capstone-tools-env", checkID: "tools-oauth-cimd"),
        "mcp-schema-hash-guard": .init(projectID: "capstone-tools-env", checkID: "tools-oauth-cimd"),
        // Legacy capstone-agent-skills (5)
        "skills-metadata-budget": .init(projectID: "capstone-tools-env", checkID: "tools-skill-progressive-load"),
        "skills-progressive-load": .init(projectID: "capstone-tools-env", checkID: "tools-skill-progressive-load"),
        "skills-runtime-boundary": .init(projectID: "capstone-tools-env", checkID: "tools-fs-path-guard"),
        "skills-deterministic-script": .init(projectID: "capstone-tools-env", checkID: "tools-skill-progressive-load"),
        "skills-cross-host-check": .init(projectID: "capstone-tools-env", checkID: "tools-skill-progressive-load"),
        // Legacy capstone-agent-harness (5)
        "harness-sandbox-egress": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-proxy-swap"),
        "harness-four-tier-memory": .init(projectID: "capstone-memory-context", checkID: "mem-four-tier-loop"),
        "harness-kv-cache-prefix": .init(projectID: "capstone-memory-context", checkID: "mem-kv-cache-prefix"),
        "harness-secret-proxy": .init(projectID: "capstone-production-eng", checkID: "prod-sandbox-proxy-swap"),
        "harness-compaction-errors": .init(projectID: "capstone-memory-context", checkID: "mem-compaction-keep-errors"),
        // Legacy capstone-a2a-agui (5)
        "a2a-agent-card": .init(projectID: "capstone-multi-agent", checkID: "ma-a2a-card-jws"),
        "a2a-task-state-machine": .init(projectID: "capstone-multi-agent", checkID: "ma-a2a-task-ssrf"),
        "a2a-agui-shared-state": .init(projectID: "capstone-agentic-workflow", checkID: "wf-agui-state-delta"),
        "a2a-blackbox-artifacts": .init(projectID: "capstone-multi-agent", checkID: "ma-a2a-task-ssrf"),
        "a2a-timeout-retry": .init(projectID: "capstone-eval-reliability", checkID: "eval-fallback-barge-in"),
        // Legacy capstone-multi-agent (5)
        "ma-role-handoff-contract": .init(projectID: "capstone-multi-agent", checkID: "ma-swarm-hop-contract"),
        "ma-hop-loop-guard": .init(projectID: "capstone-multi-agent", checkID: "ma-swarm-hop-contract"),
        "ma-subagent-isolation": .init(projectID: "capstone-multi-agent", checkID: "ma-worktree-isolation"),
        "ma-copilot-approval": .init(projectID: "capstone-agentic-workflow", checkID: "wf-idempotent-interrupt"),
        "ma-baseline-benchmark": .init(projectID: "capstone-multi-agent", checkID: "ma-single-vs-multi-cost"),
        // Legacy capstone-pi-deepseek (5)
        "pi-minimal-core": .init(projectID: "capstone-agent-core", checkID: "core-pi-minimal-tools"),
        "pi-deepseek-reasoning-replay": .init(projectID: "capstone-agent-core", checkID: "core-deepseek-reasoning"),
        "pi-strict-schema-dsml": .init(projectID: "capstone-agent-core", checkID: "core-deepseek-reasoning"),
        "pi-disk-cache-stability": .init(projectID: "capstone-production-eng", checkID: "prod-concurrency-cache-budget"),
        "pi-extension-hook": .init(projectID: "capstone-agent-core", checkID: "core-pi-minimal-tools"),
        // Legacy capstone-frontier-security (5)
        "sec-owasp-asi-redteam": .init(projectID: "capstone-production-eng", checkID: "prod-owasp-asi-redteam"),
        "sec-camel-dual-plane": .init(projectID: "capstone-production-eng", checkID: "prod-camel-taint-gate"),
        "sec-taint-policy-gate": .init(projectID: "capstone-production-eng", checkID: "prod-camel-taint-gate"),
        "sec-gui-visual-guard": .init(projectID: "capstone-production-eng", checkID: "prod-camel-taint-gate"),
        "sec-voice-barge-in": .init(projectID: "capstone-eval-reliability", checkID: "eval-fallback-barge-in"),
        // Legacy capstone-otel-evals (5)
        "eval-otel-genai-spans": .init(projectID: "capstone-eval-reliability", checkID: "eval-otel-genai-spans"),
        "eval-golden-trajectory": .init(projectID: "capstone-eval-reliability", checkID: "eval-golden-60-trajectory"),
        "eval-pass-k-reliability": .init(projectID: "capstone-eval-reliability", checkID: "eval-pass-k-ci-gate"),
        "eval-2026-benchmarks": .init(projectID: "capstone-eval-reliability", checkID: "eval-readonly-anti-hack"),
        "eval-cost-ci-gate": .init(projectID: "capstone-eval-reliability", checkID: "eval-pass-k-ci-gate")
    ]

    public static func migrateChapterID(_ legacyID: String) -> String {
        legacyChapterMap[legacyID]?.chapterID ?? legacyID
    }

    public static func migrateCardNumber(_ legacyNumber: Int) -> Int {
        legacyCardNumberMap[legacyNumber] ?? min(64, max(1, legacyNumber))
    }

    /// Lossless bijection remapping R8 v3 card numbers (`1...56`, 7/unit) onto R9 v4 (`1...64`, 8/unit),
    /// leaving slots `{8, 16, 24, 32, 40, 48, 56, 64}` free for the 8 appended lessons (`ch-01-08`..`ch-08-08`).
    public static func migrateV3CardNumberToV4(_ v3Card: Int) -> Int {
        guard (1...56).contains(v3Card) else { return min(64, max(1, v3Card)) }
        return ((v3Card - 1) / 7) * 8 + ((v3Card - 1) % 7) + 1
    }

    public static func migrateV3CardNumbersToV4(_ numbers: Set<Int>) -> Set<Int> {
        Set(numbers.filter { $0 > 0 }.map(migrateV3CardNumberToV4))
    }

    public static func migrateChapterIDs(_ ids: Set<String>) -> Set<String> {
        Set(ids.map(migrateChapterID))
    }

    public static func migrateCardNumbers(_ numbers: Set<Int>) -> Set<Int> {
        Set(numbers.filter { $0 > 0 }.map(migrateCardNumber))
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

    public static func migrateSkillMasteryStates(_ states: [String: SkillMasteryState]) -> [String: SkillMasteryState] {
        var merged: [String: SkillMasteryState] = [:]
        for (rawKey, state) in states {
            let remapped = remapMasteryState(key: rawKey, state: state)
            if let existing = merged[remapped.objectiveID] {
                merged[remapped.objectiveID] = mergeMasteryStates(existing, remapped)
            } else {
                merged[remapped.objectiveID] = remapped
            }
        }
        return merged
    }

    public static func migrateFSRSCardStates(_ states: [String: FSRSCardState]) -> [String: FSRSCardState] {
        var merged: [String: FSRSCardState] = [:]
        for (rawKey, state) in states {
            let targetID = migrateFSRSCardID(rawKey)
            let remapped = FSRSCardState(
                cardID: targetID, stabilityDays: state.stabilityDays, intervalDays: state.intervalDays,
                repetitions: state.repetitions, lapses: state.lapses, dueAt: state.dueAt,
                lastReviewedAt: state.lastReviewedAt, needsLessonReview: state.needsLessonReview,
                consecutiveMisses: state.consecutiveMisses, recentOutcomes: state.recentOutcomes,
                difficulty: state.difficulty
            )
            merged[targetID] = merged[targetID].map { mergeFSRSStates($0, remapped) } ?? remapped
        }
        return merged
    }

    public static func migrateDailyReviewLedger(_ ledger: DailyReviewLedger?) -> DailyReviewLedger? {
        guard let ledger else { return nil }
        return DailyReviewLedger(
            dayKey: ledger.dayKey,
            completedFlashcardIDs: Set(ledger.completedFlashcardIDs.map(migrateFSRSCardID)),
            completedDrillCount: ledger.completedDrillCount
        )
    }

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

    public static func migrateAttemptRecords(_ records: [LearningAttemptRecord]) -> [LearningAttemptRecord] {
        records.map { record in
            let target = record.chapterID.flatMap { legacyChapterMap[$0] }
            return LearningAttemptRecord(
                id: record.id, timestamp: record.timestamp, pillar: target?.pillar ?? record.pillar,
                chapterID: target?.chapterID ?? record.chapterID,
                objectiveID: migrateObjectiveID(record.objectiveID, fallbackTarget: target),
                source: record.source, isCorrect: record.isCorrect,
                matchedCount: record.matchedCount, expectedCount: record.expectedCount, mistakeTag: record.mistakeTag
            )
        }
    }

    public static func migratePersonalNotesSnapshot(_ snapshot: PersonalNotesSnapshot) -> PersonalNotesSnapshot {
        let migratedNotes = snapshot.notes.map { note -> PersonalNote in
            var copy = note
            if let legacyChapter = note.linkedChapterID, let target = legacyChapterMap[legacyChapter] {
                copy.linkedChapterID = target.chapterID
                copy.linkedPillar = target.pillar
            }
            if let legacyCard = note.linkedCardNumber, legacyCard > 0 {
                let migratedCard = migrateCardNumber(legacyCard)
                copy.linkedCardNumber = migratedCard
                if note.linkedChapterID == nil {
                    let unitIndex = (migratedCard - 1) / 8
                    if PillarID.learningOrder.indices.contains(unitIndex) {
                        copy.linkedPillar = PillarID.learningOrder[unitIndex]
                    }
                }
            }
            return copy
        }
        var migratedCollections: [Int: Set<UUID>] = [:]
        for (cardNumber, collectionIDs) in snapshot.savedCardCollections where cardNumber > 0 && !collectionIDs.isEmpty {
            migratedCollections[migrateCardNumber(cardNumber), default: []].formUnion(collectionIDs)
        }
        return PersonalNotesSnapshot(
            schemaVersion: PersonalNotesSnapshot.currentSchemaVersion,
            notes: migratedNotes, collections: snapshot.collections,
            savedCardCollections: migratedCollections, updatedAt: snapshot.updatedAt
        )
    }

    /// Lossless schema v3 -> v4 progress migration: remaps card numbers (`1...56` -> `1...64`)
    /// while preserving 100% of existing `completedChapterIDs`, FSRS states, streaks, and mastery records.
    public static func migrateV3ProgressSnapshotToV4(_ snapshot: StudyProgressSnapshot) -> StudyProgressSnapshot {
        StudyProgressSnapshot(
            schemaVersion: StudyProgressSnapshot.currentSchemaVersion,
            completedChapterIDs: snapshot.completedChapterIDs,
            unlockedCardNumbers: migrateV3CardNumbersToV4(snapshot.unlockedCardNumbers),
            favoriteCardNumbers: migrateV3CardNumbersToV4(snapshot.favoriteCardNumbers),
            masteredCardNumbers: migrateV3CardNumbersToV4(snapshot.masteredCardNumbers),
            streakDays: snapshot.streakDays,
            freezeShields: snapshot.freezeShields,
            activePillar: snapshot.activePillar,
            lastStudiedChapterID: snapshot.lastStudiedChapterID,
            lastStudyDayKey: snapshot.lastStudyDayKey,
            lastShieldConsumedDayKey: snapshot.lastShieldConsumedDayKey,
            previousStreakBeforeBreak: snapshot.previousStreakBeforeBreak,
            updatedAt: snapshot.updatedAt,
            fsrsCardStates: snapshot.fsrsCardStates,
            dailyReviewLedger: snapshot.dailyReviewLedger,
            weekendShieldSnooze: snapshot.weekendShieldSnooze,
            careerSelfAuditIDs: snapshot.careerSelfAuditIDs,
            learnerProfile: snapshot.learnerProfile,
            skillMasteryStates: snapshot.skillMasteryStates,
            attemptRecords: snapshot.attemptRecords,
            skippedUnitPillars: snapshot.skippedUnitPillars,
            unitExamScores: snapshot.unitExamScores,
            completedCapstoneChecks: snapshot.completedCapstoneChecks
        )
    }

    /// Lossless schema v2 -> v3 personal-notes migration: remaps `linkedCardNumber` and
    /// `savedCardCollections` keys from R8 v3 (`1...56`) onto R9 v4 (`1...64`).
    public static func migrateV2PersonalNotesToV3(_ snapshot: PersonalNotesSnapshot) -> PersonalNotesSnapshot {
        let migratedNotes = snapshot.notes.map { note -> PersonalNote in
            var copy = note
            if let v3Card = note.linkedCardNumber, v3Card > 0 {
                let migratedCard = migrateV3CardNumberToV4(v3Card)
                copy.linkedCardNumber = migratedCard
                if note.linkedChapterID == nil {
                    let unitIndex = (migratedCard - 1) / 8
                    if PillarID.learningOrder.indices.contains(unitIndex) {
                        copy.linkedPillar = PillarID.learningOrder[unitIndex]
                    }
                }
            }
            return copy
        }
        var migratedCollections: [Int: Set<UUID>] = [:]
        for (cardNumber, collectionIDs) in snapshot.savedCardCollections where cardNumber > 0 && !collectionIDs.isEmpty {
            migratedCollections[migrateV3CardNumberToV4(cardNumber), default: []].formUnion(collectionIDs)
        }
        return PersonalNotesSnapshot(
            schemaVersion: PersonalNotesSnapshot.currentSchemaVersion,
            notes: migratedNotes, collections: snapshot.collections,
            savedCardCollections: migratedCollections, updatedAt: snapshot.updatedAt
        )
    }

    private static func migrateFSRSCardID(_ rawID: String) -> String {
        guard rawID.hasPrefix("fsrs-") else { return rawID }
        guard let target = legacyChapterMap["ch-\(rawID.dropFirst(5))"] else { return rawID }
        return target.chapterID.hasPrefix("ch-") ? "fsrs-\(target.chapterID.dropFirst(3))" : rawID
    }

    private static func migrateObjectiveID(_ rawID: String, fallbackTarget: ChapterTarget?) -> String {
        if rawID.hasPrefix("obj-ch-"), let target = legacyChapterMap[String(rawID.dropFirst(4))] {
            return "obj-\(target.chapterID)"
        }
        if rawID.hasPrefix("obj-unit-"), let migrated = PillarID.migrating(rawValue: String(rawID.dropFirst(9))) {
            return "obj-unit-\(migrated.rawValue)"
        }
        return fallbackTarget.map { "obj-\($0.chapterID)" } ?? rawID
    }

    private static func remapMasteryState(key: String, state: SkillMasteryState) -> SkillMasteryState {
        let legacyChapter = state.chapterID ?? (key.hasPrefix("obj-ch-") ? String(key.dropFirst(4)) : nil)
        let target = legacyChapter.flatMap { legacyChapterMap[$0] }
        return SkillMasteryState(
            objectiveID: migrateObjectiveID(key, fallbackTarget: target),
            pillar: target?.pillar ?? state.pillar, chapterID: target?.chapterID ?? state.chapterID,
            masteryScore: state.masteryScore, attemptCount: state.attemptCount, correctCount: state.correctCount,
            consecutiveMisses: state.consecutiveMisses, lastAttemptAt: state.lastAttemptAt,
            needsRemediation: state.needsRemediation, remediationCompletedAt: state.remediationCompletedAt
        )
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
            consecutiveMisses: newer.consecutiveMisses, recentOutcomes: newer.recentOutcomes,
            difficulty: newer.difficulty
        )
    }
}
