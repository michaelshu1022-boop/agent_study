import SwiftUI

/// Duolingo-style 3D-beveled circular stepping-stone lesson node (`72×64pt` elliptical face
/// + `7pt` darker 3D base rim) with tactile press depression, active segmented progress ring,
/// and accessible VoiceOver metadata.
internal struct SteppingStoneNodeView: View {
    internal enum NodeState: Hashable, Sendable {
        case completed
        case active
        case upcoming
        case locked
    }

    private let chapter: ChapterIndexEntry
    private let stepNumber: Int
    private let totalSteps: Int
    private let pillar: PillarID
    private let state: NodeState
    private let isSelected: Bool
    private let completedCountInUnit: Int
    private let onTapNode: @MainActor () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    internal init(
        chapter: ChapterIndexEntry,
        stepNumber: Int,
        totalSteps: Int,
        pillar: PillarID,
        state: NodeState,
        isSelected: Bool,
        completedCountInUnit: Int,
        onTapNode: @escaping @MainActor () -> Void
    ) {
        self.chapter = chapter
        self.stepNumber = stepNumber
        self.totalSteps = max(1, totalSteps)
        self.pillar = pillar
        self.state = state
        self.isSelected = isSelected
        self.completedCountInUnit = max(0, completedCountInUnit)
        self.onTapNode = onTapNode
    }

    internal var body: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let ringAccent = unitPalette.readableForeground(for: colorScheme)

        let isSelectedCompleted = state == .completed && isSelected

        ZStack {
            if state == .active {
                activeSegmentedRing(accent: ringAccent)
            } else if isSelectedCompleted {
                completedGoldSelectionGlow
            } else if isSelected {
                selectionHaloRing(accent: ringAccent)
            }

            Button(action: onTapNode) {
                EmptyView()
            }
            .buttonStyle(
                DuolingoDiscButtonStyle(
                    faceColor: discFaceColor(unitPalette: unitPalette),
                    lipColor: discLipColor(unitPalette: unitPalette),
                    symbolName: nodeSymbolName,
                    symbolColor: discSymbolColor,
                    showsSelectionBorder: differentiateWithoutColor && isSelected,
                    isSelectedCompleted: isSelectedCompleted,
                    reduceMotion: reduceMotion
                )
            )
            .accessibilityLabel(accessibilityTitle)
            .accessibilityHint(
                state == .locked
                    ? "该单元尚未解锁，可通过跳级测验解锁"
                    : "轻点选中第 \(stepNumber) 课并查看开始学习按钮"
            )
            .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
        .opacity(state == .locked ? 0.72 : 1.0)
        .frame(width: 96, height: 96)
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: isSelectedCompleted
        )
    }

    private func activeSegmentedRing(accent: Color) -> some View {
        let total = max(1, totalSteps)
        let gap: CGFloat = 0.025
        let segmentSpan = (1.0 / CGFloat(total)) - gap
        let filledSegments = max(1, min(total, completedCountInUnit + 1))

        return ZStack {
            ForEach(0..<total, id: \.self) { idx in
                let start = CGFloat(idx) / CGFloat(total) + gap * 0.5
                let end = start + segmentSpan
                let isLit = idx < filledSegments
                Circle()
                    .trim(from: start, to: end)
                    .stroke(
                        isLit ? accent : SharedDesignTokens.borderHairline,
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }
        }
        .frame(width: 88, height: 88)
        .accessibilityHidden(true)
    }

    private var completedGoldSelectionGlow: some View {
        let peakOpacity: Double = colorScheme == .dark ? 0.42 : 0.30
        let midOpacity: Double = colorScheme == .dark ? 0.16 : 0.12
        return Ellipse()
            .fill(
                RadialGradient(
                    colors: [
                        PathUnitVisualPalette.completedGoldFace.opacity(peakOpacity),
                        PathUnitVisualPalette.completedGoldFace.opacity(midOpacity),
                        .clear
                    ],
                    center: .center,
                    startRadius: 10,
                    endRadius: 48
                )
            )
            .frame(width: 94, height: 84)
            .offset(y: 3)
            .transition(.opacity)
            .accessibilityHidden(true)
    }

    private func selectionHaloRing(accent: Color) -> some View {
        Circle()
            .strokeBorder(accent.opacity(0.45), lineWidth: 3.5)
            .frame(width: 86, height: 86)
            .accessibilityHidden(true)
    }

    private func discFaceColor(unitPalette: PathUnitVisualPalette) -> Color {
        switch state {
        case .completed:
            return PathUnitVisualPalette.completedGoldFace
        case .active:
            return unitPalette.face
        case .upcoming:
            return colorScheme == .dark
                ? Color(red: 0.169, green: 0.231, blue: 0.267)
                : Color(red: 0.898, green: 0.898, blue: 0.898)
        case .locked:
            return SharedDesignTokens.surfaceInset
        }
    }

    private func discLipColor(unitPalette: PathUnitVisualPalette) -> Color {
        switch state {
        case .completed:
            return PathUnitVisualPalette.completedGoldLip
        case .active:
            return unitPalette.lip
        case .upcoming:
            return colorScheme == .dark
                ? Color(red: 0.118, green: 0.169, blue: 0.196)
                : Color(red: 0.784, green: 0.784, blue: 0.784)
        case .locked:
            return SharedDesignTokens.borderHairline
        }
    }

    private var discSymbolColor: Color {
        switch state {
        case .completed:
            return PathUnitVisualPalette.completedGoldInk
        case .active:
            return Color.white
        case .upcoming:
            return colorScheme == .dark
                ? Color(red: 0.796, green: 0.835, blue: 0.882)
                : Color(red: 0.322, green: 0.322, blue: 0.357)
        case .locked:
            return SharedDesignTokens.inkSecondary
        }
    }

    private var nodeSymbolName: String {
        switch state {
        case .completed:
            return "checkmark"
        case .active:
            return "star.fill"
        case .upcoming:
            let symbols = [
                "book.fill",
                "terminal.fill",
                "shield.fill",
                "cpu.fill",
                "sparkles",
                "wrench.and.screwdriver.fill",
                "flag.checkered"
            ]
            return symbols[(max(1, stepNumber) - 1) % symbols.count]
        case .locked:
            return "lock.fill"
        }
    }

    private var accessibilityTitle: String {
        let statusText: String
        switch state {
        case .completed: statusText = "已完成"
        case .active: statusText = "推荐学习"
        case .upcoming: statusText = "可学习"
        case .locked: statusText = "待解锁"
        }
        return "第 \(stepNumber) 课，共 \(totalSteps) 课，\(statusText)，\(chapter.title)，约 \(chapter.estimatedMinutes) 分钟"
    }
}

