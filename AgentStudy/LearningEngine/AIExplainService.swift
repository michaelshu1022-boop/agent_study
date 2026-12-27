import Foundation

/// Prompt lenses offered inside the contextual AI Explain drawer.
public enum AIExplainPromptMode: String, CaseIterable, Identifiable, Sendable {
    case summary, codeExample, commonPitfalls, counterexample

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .summary: "分步拆解"
        case .codeExample: "举个代码例子"
        case .commonPitfalls: "对比常见误区"
        case .counterexample: "看反例拆解"
        }
    }

    public var symbolName: String {
        switch self {
        case .summary: "list.number"
        case .codeExample: "chevron.left.forwardslash.chevron.right"
        case .commonPitfalls: "exclamationmark.triangle"
        case .counterexample: "arrow.uturn.backward.circle"
        }
    }

    public var accessibilityHint: String {
        switch self {
        case .summary: "按步骤梳理核心原理与落地要点"
        case .codeExample: "查看可对照的协议或代码片段与字段说明"
        case .commonPitfalls: "对比工程实践中的常见误区与正确做法"
        case .counterexample: "通过错误反例定位故障链路与修正方式"
        }
    }
}

/// Normalized contextual snapshot extracted from a `MicroLesson` or `VaultCardCatalogEntry`.
public struct AIExplainContext: Hashable, Sendable {
    public enum SourceKind: String, Hashable, Sendable { case lesson, vaultCard }

    public let sourceKind: SourceKind
    public let contextBadge, chapterCode, title, hookHeadline, plainSummary: String
    public let pillar: PillarID
    public let humanAnalogy: String?
    public let keyPoints, codeAnnotations, checklist: [String]
    public let protocolLabel, codeSnippet, oneLineMantra: String
    public let quickCheckCorrectOption, quickCheckWrongOption, quickCheckExplanation: String?
    public let coachingWhatHit, coachingProdBlast: String?
    public let evolutionLegacy, evolutionModern, evolutionMigration: String?

    public init(lesson: MicroLesson, chapterTitle: String? = nil) {
        let options = lesson.quickCheck.options
        let safeCorrect = options.indices.contains(lesson.quickCheck.correctIndex) ? options[lesson.quickCheck.correctIndex] : nil
        let safeWrong = options.enumerated().first { $0.offset != lesson.quickCheck.correctIndex }?.element
        let rawPayload = lesson.protocolDrawer.monoPayload.trimmingCharacters(in: .whitespacesAndNewlines)

        self.sourceKind = .lesson; self.contextBadge = "第 \(lesson.code) 课"; self.pillar = lesson.pillar
        self.chapterCode = lesson.code; self.title = chapterTitle ?? lesson.title
        self.hookHeadline = lesson.hookBlock.headline; self.plainSummary = lesson.conceptBlock.plainExplanation
        self.humanAnalogy = lesson.conceptBlock.humanViewSummary; self.keyPoints = lesson.conceptBlock.keyPoints
        self.protocolLabel = lesson.protocolDrawer.protocolLabel
        self.codeSnippet = rawPayload.isEmpty ? lesson.vaultCard.protocolTemplate : lesson.protocolDrawer.monoPayload
        self.codeAnnotations = lesson.protocolDrawer.annotations.map { "\($0.label)：\($0.detail)" }
        self.oneLineMantra = lesson.vaultCard.oneLineMantra; self.checklist = lesson.vaultCard.productionChecklist
        self.quickCheckCorrectOption = safeCorrect; self.quickCheckWrongOption = safeWrong
        self.quickCheckExplanation = lesson.quickCheck.explanation
        self.coachingWhatHit = lesson.challenge.coaching.whatHit; self.coachingProdBlast = lesson.challenge.coaching.prodBlast
        self.evolutionLegacy = lesson.evolutionTip?.legacyBehavior
        self.evolutionModern = lesson.evolutionTip?.modernStandard
        self.evolutionMigration = lesson.evolutionTip?.migrationAction
    }

