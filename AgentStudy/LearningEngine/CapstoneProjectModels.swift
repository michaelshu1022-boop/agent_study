import Foundation

/// Single objective verification criterion for a unit capstone project.
public struct CapstoneCheckItem: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let verificationHint: String
    public let isRequired: Bool

    public init(
        id: String,
        title: String,
        verificationHint: String,
        isRequired: Bool
    ) {
        self.id = id
        self.title = title
        self.verificationHint = verificationHint
        self.isRequired = isRequired
    }
}

/// Deliverable engineering project specification paired with a curriculum unit.
public struct CapstoneProjectSpec: Identifiable, Hashable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let title: String
    public let deliverableSummary: String
    public let architectureStack: [String]
    public let estimatedHours: Int
    public let checklist: [CapstoneCheckItem]
    public let acceptanceArtifact: String

    public init(
        id: String,
        pillar: PillarID,
        title: String,
        deliverableSummary: String,
        architectureStack: [String],
        estimatedHours: Int,
        checklist: [CapstoneCheckItem],
        acceptanceArtifact: String
    ) {
        self.id = id
        self.pillar = pillar
        self.title = title
        self.deliverableSummary = deliverableSummary
        self.architectureStack = architectureStack
        self.estimatedHours = max(1, estimatedHours)
        self.checklist = checklist
        self.acceptanceArtifact = acceptanceArtifact
    }

    public var requiredCheckCount: Int {
        checklist.reduce(0) { $0 + ($1.isRequired ? 1 : 0) }
    }
}

/// Deterministic rubric readiness state for a capstone project.
public enum CapstoneVerificationStatus: String, CaseIterable, Codable, Hashable, Sendable {
    case notStarted
    case inProgress
    case readyForReview
    case verified

    public var displayTitle: String {
        switch self {
        case .notStarted: "未开始"
        case .inProgress: "搭建中"
        case .readyForReview: "待终验"
        case .verified: "已达标"
        }
    }

    public var symbolName: String {
        switch self {
        case .notStarted: "circle.dashed"
        case .inProgress: "hammer.fill"
        case .readyForReview: "checklist"
        case .verified: "checkmark.seal.fill"
        }
    }
}

/// Objective evaluation snapshot computed from a capstone checklist and completed check IDs.
public struct CapstoneEvaluationResult: Equatable, Hashable, Sendable {
    public let completedCount: Int
    public let totalCount: Int
    public let requiredCompletedCount: Int
    public let requiredTotalCount: Int
    public let completionRatio: Double
    public let status: CapstoneVerificationStatus
    public let missingRequiredTitles: [String]
    public let feedbackHeadline: String
    public let nextActionHint: String

    public init(
        completedCount: Int,
        totalCount: Int,
        requiredCompletedCount: Int,
        requiredTotalCount: Int,
        completionRatio: Double,
        status: CapstoneVerificationStatus,
        missingRequiredTitles: [String],
        feedbackHeadline: String,
        nextActionHint: String
    ) {
        self.completedCount = completedCount
        self.totalCount = totalCount
        self.requiredCompletedCount = requiredCompletedCount
        self.requiredTotalCount = requiredTotalCount
        self.completionRatio = completionRatio
        self.status = status
        self.missingRequiredTitles = missingRequiredTitles
        self.feedbackHeadline = feedbackHeadline
        self.nextActionHint = nextActionHint
    }

    public var completionPercent: Int {
        Int((min(1.0, max(0.0, completionRatio)) * 100.0).rounded())
    }
}

/// Pure, deterministic objective rubric evaluator for all 7 unit capstone projects.
public enum CapstoneEvaluationEngine: Sendable {
    /// Minimum total checklist completion ratio required alongside 100% required checks.
    public static let verificationRatioThreshold: Double = 0.8