/// Tactile 3D elliptical stepping-stone button style matching Duolingo's raised disc physics.
private struct DuolingoDiscButtonStyle: ButtonStyle {
    let faceColor: Color
    let lipColor: Color
    let symbolName: String
    let symbolColor: Color
    let showsSelectionBorder: Bool
    let isSelectedCompleted: Bool
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        let depressed = configuration.isPressed
        let faceOffsetY: CGFloat = depressed && !reduceMotion ? 5 : 0
        let discScale: CGFloat = {
            if reduceMotion { return 1.0 }
            if depressed { return 0.98 }
            return isSelectedCompleted ? 1.06 : 1.0
        }()
        let innerSpecularOpacity: Double = isSelectedCompleted ? 0.50 : 0.24
        let innerSpecularWidth: CGFloat = (showsSelectionBorder || isSelectedCompleted) ? 2.2 : 1.5

        ZStack {
            Ellipse()
                .fill(lipColor)
                .frame(width: 72, height: 64)
                .offset(y: 7)
                .shadow(
                    color: isSelectedCompleted
                        ? PathUnitVisualPalette.completedGoldLip.opacity(0.38)
                        : .clear,
                    radius: isSelectedCompleted ? 10 : 0,
                    x: 0,
                    y: isSelectedCompleted ? 4 : 0
                )

            ZStack {
                Ellipse()
                    .fill(faceColor)
                    .frame(width: 72, height: 64)

                Ellipse()
                    .stroke(
                        Color.white.opacity(innerSpecularOpacity),
                        lineWidth: innerSpecularWidth
                    )
                    .frame(width: 66, height: 58)

                Image(systemName: symbolName)
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(symbolColor)
            }
            .offset(y: faceOffsetY)
            .opacity(depressed && reduceMotion ? 0.85 : 1.0)
        }
        .scaleEffect(discScale)
        .frame(width: 72, height: 74)
        .contentShape(Circle())
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: depressed
        )
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: isSelectedCompleted
        )
    }
}

