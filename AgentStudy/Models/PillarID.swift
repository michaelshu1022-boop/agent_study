import Foundation

/// Canonical 9 curriculum worlds spanning Act I (Foundations), Act II (Systems & Frontier),
/// and Act III (Production Frameworks & Junior-to-Mid Agent Engineer Career Readiness).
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
        "World \(worldNumber < 10 ? "0" : "")\(worldNumber)"
    }

    public var shortTitle: String {
        switch self {
        case .mcp: "MCP 插排岛"
        case .skills: "Skills 秘籍阁"
        case .a2a: "A2A 外交部"
        case .agentHarness: "Harness 钢铁笼"
        case .multiAgent: "多智能体特战队"
        case .frontierTopics: "前沿无人区"
        case .reactLoopLangGraph: "循环与图引擎岛"
        case .piDeepSeekHarness: "极简与推理外骨骼"
        case .careerInterviewArena: "就业实战演武场"
        }
    }

    public var conciseSummary: String {
        switch self {
        case .mcp: "给大模型接上安全可控的外部工具与上下文插排"
        case .skills: "三层渐进式披露：按需翻开的本地工程 SOP 秘籍"
        case .a2a: "跨团队黑盒智能体协作：名片、八态工单与主权边界"
        case .agentHarness: "外层控制循环、只读沙箱、验证门禁与防漂移锚点"
        case .multiAgent: "五权分立流水线、交接契约、隔离工位与震荡熔断"
        case .frontierTopics: "视觉代驾、长寿恢复、反作弊审计、实时语音与 CaMeL"
        case .reactLoopLangGraph: "ReAct 闭环、Loop Engineering 与 LangGraph v1.x 状态图"
        case .piDeepSeekHarness: "PiAgent 极简四工具内核与 DeepSeek 推理外骨骼实践"
        case .careerInterviewArena: "面向初中级 Agent 开发工程师的能力雷达、作品集与面试"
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
            "第一幕 · 协议地基"
        case .agentHarness, .multiAgent, .frontierTopics:
            "第二幕 · 系统与前沿"
        case .reactLoopLangGraph, .piDeepSeekHarness, .careerInterviewArena:
            "第三幕 · 生产框架与求职"
        }
    }
}
