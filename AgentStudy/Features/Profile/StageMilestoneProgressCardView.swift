import SwiftUI

/// Displays the 3 bottom-up Agent engineering stages (`第 1–3 阶段`, 4+2+2 = 8 units)
/// with real per-stage completion progress and unit-level exam/chapter milestone badges.
public struct StageMilestoneProgressCardView: View {
    private enum LearningStage: Int, CaseIterable, Identifiable, Sendable {
        case stage1 = 1
        case stage2 = 2
        case stage3 = 3

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .stage1: "第 1 阶段 · 基础与核心"
            case .stage2: "第 2 阶段 · 编排与协同"
            case .stage3: "第 3 阶段 · 评估与生产"
            }
        }

        var pillars: [PillarID] {
            switch self {
            case .stage1: [.llmFoundations, .agentCore, .toolsEnvironment, .memoryContext]
            case .stage2: [.agenticWorkflow, .multiAgentSystems]
            case .stage3: [.evalReliability, .productionEngineering]
            }
        }
    }

    private let summaries: [PillarMasterySummary]
    private let unlockedPillars: Set<PillarID>
    private let skippedPillars: Set<PillarID>
    private let unitExamScores: [PillarID: Int]
    private let onSelectUnit: @MainActor (PillarID) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        summaries: [PillarMasterySummary],
        unlockedPillars: Set<PillarID>,
        skippedPillars: Set<PillarID>,
        unitExamScores: [PillarID: Int],
        onSelectUnit: @escaping @MainActor (PillarID) -> Void
    ) {
        self.summaries = summaries
        self.unlockedPillars = unlockedPillars
        self.skippedPillars = skippedPillars
        self.unitExamScores = unitExamScores
        self.onSelectUnit = onSelectUnit
    }

    public var body: some View {
        let summaryByPillar = Dictionary(uniqueKeysWithValues: summaries.map { ($0.pillar, $0) })

        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("三阶段成长里程碑")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("共 8 单元")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }

                ForEach(LearningStage.allCases) { stage in
                    stageBlock(stage: stage, summaryByPillar: summaryByPillar)
                }
            }
        }
    }

    private func stageBlock(
        stage: LearningStage,
        summaryByPillar: [PillarID: PillarMasterySummary]
    ) -> some View {
        let completedUnits = stage.pillars.filter {
            isUnitMilestoneCompleted(pillar: $0, summary: summaryByPillar[$0])
        }.count
        let ratio = CGFloat(completedUnits) / CGFloat(max(1, stage.pillars.count))
        let stageTint = completedUnits == stage.pillars.count
            ? SharedDesignTokens.statusVerified
            : PathUnitVisualPalette.palette(for: stage.pillars[0]).readableForeground(for: colorScheme)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    stageTitleLabel(stage.title)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    stageCounterLabel(completedUnits: completedUnits, total: stage.pillars.count)
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    stageTitleLabel(stage.title)
                    stageCounterLabel(completedUnits: completedUnits, total: stage.pillars.count)
                }
            }

            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Rectangle()
                    .fill(stageTint)
                    .scaleEffect(x: max(ratio, 0), y: 1, anchor: .leading)
                    .clipShape(Capsule())
            }
            .frame(height: 6)
            .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: completedUnits)

            VStack(spacing: SharedDesignTokens.Space.xxs4) {
                ForEach(stage.pillars) { pillar in
                    unitMilestoneRow(pillar: pillar, summary: summaryByPillar[pillar])
                }
            }
            .padding(.top, SharedDesignTokens.Space.xxs4)
        }
    }

    private func stageTitleLabel(_ title: String) -> some View {
        Text(title)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stageCounterLabel(completedUnits: Int, total: Int) -> some View {
        Text("已完成 \(completedUnits)/\(total) 单元")
            .font(SharedTypography.protocolBadge)
            .monospacedDigit()
            .foregroundStyle(completedUnits == total ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
    }

    private func unitMilestoneRow(pillar: PillarID, summary: PillarMasterySummary?) -> some View {
        let isUnlocked = unlockedPillars.contains(pillar)
        let isSkipped = skippedPillars.contains(pillar) || (summary?.isSkipped ?? false)
        let examScore = unitExamScores[pillar]
        let done = summary?.completedLessons ?? 0
        let total = max(1, summary?.totalLessons ?? 8)
        let allChaptersDone = done >= total
        let unitAccent = PathUnitVisualPalette.palette(for: pillar).readableForeground(for: colorScheme)
        let subtitleText = unitSubtitle(done: done, total: total, isUnlocked: isUnlocked, isSkipped: isSkipped, examScore: examScore, allChaptersDone: allChaptersDone)

        return Button {
            onSelectUnit(pillar)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: isUnlocked ? pillar.symbolName : "lock.fill")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(isUnlocked ? unitAccent : SharedDesignTokens.inkSecondary)
                    .frame(width: 24)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("\(pillar.learningOrderIndex + 1). \(pillar.shortTitle)")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitleText)
                        .font(SharedTypography.footnote)
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                milestoneBadge(isUnlocked: isUnlocked, isSkipped: isSkipped, examScore: examScore, allChaptersDone: allChaptersDone, done: done, total: total)
            }
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .fill(SharedDesignTokens.surfaceInset.opacity(0.45))
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.99))
        .accessibilityLabel("\(pillar.learningUnitLabel)，\(pillar.shortTitle)，\(subtitleText)")
        .accessibilityHint(isUnlocked ? "轻点前往该单元学习路径" : "轻点预览该单元并可参加跳级测验")
    }

    @ViewBuilder
    private func milestoneBadge(
        isUnlocked: Bool, isSkipped: Bool, examScore: Int?, allChaptersDone: Bool, done: Int, total: Int
    ) -> some View {
        let passing = UnitExamMode.unitMastery.passingPercentage
        if isSkipped {
            verifiedPill(label: "已跳级", symbol: "bolt.shield.fill")
        } else if let examScore, examScore >= passing {
            verifiedPill(label: "测验 \(examScore)%", symbol: "checkmark.seal.fill")
        } else if let examScore {
            warningExamPill(score: examScore)
        } else if allChaptersDone {
            verifiedPill(label: "\(done)/\(total) 课", symbol: "checkmark.circle.fill")
        } else if !isUnlocked {
            HStack(spacing: 4) {
                Image(systemName: "lock.fill")
                    .font(.system(.caption2, design: .rounded).weight(.semibold))
                    .accessibilityHidden(true)
                Text("待解锁")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
            }
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .lineLimit(1)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .background { Capsule().fill(SharedDesignTokens.surfaceInset) }
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
        } else {
            Image(systemName: "chevron.right")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)
        }
    }

    private func verifiedPill(label: String, symbol: String) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: symbol)
                .font(.system(.caption2, design: .rounded).weight(.bold))
                .accessibilityHidden(true)
            Text(label)
                .font(.system(.caption, design: .rounded).weight(.bold))
                .monospacedDigit()
        }
        .foregroundStyle(SharedDesignTokens.statusVerified)
        .lineLimit(1)
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            ZStack {
                Capsule().fill(SharedDesignTokens.surfaceCard)
                Capsule().fill(SharedDesignTokens.statusVerified.opacity(0.08))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
    }

    private func warningExamPill(score: Int) -> some View {
        let labelColor = colorScheme == .dark ? SharedDesignTokens.statusWarning : SharedDesignTokens.inkPrimary
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "arrow.clockwise")
                .font(.system(.caption2, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.statusWarning)
                .accessibilityHidden(true)
            Text("测验 \(score)%")
                .font(.system(.caption, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(labelColor)
        }
        .lineLimit(1)
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            ZStack {
                Capsule().fill(SharedDesignTokens.surfaceCard)
                Capsule().fill(SharedDesignTokens.statusWarning.opacity(0.10))
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .layoutPriority(1)
    }

    private func unitSubtitle(
        done: Int, total: Int, isUnlocked: Bool, isSkipped: Bool, examScore: Int?, allChaptersDone: Bool
    ) -> String {
        let passing = UnitExamMode.unitMastery.passingPercentage
        if isSkipped { return done > 0 ? "已通过跳级测验 · 已学 \(done)/\(total) 课" : "已通过跳级测验解锁" }
        if let examScore, examScore < passing {
            return allChaptersDone ? "已完成 \(done)/\(total) 课 · 建议重测" : "已学 \(done)/\(total) 课 · 未达通过线"
        }
        if allChaptersDone { return "已完成全部 \(done)/\(total) 课" }
        return isUnlocked ? "已学 \(done)/\(total) 课" : "完成前置单元或跳级测验解锁"
    }

    private func isUnitMilestoneCompleted(pillar: PillarID, summary: PillarMasterySummary?) -> Bool {
        if skippedPillars.contains(pillar) { return true }
        if (unitExamScores[pillar] ?? 0) >= UnitExamMode.unitMastery.passingPercentage { return true }
        guard let summary, summary.totalLessons > 0 else { return false }
        return summary.isSkipped || summary.examPassed || summary.completedLessons >= summary.totalLessons
    }
}