/// Anchored speech-bubble popover directly beneath the currently selected stepping-stone node.
/// Displays ONLY 3 crisp items: lesson title, compact step subtitle, and chunky 3D white CTA.
internal struct LessonNodePopoverCardView: View {
    private let chapter: ChapterIndexEntry
    private let stepNumber: Int
    private let totalSteps: Int
    private let pillar: PillarID
    private let state: SteppingStoneNodeView.NodeState
    private let isFirstUnstartedLesson: Bool
    private let caretOffsetX: CGFloat
    private let onStartLesson: @MainActor () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    internal init(
        chapter: ChapterIndexEntry,
        stepNumber: Int,
        totalSteps: Int,
        pillar: PillarID,
        state: SteppingStoneNodeView.NodeState,
        isFirstUnstartedLesson: Bool,
        caretOffsetX: CGFloat,
        onStartLesson: @escaping @MainActor () -> Void
    ) {
        self.chapter = chapter
        self.stepNumber = stepNumber
        self.totalSteps = max(1, totalSteps)
        self.pillar = pillar
        self.state = state
        self.isFirstUnstartedLesson = isFirstUnstartedLesson
        self.caretOffsetX = caretOffsetX
        self.onStartLesson = onStartLesson
    }

    internal var body: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let clampedCaret = min(max(caretOffsetX, -88), 88)

        VStack(spacing: 0) {
            PopoverCaretTriangle()
                .fill(unitPalette.face)
                .frame(width: 20, height: 10)
                .offset(x: clampedCaret, y: 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(chapter.title)
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(Color.white)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("第 \(stepNumber)/\(totalSteps) 课 · 约 \(chapter.estimatedMinutes) 分钟")
                        .font(.system(.subheadline, design: .rounded).weight(.medium))
                        .monospacedDigit()
                        .foregroundStyle(Color.white.opacity(0.92))
                        .fixedSize(horizontal: false, vertical: true)
                }

                startButton(unitPalette: unitPalette)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    cardShape
                        .fill(unitPalette.lip)
                        .offset(y: 4)
                    cardShape
                        .fill(unitPalette.face)
                }
            }
            .padding(.bottom, 4)
        }
    }

    private func startButton(unitPalette: PathUnitVisualPalette) -> some View {
        Button(action: onStartLesson) {
            Text(ctaLabel)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(unitPalette.face)
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(DuolingoChunkyWhiteButtonStyle(reduceMotion: reduceMotion))
        .accessibilityLabel("\(ctaLabel)，\(chapter.title)")
        .accessibilityHint("轻点进入第 \(stepNumber) 课")
    }

    private var ctaLabel: String {
        switch state {
        case .completed:
            return "再学一次"
        case .active:
            return isFirstUnstartedLesson ? "开始学习" : "继续学习"
        case .upcoming:
            return "开始学习"
        case .locked:
            return "跳级测验解锁"
        }
    }
}

private struct PopoverCaretTriangle: Shape {
    nonisolated func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

private struct DuolingoChunkyWhiteButtonStyle: ButtonStyle {
    let reduceMotion: Bool

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        let depressed = configuration.isPressed
        let offsetY: CGFloat = depressed && !reduceMotion ? 3 : 0

        configuration.label
            .background { shape.fill(Color.white) }
            .clipShape(shape)
            .offset(y: offsetY)
            .opacity(depressed && reduceMotion ? 0.88 : 1.0)
            .background {
                shape
                    .fill(Color(red: 0.847, green: 0.871, blue: 0.902))
                    .offset(y: 3)
            }
            .padding(.bottom, 3)
            .contentShape(.rect)
            .animation(
                SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
                value: depressed
            )
    }
}
