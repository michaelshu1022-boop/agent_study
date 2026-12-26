import Foundation

/// Deterministic grading outcome returned by `PracticeAttemptEvaluator`
/// for interactive lab drills and micro-lesson challenges.
public struct AttemptEvaluationResult: Identifiable, Hashable, Sendable {
    public let id: String
    public let isPassed: Bool
    public let archetype: ChallengeArchetype
    public let headline: String
    public let summary: String
    public let coaching: CoachingFeedback
    public let matchedCount: Int
    public let expectedCount: Int
    public let selectedItemIDs: [String]
    public let correctItemIDs: [String]

    public init(
        id: String,
        isPassed: Bool,
        archetype: ChallengeArchetype,
        headline: String,
        summary: String,
        coaching: CoachingFeedback,
        matchedCount: Int,
        expectedCount: Int,
        selectedItemIDs: [String],
        correctItemIDs: [String]
    ) {
        self.id = id
        self.isPassed = isPassed
        self.archetype = archetype
        self.headline = headline
        self.summary = summary
        self.coaching = coaching
        self.matchedCount = matchedCount
        self.expectedCount = expectedCount
        self.selectedItemIDs = selectedItemIDs
        self.correctItemIDs = correctItemIDs
    }
}

/// Pure, deterministic, `Sendable` evaluator supporting all 5 `ChallengeArchetype`
/// cases with strict `requiresExactOrder` semantics and iOS 17.0 stdlib safety.
public enum PracticeAttemptEvaluator: Sendable {
    public static func evaluate(
        challenge: LessonChallenge,
        selectedItemIDs: [String]
    ) -> AttemptEvaluationResult {
        let expected = challenge.correctItemIDs
        if selectedItemIDs.isEmpty {
            return AttemptEvaluationResult(
                id: "eval-\(challenge.archetype.rawValue)-fail-empty",
                isPassed: false,
                archetype: challenge.archetype,
                headline: "还没选好作答项",
                summary: "请先点选至少 1 项，再提交验证。",
                coaching: challenge.coaching,
                matchedCount: 0,
                expectedCount: expected.count,
                selectedItemIDs: [],
                correctItemIDs: expected
            )
        }

        let validIDSet = Set(challenge.items.map(\.id))
        var seenIDs: Set<String> = []
        var hasUnknownIDs = false
        var hasDuplicates = false
        var validSelected: [String] = []
        var uniqueValidSelected: [String] = []

        for itemID in selectedItemIDs {
            if !seenIDs.insert(itemID).inserted { hasDuplicates = true }
            if validIDSet.contains(itemID) {
                validSelected.append(itemID)
                if !uniqueValidSelected.contains(itemID) { uniqueValidSelected.append(itemID) }
            } else {
                hasUnknownIDs = true
            }
        }

        let expectedSet = Set(expected)
        let hasExpected = !expected.isEmpty
        let isPassed: Bool
        let matchedCount: Int

        if challenge.requiresExactOrder {
            isPassed = hasExpected && !hasUnknownIDs && validSelected == expected
            matchedCount = countPositionalMatches(selected: selectedItemIDs, expected: expected)
        } else {
            isPassed = hasExpected
                && !hasUnknownIDs
                && !hasDuplicates
                && selectedItemIDs.count == expectedSet.count
                && Set(validSelected) == expectedSet
            matchedCount = countSetMatches(uniqueSelected: uniqueValidSelected, expectedSet: expectedSet)
        }

        let statusTag = isPassed ? "pass" : "fail"
        let deterministicID = "eval-\(challenge.archetype.rawValue)-\(statusTag)-\(selectedItemIDs.joined(separator: ","))"
        let orderMismatchOnly = challenge.requiresExactOrder
            && !hasUnknownIDs
            && validSelected.count == expected.count
            && Set(validSelected) == expectedSet

        return AttemptEvaluationResult(
            id: deterministicID,
            isPassed: isPassed,
            archetype: challenge.archetype,
            headline: makeHeadline(
                archetype: challenge.archetype,
                isPassed: isPassed,
                requiresExactOrder: challenge.requiresExactOrder,
                hasUnknownIDs: hasUnknownIDs,
                hasDuplicates: hasDuplicates,
                isOrderMismatchOnly: orderMismatchOnly
            ),
            summary: isPassed ? challenge.successCelebration : challenge.coaching.whatHit,
            coaching: challenge.coaching,
            matchedCount: matchedCount,
            expectedCount: expected.count,
            selectedItemIDs: selectedItemIDs,
            correctItemIDs: expected
        )
    }

    private static func countPositionalMatches(selected: [String], expected: [String]) -> Int {
        var matches = 0
        for index in 0..<min(selected.count, expected.count) where selected[index] == expected[index] {
            matches += 1
        }
        return matches
    }

    private static func countSetMatches(uniqueSelected: [String], expectedSet: Set<String>) -> Int {
        var matches = 0
        for itemID in uniqueSelected where expectedSet.contains(itemID) {
            matches += 1
        }
        return matches
    }

    private static func makeHeadline(
        archetype: ChallengeArchetype,
        isPassed: Bool,
        requiresExactOrder: Bool,
        hasUnknownIDs: Bool,
        hasDuplicates: Bool,
        isOrderMismatchOnly: Bool
    ) -> String {
        if isPassed {
            return switch archetype {
            case .packetAssembly: "协议顺序完全正确"
            case .toxicLineHunt: "风险代码已准确定位"
            case .protocolRoutingStepper: "流程与选型判断正确"
            case .guardSwitchReplay: "安全护栏配置达标"
            case .clinicTriage: "故障修复方案正确"
            }
        }
        if hasUnknownIDs { return "检测到无效选项，请重新作答" }
        if !requiresExactOrder && hasDuplicates { return "检测到重复选项，请取消重复后重试" }
        if isOrderMismatchOnly { return "步骤选对了，但先后顺序有误" }
        return switch archetype {
        case .packetAssembly: "步骤顺序或关键字段有遗漏"
        case .toxicLineHunt: "仍有风险行未定位，请再检查底层字段"
        case .protocolRoutingStepper: "状态流转或边界条件判断有误"
        case .guardSwitchReplay: "安全护栏尚未形成完整防护"
        case .clinicTriage: "当前方案仍存在线上风险，请重新评估"
        }
    }
}