    public init(card: VaultCardCatalogEntry, linkedLesson: MicroLesson? = nil) {
        let options = linkedLesson?.quickCheck.options ?? []
        let correctIdx = linkedLesson?.quickCheck.correctIndex ?? -1
        let tip = card.evolutionTip ?? linkedLesson?.evolutionTip
        let rawTemplate = card.card.protocolTemplate.trimmingCharacters(in: .whitespacesAndNewlines)

        self.sourceKind = .vaultCard; self.contextBadge = "\(card.card.formattedNumber) 知识卡"; self.pillar = card.pillar
        self.chapterCode = card.chapterCode; self.title = card.card.title
        self.hookHeadline = linkedLesson?.hookBlock.headline ?? card.card.oneLineMantra
        self.plainSummary = card.card.plainSummary; self.humanAnalogy = linkedLesson?.conceptBlock.humanViewSummary
        self.keyPoints = linkedLesson?.conceptBlock.keyPoints ?? card.card.productionChecklist
        self.protocolLabel = linkedLesson?.protocolDrawer.protocolLabel ?? "\(card.pillar.shortTitle) · 协议模板"
        self.codeSnippet = rawTemplate.isEmpty ? (linkedLesson?.protocolDrawer.monoPayload ?? "") : card.card.protocolTemplate
        self.codeAnnotations = linkedLesson?.protocolDrawer.annotations.map { "\($0.label)：\($0.detail)" } ?? []
        self.oneLineMantra = card.card.oneLineMantra; self.checklist = card.card.productionChecklist
        self.quickCheckCorrectOption = options.indices.contains(correctIdx) ? options[correctIdx] : nil
        self.quickCheckWrongOption = options.enumerated().first { $0.offset != correctIdx }?.element
        self.quickCheckExplanation = linkedLesson?.quickCheck.explanation
        self.coachingWhatHit = linkedLesson?.challenge.coaching.whatHit; self.coachingProdBlast = linkedLesson?.challenge.coaching.prodBlast
        self.evolutionLegacy = tip?.legacyBehavior; self.evolutionModern = tip?.modernStandard
        self.evolutionMigration = tip?.migrationAction
    }
}

/// Structured explanation rendered inside `AIExplainDrawerView`.
public struct AIExplainResponse: Equatable, Sendable {
    public let headline: String
    public let steps: [String]
    public let codeExample: String?
    public let codeLanguage: String?
    public let pitfallNote: String?
    public let sourceLabel: String

    public init(
        headline: String, steps: [String], codeExample: String? = nil,
        codeLanguage: String? = nil, pitfallNote: String? = nil, sourceLabel: String
    ) {
        self.headline = headline; self.steps = steps; self.codeExample = codeExample
        self.codeLanguage = codeLanguage; self.pitfallNote = pitfallNote; self.sourceLabel = sourceLabel
    }
}

/// Optional remote API extension seam. Defaults to `.disabled` for strict offline-first operation.
public struct RemoteAIExplainEndpointConfig: Codable, Equatable, Sendable {
    public let endpointURLString: String?
    public let modelName: String
    public let isEnabled: Bool
    public let timeoutSeconds: TimeInterval

    public static let disabled = RemoteAIExplainEndpointConfig(endpointURLString: nil, modelName: "offline-local", isEnabled: false)

    public init(endpointURLString: String?, modelName: String, isEnabled: Bool, timeoutSeconds: TimeInterval = 8.0) {
        self.endpointURLString = endpointURLString; self.modelName = modelName
        self.isEnabled = isEnabled; self.timeoutSeconds = timeoutSeconds
    }

    public var validatedHTTPSURL: URL? {
        guard isEnabled, let raw = endpointURLString?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty, let url = URL(string: raw),
              url.scheme?.lowercased() == "https", let host = url.host, !host.isEmpty else { return nil }
        return url
    }
}

/// Protocol abstraction supporting deterministic offline synthesis and optional HTTPS remote extension.
public protocol AIExplainServing: Sendable {
    func explain(context: AIExplainContext, mode: AIExplainPromptMode) -> AIExplainResponse
    func explainAsync(context: AIExplainContext, mode: AIExplainPromptMode, remoteConfig: RemoteAIExplainEndpointConfig) async -> AIExplainResponse
}

/// Deterministic offline-first contextual explanation engine grounded directly in curriculum records.
public struct OfflineAIExplainService: AIExplainServing, Sendable {
    public static let offlineSourceLabel = "离线本地解析 · 基于当前课程内容"

    public init() {}

    public func explain(context: AIExplainContext, mode: AIExplainPromptMode) -> AIExplainResponse {
        switch mode {
        case .summary: synthesizeSummary(for: context)
        case .codeExample: synthesizeCodeExample(for: context)
        case .commonPitfalls: synthesizeCommonPitfalls(for: context)
        case .counterexample: synthesizeCounterexample(for: context)
        }
    }