    public static func evaluate(
        project: CapstoneProjectSpec,
        completedCheckIDs: Set<String>
    ) -> CapstoneEvaluationResult {
        let validIDs = Set(project.checklist.map(\.id))
        let completedValidIDs = completedCheckIDs.intersection(validIDs)

        let totalCount = project.checklist.count
        let completedCount = completedValidIDs.count
        let requiredItems = project.checklist.filter(\.isRequired)
        let requiredTotalCount = requiredItems.count
        let missingRequiredItems = requiredItems.filter { !completedValidIDs.contains($0.id) }
        let requiredCompletedCount = requiredTotalCount - missingRequiredItems.count
        let missingOptionalItems = project.checklist.filter {
            !$0.isRequired && !completedValidIDs.contains($0.id)
        }

        let completionRatio = totalCount > 0 ? Double(completedCount) / Double(totalCount) : 0.0
        let meetsRequired = requiredCompletedCount == requiredTotalCount
        // Exact integer arithmetic for >= 80% avoids IEEE-754 boundary rounding drift.
        let meetsThreshold = totalCount > 0 && (completedCount * 5 >= totalCount * 4)

        let status: CapstoneVerificationStatus
        if completedCount == 0 {
            status = .notStarted
        } else if meetsRequired && meetsThreshold {
            status = .verified
        } else if meetsRequired {
            status = .readyForReview
        } else {
            status = .inProgress
        }

        let feedback = buildFeedback(
            project: project,
            status: status,
            completedCount: completedCount,
            totalCount: totalCount,
            requiredCompletedCount: requiredCompletedCount,
            requiredTotalCount: requiredTotalCount,
            missingRequiredItems: missingRequiredItems,
            missingOptionalItems: missingOptionalItems
        )

        return CapstoneEvaluationResult(
            completedCount: completedCount,
            totalCount: totalCount,
            requiredCompletedCount: requiredCompletedCount,
            requiredTotalCount: requiredTotalCount,
            completionRatio: completionRatio,
            status: status,
            missingRequiredTitles: missingRequiredItems.map(\.title),
            feedbackHeadline: feedback.headline,
            nextActionHint: feedback.hint
        )
    }

    private static func buildFeedback(
        project: CapstoneProjectSpec,
        status: CapstoneVerificationStatus,
        completedCount: Int,
        totalCount: Int,
        requiredCompletedCount: Int,
        requiredTotalCount: Int,
        missingRequiredItems: [CapstoneCheckItem],
        missingOptionalItems: [CapstoneCheckItem]
    ) -> (headline: String, hint: String) {
        switch status {
        case .verified:
            let headline = "已达标（\(completedCount)/\(totalCount) 项通过）"
            if let nextOptional = missingOptionalItems.first {
                let hint = "必检项与 80% 验收线均已达标，可交付「\(project.acceptanceArtifact)」，也可继续完善加分项「\(nextOptional.title)」。"
                return (headline, hint)
            }
            let hint = "全部验收标准已通过，可直接整理交付物「\(project.acceptanceArtifact)」并沉淀项目笔记。"
            return (headline, hint)

        case .readyForReview:
            let targetCount = (totalCount * 4 + 4) / 5
            let remaining = max(1, targetCount - completedCount)
            let headline = "必检项已全部完成，还差 \(remaining) 项达到 80% 验收线"
            if let nextOptional = missingOptionalItems.first {
                let hint = "建议补齐「\(nextOptional.title)」：\(nextOptional.verificationHint)"
                return (headline, hint)
            }
            return (headline, "请复核各项验收产物并记录最终结论。")

        case .inProgress:
            let headline = "搭建中：必检已完成 \(requiredCompletedCount)/\(requiredTotalCount) 项"
            if let nextRequired = missingRequiredItems.first {
                let hint = "下一项必检「\(nextRequired.title)」：\(nextRequired.verificationHint)"
                return (headline, hint)
            }
            return (headline, "继续推进剩余验收项，完成后即可进入终验。")

        case .notStarted:
            let headline = "尚未开始核验（共 \(totalCount) 项验收标准）"
            if let firstRequired = missingRequiredItems.first ?? project.checklist.first {
                let hint = "建议先攻克首项必检「\(firstRequired.title)」：\(firstRequired.verificationHint)"
                return (headline, hint)
            }
            return (headline, "按清单逐项验证并记录工程产物。")
        }
    }
}
