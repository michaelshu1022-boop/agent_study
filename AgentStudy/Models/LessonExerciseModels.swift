import Foundation

/// Dedicated dark-editor code snippet cleanly separated from concept prose,
/// complete with simulated terminal output for one-tap preview.
public struct CodeExampleBlock: Codable, Hashable, Sendable {
    public let title: String
    public let language: String
    public let code: String
    public let simulatedOutput: String
    public let outputLabel: String

    private enum CodingKeys: String, CodingKey {
        case title, language, code, simulatedOutput, outputLabel
    }

    public init(
        title: String, language: String, code: String,
        simulatedOutput: String, outputLabel: String = "运行输出"
    ) {
        self.title = title
        self.language = language
        self.code = code
        self.simulatedOutput = simulatedOutput
        self.outputLabel = outputLabel
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        title = try c.decode(String.self, forKey: .title)
        language = try c.decode(String.self, forKey: .language)
        code = try c.decode(String.self, forKey: .code)
        simulatedOutput = try c.decode(String.self, forKey: .simulatedOutput)
        outputLabel = try c.decodeIfPresent(String.self, forKey: .outputLabel) ?? "运行输出"
    }
}

/// Canonical 6 IT-native hands-on exercise templates used across micro-lessons.
public enum ExerciseTemplateKind: String, Codable, CaseIterable, Hashable, Sendable {
    case parsonsCodeBuilder = "parsons_code_builder"
    case inlineCodeBlank = "inline_code_blank"
    case debugLineHunt = "debug_line_hunt"
    case traceStepPredict = "trace_step_predict"
    case paramGuardSimulator = "param_guard_simulator"
    case pipelineOrdering = "pipeline_ordering"

    public var displayTitle: String {
        switch self {
        case .parsonsCodeBuilder: "代码积木拼装"
        case .inlineCodeBlank: "代码行内填空"
        case .debugLineHunt: "终端找 Bug 排雷"
        case .traceStepPredict: "单步追踪预测"
        case .paramGuardSimulator: "参数与护栏仿真"
        case .pipelineOrdering: "执行流水线排序"
        }
    }

    public var shortBadge: String {
        switch self {
        case .parsonsCodeBuilder: "代码拼装"
        case .inlineCodeBlank: "行内填空"
        case .debugLineHunt: "代码排雷"
        case .traceStepPredict: "单步推演"
        case .paramGuardSimulator: "参数仿真"
        case .pipelineOrdering: "流程排序"
        }
    }

    public var symbolName: String {
        switch self {
        case .parsonsCodeBuilder: "square.stack.3d.up.fill"
        case .inlineCodeBlank: "curlybraces.square.fill"
        case .debugLineHunt: "ladybug.fill"
        case .traceStepPredict: "arrow.triangle.branch"
        case .paramGuardSimulator: "slider.horizontal.3"
        case .pipelineOrdering: "list.number"
        }
    }

    public var actionHint: String {
        switch self {
        case .parsonsCodeBuilder: "按执行顺序点选代码块填入插槽"
        case .inlineCodeBlank: "点击代码空位，从下方词库选择准确语法项"
        case .debugLineHunt: "在代码编辑器中点选存在漏洞或隐患的目标行"
        case .traceStepPredict: "逐步回放运行状态，再预测下一步输出"
        case .paramGuardSimulator: "调节参数滑块并配置安全护栏，直到校验通过"
        case .pipelineOrdering: "按实际执行阶段先后顺序排列流水线节点"
        }
    }
}

/// Structured code frame metadata for Parsons-style code/JSON block assembly exercises.
public struct ParsonsPayload: Codable, Hashable, Sendable {
    public let language: String
    public let headerTitle: String
    public let prefixLines: [String]
    public let suffixLines: [String]
    public let slotCount: Int

    private enum CodingKeys: String, CodingKey {
        case language, headerTitle, prefixLines, suffixLines, slotCount
    }

    public init(
        language: String, headerTitle: String,
        prefixLines: [String] = [], suffixLines: [String] = [], slotCount: Int
    ) {
        self.language = language
        self.headerTitle = headerTitle
        self.prefixLines = prefixLines
        self.suffixLines = suffixLines
        self.slotCount = slotCount
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        language = try c.decodeIfPresent(String.self, forKey: .language) ?? "json"
        headerTitle = try c.decodeIfPresent(String.self, forKey: .headerTitle) ?? "代码结构拼装"
        prefixLines = try c.decodeIfPresent([String].self, forKey: .prefixLines) ?? []
        suffixLines = try c.decodeIfPresent([String].self, forKey: .suffixLines) ?? []
        slotCount = try c.decode(Int.self, forKey: .slotCount)
    }
}

