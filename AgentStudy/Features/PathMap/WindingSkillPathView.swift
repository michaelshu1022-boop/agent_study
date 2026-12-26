import SwiftUI

/// Breathable Duolingo-style sinusoidal S-curve learning path displaying 7 circular 3D
/// stepping-stone nodes, an anchored speech-bubble popover, an end-of-unit trophy milestone,
/// and a clean next-unit divider.
internal struct WindingSkillPathView: View {
    private static let baseSinusoidalOffsets: [CGFloat] = [0, -44, -64, -20, 36, 58, 0]

    private let pillar: PillarID
    private let chapters: [ChapterIndexEntry]
    private let completedChapterIDs: Set<String>
    private let activeChapterID: String?
    private let selectedChapterID: String?
    private let nextPillar: PillarID?
    private let onTapNode: @MainActor (ChapterIndexEntry) -> Void
    private let onStartChapter: @MainActor (ChapterIndexEntry) -> Void
    private let onSwitchToNextPillar: @MainActor (PillarID) -> Void
    private let onOpenCareerArena: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        pillar: PillarID,
        chapters: [ChapterIndexEntry],
        completedChapterIDs: Set<String>,
        activeChapterID: String?,
        selectedChapterID: String?,
        nextPillar: PillarID?,
        onTapNode: @escaping @MainActor (ChapterIndexEntry) -> Void,
        onStartChapter: @escaping @MainActor (ChapterIndexEntry) -> Void,
        onSwitchToNextPillar: @escaping @MainActor (PillarID) -> Void,
        onOpenCareerArena: @escaping @MainActor () -> Void
    ) {
        self.pillar = pillar
        self.chapters = chapters
        self.completedChapterIDs = completedChapterIDs
        self.activeChapterID = activeChapterID
        self.selectedChapterID = selectedChapterID
        self.nextPillar = nextPillar
        self.onTapNode = onTapNode
        self.onStartChapter = onStartChapter
        self.onSwitchToNextPillar = onSwitchToNextPillar
        self.onOpenCareerArena = onOpenCareerArena
    }

    internal var body: some View {
        let completedInUnit = chapters.filter { completedChapterIDs.contains($0.id) }.count
        let isUnitCompleted = !chapters.isEmpty && completedInUnit >= chapters.count
        let effectiveSelectedID = resolvedSelectedChapterID

        VStack(spacing: SharedDesignTokens.Space.sm16) {
            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                nodeRow(
                    chapter: chapter,
                    index: index,
                    completedInUnit: completedInUnit,
                    isSelected: chapter.id == effectiveSelectedID
                )
                .id(chapter.id)
            }

            trophyMilestoneNode(isUnitCompleted: isUnitCompleted)
                .padding(.top, SharedDesignTokens.Space.xs8)

            nextSectionDivider
                .padding(.top, SharedDesignTokens.Space.compact12)
        }
        .frame(maxWidth: .infinity)
        .sensoryFeedback(.selection, trigger: effectiveSelectedID)
    }

    private func nodeRow(
        chapter: ChapterIndexEntry,
        index: Int,
        completedInUnit: Int,
        isSelected: Bool
    ) -> some View {
        let offsetX = horizontalOffset(for: index)
        let state = nodeState(for: chapter)

        return VStack(spacing: SharedDesignTokens.Space.xs8) {
            SteppingStoneNodeView(
                chapter: chapter,
                stepNumber: index + 1,
                totalSteps: chapters.count,
                pillar: pillar,
                state: state,
                isSelected: isSelected,
                completedCountInUnit: completedInUnit,
                onTapNode: { onTapNode(chapter) }
            )
            .offset(x: offsetX)

            if isSelected {
                LessonNodePopoverCardView(
                    chapter: chapter,
                    stepNumber: index + 1,
                    totalSteps: chapters.count,
                    pillar: pillar,
                    state: state,
                    isFirstUnstartedLesson: completedInUnit == 0 && index == 0,
                    caretOffsetX: offsetX,
                    onStartLesson: { onStartChapter(chapter) }
                )
                .transition(popoverTransition)
            }
        }
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: isSelected
        )
    }

    private func trophyMilestoneNode(isUnitCompleted: Bool) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let badgeTitle = PathUnitVisualPalette.masteryBadgeTitle(for: pillar)
        let discFace: Color = isUnitCompleted
            ? PathUnitVisualPalette.completedGoldFace
            : (colorScheme == .dark
                ? Color(red: 0.169, green: 0.231, blue: 0.267)
                : Color(red: 0.898, green: 0.898, blue: 0.898))
        let discLip: Color = isUnitCompleted
            ? PathUnitVisualPalette.completedGoldLip
            : (colorScheme == .dark
                ? Color(red: 0.118, green: 0.169, blue: 0.196)
                : Color(red: 0.784, green: 0.784, blue: 0.784))
        let iconColor: Color = isUnitCompleted
            ? PathUnitVisualPalette.completedGoldInk
            : SharedDesignTokens.inkSecondary

        return VStack(spacing: SharedDesignTokens.Space.xs8) {
            ZStack {
                Ellipse()
                    .fill(discLip)
                    .frame(width: 72, height: 64)
                    .offset(y: 7)

                Ellipse()
                    .fill(discFace)
                    .frame(width: 72, height: 64)

                Image(systemName: "trophy.fill")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(iconColor)
            }
            .frame(width: 72, height: 74)
            .accessibilityHidden(true)

            Text(isUnitCompleted ? "第 \(pillar.worldNumber) 单元已完成" : "第 \(pillar.worldNumber) 单元里程碑")
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .foregroundStyle(
                    isUnitCompleted
                        ? unitPalette.readableForeground(for: colorScheme)
                        : SharedDesignTokens.inkPrimary
                )

            Text(badgeTitle)
                .font(.system(.footnote, design: .rounded).weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            isUnitCompleted
                ? "第 \(pillar.worldNumber) 单元已完成，已达成\(badgeTitle)"
                : "第 \(pillar.worldNumber) 单元里程碑，目标\(badgeTitle)"
        )
    }

    @ViewBuilder
    private var nextSectionDivider: some View {
        if let upcoming = nextPillar {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                dividerLine(label: "下一单元：\(upcoming.shortTitle)")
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
                    accent: PathUnitVisualPalette.palette(for: .careerInterviewArena).readableForeground(for: colorScheme),
                    action: onOpenCareerArena
                )
            }
        }
    }

    private func dividerLine(label: String) -> some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            Rectangle()
                .fill(SharedDesignTokens.borderHairline)
                .frame(height: 1.5)
                .accessibilityHidden(true)

            Text(label)
                .font(.system(.footnote, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                .fixedSize(horizontal: false, vertical: true)

            Rectangle()
                .fill(SharedDesignTokens.borderHairline)
                .frame(height: 1.5)
                .accessibilityHidden(true)
        }
    }

    private func nextStepButton(
        title: String,
        symbolName: String,
        accent: Color,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(title)
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(accent)

                Image(systemName: symbolName)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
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
        if let selectedChapterID, chapters.contains(where: { $0.id == selectedChapterID }) {
            return selectedChapterID
        }
        if let activeChapterID, chapters.contains(where: { $0.id == activeChapterID }) {
            return activeChapterID
        }
        return chapters.first?.id
    }

    private func nodeState(for chapter: ChapterIndexEntry) -> SteppingStoneNodeView.NodeState {
        if completedChapterIDs.contains(chapter.id) {
            return .completed
        }
        if chapter.id == activeChapterID {
            return .active
        }
        return .upcoming
    }

    private func horizontalOffset(for index: Int) -> CGFloat {
        guard !dynamicTypeSize.isAccessibilitySize else { return 0 }
        return Self.baseSinusoidalOffsets[index % Self.baseSinusoidalOffsets.count]
    }

    private var popoverTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .opacity.combined(with: .scale(scale: 0.96, anchor: .top))
    }
}
