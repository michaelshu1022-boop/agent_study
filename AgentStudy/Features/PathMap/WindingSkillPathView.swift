import SwiftUI

/// Breathable Duolingo-style sinusoidal S-curve learning path displaying 7 circular 3D
/// stepping-stone nodes, curved solid/dashed path connectors, an interactive mastery exam
/// trophy milestone, a Fog-of-War veil for locked future units, and a clean next-unit divider.
internal struct WindingSkillPathView: View {
    private static let baseSinusoidalOffsets: [CGFloat] = [0, -44, -64, -20, 36, 58, 0]

    private let pillar: PillarID
    private let chapters: [ChapterIndexEntry]
    private let completedChapterIDs: Set<String>
    private let activeChapterID: String?
    private let selectedChapterID: String?
    private let nextPillar: PillarID?
    private let isUnitUnlocked: Bool
    private let isUnitSkipped: Bool
    private let unitExamScore: Int?
    private let prerequisitePillar: PillarID?
    private let onTapNode: @MainActor (ChapterIndexEntry) -> Void
    private let onStartChapter: @MainActor (ChapterIndexEntry) -> Void
    private let onSwitchToNextPillar: @MainActor (PillarID) -> Void
    private let onOpenCareerArena: @MainActor () -> Void
    private let onOpenMasteryExam: @MainActor (PillarID) -> Void
    private let onOpenSkipExam: @MainActor (PillarID) -> Void
    private let onOpenGuidebook: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        pillar: PillarID,
        chapters: [ChapterIndexEntry],
        completedChapterIDs: Set<String>,
        activeChapterID: String?,
        selectedChapterID: String?,
        nextPillar: PillarID?,
        isUnitUnlocked: Bool = true,
        isUnitSkipped: Bool = false,
        unitExamScore: Int? = nil,
        prerequisitePillar: PillarID? = nil,
        onTapNode: @escaping @MainActor (ChapterIndexEntry) -> Void,
        onStartChapter: @escaping @MainActor (ChapterIndexEntry) -> Void,
        onSwitchToNextPillar: @escaping @MainActor (PillarID) -> Void,
        onOpenCareerArena: @escaping @MainActor () -> Void,
        onOpenMasteryExam: @escaping @MainActor (PillarID) -> Void = { _ in },
        onOpenSkipExam: @escaping @MainActor (PillarID) -> Void = { _ in },
        onOpenGuidebook: @escaping @MainActor () -> Void = {}
    ) {
        self.pillar = pillar; self.chapters = chapters
        self.completedChapterIDs = completedChapterIDs
        self.activeChapterID = activeChapterID; self.selectedChapterID = selectedChapterID
        self.nextPillar = nextPillar; self.isUnitUnlocked = isUnitUnlocked
        self.isUnitSkipped = isUnitSkipped; self.unitExamScore = unitExamScore
        self.prerequisitePillar = prerequisitePillar
        self.onTapNode = onTapNode; self.onStartChapter = onStartChapter
        self.onSwitchToNextPillar = onSwitchToNextPillar
        self.onOpenCareerArena = onOpenCareerArena
        self.onOpenMasteryExam = onOpenMasteryExam
        self.onOpenSkipExam = onOpenSkipExam; self.onOpenGuidebook = onOpenGuidebook
    }

    internal var body: some View {
        let completedInUnit = chapters.filter { completedChapterIDs.contains($0.id) }.count
        let isUnitCompleted = (!chapters.isEmpty && completedInUnit >= chapters.count) || isUnitSkipped
        let effectiveSelectedID = isUnitUnlocked ? resolvedSelectedChapterID : nil

        VStack(spacing: SharedDesignTokens.Space.sm16) {
            ZStack {
                unitPathContent(
                    completedInUnit: completedInUnit,
                    isUnitCompleted: isUnitCompleted,
                    effectiveSelectedID: effectiveSelectedID
                )
                .blur(radius: (!isUnitUnlocked && !reduceTransparency) ? 2.5 : 0)
                .clipped()
                .allowsHitTesting(isUnitUnlocked)
                .accessibilityHidden(!isUnitUnlocked)

                if !isUnitUnlocked {
                    FogOfWarOverlayView(
                        pillar: pillar,
                        prerequisitePillar: prerequisitePillar,
                        onStartSkipExam: { onOpenSkipExam(pillar) },
                        onPreviewGuidebook: onOpenGuidebook
                    )
                    .transition(.opacity)
                }
            }
            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: isUnitUnlocked)

            nextSectionDivider
                .padding(.top, SharedDesignTokens.Space.compact12)
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: effectiveSelectedID)
    }

    private func unitPathContent(completedInUnit: Int, isUnitCompleted: Bool, effectiveSelectedID: String?) -> some View {
        VStack(spacing: 0) {
            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                nodeRow(
                    chapter: chapter,
                    index: index,
                    completedInUnit: completedInUnit,
                    isSelected: chapter.id == effectiveSelectedID,
                    isUnitCompleted: isUnitCompleted
                )
                .id(chapter.id)
                if index + 1 < chapters.count {
                    pathConnectorSegment(
                        fromOffset: horizontalOffset(for: index),
                        toOffset: horizontalOffset(for: index + 1),
                        isCompletedSegment: completedChapterIDs.contains(chapter.id)
                    )
                }
            }
            pathConnectorSegment(
                fromOffset: horizontalOffset(for: max(0, chapters.count - 1)),
                toOffset: 0,
                isCompletedSegment: isUnitCompleted
            )
            trophyMilestoneNode(isUnitCompleted: isUnitCompleted)
                .padding(.top, SharedDesignTokens.Space.xxs4)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity)
    }

    private func pathConnectorSegment(fromOffset: CGFloat, toOffset: CGFloat, isCompletedSegment: Bool) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let strokeColor: Color = isUnitUnlocked
            ? (isCompletedSegment ? unitPalette.readableForeground(for: colorScheme).opacity(0.65) : SharedDesignTokens.borderHairline)
            : SharedDesignTokens.borderHairline.opacity(0.75)
        let strokeStyle = isUnitUnlocked
            ? StrokeStyle(lineWidth: 4, lineCap: .round)
            : StrokeStyle(lineWidth: 4, lineCap: .round, dash: [8, 8])

        return SCurvePathConnectorShape(startOffsetX: fromOffset, endOffsetX: toOffset)
            .stroke(strokeColor, style: strokeStyle)
            .frame(maxWidth: .infinity)
            .frame(height: 22)
            .accessibilityHidden(true)
    }

    private func nodeRow(
        chapter: ChapterIndexEntry, index: Int, completedInUnit: Int, isSelected: Bool, isUnitCompleted: Bool
    ) -> some View {
        let offsetX = horizontalOffset(for: index)
        let state = nodeState(for: chapter)
        let showsSidekick = isUnitUnlocked && !dynamicTypeSize.isAccessibilitySize && chapter.id == sidekickAnchorChapterID

        return VStack(spacing: SharedDesignTokens.Space.xs8) {
            ZStack {
                if showsSidekick {
                    PandaMascotView(
                        pose: sidekickPose(completedInUnit: completedInUnit, isUnitCompleted: isUnitCompleted),
                        size: 64, animated: true
                    )
                    .offset(x: sidekickOffsetX(for: offsetX))
                }
                SteppingStoneNodeView(
                    chapter: chapter, stepNumber: index + 1, totalSteps: chapters.count, pillar: pillar,
                    state: state, isSelected: isSelected, completedCountInUnit: completedInUnit,
                    onTapNode: { onTapNode(chapter) }
                )
                .offset(x: offsetX)
            }
            .frame(maxWidth: .infinity)

            if isSelected {
                LessonNodePopoverCardView(
                    chapter: chapter, stepNumber: index + 1, totalSteps: chapters.count, pillar: pillar,
                    state: state, isFirstUnstartedLesson: completedInUnit == 0 && index == 0,
                    caretOffsetX: offsetX, onStartLesson: { onStartChapter(chapter) }
                )
                .transition(popoverTransition)
            }
        }
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: isSelected)
    }

    private func trophyMilestoneNode(isUnitCompleted: Bool) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let badgeTitle = PathUnitVisualPalette.masteryBadgeTitle(for: pillar)
        let passingThreshold = UnitExamMode.unitMastery.passingPercentage
        let hasPassedExam = (unitExamScore ?? 0) >= passingThreshold || isUnitSkipped
        let isGold = isUnitCompleted || hasPassedExam
        let discFace: Color = isGold
            ? PathUnitVisualPalette.completedGoldFace
            : (colorScheme == .dark ? Color(red: 0.169, green: 0.231, blue: 0.267) : Color(red: 0.898, green: 0.898, blue: 0.898))
        let discLip: Color = isGold
            ? PathUnitVisualPalette.completedGoldLip
            : (colorScheme == .dark ? Color(red: 0.118, green: 0.169, blue: 0.196) : Color(red: 0.784, green: 0.784, blue: 0.784))
        let iconColor: Color = isGold ? PathUnitVisualPalette.completedGoldInk : SharedDesignTokens.inkSecondary

        return Button { onOpenMasteryExam(pillar) } label: {
            VStack(spacing: SharedDesignTokens.Space.xs8) {
                ZStack {
                    Ellipse().fill(discLip).frame(width: 72, height: 64).offset(y: 7)
                    Ellipse().fill(discFace).frame(width: 72, height: 64)
                    Image(systemName: "trophy.fill").font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(iconColor)
                }
                .frame(width: 72, height: 74)
                .accessibilityHidden(true)

                Text(isUnitCompleted ? "\(pillar.learningUnitLabel)已完成" : "\(pillar.learningUnitLabel)综合测验")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(isGold ? unitPalette.readableForeground(for: colorScheme) : SharedDesignTokens.inkPrimary)

                trophyExamSubtitle(badgeTitle: badgeTitle, passingThreshold: passingThreshold)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(!isUnitUnlocked)
        .accessibilityLabel(trophyAccessibilityLabel(isUnitCompleted: isUnitCompleted, badgeTitle: badgeTitle))
        .accessibilityHint("轻点参加\(pillar.learningUnitLabel)综合掌握测验")
    }

    @ViewBuilder
    private func trophyExamSubtitle(badgeTitle: String, passingThreshold: Int) -> some View {
        if let score = unitExamScore {
            let passed = score >= passingThreshold
            SemanticStatusBadgeView(
                label: passed ? "已通过 · \(score)%" : "测验得分 · \(score)%",
                tone: passed ? .verified : .warning,
                systemImage: passed ? "checkmark.seal.fill" : "arrow.clockwise"
            )
        } else {
            Text(isUnitUnlocked ? "\(badgeTitle) · 轻点测验" : badgeTitle)
                .font(.system(.footnote, design: .rounded).weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var nextSectionDivider: some View {
        if let upcoming = nextPillar {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                dividerLine(label: "下一单元：\(upcoming.learningUnitLabel) · \(upcoming.shortTitle)")
                nextStepButton(
                    title: "切换到下一单元",
                    symbolName: "arrow.right.circle.fill",
                    accent: PathUnitVisualPalette.palette(for: upcoming).readableForeground(for: colorScheme),
                    action: { onSwitchToNextPillar(upcoming) }
                )
            }
        } else {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                dividerLine(label: "综合演练与面试准备")
                nextStepButton(
                    title: "前往面试备考",
                    symbolName: "briefcase.fill",
                    accent: PathUnitVisualPalette.palette(for: .productionEngineering).readableForeground(for: colorScheme),
                    action: onOpenCareerArena
                )
            }
        }
    }

    private func dividerLine(label: String) -> some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            Rectangle().fill(SharedDesignTokens.borderHairline).frame(height: 1.5).accessibilityHidden(true)
            Text(label)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(SharedDesignTokens.borderHairline).frame(height: 1.5).accessibilityHidden(true)
        }
    }

    private func nextStepButton(title: String, symbolName: String, accent: Color, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(title).font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(accent)
                Image(systemName: symbolName).font(.system(.subheadline, design: .rounded).weight(.semibold)).foregroundStyle(accent).accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.md24)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var resolvedSelectedChapterID: String? {
        if let selectedChapterID, chapters.contains(where: { $0.id == selectedChapterID }) { return selectedChapterID }
        if let activeChapterID, chapters.contains(where: { $0.id == activeChapterID }) { return activeChapterID }
        return chapters.first?.id
    }

    private func nodeState(for chapter: ChapterIndexEntry) -> SteppingStoneNodeView.NodeState {
        if !isUnitUnlocked { return .locked }
        if completedChapterIDs.contains(chapter.id) { return .completed }
        if chapter.id == activeChapterID { return .active }
        return .upcoming
    }

    private var sidekickAnchorChapterID: String? {
        if let activeChapterID, chapters.contains(where: { $0.id == activeChapterID }) { return activeChapterID }
        if chapters.allSatisfy({ completedChapterIDs.contains($0.id) }) { return chapters.last?.id }
        return chapters.first?.id
    }

    private func sidekickPose(completedInUnit: Int, isUnitCompleted: Bool) -> PandaMascotPose {
        if isUnitCompleted { return .celebrating }
        return completedInUnit == 0 ? .welcome : .encouraging
    }

    private func sidekickOffsetX(for nodeOffsetX: CGFloat) -> CGFloat {
        nodeOffsetX <= 0 ? max(76, 100 + nodeOffsetX * 0.4) : min(-76, -100 + nodeOffsetX * 0.4)
    }

    private func horizontalOffset(for index: Int) -> CGFloat {
        guard !dynamicTypeSize.isAccessibilitySize else { return 0 }
        return Self.baseSinusoidalOffsets[index % Self.baseSinusoidalOffsets.count]
    }

    private func trophyAccessibilityLabel(isUnitCompleted: Bool, badgeTitle: String) -> String {
        if let score = unitExamScore { return "\(pillar.learningUnitLabel)综合测验，成绩 \(score)%，\(badgeTitle)" }
        return isUnitCompleted
            ? "\(pillar.learningUnitLabel)已完成，可参加综合测验验证\(badgeTitle)"
            : "\(pillar.learningUnitLabel)综合测验，目标\(badgeTitle)"
    }

    private var popoverTransition: AnyTransition {
        reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top))
    }
}

private struct SCurvePathConnectorShape: Shape {
    let startOffsetX: CGFloat
    let endOffsetX: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        let start = CGPoint(x: rect.midX + startOffsetX, y: rect.minY)
        let end = CGPoint(x: rect.midX + endOffsetX, y: rect.maxY)
        path.move(to: start)
        path.addCurve(to: end, control1: CGPoint(x: start.x, y: rect.midY), control2: CGPoint(x: end.x, y: rect.midY))
        return path
    }
}
