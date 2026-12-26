import SwiftUI

/// Custom SwiftUI Canvas sinusoidal C1-continuous dashed S-curve winding path
/// connecting the 7 stepping-stone chapters of the active world.
internal struct WindingSkillPathView: View {
    private let pillar: PillarID
    private let chapters: [ChapterIndexEntry]
    private let completedChapterIDs: Set<String>
    private let unlockedCardNumbers: Set<Int>
    private let focusChapterID: String?
    private let onSelectChapter: @MainActor (ChapterIndexEntry) -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    internal init(
        pillar: PillarID,
        chapters: [ChapterIndexEntry],
        completedChapterIDs: Set<String>,
        unlockedCardNumbers: Set<Int>,
        focusChapterID: String?,
        onSelectChapter: @escaping @MainActor (ChapterIndexEntry) -> Void
    ) {
        self.pillar = pillar
        self.chapters = chapters
        self.completedChapterIDs = completedChapterIDs
        self.unlockedCardNumbers = unlockedCardNumbers
        self.focusChapterID = focusChapterID
        self.onSelectChapter = onSelectChapter
    }

    internal var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            sectionKicker
            nodesStack
                .background {
                    pathCanvasLayer
                }
        }
    }

    private var sectionKicker: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.spacePalette(for: pillar.rawValue).accent)
                .accessibilityHidden(true)

            Text("本世界 \(chapters.count) 节闯关踏脚石 · 任意节点可自由直达")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityAddTraits(.isHeader)
    }

    private var nodesStack: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            ForEach(Array(chapters.enumerated()), id: \.element.id) { index, chapter in
                SteppingStoneNodeView(
                    chapter: chapter,
                    stepNumber: index + 1,
                    totalSteps: chapters.count,
                    pillar: pillar,
                    state: nodeState(for: chapter),
                    isCardUnlocked: unlockedCardNumbers.contains(chapter.vaultCardNumber),
                    onSelect: { onSelectChapter(chapter) }
                )
                .padding(.leading, leadingStaggerInset(for: index, total: chapters.count))
                .padding(.trailing, trailingStaggerInset(for: index, total: chapters.count))
            }
        }
    }

    private var pathCanvasLayer: some View {
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let isAccessibility = dynamicTypeSize.isAccessibilitySize
        let chapterCount = chapters.count
        let anchorFractions: [CGFloat] = (0..<chapterCount).map {
            Self.anchorFraction(for: $0, total: chapterCount, isAccessibility: isAccessibility)
        }
        let completedFlags: [Bool] = chapters.map { completedChapterIDs.contains($0.id) }
        let litFlags: [Bool] = chapters.map {
            completedChapterIDs.contains($0.id) || $0.id == focusChapterID
        }

        return Canvas { context, size in
            guard chapterCount >= 2, size.width > 0, size.height >= 2 else { return }

            let verticalInset = min(56, size.height / CGFloat(chapterCount * 2))
            let usableHeight = max(1, size.height - verticalInset * 2)
            let stepY = usableHeight / CGFloat(chapterCount - 1)

            let anchors: [CGPoint] = (0..<chapterCount).map { index in
                let x = size.width * anchorFractions[index]
                let y = verticalInset + stepY * CGFloat(index)
                return CGPoint(x: x, y: y)
            }

            let dashStyle = StrokeStyle(
                lineWidth: 4,
                lineCap: .round,
                lineJoin: .round,
                dash: [8, 8]
            )

            for index in 0..<(chapterCount - 1) {
                let start = anchors[index]
                let end = anchors[index + 1]
                var segment = Path()
                segment.move(to: start)

                if isAccessibility {
                    segment.addLine(to: end)
                } else {
                    let deltaY = end.y - start.y
                    let control1 = CGPoint(x: start.x, y: start.y + deltaY * 0.52)
                    let control2 = CGPoint(x: end.x, y: end.y - deltaY * 0.52)
                    segment.addCurve(to: end, control1: control1, control2: control2)
                }

                let isCompletedSegment = completedFlags[index]
                let strokeColor = isCompletedSegment
                    ? palette.accent
                    : SharedDesignTokens.borderHairline

                context.stroke(segment, with: .color(strokeColor), style: dashStyle)
            }

            for index in 0..<chapterCount {
                let point = anchors[index]
                let dotRect = CGRect(x: point.x - 4, y: point.y - 4, width: 8, height: 8)
                let isLit = litFlags[index]
                let dotColor = isLit ? palette.accent : SharedDesignTokens.borderHairline
                context.fill(Path(ellipseIn: dotRect), with: .color(dotColor))
            }
        }
        .accessibilityHidden(true)
    }

    private func nodeState(for chapter: ChapterIndexEntry) -> SteppingStoneNodeView.NodeState {
        if completedChapterIDs.contains(chapter.id) {
            return .completed
        }
        if chapter.id == focusChapterID {
            return .currentFocus
        }
        return .upcoming
    }

    nonisolated private static func anchorFraction(
        for index: Int,
        total: Int,
        isAccessibility: Bool
    ) -> CGFloat {
        guard !isAccessibility else { return 0.50 }
        if index == total - 1 {
            return 0.50
        }
        return index.isMultiple(of: 2) ? 0.36 : 0.64
    }

    private func leadingStaggerInset(for index: Int, total: Int) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize || index == total - 1 {
            return 0
        }
        return index.isMultiple(of: 2) ? 0 : SharedDesignTokens.Space.md24
    }

    private func trailingStaggerInset(for index: Int, total: Int) -> CGFloat {
        if dynamicTypeSize.isAccessibilitySize || index == total - 1 {
            return 0
        }
        return index.isMultiple(of: 2) ? SharedDesignTokens.Space.md24 : 0
    }
}