/// Single interactive blank slot referenced by `{{id}}` inside `InlineBlankPayload.codeLines`.
public struct InlineBlankSlot: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let expectedTokenID: String

    public init(id: String, label: String, expectedTokenID: String) {
        self.id = id
        self.label = label
        self.expectedTokenID = expectedTokenID
    }
}

/// Code snippet containing `{{blank_id}}` placeholders paired with a tappable token bank.
public struct InlineBlankPayload: Codable, Hashable, Sendable {
    public let language: String
    public let headerTitle: String
    public let codeLines: [String]
    public let blanks: [InlineBlankSlot]
    public let tokenBank: [ChallengeItem]

    public init(
        language: String, headerTitle: String, codeLines: [String],
        blanks: [InlineBlankSlot], tokenBank: [ChallengeItem]
    ) {
        self.language = language
        self.headerTitle = headerTitle
        self.codeLines = codeLines
        self.blanks = blanks
        self.tokenBank = tokenBank
    }
}

/// Numbered source line rendered in the dark debug-hunt editor.
public struct DebugHuntLine: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let lineNumber: Int
    public let code: String
    public let faultCallout: String?

    public init(id: String, lineNumber: Int, code: String, faultCallout: String? = nil) {
        self.id = id
        self.lineNumber = lineNumber
        self.code = code
        self.faultCallout = faultCallout
    }
}

/// Interactive code-auditing exercise where learners tap exact buggy or unsafe lines.
public struct DebugHuntPayload: Codable, Hashable, Sendable {
    public let language: String
    public let headerTitle: String
    public let lines: [DebugHuntLine]
    public let bugLineIDs: [String]
    public let hintBadge: String

    private enum CodingKeys: String, CodingKey {
        case language, headerTitle, lines, bugLineIDs, hintBadge
    }

    public init(
        language: String, headerTitle: String, lines: [DebugHuntLine],
        bugLineIDs: [String], hintBadge: String = "点击问题代码行"
    ) {
        self.language = language
        self.headerTitle = headerTitle
        self.lines = lines
        self.bugLineIDs = bugLineIDs
        self.hintBadge = hintBadge
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        language = try c.decode(String.self, forKey: .language)
        headerTitle = try c.decode(String.self, forKey: .headerTitle)
        lines = try c.decode([DebugHuntLine].self, forKey: .lines)
        bugLineIDs = try c.decode([String].self, forKey: .bugLineIDs)
        hintBadge = try c.decodeIfPresent(String.self, forKey: .hintBadge) ?? "点击问题代码行"
    }
}

/// Single runtime frame inspected during a trace step-through exercise.
public struct TraceStepFrame: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let stepLabel: String
    public let actor: String
    public let eventSummary: String
    public let stateSnapshot: String

    public init(id: String, stepLabel: String, actor: String, eventSummary: String, stateSnapshot: String) {
        self.id = id
        self.stepLabel = stepLabel
        self.actor = actor
        self.eventSummary = eventSummary
        self.stateSnapshot = stateSnapshot
    }
}

/// Multi-frame Agent execution trace followed by an output-prediction prompt.
public struct TracePredictPayload: Codable, Hashable, Sendable {
    public let headerTitle: String
    public let frames: [TraceStepFrame]
    public let predictPrompt: String

    public init(headerTitle: String, frames: [TraceStepFrame], predictPrompt: String) {
        self.headerTitle = headerTitle
        self.frames = frames
        self.predictPrompt = predictPrompt
    }
}

/// Numeric slider constraint graded within `[targetMin, targetMax]` in a live parameter simulator.
public struct SimSliderRule: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let unit: String
    public let minValue: Double
    public let maxValue: Double
    public let step: Double
    public let initialValue: Double
    public let targetMin: Double
    public let targetMax: Double

    public init(
        id: String, label: String, unit: String, minValue: Double, maxValue: Double,
        step: Double, initialValue: Double, targetMin: Double, targetMax: Double
    ) {
        self.id = id
        self.label = label
        self.unit = unit
        self.minValue = minValue
        self.maxValue = maxValue
        self.step = step
        self.initialValue = initialValue
        self.targetMin = targetMin
        self.targetMax = targetMax
    }

    public func isSatisfied(by value: Double) -> Bool {
        value >= targetMin - 1e-6 && value <= targetMax + 1e-6
    }
}

