import Foundation

/// Canonical 9 curriculum units spanning Stage 1 (Core Protocol Foundations),
/// Stage 2 (Systems Engineering & Frontier), and Stage 3 (Production Frameworks & Career Prep).
public enum PillarID: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case mcp = "mcp"
    case skills = "skills"
    case a2a = "a2a"
    case agentHarness = "agent-harness"
    case multiAgent = "multi-agent"
    case frontierTopics = "frontier-topics"
    case reactLoopLangGraph = "react-loop-langgraph"
    case piDeepSeekHarness = "pi-deepseek-harness"
    case careerInterviewArena = "career-interview-arena"

    public var id: String { rawValue }

    public var worldNumber: Int {
        switch self {
        case .mcp: 1
        case .skills: 2
        case .a2a: 3
        case .agentHarness: 4
        case .multiAgent: 5
        case .frontierTopics: 6
        case .reactLoopLangGraph: 7
        case .piDeepSeekHarness: 8
        case .careerInterviewArena: 9
        }
    }

    public var worldCode: String {
        "第 \(worldNumber) 单元"
    }

    public var shortTitle: String {
        switch self {
        case .mcp: "MCP 工具协议"
        case .skills: "Skills 技能规范"
        case .a2a: "A2A 多智能体通信"
        case .agentHarness: "Agent 运行控制与沙箱"
        case .multiAgent: "多智能体协作架构"
        case .frontierTopics: "前沿技术与安全防护"
        case .reactLoopLangGraph: "ReAct 循环与 LangGraph"
        case .piDeepSeekHarness: "PiAgent 与 DeepSeek 实践"
        case .careerInterviewArena: "工程师求职与面试"
        }
    }

    public var conciseSummary: String {
        switch self {
        case .mcp: "学习让模型安全调用外部工具与数据"
        case .skills: "用标准技能文档按需加载工程规范与脚本"
        case .a2a: "掌握跨系统智能体发现、任务状态与异步协作"
        case .agentHarness: "构建可控循环、隔离沙箱、验证门禁与评测体系"
        case .multiAgent: "设计分工编排、交接契约、工作区隔离与防死循环机制"
        case .frontierTopics: "掌握 GUI 操作、持久化运行、实时语音与防提示词注入"
        case .reactLoopLangGraph: "掌握有界循环工程、前缀缓存优化与状态图持久化"
        case .piDeepSeekHarness: "学习轻量工具内核、推理链续传与缓存降本方案"
        case .careerInterviewArena: "评估能力短板、梳理架构选型与系统设计面试表达"
        }
    }

    public var symbolName: String {
        switch self {
        case .mcp: "powerplug.fill"
        case .skills: "books.vertical.fill"
        case .a2a: "arrow.left.arrow.right.circle.fill"
        case .agentHarness: "shield.lefthalf.filled"
        case .multiAgent: "person.3.sequence.fill"
        case .frontierTopics: "sparkles"
        case .reactLoopLangGraph: "point.3.connected.trianglepath.dotted"
        case .piDeepSeekHarness: "cpu.fill"
        case .careerInterviewArena: "briefcase.fill"
        }
    }

    public var actLabel: String {
        switch self {
        case .mcp, .skills, .a2a:
            "第 1 阶段 · 核心协议基础"
        case .agentHarness, .multiAgent, .frontierTopics:
            "第 2 阶段 · 系统工程与前沿"
        case .reactLoopLangGraph, .piDeepSeekHarness, .careerInterviewArena:
            "第 3 阶段 · 生产框架与求职"
        }
    }

    /// Canonical bottom-up L0–L8 learning progression aligned with the systematic Agent engineering path:
    /// core loop & protocols → runtime control & collaboration → model exoskeleton, frontier & delivery.
    public static let learningOrder: [PillarID] = [
        // Stage 1: 核心循环与协议 (L0–L3)
        .reactLoopLangGraph, .mcp, .skills,
        // Stage 2: 运行控制与协作 (L2–L5)
        .agentHarness, .a2a, .multiAgent,
        // Stage 3: 进阶实践与工程交付 (L4–L8)
        .piDeepSeekHarness, .frontierTopics, .careerInterviewArena
    ]

    public var learningOrderIndex: Int {
        Self.learningOrder.firstIndex(of: self) ?? 0
    }

    public var learningStageIndex: Int {
        (learningOrderIndex / 3) + 1
    }

    public var learningStageTitle: String {
        switch learningStageIndex {
        case 1: return "核心循环与协议"
        case 2: return "运行控制与协作"
        default: return "进阶实践与工程交付"
        }
    }

    public var learningUnitLabel: String {
        "第 \(learningOrderIndex + 1) 单元"
    }
}
