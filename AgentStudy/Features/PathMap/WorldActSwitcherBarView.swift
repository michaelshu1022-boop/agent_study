import SwiftUI

/// Stage & Unit Directory sheet (`Agent 智能体工程路线图`) opened from the sticky Unit Banner
/// or top-left stage badge. Groups all 7 units cleanly into 3 progressive stages (3 + 3 + 1).
internal struct WorldActSwitcherBarView: View {
    private enum LearningStage: Int, CaseIterable, Identifiable {
        case stage1 = 1
        case stage2 = 2
        case stage3 = 3

        var id: Int { rawValue }

        var title: String {
            switch self {
            case .stage1: "第 1 阶段 · 基础与核心模式"
            case .stage2: "第 2 阶段 · 工具、评测与协作"
            case .stage3: "第 3 阶段 · 生产工程与求职"
            }
        }

        var pillars: [PillarID] {
            switch self {
            case .stage1: [.llmFoundations, .agenticWorkflows, .reflectionPattern]
            case .stage2: [.toolUseMcp, .evalsErrorAnalysis, .planningMultiAgent]
            case .stage3: [.productionEngineering]
            }
        }
    }

    private let activePillar: PillarID
    private let worlds: [WorldSummary]
    private let completedCountByPillar: [PillarID: Int]
    private let totalCountByPillar: [PillarID: Int]
    private let unlockedPillars: Set<PillarID>
    private let skippedPillars: Set<PillarID>
    private let unitExamScores: [PillarID: Int]
    private let onSelectPillar: @MainActor (PillarID) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        activePillar: PillarID,
        worlds: [WorldSummary],
        completedCountByPillar: [PillarID: Int],
        totalCountByPillar: [PillarID: Int],
        unlockedPillars: Set<PillarID> = Set(PillarID.learningOrder),
        skippedPillars: Set<PillarID> = [],
        unitExamScores: [PillarID: Int] = [:],
        onSelectPillar: @escaping @MainActor (PillarID) -> Void
    ) {
        self.activePillar = activePillar
        self.worlds = worlds
        self.completedCountByPillar = completedCountByPillar
        self.totalCountByPillar = totalCountByPillar
        self.unlockedPillars = unlockedPillars
        self.skippedPillars = skippedPillars
        self.unitExamScores = unitExamScores
        self.onSelectPillar = onSelectPillar
    }

    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    roadmapDirectoryHeader
                    ForEach(LearningStage.allCases) { stage in
                        stageSection(for: stage)
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .navigationTitle("课程路线图")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭") {
                        dismiss()
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .appSensoryFeedback(.selection, trigger: activePillar)
    }

    private var roadmapDirectoryHeader: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Agent 智能体工程路线图")
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            Text("全 7 单元 · 56 节微课")
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    private func stageSection(for stage: LearningStage) -> some View {
        let completedInStage = stage.pillars.reduce(0) { partial, pillar in
            partial + (completedCountByPillar[pillar] ?? 0)
        }
        let totalInStage = stage.pillars.reduce(0) { partial, pillar in
            partial + (totalCountByPillar[pillar] ?? 8)
        }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(stage.title)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("\(completedInStage)/\(totalInStage) 课")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            ForEach(stage.pillars) { pillar in
                unitCard(for: pillar)
            }
        }
    }

    private func unitCard(for pillar: PillarID) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)
        let isSelected = pillar == activePillar
        let isUnlocked = unlockedPillars.contains(pillar)
        let isSkipped = skippedPillars.contains(pillar)
        let examScore = unitExamScores[pillar]
        let done = completedCountByPillar[pillar] ?? 0
        let total = max(1, totalCountByPillar[pillar] ?? 8)
        let isCompleted = done >= total
        let ratio = min(1, CGFloat(done) / CGFloat(total))
        let summary = worldSummary(for: pillar)
        let unitTitle = summary?.title ?? pillar.shortTitle
        let unitDescription = summary?.tagline ?? pillar.conciseSummary
        let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return Button {
            selectAndDismiss(pillar)
        } label: {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                unitHeaderRow(
                    pillar: pillar,
                    unitTitle: unitTitle,
                    unitPalette: unitPalette,
                    adaptiveAccent: adaptiveAccent,
                    isSelected: isSelected,
                    isCompleted: isCompleted,
                    isUnlocked: isUnlocked,
                    isSkipped: isSkipped
                )

                Text(unitDescription)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                unitProgressRow(
                    done: done,
                    total: total,
                    ratio: ratio,
                    examScore: examScore,
                    isUnlocked: isUnlocked,
                    tint: isCompleted ? PathUnitVisualPalette.completedProgressTint(for: colorScheme) : adaptiveAccent
                )
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay {
                cardShape.strokeBorder(
                    isSelected ? adaptiveAccent : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? 2 : 1.5
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(
            "\(pillar.englishSubtitle)，\(unitTitle)，\(pillar.tierBadgeTitle)，\(isUnlocked ? "已解锁" : "待解锁")，已完成 \(done) 课，共 \(total) 课"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint(isUnlocked ? "轻点切换到该单元学习路径" : "轻点预览该单元并可参加跳级测验解锁")
    }

    private func unitHeaderRow(
        pillar: PillarID,
        unitTitle: String,
        unitPalette: PathUnitVisualPalette,
        adaptiveAccent: Color,
        isSelected: Bool,
        isCompleted: Bool,
        isUnlocked: Bool,
        isSkipped: Bool
    ) -> some View {
        let iconShape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        let tierPill = tierBadgePill(pillar.tierBadgeTitle, accent: adaptiveAccent, isUnlocked: isUnlocked)
        let badge = statusBadge(
            isSelected: isSelected,
            isCompleted: isCompleted,
            isUnlocked: isUnlocked,
            isSkipped: isSkipped,
            unitPalette: unitPalette
        )
        .layoutPriority(1)

        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            ZStack {
                iconShape
                    .fill(isUnlocked ? unitPalette.lip : SharedDesignTokens.borderHairline)
                    .offset(y: 2)
                iconShape
                    .fill(isUnlocked ? unitPalette.face : SharedDesignTokens.surfaceInset)
                Image(systemName: isUnlocked ? pillar.symbolName : "lock.fill")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(isUnlocked ? Color.white : SharedDesignTokens.inkSecondary)
            }
            .frame(width: 38, height: 38)
            .padding(.bottom, 2)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                        eyebrowSubtitleText(pillar.englishSubtitle, accent: adaptiveAccent, isUnlocked: isUnlocked)
                        tierPill
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        eyebrowSubtitleText(pillar.englishSubtitle, accent: adaptiveAccent, isUnlocked: isUnlocked)
                        tierPill
                    }
                }

                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                        unitTitleText(unitTitle)
                        Spacer(minLength: SharedDesignTokens.Space.xxs4)
                        badge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        unitTitleText(unitTitle)
                        badge
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func eyebrowSubtitleText(_ subtitle: String, accent: Color, isUnlocked: Bool) -> some View {
        Text(subtitle)
            .font(.system(.caption, design: .rounded).weight(.bold))
            .foregroundStyle(isUnlocked ? accent : SharedDesignTokens.inkSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.88)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func unitTitleText(_ title: String) -> some View {
        Text(title)
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func tierBadgePill(_ label: String, accent: Color, isUnlocked: Bool) -> some View {
        Text(label)
            .font(.system(.caption2, design: .rounded).weight(.bold))
            .foregroundStyle(isUnlocked ? accent : SharedDesignTokens.inkSecondary)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background {
                Capsule().fill(
                    isUnlocked
                        ? accent.opacity(colorScheme == .dark ? 0.16 : 0.10)
                        : SharedDesignTokens.surfaceInset
                )
            }
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
    }

    @ViewBuilder
    private func statusBadge(
        isSelected: Bool,
        isCompleted: Bool,
        isUnlocked: Bool,
        isSkipped: Bool,
        unitPalette: PathUnitVisualPalette
    ) -> some View {
        if isCompleted {
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .accessibilityHidden(true)
                Text("已完成")
                    .font(.system(.caption, design: .rounded).weight(.bold))
            }
            .foregroundStyle(PathUnitVisualPalette.completedGoldInk)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background { Capsule().fill(PathUnitVisualPalette.completedGoldFace) }
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
        } else if isSkipped {
            HStack(spacing: 4) {
                Image(systemName: "bolt.shield.fill")
                    .font(.system(.caption2, design: .rounded).weight(.bold))
                    .accessibilityHidden(true)
                Text("已跳级")
                    .font(.system(.caption, design: .rounded).weight(.bold))
            }
            .foregroundStyle(SharedDesignTokens.statusVerified)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background { Capsule().fill(SharedDesignTokens.statusVerified.opacity(0.08)) }
            .fixedSize(horizontal: true, vertical: false)
            .layoutPriority(1)
        } else if isSelected {
            Text("进行中")
                .font(.system(.caption, design: .rounded).weight(.bold))
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background { Capsule().fill(unitPalette.face) }
                .fixedSize(horizontal: true, vertical: false)
                .layoutPriority(1)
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
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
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

    private func unitProgressRow(
        done: Int,
        total: Int,
        ratio: CGFloat,
        examScore: Int?,
        isUnlocked: Bool,
        tint: Color
    ) -> some View {
        let trackShape = Capsule()

        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(isUnlocked ? "已完成 \(done) / \(total) 课" : "支持跳级测验解锁")
                    .font(.system(.caption, design: .rounded).weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                Spacer()

                if let examScore {
                    let passed = examScore >= UnitExamMode.unitMastery.passingPercentage
                    if passed {
                        Text("掌握度 \(examScore)%")
                            .font(.system(.caption, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(SharedDesignTokens.statusVerified)
                    } else {
                        HStack(spacing: 4) {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(.caption2, design: .rounded).weight(.bold))
                                .foregroundStyle(SharedDesignTokens.statusWarning)
                                .accessibilityHidden(true)
                            Text("测验 \(examScore)%")
                                .font(.system(.caption, design: .rounded).weight(.bold))
                                .monospacedDigit()
                                .foregroundStyle(colorScheme == .dark ? SharedDesignTokens.statusWarning : SharedDesignTokens.inkPrimary)
                        }
                    }
                } else {
                    Text("\(Int((ratio * 100).rounded()))%")
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }

            ZStack(alignment: .leading) {
                trackShape
                    .fill(SharedDesignTokens.surfaceInset)
                Rectangle()
                    .fill(tint)
                    .scaleEffect(x: max(ratio, 0), y: 1, anchor: .leading)
                    .clipShape(trackShape)
            }
            .frame(height: 8)
            .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: done)
        }
    }

    private func worldSummary(for pillar: PillarID) -> WorldSummary? {
        worlds.first { $0.id == pillar }
    }

    private func selectAndDismiss(_ pillar: PillarID) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            onSelectPillar(pillar)
        }
        dismiss()
    }
}
