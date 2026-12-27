import Foundation

/// Canonical 8 curriculum units for the Agent Engineering Roadmap spanning
/// Stage 1 (基础与核心, Units 1–4), Stage 2 (编排与协同, Units 5–6), and Stage 3 (评估与生产, Units 7–8).
public enum PillarID: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case llmFoundations = "llm-foundations"
    case agentCore = "agent-core"
    case toolsEnvironment = "tools-environment"
    case memoryContext = "memory-context"
    case agenticWorkflow = "agentic-workflow"
    case multiAgentSystems = "multi-agent-systems"
    case evalReliability = "eval-reliability"
    case productionEngineering = "production-engineering"

    public var id: String { rawValue }

    public var worldNumber: Int {
        switch self {
        case .llmFoundations: 1
        case .agentCore: 2
        case .toolsEnvironment: 3
        case .memoryContext: 4
        case .agenticWorkflow: 5
        case .multiAgentSystems: 6
        case .evalReliability: 7
        case .productionEngineering: 8
        }
    }

    public var worldCode: String {
        "第 \(worldNumber) 单元"
    }

    public var shortTitle: String {
        switch self {
        case .llmFoundations: "LLM 基础"
        case .agentCore: "Agent 核心架构"
        case .toolsEnvironment: "工具与环境交互"
        case .memoryContext: "记忆与上下文工程"
        case .agenticWorkflow: "智能体工作流"
        case .multiAgentSystems: "多智能体协同"
        case .evalReliability: "评估与可靠性"
        case .productionEngineering: "生产级 Agent 工程"
        }
    }

    public var englishSubtitle: String {
        switch self {
        case .llmFoundations: "01 · LLM Foundations"
        case .agentCore: "02 · Agent Core Architecture"
        case .toolsEnvironment: "03 · Tools & Environment"
        case .memoryContext: "04 · Memory & Context Engineering"
        case .agenticWorkflow: "05 · Agentic Workflow"
        case .multiAgentSystems: "06 · Multi-Agent Systems"
        case .evalReliability: "07 · Agent Evaluation & Reliability"
        case .productionEngineering: "08 · Production Agent Engineering"
        }
    }

    public var tierBadgeTitle: String {
        switch self {
        case .llmFoundations: "基础必修"
        case .agentCore, .toolsEnvironment, .memoryContext: "核心必修"
        case .agenticWorkflow, .multiAgentSystems: "进阶编排"
        case .evalReliability, .productionEngineering: "生产工程"
        }
    }

    public var conciseSummary: String {
        switch self {
        case .llmFoundations: "理解 Token 计费、上下文窗口、提示词角色边界与结构化输出"
        case .agentCore: "掌握 ReAct 推理循环、Tool Calling 协议、有界熔断与状态管理"
        case .toolsEnvironment: "掌握 Function Calling、MCP 协议、Agent Skills 与代码及浏览器环境交互"
        case .memoryContext: "掌握上下文压缩、KV-Cache 前缀优化、四层记忆架构与持久化状态"
        case .agenticWorkflow: "设计路由分流、反思优化、LangGraph 状态图、人工审批与持久化执行"
        case .multiAgentSystems: "掌握多智能体选型、Swarm 接力、A2A 协议、工作区隔离与防循环机制"
        case .evalReliability: "搭建 OTel 可观测性、轨迹与 Pass^k 评测、核心基准与输出安全门禁"
        case .productionEngineering: "落地代码隔离沙盒、OWASP 安全防护、CaMeL 隔离、成本优化与生产运维"
        }
    }

    public var symbolName: String {
        switch self {
        case .llmFoundations: "cpu.fill"
        case .agentCore: "arrow.triangle.2.circlepath.circle.fill"
        case .toolsEnvironment: "wrench.and.screwdriver.fill"
        case .memoryContext: "memorychip.fill"
        case .agenticWorkflow: "point.3.connected.trianglepath.dotted"
        case .multiAgentSystems: "person.3.sequence.fill"
        case .evalReliability: "checkmark.shield.fill"
        case .productionEngineering: "server.rack"
        }
    }

    public var actLabel: String {
        switch learningStageIndex {
        case 1: "第 1 阶段 · 基础与核心"
        case 2: "第 2 阶段 · 编排与协同"
        default: "第 3 阶段 · 评估与生产"
        }
    }

    /// Canonical bottom-up 8-unit learning progression (`allCases == learningOrder`).
    public static let learningOrder: [PillarID] = allCases

    public var learningOrderIndex: Int {
        worldNumber - 1
    }

    /// Three-stage progression grouped 4 + 2 + 2:
    /// Stage 1 (Units 1–4), Stage 2 (Units 5–6), Stage 3 (Units 7–8).
    public var learningStageIndex: Int {
        switch self {
        case .llmFoundations, .agentCore, .toolsEnvironment, .memoryContext: 1
        case .agenticWorkflow, .multiAgentSystems: 2
        case .evalReliability, .productionEngineering: 3
        }
    }

    public var learningStageTitle: String {
        switch learningStageIndex {
        case 1: "基础与核心"
        case 2: "编排与协同"
        default: "评估与生产"
        }
    }

    public var learningUnitLabel: String {
        "第 \(learningOrderIndex + 1) 单元"
    }

    /// Losslessly resolves all 8 canonical v3 rawValues and all 9 legacy v2 rawValues.
    public static func migrating(rawValue: String) -> PillarID? {
        if let canonical = PillarID(rawValue: rawValue) {
            return canonical
        }
        switch rawValue {
        case "mcp", "skills":
            return .toolsEnvironment
        case "a2a", "multi-agent":
            return .multiAgentSystems
        case "agent-harness":
            return .evalReliability
        case "react-loop-langgraph":
            return .agenticWorkflow
        case "frontier-topics", "pi-deepseek-harness", "career-interview-arena":
            return .productionEngineering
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
