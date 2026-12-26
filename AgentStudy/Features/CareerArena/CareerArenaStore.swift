import Foundation
import Observation

/// Main-actor observable state store driving the Career Arena (`就业实战演武场`).
/// Reads only Stage 1 `AppStateStore` APIs (`completedCount(for:)`, `masteredCardNumbers`,
/// `manifest`, `vaultCards`) so Wave 1 tracks remain cleanly decoupled.
@MainActor
@Observable
public final class CareerArenaStore {
    public enum Mode: String, CaseIterable, Hashable, Identifiable, Sendable {
        case radar
        case decisionTree
        case interviewDebrief

        public var id: String { rawValue }

        public var title: String {
            switch self {
            case .radar: "能力雷达"
            case .decisionTree: "选型决策树"
            case .interviewDebrief: "面试复盘"
            }
        }

        public var symbolName: String {
            switch self {
            case .radar: "hexagon.fill"
            case .decisionTree: "arrow.triangle.branch"
            case .interviewDebrief: "person.badge.shield.checkmark.fill"
            }
        }
    }

    public enum FinalLoopPreference: String, CaseIterable, Hashable, Identifiable, Sendable {
        case reasoningTools
        case minimalTokens
        case backgroundAutopilot

        public var id: String { rawValue }
    }

    public static let totalDecisionSteps: Int = 5

    public var selectedMode: Mode = .radar
    public private(set) var report: CareerReadinessReport
    public private(set) var completedSelfAuditIDs: Set<String> = []

    public private(set) var decisionStepIndex: Int = 0
    public private(set) var isDecisionComplete: Bool = false
    public private(set) var decisionInput: FrameworkDecisionInput = FrameworkDecisionInput()
    public private(set) var recommendation: FrameworkRecommendation

    public private(set) var activeScenarioIndex: Int = 0
    public var isShowingStrongSignal: Bool = false
    public private(set) var selectedRubricIDsByScenario: [String: Set<String>] = [:]

    @ObservationIgnored private var cachedCompletedByPillar: [PillarID: Int] = [:]
    @ObservationIgnored private var cachedMasteredByPillar: [PillarID: Int] = [:]
    @ObservationIgnored private var cachedLessonsPerPillar: Int = 7

    public init() {
        self.report = CareerReadinessEngine.evaluate(
            completedByPillar: [:],
            masteredByPillar: [:],
            totalLessonsPerPillar: 7,
            selfAuditCompletedCount: 0,
            selfAuditTotalCount: CareerReadinessEngine.selfAuditItems.count
        )
        self.recommendation = FrameworkDecisionEngine.recommend(for: FrameworkDecisionInput())
    }

    public var scenarios: [ScoreStarScenario] {
        ScoreStarRubricEvaluator.scenarios
    }

    public var activeScenario: ScoreStarScenario {
        let list = scenarios
        guard !list.isEmpty else {
            return ScoreStarScenario(
                id: "fallback",
                title: "系统设计复盘",
                interviewQuestion: "如何按 SCORE 框架界定 Agent 控制流边界？",
                paradigmFocus: "SCORE · 架构边界",
                weakAnswer: "直接上多智能体框架自动执行。",
                strongAnswer: "先对齐 SLA、成本上限与可逆性，固定流程走确定性 Workflow。",
                rubricChecks: []
            )
        }
        let clamped = min(max(0, activeScenarioIndex), list.count - 1)
        return list[clamped]
    }

    public var activeScenarioSelectedRubricIDs: Set<String> {
        selectedRubricIDsByScenario[activeScenario.id] ?? []
    }

    public var activeAuditResult: ScoreStarAuditResult {
        ScoreStarRubricEvaluator.evaluate(
            selectedCheckIDs: activeScenarioSelectedRubricIDs,
            requiredCheckIDs: activeScenario.requiredCheckIDs
        )
    }

    public func sync(with appState: AppStateStore) {
        var completedByPillar: [PillarID: Int] = [:]
        var masteredByPillar: [PillarID: Int] = [:]
        var lessonsPerPillar = 7

        if let worlds = appState.manifest?.worlds, !worlds.isEmpty {
            let maxCount = worlds.map(\.chapters.count).max() ?? 7
            lessonsPerPillar = max(1, maxCount)
        }

        for pillar in PillarID.allCases {
            completedByPillar[pillar] = appState.completedCount(for: pillar)
        }

        let masteredNumbers = appState.masteredCardNumbers
        if !appState.vaultCards.isEmpty {
            for entry in appState.vaultCards where masteredNumbers.contains(entry.cardNumber) {
                masteredByPillar[entry.pillar, default: 0] += 1
            }
        } else if let worlds = appState.manifest?.worlds {
            for world in worlds {
                for chapter in world.chapters where masteredNumbers.contains(chapter.vaultCardNumber) {
                    masteredByPillar[world.id, default: 0] += 1
                }
            }
        }

        cachedCompletedByPillar = completedByPillar
        cachedMasteredByPillar = masteredByPillar
        cachedLessonsPerPillar = lessonsPerPillar
        completedSelfAuditIDs = appState.careerSelfAuditIDs
        recomputeReport()
    }

