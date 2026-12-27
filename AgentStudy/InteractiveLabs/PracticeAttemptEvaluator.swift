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
                template: challenge.template,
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
        template: ExerciseTemplateKind? = nil,
        isPassed: Bool,
        requiresExactOrder: Bool,
        hasUnknownIDs: Bool,
        hasDuplicates: Bool,
        isOrderMismatchOnly: Bool
    ) -> String {
        if isPassed {
            if let template {
                return switch template {
                case .parsonsCodeBuilder: "代码块结构拼装正确"
                case .inlineCodeBlank: "代码填空全部正确"
                case .debugLineHunt: "问题代码行定位准确"
                case .traceStepPredict: "运行状态推演与预测正确"
                case .paramGuardSimulator: "参数与护栏配置全部达标"
                case .pipelineOrdering: "执行流水线顺序完全正确"
                }
            }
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
        if let template {
            return switch template {
            case .parsonsCodeBuilder: "代码块顺序或关键语句有遗漏"
            case .inlineCodeBlank: "仍有代码空位不匹配，请检查语法与参数"
            case .debugLineHunt: "仍有问题代码行未定位，请再检查关键字段"
            case .traceStepPredict: "状态流转或结果预测有偏差，请结合轨迹帧复核"
            case .paramGuardSimulator: "参数阈值或安全护栏尚未全部达标"
            case .pipelineOrdering: "执行阶段先后顺序或关键节点有误"
            }
        }
        return switch archetype {
        case .packetAssembly: "步骤顺序或关键字段有遗漏"
        case .toxicLineHunt: "仍有风险行未定位，请再检查底层字段"
        case .protocolRoutingStepper: "状态流转或边界条件判断有误"
        case .guardSwitchReplay: "安全护栏尚未形成完整防护"
        case .clinicTriage: "当前方案仍存在线上风险，请重新评估"
        }
    }

    /// Grades an inline code fill-in-the-blank exercise by comparing every blank slot's
    /// selected token ID against `InlineBlankSlot.expectedTokenID`.
    public static func evaluateInlineBlanks(
        challenge: LessonChallenge,
        selections: [String: String]
    ) -> PracticeEvaluationResult {
        guard let payload = challenge.exercisePayload?.inlineBlank, !payload.blanks.isEmpty else {
            return evaluate(challenge: challenge, selectedItemIDs: selections.sorted { $0.key < $1.key }.map(\.value))
        }
        let expectedIDs = payload.blanks.map(\.expectedTokenID)
        let selectedOrdered = payload.blanks.compactMap { slot -> String? in
            guard let chosen = selections[slot.id], !chosen.isEmpty else { return nil }
            return chosen
        }
        if selectedOrdered.isEmpty {
            return makeResult(
                id: "eval-inline-blank-fail-empty", isPassed: false, challenge: challenge,
                headline: "还有代码空位未填写",
                summary: "请点击代码区中的空位，并从下方词库选择准确项（共 \(payload.blanks.count) 处）。",
                matchedCount: 0, expectedCount: payload.blanks.count, selected: [], expected: expectedIDs
            )
        }
        var matched = 0
        var unfilled: [String] = []
        var mismatched: [String] = []
        for slot in payload.blanks {
            guard let chosen = selections[slot.id], !chosen.isEmpty else { unfilled.append(slot.label); continue }
            if chosen == slot.expectedTokenID { matched += 1 } else { mismatched.append(slot.label) }
        }
        let isPassed = matched == payload.blanks.count && unfilled.isEmpty
        let sig = payload.blanks.map { "\($0.id)=\(selections[$0.id] ?? "_")" }.joined(separator: "|")
        let headline = isPassed ? "代码填空全部正确"
            : !unfilled.isEmpty ? "还有 \(unfilled.count) 处空位未填写"
            : "有 \(mismatched.count) 处填空不匹配"
        let summary = isPassed ? challenge.successCelebration
            : !unfilled.isEmpty ? "请补全「\(unfilled.joined(separator: "、"))」。\(challenge.coaching.whatHit)"
            : "请检查「\(mismatched.joined(separator: "、"))」处的语法或参数值。\(challenge.coaching.whatHit)"
        return makeResult(
            id: "eval-inline-blank-\(isPassed ? "pass" : "fail")-\(sig)",
            isPassed: isPassed, challenge: challenge, headline: headline, summary: summary,
            matchedCount: matched, expectedCount: payload.blanks.count,
            selected: selectedOrdered, expected: expectedIDs
        )
    }

    /// Grades a parameter & guardrail simulator exercise by validating every slider range
    /// (`targetMin - 1e-6 <= val <= targetMax + 1e-6`) and every toggle expectation.
    public static func evaluateParamSimulator(
        challenge: LessonChallenge,
        sliderValues: [String: Double],
        enabledToggles: Set<String>
    ) -> PracticeEvaluationResult {
        guard let payload = challenge.exercisePayload?.paramSim else {
            return evaluate(challenge: challenge, selectedItemIDs: enabledToggles.sorted())
        }
        let expectedCount = payload.sliders.count + payload.toggles.count
        var matched = 0
        var passedRuleIDs: [String] = []
        var failedDetails: [String] = []

        for slider in payload.sliders {
            let val = sliderValues[slider.id] ?? slider.initialValue
            if val >= slider.targetMin - 1e-6 && val <= slider.targetMax + 1e-6 {
                matched += 1
                passedRuleIDs.append(slider.id)
            } else {
                let targetText = formatTargetRange(min: slider.targetMin, max: slider.targetMax, unit: slider.unit)
                let dir = val < slider.targetMin - 1e-6 ? "偏低" : "偏高"
                failedDetails.append("\(slider.label)\(dir)（建议 \(targetText)）")
            }
        }
        for toggle in payload.toggles {
            if enabledToggles.contains(toggle.id) == toggle.expectedOn {
                matched += 1
                passedRuleIDs.append(toggle.id)
            } else {
                failedDetails.append(toggle.expectedOn ? "缺少护栏「\(toggle.label)」" : "需关闭「\(toggle.label)」")
            }
        }

        let isPassed = expectedCount > 0 && failedDetails.isEmpty
        let sliderSig = payload.sliders
            .map { "\($0.id):\(String(format: "%.2f", sliderValues[$0.id] ?? $0.initialValue))" }
            .joined(separator: ",")
        let expectedRuleIDs = payload.sliders.map(\.id) + payload.toggles.map(\.id)
        let headline = isPassed ? "参数与护栏配置全部达标" : "仍有 \(failedDetails.count) 项参数或护栏未达标"
        let summary = isPassed
            ? (payload.passReadout.isEmpty ? challenge.successCelebration : payload.passReadout)
            : "未达标项：\(failedDetails.joined(separator: "；"))。\(challenge.coaching.whatHit)"
        return makeResult(
            id: "eval-param-sim-\(isPassed ? "pass" : "fail")-\(sliderSig)|\(enabledToggles.sorted().joined(separator: ","))",
            isPassed: isPassed, challenge: challenge, headline: headline, summary: summary,
            matchedCount: matched, expectedCount: expectedCount,
            selected: passedRuleIDs, expected: expectedRuleIDs
        )
    }

    /// Grades a dark-editor debug line hunt exercise using exact set equality against
    /// `payload.bugLineIDs` when authored, falling back to `challenge.correctItemIDs`.
    public static func evaluateDebugLines(
        challenge: LessonChallenge,
        selectedLineIDs: [String]
    ) -> PracticeEvaluationResult {
        guard let payload = challenge.exercisePayload?.debugHunt, !payload.bugLineIDs.isEmpty else {
            return evaluate(challenge: challenge, selectedItemIDs: selectedLineIDs)
        }
        let expected = payload.bugLineIDs
        let expectedSet = Set(expected)
        if selectedLineIDs.isEmpty {
            return makeResult(
                id: "eval-debug-lines-fail-empty", isPassed: false, challenge: challenge,
                headline: "还没选中问题代码行",
                summary: "请点击代码编辑器中存在漏洞或隐患的目标行，再提交验证。",
                matchedCount: 0, expectedCount: expectedSet.count, selected: [], expected: expected
            )
        }
        let validLineIDs = payload.lines.isEmpty ? Set(challenge.items.map(\.id)) : Set(payload.lines.map(\.id))
        var hasUnknown = false
        var uniqueValid: [String] = []
        var seen: Set<String> = []
        for lineID in selectedLineIDs {
            if validLineIDs.contains(lineID) {
                if seen.insert(lineID).inserted { uniqueValid.append(lineID) }
            } else {
                hasUnknown = true
            }
        }
        let selectedSet = Set(uniqueValid)
        let matched = selectedSet.intersection(expectedSet).count
        let isPassed = !hasUnknown && selectedSet == expectedSet
        let missing = expectedSet.subtracting(selectedSet).count
        let extra = selectedSet.subtracting(expectedSet).count
        let headline: String = isPassed ? "问题代码行定位准确"
            : hasUnknown ? "检测到无效代码行编号，请重新点选"
            : (extra > 0 && missing > 0) ? "误选了 \(extra) 行正常代码，还漏掉 \(missing) 处问题行"
            : extra > 0 ? "多选了 \(extra) 行正常代码，请取消误选"
            : "已找到 \(matched)/\(expectedSet.count) 处，还有 \(missing) 行问题未定位"
        return makeResult(
            id: "eval-debug-lines-\(isPassed ? "pass" : "fail")-\(selectedLineIDs.sorted().joined(separator: ","))",
            isPassed: isPassed, challenge: challenge, headline: headline,
            summary: isPassed ? challenge.successCelebration : challenge.coaching.whatHit,
            matchedCount: matched, expectedCount: expectedSet.count,
            selected: uniqueValid, expected: expected
        )
    }

    private static func makeResult(
        id: String, isPassed: Bool, challenge: LessonChallenge, headline: String, summary: String,
        matchedCount: Int, expectedCount: Int, selected: [String], expected: [String]
    ) -> PracticeEvaluationResult {
        PracticeEvaluationResult(
            id: id, isPassed: isPassed, archetype: challenge.archetype, headline: headline,
            summary: summary, coaching: challenge.coaching, matchedCount: matchedCount,
            expectedCount: expectedCount, selectedItemIDs: selected, correctItemIDs: expected
        )
    }

    private static func formatTargetRange(min: Double, max: Double, unit: String) -> String {
        let minText = formatNumeric(min)
        let maxText = formatNumeric(max)
        let suffix = unit.isEmpty ? "" : " \(unit)"
        return abs(min - max) < 1e-6 ? "\(minText)\(suffix)" : "\(minText)–\(maxText)\(suffix)"
    }

    private static func formatNumeric(_ value: Double) -> String {
        if abs(value.rounded() - value) < 1e-6 { return String(Int(value.rounded())) }
        return String(format: "%.2f", value)
            .replacingOccurrences(of: #"\.?0+$"#, with: "", options: .regularExpression)
    }
}