    public func explainAsync(
        context: AIExplainContext, mode: AIExplainPromptMode, remoteConfig: RemoteAIExplainEndpointConfig
    ) async -> AIExplainResponse {
        let offlineFallback = explain(context: context, mode: mode)
        guard let endpointURL = remoteConfig.validatedHTTPSURL else { return offlineFallback }
        let payload = RemoteExplainRequestDTO(
            model: remoteConfig.modelName, mode: mode.rawValue, contextBadge: context.contextBadge,
            pillar: context.pillar.rawValue, title: context.title, summary: context.plainSummary, codeSnippet: context.codeSnippet
        )
        guard let bodyData = try? JSONEncoder().encode(payload) else { return offlineFallback }

        var request = URLRequest(url: endpointURL)
        request.httpMethod = "POST"
        request.timeoutInterval = max(2.0, min(15.0, remoteConfig.timeoutSeconds))
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = bodyData

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return offlineFallback }
            let decoded = try JSONDecoder().decode(RemoteExplainResponseDTO.self, from: data)
            let cleanedSteps = decoded.steps.compactMap { nonEmpty($0) }
            guard let headline = nonEmpty(decoded.headline), !cleanedSteps.isEmpty else { return offlineFallback }
            return AIExplainResponse(
                headline: headline, steps: cleanedSteps, codeExample: nonEmpty(decoded.codeExample),
                codeLanguage: nonEmpty(decoded.codeLanguage), pitfallNote: nonEmpty(decoded.pitfallNote),
                sourceLabel: "远端解析 · \(remoteConfig.modelName)"
            )
        } catch {
            return offlineFallback
        }
    }

    private func synthesizeSummary(for context: AIExplainContext) -> AIExplainResponse {
        var steps: [String] = ["先记住核心结论：\(context.hookHeadline)"]
        if let analogy = nonEmpty(context.humanAnalogy) { steps.append("放到真实工程场景：\(analogy)") }
        else if let summary = nonEmpty(context.plainSummary) { steps.append("核心机制说明：\(summary)") }
        for point in context.keyPoints.prefix(2).compactMap({ nonEmpty($0) }) { steps.append("关键要点：\(point)") }
        if steps.count < 3, let item = context.checklist.first { steps.append("落地核对：\(item)") }
        let note = nonEmpty(context.quickCheckExplanation) ?? nonEmpty(context.evolutionMigration) ?? "一句话复述：\(context.oneLineMantra)"
        return AIExplainResponse(headline: "\(context.title)：分步拆解", steps: steps, pitfallNote: note, sourceLabel: Self.offlineSourceLabel)
    }

    private func synthesizeCodeExample(for context: AIExplainContext) -> AIExplainResponse {
        let language = inferCodeLanguage(label: context.protocolLabel, snippet: context.codeSnippet)
        var steps: [String] = !context.codeAnnotations.isEmpty
            ? Array(context.codeAnnotations.prefix(3))
            : ["协议定位：该片段属于 \(context.protocolLabel)，用于约束 \(context.title) 的输入输出契约。"] + context.checklist.prefix(2).map { "字段校验点：\($0)" }
        if let migration = nonEmpty(context.evolutionMigration) { steps.append("现行版本建议：\(migration)") }
        let code = nonEmpty(context.codeSnippet) ?? "// \(context.protocolLabel)\n// 核心规则：\(context.oneLineMantra)"
        let note = nonEmpty(context.evolutionModern) ?? "调试建议：对照 \(context.protocolLabel) 检查必填字段与错误码处理。"
        return AIExplainResponse(
            headline: "\(context.protocolLabel) 代码与协议示例", steps: steps,
            codeExample: code, codeLanguage: language, pitfallNote: note, sourceLabel: Self.offlineSourceLabel
        )
    }

    private func synthesizeCommonPitfalls(for context: AIExplainContext) -> AIExplainResponse {
        var steps: [String] = []
        if let whatHit = nonEmpty(context.coachingWhatHit) { steps.append("高频踩坑点：\(whatHit)") }
        if let prodBlast = nonEmpty(context.coachingProdBlast) { steps.append("线上真实后果：\(prodBlast)") }
        if let legacy = nonEmpty(context.evolutionLegacy), let modern = nonEmpty(context.evolutionModern) {
            steps.append("旧写法 vs 现行标准：避免「\(legacy)」，改用「\(modern)」。")
        }
        if steps.count < 2 {
            steps.append("典型误区：\(pillarDefaultPitfall(for: context.pillar))")
            steps.append("正确做法：\(context.oneLineMantra)")
        }
        if let guardItem = context.checklist.first { steps.append("上线前防线：\(guardItem)") }
        let note = nonEmpty(context.quickCheckExplanation) ?? nonEmpty(context.evolutionMigration) ?? "记住原则：\(context.oneLineMantra)"
        return AIExplainResponse(headline: "常见误区与正确做法对照", steps: steps, pitfallNote: note, sourceLabel: Self.offlineSourceLabel)
    }

    private func synthesizeCounterexample(for context: AIExplainContext) -> AIExplainResponse {
        let wrongCase = nonEmpty(context.quickCheckWrongOption) ?? nonEmpty(context.coachingWhatHit) ?? nonEmpty(context.evolutionLegacy) ?? pillarDefaultPitfall(for: context.pillar)
        let failureChain = nonEmpty(context.coachingProdBlast) ?? nonEmpty(context.quickCheckExplanation) ?? "违背契约后会在协议解析、权限校验或状态流转阶段直接触发运行异常或上下文污染。"
        let fixAction = nonEmpty(context.quickCheckCorrectOption) ?? nonEmpty(context.evolutionMigration) ?? context.oneLineMantra
        var steps = ["反例做法：\(wrongCase)", "故障链路：\(failureChain)", "正确修正：\(fixAction)"]
        if let verify = context.checklist.last { steps.append("回归验证：\(verify)") }

        let baselineLines = context.codeSnippet.split(separator: "\n", omittingEmptySubsequences: false).prefix(8).joined(separator: "\n")
        let comparisonSnippet = nonEmpty(baselineLines).map { "// 正确基线（排查反例时逐行对照）\n\($0)" }
        return AIExplainResponse(
            headline: "反例拆解：违背规则会触发什么故障？", steps: steps, codeExample: comparisonSnippet,
            codeLanguage: comparisonSnippet == nil ? nil : inferCodeLanguage(label: context.protocolLabel, snippet: context.codeSnippet),
            pitfallNote: "排查口诀：\(context.oneLineMantra)", sourceLabel: Self.offlineSourceLabel
        )
    }

    private func inferCodeLanguage(label: String, snippet: String) -> String {
        let combined = (label + " " + snippet).lowercased()
        if combined.contains("json-rpc") || combined.contains("\"jsonrpc\"") { return "JSON-RPC 2.0" }
        if combined.contains("yaml") || snippet.contains("---") { return "YAML" }
        if combined.contains("def ") || combined.contains("import ") || combined.contains("python") { return "Python" }
        if snippet.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("{") { return "JSON" }
        return "协议片段"
    }

    private func pillarDefaultPitfall(for pillar: PillarID) -> String {
        switch pillar {
        case .llmFoundations: "忽略上下文窗口衰减或依赖自然语言约定输出格式，未使用 strict JSON Schema 约束解析。"
        case .agentCore: "未设置最大步数与重复调用熔断，或在 DeepSeek 工具循环同回合丢弃 reasoning_content 导致 400。"
        case .toolsEnvironment: "MCP stdio 通道把调试日志写进 stdout 破坏帧解析，或一次性塞入全部 SKILL.md 撑爆上下文。"
        case .memoryContext: "每轮在系统提示词头部插入易变时间戳破坏 KV-Cache，或将全部历史无差别堆进工作窗口。"
        case .agenticWorkflow: "在 LangGraph interrupt() 人工审批前直接执行外部副作用，导致恢复重放时重复扣款或发信。"
        case .multiAgentSystems: "多智能体交接缺少跳数熔断与结构化摘要，或把 A2A 异步 Task 当作同步短接口硬等。"
        case .evalReliability: "只看单次 Pass@1 或允许 Agent 修改测试目录，缺少 Pass^k 稳定性门禁与轨迹断言。"
        case .productionEngineering: "在宿主机直接执行生成代码并暴露明文密钥，未用沙箱隔离与控制/数据双平面防间接注入。"
        }
    }

    private func nonEmpty(_ text: String?) -> String? {
        guard let trimmed = text?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else { return nil }
        return trimmed
    }
}

private struct RemoteExplainRequestDTO: Encodable, Sendable {
    let model, mode, contextBadge, pillar, title, summary, codeSnippet: String
}

private struct RemoteExplainResponseDTO: Decodable, Sendable {
    let headline: String; let steps: [String]; let codeExample, codeLanguage, pitfallNote: String?
}
