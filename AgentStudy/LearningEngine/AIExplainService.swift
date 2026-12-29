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
    public let protocolLabel, codeSnippet, codeLanguage, codeTitle, oneLineMantra: String
    public let comparisonBadTitle, comparisonBadText, comparisonGoodTitle, comparisonGoodText: String?
    public let quickCheckCorrectOption, quickCheckWrongOption, quickCheckExplanation: String?
    public let coachingWhatHit, coachingProdBlast: String?
    public let evolutionLegacy, evolutionModern, evolutionMigration: String?

    public init(lesson: MicroLesson, chapterTitle: String? = nil) {
        let options = lesson.quickCheck.options
        let safeCorrect = options.indices.contains(lesson.quickCheck.correctIndex) ? options[lesson.quickCheck.correctIndex] : nil
        let safeWrong = options.enumerated().first { $0.offset != lesson.quickCheck.correctIndex }?.element
        let resolved = lesson.resolvedCodeExample
        let pair = lesson.conceptBlock.comparisonPair

        self.sourceKind = .lesson; self.contextBadge = "第 \(lesson.code) 课"; self.pillar = lesson.pillar
        self.chapterCode = lesson.code; self.title = chapterTitle ?? lesson.title
        self.hookHeadline = lesson.hookBlock.headline; self.plainSummary = lesson.conceptBlock.plainExplanation
        self.humanAnalogy = lesson.conceptBlock.humanViewSummary; self.keyPoints = lesson.conceptBlock.keyPoints
        self.protocolLabel = lesson.protocolDrawer.protocolLabel
        self.codeSnippet = resolved.code
        self.codeLanguage = resolved.language
        self.codeTitle = resolved.title
        self.codeAnnotations = lesson.protocolDrawer.annotations.map { "\($0.label)：\($0.detail)" }
        self.oneLineMantra = lesson.vaultCard.oneLineMantra; self.checklist = lesson.vaultCard.productionChecklist
        self.comparisonBadTitle = pair?.badTitle; self.comparisonBadText = pair?.badText
        self.comparisonGoodTitle = pair?.goodTitle; self.comparisonGoodText = pair?.goodText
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
        let resolved = linkedLesson?.resolvedCodeExample
        let fallbackTemplate = card.card.protocolTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
        let protocolText = linkedLesson?.protocolDrawer.protocolLabel ?? "\(card.pillar.shortTitle) · 协议模板"
        let snippet = resolved?.code ?? fallbackTemplate
        let language = resolved?.language ?? Self.inferFallbackLanguage(label: protocolText, snippet: snippet)
        let snippetTitle = resolved?.title ?? "\(card.card.title) · 代码示例"
        let pair = linkedLesson?.conceptBlock.comparisonPair

        self.sourceKind = .vaultCard; self.contextBadge = "\(card.card.formattedNumber) 知识卡"; self.pillar = card.pillar
        self.chapterCode = card.chapterCode; self.title = card.card.title
        self.hookHeadline = linkedLesson?.hookBlock.headline ?? card.card.oneLineMantra
        self.plainSummary = card.card.plainSummary; self.humanAnalogy = linkedLesson?.conceptBlock.humanViewSummary
        self.keyPoints = linkedLesson?.conceptBlock.keyPoints ?? card.card.productionChecklist
        self.protocolLabel = protocolText
        self.codeSnippet = snippet
        self.codeLanguage = language
        self.codeTitle = snippetTitle
        self.codeAnnotations = linkedLesson?.protocolDrawer.annotations.map { "\($0.label)：\($0.detail)" } ?? []
        self.oneLineMantra = card.card.oneLineMantra; self.checklist = card.card.productionChecklist
        self.comparisonBadTitle = pair?.badTitle; self.comparisonBadText = pair?.badText
        self.comparisonGoodTitle = pair?.goodTitle; self.comparisonGoodText = pair?.goodText
        self.quickCheckCorrectOption = options.indices.contains(correctIdx) ? options[correctIdx] : nil
        self.quickCheckWrongOption = options.enumerated().first { $0.offset != correctIdx }?.element
        self.quickCheckExplanation = linkedLesson?.quickCheck.explanation
        self.coachingWhatHit = linkedLesson?.challenge.coaching.whatHit; self.coachingProdBlast = linkedLesson?.challenge.coaching.prodBlast
        self.evolutionLegacy = tip?.legacyBehavior; self.evolutionModern = tip?.modernStandard
        self.evolutionMigration = tip?.migrationAction
    }

    internal static func inferFallbackLanguage(label: String, snippet: String) -> String {
        let lower = label.lowercased()
        let trimmed = snippet.trimmingCharacters(in: .whitespacesAndNewlines)
        let lines = trimmed.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        let firstLine = lines.first ?? ""

        if ((trimmed.hasPrefix("{") && trimmed.hasSuffix("}"))
            || (trimmed.hasPrefix("[") && trimmed.hasSuffix("]"))),
           !trimmed.contains("def "), !trimmed.contains("import ") {
            return "json"
        }
        if firstLine.hasPrefix("POST ") || firstLine.hasPrefix("GET ") || firstLine.hasPrefix("PUT ")
            || firstLine.hasPrefix("PATCH ") || firstLine.hasPrefix("DELETE ") || firstLine.hasPrefix("HTTP/")
            || lines.contains(where: { $0.hasPrefix("Mcp-Method:") || $0.hasPrefix("Mcp-Name:") || $0.hasPrefix("Content-Type:") || $0.hasPrefix("Authorization:") }) {
            return "http"
        }
        let upper = trimmed.uppercased()
        let upperLines = lines.map { $0.uppercased() }
        let hasSQLQuery = upperLines.contains(where: {
            $0.hasPrefix("SELECT ") || $0.hasPrefix("WITH ") || $0.hasPrefix("INSERT ")
                || $0.hasPrefix("UPDATE ") || $0.hasPrefix("DELETE ") || $0.hasPrefix("CREATE TABLE ")
        }) && (upper.contains("FROM ") || upper.contains("WHERE ") || upper.contains("INTO ") || upper.contains("VALUES "))
        if lower.contains("sql") || lines.contains(where: { $0.hasPrefix("-- ") }) || hasSQLQuery {
            return "sql"
        }
        if lower.contains("bash") || lower.contains("shell")
            || firstLine.hasPrefix("$ ") || firstLine.hasPrefix("#!/bin/")
            || firstLine.hasPrefix("curl ") || firstLine.hasPrefix("git ")
            || firstLine.hasPrefix("docker ") || firstLine.hasPrefix("pytest ")
            || firstLine.hasPrefix("uv ") || firstLine.hasPrefix("export ") {
            return "bash"
        }
        let pyPrefixes = ["# ", "def ", "async def ", "import ", "from ", "class ", "while ", "for ", "if ", "elif ", "return ", "assert ", "raise "]
        let pyTokens = ["def ", "import ", ".append(", "print(", "return ", "assert ", "raise "]
        if lower.contains("python")
            || lines.contains(where: { line in pyPrefixes.contains(where: { line.hasPrefix($0) }) || isPythonAssignmentLine(line) })
            || pyTokens.contains(where: { trimmed.contains($0) }) {
            return "python"
        }
        if lower.contains("yaml") || lower.contains("yml") || firstLine == "---" { return "yaml" }
        if lower.contains("http") { return "http" }
        return "text"
    }

    private static func isPythonAssignmentLine(_ line: String) -> Bool {
        guard let eqRange = line.range(of: " = "), eqRange.lowerBound > line.startIndex else { return false }
        if let colonIdx = line.firstIndex(of: ":"), colonIdx < eqRange.lowerBound { return false }
        let lhs = line[..<eqRange.lowerBound].trimmingCharacters(in: .whitespaces)
        guard let first = lhs.first, first.isLetter || first == "_" else { return false }
        return lhs.allSatisfy { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "," || $0 == " " || $0 == "." || $0 == "[" || $0 == "]" }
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
        let language = displayCodeLanguage(rawLanguage: context.codeLanguage, label: context.protocolLabel, snippet: context.codeSnippet)
        let title = nonEmpty(context.codeTitle) ?? "\(context.protocolLabel) 代码示例"
        var steps: [String] = !context.codeAnnotations.isEmpty
            ? Array(context.codeAnnotations.prefix(3))
            : ["示例定位：该片段对应「\(title)」，用于落地 \(context.title) 的核心约束。"] + context.checklist.prefix(2).map { "关键核对点：\($0)" }
        if let migration = nonEmpty(context.evolutionMigration) { steps.append("现行版本建议：\(migration)") }
        let code = nonEmpty(context.codeSnippet) ?? fallbackCodeSnippet(language: language, title: title, mantra: context.oneLineMantra)
        let note = nonEmpty(context.evolutionModern) ?? "调试建议：逐行核对「\(title)」中的关键参数、状态守卫与错误处理。"
        return AIExplainResponse(
            headline: title, steps: steps,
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
        var steps = buildCoherentCounterexampleSteps(for: context)
        if let verify = context.checklist.last { steps.append("回归验证：\(verify)") }

        let language = displayCodeLanguage(rawLanguage: context.codeLanguage, label: context.protocolLabel, snippet: context.codeSnippet)
        let fullSnippet = nonEmpty(context.codeSnippet)
        let comparisonSnippet = fullSnippet.map { snippet in
            let header = commentHeader(for: language, text: "正确基线（排查反例时逐行对照）")
            return header.isEmpty ? snippet : "\(header)\(snippet)"
        }
        return AIExplainResponse(
            headline: "反例拆解：违背规则会触发什么故障？", steps: steps, codeExample: comparisonSnippet,
            codeLanguage: comparisonSnippet == nil ? nil : language,
            pitfallNote: "排查口诀：\(context.oneLineMantra)", sourceLabel: Self.offlineSourceLabel
        )
    }

    private func buildCoherentCounterexampleSteps(for context: AIExplainContext) -> [String] {
        if let badText = nonEmpty(context.comparisonBadText), let goodText = nonEmpty(context.comparisonGoodText) {
            let badLabel = nonEmpty(context.comparisonBadTitle).map { "反例做法（\($0)）：" } ?? "反例做法："
            let goodLabel = nonEmpty(context.comparisonGoodTitle).map { "正确修正（\($0)）：" } ?? "正确修正："
            let impact = nonEmpty(context.coachingProdBlast) ?? "违背该边界后，请求链路会在解析、路由或权限校验阶段触发隐性故障。"
            return ["\(badLabel)\(badText)", "线上后果：\(impact)", "\(goodLabel)\(goodText)"]
        }
        if let whatHit = nonEmpty(context.coachingWhatHit), let prodBlast = nonEmpty(context.coachingProdBlast) {
            return ["反例做法：\(whatHit)", "故障链路：\(prodBlast)", "正确修正：\(context.oneLineMantra)"]
        }
        if let wrong = nonEmpty(context.quickCheckWrongOption),
           let exp = nonEmpty(context.quickCheckExplanation),
           let correct = nonEmpty(context.quickCheckCorrectOption) {
            return ["反例做法：\(wrong)", "故障原因：\(exp)", "正确修正：\(correct)"]
        }
        return [
            "反例做法：\(pillarDefaultPitfall(for: context.pillar))",
            "故障链路：违背工程契约后会在解析、路由或状态流转阶段触发运行异常或成本失控。",
            "正确修正：\(context.oneLineMantra)"
        ]
    }

    private func displayCodeLanguage(rawLanguage: String, label: String, snippet: String) -> String {
        if let canonical = canonicalDisplayLanguage(rawLanguage) { return canonical }
        let inferred = AIExplainContext.inferFallbackLanguage(label: label, snippet: snippet)
        return canonicalDisplayLanguage(inferred) ?? "Text"
    }

    private func canonicalDisplayLanguage(_ raw: String) -> String? {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower == "python" || lower == "py" { return "Python" }
        if lower == "json" || lower.contains("json-rpc") { return "JSON" }
        if lower == "sql" || lower == "duckdb" || lower == "sqlite" { return "SQL" }
        if lower == "yaml" || lower == "yml" { return "YAML" }
        if lower == "http" || lower == "rest" || lower == "sse" { return "HTTP" }
        if lower == "bash" || lower == "shell" || lower == "sh" { return "Bash" }
        if lower == "text" || lower == "plain" || lower == "spec" { return "Text" }
        return nil
    }

    private func commentHeader(for language: String, text: String) -> String {
        switch language {
        case "Python", "YAML", "Bash":
            "# \(text)\n"
        case "SQL":
            "-- \(text)\n"
        default:
            ""
        }
    }

    private func fallbackCodeSnippet(language: String, title: String, mantra: String) -> String {
        let header = commentHeader(for: language, text: "\(title) · \(mantra)")
        if !header.isEmpty {
            return header.trimmingCharacters(in: .newlines)
        }
        if language == "Text" {
            return "\(title)\n\(mantra)"
        }
        let escapedTitle = title.replacingOccurrences(of: "\"", with: "\\\"")
        let escapedMantra = mantra.replacingOccurrences(of: "\"", with: "\\\"")
        return "{\n  \"topic\": \"\(escapedTitle)\",\n  \"rule\": \"\(escapedMantra)\"\n}"
    }

    private func pillarDefaultPitfall(for pillar: PillarID) -> String {
        switch pillar {
        case .llmFoundations: "忽略上下文窗口衰减或依赖自然语言约定输出格式，未使用 strict JSON Schema 约束解析与截断校验。"
        case .agenticWorkflows: "把复杂任务塞进单次提示直出而不做步骤拆解，或在路由层使用脆弱的子串匹配与启动清空数据库。"
        case .reflectionPattern: "仅靠模型纯文本自我反思却不引入执行结果或渲染图等外部反馈，且缺少 V2 > V1 量化验证与最大轮次上限。"
        case .toolUseMcp: "对删除、发信等破坏性工具缺少人工审批（HITL），在宿主机无沙盒直接执行生成代码，或将 MCP stdio 调试日志写入 stdout。"
        case .evalsErrorAnalysis: "未读 Trace 做误差归因就盲目改 Prompt，用子串 in 校验域名白名单，或依赖飘移的 1–5 分制而非二元 Rubric。"
        case .planningMultiAgent: "忽略多智能体串联复合失效率，用裸 json.loads() 路由且缺少跳数与回环熔断，或在非沙盒环境中执行 CodeAct 代码。"
        case .productionEngineering: "在系统提示词头部插入动态时间戳破坏 KV-Cache，在 LangGraph interrupt() 前执行非幂等副作用，或未隔离不可信数据导致间接注入。"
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