/// Boolean safety guardrail toggle graded against `expectedOn` in a live parameter simulator.
public struct SimToggleRule: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let label: String
    public let detail: String
    public let initialOn: Bool
    public let expectedOn: Bool

    public init(id: String, label: String, detail: String, initialOn: Bool, expectedOn: Bool) {
        self.id = id
        self.label = label
        self.detail = detail
        self.initialOn = initialOn
        self.expectedOn = expectedOn
    }

    public func isSatisfied(by isOn: Bool) -> Bool { isOn == expectedOn }
}

/// Interactive parameter-tuning and guardrail-toggle simulation payload.
public struct ParamSimPayload: Codable, Hashable, Sendable {
    public let headerTitle: String
    public let scenarioSummary: String
    public let sliders: [SimSliderRule]
    public let toggles: [SimToggleRule]
    public let passReadout: String
    public let failReadout: String

    private enum CodingKeys: String, CodingKey {
        case headerTitle, scenarioSummary, sliders, toggles, passReadout, failReadout
    }

    public init(
        headerTitle: String, scenarioSummary: String,
        sliders: [SimSliderRule] = [], toggles: [SimToggleRule] = [],
        passReadout: String, failReadout: String
    ) {
        self.headerTitle = headerTitle
        self.scenarioSummary = scenarioSummary
        self.sliders = sliders
        self.toggles = toggles
        self.passReadout = passReadout
        self.failReadout = failReadout
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        headerTitle = try c.decode(String.self, forKey: .headerTitle)
        scenarioSummary = try c.decode(String.self, forKey: .scenarioSummary)
        sliders = try c.decodeIfPresent([SimSliderRule].self, forKey: .sliders) ?? []
        toggles = try c.decodeIfPresent([SimToggleRule].self, forKey: .toggles) ?? []
        passReadout = try c.decode(String.self, forKey: .passReadout)
        failReadout = try c.decode(String.self, forKey: .failReadout)
    }
}

/// Optional template-specific payload container attached to `LessonChallenge`.
public struct ExerciseTemplatePayload: Codable, Hashable, Sendable {
    public let parsons: ParsonsPayload?
    public let inlineBlank: InlineBlankPayload?
    public let debugHunt: DebugHuntPayload?
    public let tracePredict: TracePredictPayload?
    public let paramSim: ParamSimPayload?

    public init(
        parsons: ParsonsPayload? = nil, inlineBlank: InlineBlankPayload? = nil,
        debugHunt: DebugHuntPayload? = nil, tracePredict: TracePredictPayload? = nil,
        paramSim: ParamSimPayload? = nil
    ) {
        self.parsons = parsons
        self.inlineBlank = inlineBlank
        self.debugHunt = debugHunt
        self.tracePredict = tracePredict
        self.paramSim = paramSim
    }
}

/// Pure, deterministic SplitMix64 + FNV-1a shuffler for fresh per-attempt exercise ordering.
public enum LessonExerciseRandomizer: Sendable {
    public static func seededShuffle<T>(_ items: [T], seed: UInt64) -> [T] {
        guard items.count > 1 else { return items }
        var shuffled = items
        var state = seed == 0 ? 0x9E37_79B9_7F4A_7C15 : seed
        for index in stride(from: shuffled.count - 1, through: 1, by: -1) {
            let swapIndex = Int(nextSplitMix64(&state) % UInt64(index + 1))
            if swapIndex != index { shuffled.swapAt(index, swapIndex) }
        }
        return shuffled
    }

    public static func sessionSeed(lessonID: String, attemptCount: Int) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in lessonID.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x0000_0100_0000_01B3
        }
        var mixed = hash ^ (UInt64(bitPattern: Int64(attemptCount)) &* 0x9E37_79B9_7F4A_7C15)
        let finalized = nextSplitMix64(&mixed)
        return finalized == 0 ? 0xA5A5_5A5A_1234_5678 : finalized
    }

    /// Deterministic display order (`displayPosition -> originalIndex`) for a lesson's QuickCheck options.
    public static func quickCheckDisplayOrder(for lesson: MicroLesson) -> [Int] {
        let indices = Array(lesson.quickCheck.options.indices)
        let seed = sessionSeed(lessonID: lesson.id, attemptCount: 0) &+ 31
        return seededShuffle(indices, seed: seed)
    }

    /// Returns the 0-based displayed position of `lesson.quickCheck.correctIndex` after deterministic shuffling.
    public static func displayedQuickCheckCorrectIndex(for lesson: MicroLesson) -> Int {
        let displayOrder = quickCheckDisplayOrder(for: lesson)
        return displayOrder.firstIndex(of: lesson.quickCheck.correctIndex) ?? lesson.quickCheck.correctIndex
    }

    private static func nextSplitMix64(_ state: inout UInt64) -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