    public func selectMode(_ mode: Mode) {
        guard selectedMode != mode else { return }
        selectedMode = mode
    }

    public func toggleSelfAudit(id: String) {
        if completedSelfAuditIDs.contains(id) {
            completedSelfAuditIDs.remove(id)
        } else {
            completedSelfAuditIDs.insert(id)
        }
        recomputeReport()
    }

    public func answerBinaryDecisionStep(_ isYes: Bool) {
        var nextInput = decisionInput
        switch decisionStepIndex {
        case 0:
            nextInput.isDeterministicWorkflow = isYes
            decisionInput = nextInput
            if isYes {
                finishDecisionWizard()
            } else {
                decisionStepIndex = 1
            }
        case 1:
            nextInput.requiresHumanCoDriving = isYes
            decisionInput = nextInput
            if isYes {
                finishDecisionWizard()
            } else {
                decisionStepIndex = 2
            }
        case 2:
            nextInput.requiresDurableApprovalResume = isYes
            decisionInput = nextInput
            if isYes {
                finishDecisionWizard()
            } else {
                decisionStepIndex = 3
            }
        case 3:
            nextInput.requiresDecentralizedHandoff = isYes
            decisionInput = nextInput
            if isYes {
                finishDecisionWizard()
            } else {
                decisionStepIndex = 4
            }
        default:
            answerFinalDecisionPreference(isYes ? .reasoningTools : .backgroundAutopilot)
        }
    }

    public func answerFinalDecisionPreference(_ preference: FinalLoopPreference) {
        var nextInput = decisionInput
        nextInput.usesReasoningModelTools = (preference == .reasoningTools)
        nextInput.prefersMinimalTokenFootprint = (preference == .minimalTokens)
        decisionInput = nextInput
        finishDecisionWizard()
    }

    public func stepBackDecisionTree() {
        if isDecisionComplete {
            isDecisionComplete = false
            return
        }
        guard decisionStepIndex > 0 else { return }
        decisionStepIndex -= 1
    }

    public func resetDecisionTree() {
        decisionStepIndex = 0
        isDecisionComplete = false
        decisionInput = FrameworkDecisionInput()
        recommendation = FrameworkDecisionEngine.recommend(for: decisionInput)
    }

    public func selectScenario(at index: Int) {
        let count = scenarios.count
        guard count > 0 else { return }
        let clamped = min(max(0, index), count - 1)
        guard activeScenarioIndex != clamped else { return }
        activeScenarioIndex = clamped
        isShowingStrongSignal = false
    }

    public func stepScenario(delta: Int) {
        let count = scenarios.count
        guard count > 0 else { return }
        let nextIndex = (activeScenarioIndex + delta + count) % count
        selectScenario(at: nextIndex)
    }

    public func setSignalComparison(strong: Bool) {
        guard isShowingStrongSignal != strong else { return }
        isShowingStrongSignal = strong
    }

    public func toggleRubricCheck(id: String) {
        let scenarioID = activeScenario.id
        var current = selectedRubricIDsByScenario[scenarioID] ?? []
        if current.contains(id) {
            current.remove(id)
        } else {
            current.insert(id)
        }
        selectedRubricIDsByScenario[scenarioID] = current
    }

    private func finishDecisionWizard() {
        recommendation = FrameworkDecisionEngine.recommend(for: decisionInput)
        isDecisionComplete = true
    }

    private func recomputeReport() {
        let updated = CareerReadinessEngine.evaluate(
            completedByPillar: cachedCompletedByPillar,
            masteredByPillar: cachedMasteredByPillar,
            totalLessonsPerPillar: cachedLessonsPerPillar,
            selfAuditCompletedCount: completedSelfAuditIDs.count,
            selfAuditTotalCount: CareerReadinessEngine.selfAuditItems.count
        )
        if report != updated {
            report = updated
        }
    }
}
