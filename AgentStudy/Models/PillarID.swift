import Foundation

/// Canonical 7 curriculum units for Plan A (DeepLearning.AI Agentic AI 5-module spine
/// + Unit 1 LLM & API Basics + Unit 7 2026 Production Engineering) spanning
/// Stage 1 (基础与核心模式, Units 1–3), Stage 2 (工具、评测与协作, Units 4–6), and Stage 3 (生产工程与求职, Unit 7).
public enum PillarID: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case llmFoundations = "llm-foundations"
    case agenticWorkflows = "agentic-workflows"
    case reflectionPattern = "reflection-pattern"
    case toolUseMcp = "tool-use-mcp"
    case evalsErrorAnalysis = "evals-error-analysis"
    case planningMultiAgent = "planning-multi-agent"
    case productionEngineering = "production-engineering"

    public var id: String { rawValue }

    public var worldNumber: Int {
        switch self {
        case .llmFoundations: 1
        case .agenticWorkflows: 2
        case .reflectionPattern: 3
        case .toolUseMcp: 4
        case .evalsErrorAnalysis: 5
        case .planningMultiAgent: 6
        case .productionEngineering: 7
        }
    }

    public var worldCode: String {
        "第 \(worldNumber) 单元"
    }

    public var shortTitle: String {
        switch self {
        case .llmFoundations: "LLM 与 API 入门"
        case .agenticWorkflows: "Agentic 工作流入门"
        case .reflectionPattern: "Reflection 反思模式"
        case .toolUseMcp: "工具调用、沙盒与 MCP"
        case .evalsErrorAnalysis: "评测与误差分析"
        case .planningMultiAgent: "规划、CodeAct 与多智能体"
        case .productionEngineering: "生产工程、记忆与安全"
        }
    }

    public var englishSubtitle: String {
        switch self {
        case .llmFoundations: "01 · LLM & API Basics"
        case .agenticWorkflows: "02 · Intro to Agentic Workflows"
        case .reflectionPattern: "03 · Reflection Design Pattern"
        case .toolUseMcp: "04 · Tool Use, Sandboxes & MCP"
        case .evalsErrorAnalysis: "05 · Evals & Error Analysis"
        case .planningMultiAgent: "06 · Planning, CodeAct & Multi-Agent"
        case .productionEngineering: "07 · Production, Memory & Security"
        }
    }

    public var tierBadgeTitle: String {
        switch self {
        case .llmFoundations: "基础前置"
        case .agenticWorkflows, .reflectionPattern, .toolUseMcp: "核心必修"
        case .evalsErrorAnalysis: "实战核心"
        case .planningMultiAgent: "进阶编排"
        case .productionEngineering: "生产实战"
        }
    }

    public var conciseSummary: String {
        switch self {
        case .llmFoundations: "理解 Token 分词与计费、上下文窗口、提示词角色边界、JSON Schema 结构化输出与 API 闭环"
        case .agenticWorkflows: "建立多步 Agentic 工作流心智，掌握自主度光谱、任务拆解、五大积木块与四大设计模式全景"
        case .reflectionPattern: "掌握 V1 挑刺修订闭环、外部反馈驱动改进、SQL 与图表反思实战及二元 Rubric 评测"
        case .toolUseMcp: "掌握 Function Calling、aisuite、破坏性工具人工审批、代码执行沙盒、MCP 与 Agent Skills"
        case .evalsErrorAnalysis: "落地 2×2 评测矩阵、Trace 误差归因表、组件级 Precision/Recall/F1 与延迟成本优化"
        case .planningMultiAgent: "掌握 JSON 动态规划、CodeAct 代码行动、多智能体角色分工、四大通信拓扑与 A2A/AG-UI"
        case .productionEngineering: "落地四层记忆与 KV-Cache 优化、LangGraph 持久状态机、OWASP 安全防线与工程面试实战"
        }
    }

    public var symbolName: String {
        switch self {
        case .llmFoundations: "cpu.fill"
        case .agenticWorkflows: "point.3.connected.trianglepath.dotted"
        case .reflectionPattern: "arrow.triangle.2.circlepath.circle.fill"
        case .toolUseMcp: "wrench.and.screwdriver.fill"
        case .evalsErrorAnalysis: "checkmark.shield.fill"
        case .planningMultiAgent: "person.3.sequence.fill"
        case .productionEngineering: "server.rack"
        }
    }

    public var actLabel: String {
        switch learningStageIndex {
        case 1: "第 1 阶段 · 基础与核心模式"
        case 2: "第 2 阶段 · 工具、评测与协作"
        default: "第 3 阶段 · 生产工程与求职"
        }
    }

    /// Canonical bottom-up 7-unit learning progression (`allCases == learningOrder`).
    public static let learningOrder: [PillarID] = [
        .llmFoundations,
        .agenticWorkflows,
        .reflectionPattern,
        .toolUseMcp,
        .evalsErrorAnalysis,
        .planningMultiAgent,
        .productionEngineering
    ]

    public var learningOrderIndex: Int {
        worldNumber - 1
    }

    /// Three-stage progression grouped 3 + 3 + 1:
    /// Stage 1 (Units 1–3), Stage 2 (Units 4–6), Stage 3 (Unit 7).
    public var learningStageIndex: Int {
        switch self {
        case .llmFoundations, .agenticWorkflows, .reflectionPattern: 1
        case .toolUseMcp, .evalsErrorAnalysis, .planningMultiAgent: 2
        case .productionEngineering: 3
        }
    }

    public var learningStageTitle: String {
        switch learningStageIndex {
        case 1: "基础与核心模式"
        case 2: "工具、评测与协作"
        default: "生产工程与求职"
        }
    }

    public var learningUnitLabel: String {
        "第 \(learningOrderIndex + 1) 单元"
    }

    /// Losslessly resolves all 7 canonical v5 rawValues, all 6 removed 8-unit v3/v4 rawValues,
    /// and all 9 legacy 9-unit v2 rawValues.
    public static func migrating(rawValue: String) -> PillarID? {
        if let canonical = PillarID(rawValue: rawValue) {
            return canonical
        }
        switch rawValue {
        case "agent-core":
            return .agenticWorkflows
        case "tools-environment", "mcp", "skills":
            return .toolUseMcp
        case "memory-context", "frontier-topics", "pi-deepseek-harness", "career-interview-arena":
            return .productionEngineering
        case "agentic-workflow", "react-loop-langgraph":
            return .reflectionPattern
        case "multi-agent-systems", "a2a", "multi-agent":
            return .planningMultiAgent
        case "eval-reliability", "agent-harness":
            return .evalsErrorAnalysis
        default:
            return nil
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self = Self.migrating(rawValue: raw) ?? .llmFoundations
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }
}
