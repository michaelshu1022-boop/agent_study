import SwiftUI

/// Calibrated Duolingo-style vibrant 3D palette per curriculum unit.
/// Every `face` color is verified >= 5.1:1 against white text (and >= 4.6:1 at 92% white)
/// across both Light and Dark appearances.
internal struct PathUnitVisualPalette: Sendable, Equatable {
    internal let face: Color
    internal let lip: Color
    internal let darkForeground: Color

    internal init(face: Color, lip: Color, darkForeground: Color) {
        self.face = face
        self.lip = lip
        self.darkForeground = darkForeground
    }

    internal func readableForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? darkForeground : face
    }

    internal static let completedGoldFace = Color(red: 0.961, green: 0.722, blue: 0.000)
    internal static let completedGoldLip = Color(red: 0.800, green: 0.588, blue: 0.000)
    internal static let completedGoldInk = Color(red: 0.353, green: 0.231, blue: 0.000)

    internal static func completedProgressTint(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? completedGoldFace
            : Color(red: 0.620, green: 0.435, blue: 0.000)
    }

    internal static func streakForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 1.000, green: 0.690, blue: 0.302)
            : Color(red: 0.710, green: 0.314, blue: 0.000)
    }

    internal static func progressBoltForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark
            ? Color(red: 0.302, green: 0.710, blue: 1.000)
            : Color(red: 0.043, green: 0.424, blue: 0.722)
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r, green: g, blue: b)
    }

    internal static func palette(for pillar: PillarID) -> PathUnitVisualPalette {
        switch pillar {
        case .mcp:
            return PathUnitVisualPalette(face: rgb(0.165, 0.494, 0.000), lip: rgb(0.118, 0.361, 0.000), darkForeground: rgb(0.486, 0.902, 0.180))
        case .skills:
            return PathUnitVisualPalette(face: rgb(0.043, 0.424, 0.722), lip: rgb(0.031, 0.314, 0.541), darkForeground: rgb(0.302, 0.710, 1.000))
        case .a2a:
            return PathUnitVisualPalette(face: rgb(0.310, 0.275, 0.898), lip: rgb(0.231, 0.200, 0.710), darkForeground: rgb(0.600, 0.580, 1.000))
        case .agentHarness:
            return PathUnitVisualPalette(face: rgb(0.663, 0.294, 0.024), lip: rgb(0.498, 0.216, 0.016), darkForeground: rgb(1.000, 0.690, 0.302))
        case .multiAgent:
            return PathUnitVisualPalette(face: rgb(0.039, 0.451, 0.467), lip: rgb(0.027, 0.329, 0.341), darkForeground: rgb(0.247, 0.847, 0.871))
        case .frontierTopics:
            return PathUnitVisualPalette(face: rgb(0.741, 0.133, 0.282), lip: rgb(0.561, 0.094, 0.208), darkForeground: rgb(1.000, 0.478, 0.600))
        case .reactLoopLangGraph:
            return PathUnitVisualPalette(face: rgb(0.114, 0.337, 0.784), lip: rgb(0.082, 0.251, 0.600), darkForeground: rgb(0.427, 0.651, 1.000))
        case .piDeepSeekHarness:
            return PathUnitVisualPalette(face: rgb(0.043, 0.459, 0.337), lip: rgb(0.027, 0.337, 0.247), darkForeground: rgb(0.298, 0.878, 0.682))
        case .careerInterviewArena:
            return PathUnitVisualPalette(face: rgb(0.231, 0.286, 0.369), lip: rgb(0.157, 0.200, 0.267), darkForeground: rgb(0.659, 0.729, 0.812))
        }
    }

    internal static func stageNumber(for pillar: PillarID) -> Int {
        ((pillar.worldNumber - 1) / 3) + 1
    }

    internal static func nextPillar(after pillar: PillarID) -> PillarID? {
        let all = PillarID.allCases
        guard let index = all.firstIndex(of: pillar), index + 1 < all.count else { return nil }
        return all[index + 1]
    }

    internal static func masteryBadgeTitle(for pillar: PillarID) -> String {
        switch pillar {
        case .mcp: "MCP 协议精通"
        case .skills: "Skills 规范精通"
        case .a2a: "A2A 协作精通"
        case .agentHarness: "运行控制与评测精通"
        case .multiAgent: "多智能体编排精通"
        case .frontierTopics: "前沿与安全防护精通"
        case .reactLoopLangGraph: "循环与状态图精通"
        case .piDeepSeekHarness: "轻量内核与推理优化精通"
        case .careerInterviewArena: "Agent 工程师就绪认证"
        }
    }
}

/// Sticky vibrant Duolingo-style unit banner pinned beneath the top status bar.
/// Left zone opens the Stage & Unit Directory sheet; right book icon opens the Unit Guidebook.
internal struct WorldHeaderBannerCardView: View {
    private let world: WorldSummary
    private let completedCount: Int
    private let onOpenUnitSwitcher: @MainActor () -> Void
    private let onOpenGuidebook: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    internal init(
        world: WorldSummary,
        completedCount: Int,
        onOpenUnitSwitcher: @escaping @MainActor () -> Void,
        onOpenGuidebook: @escaping @MainActor () -> Void
    ) {
        self.world = world
        self.completedCount = max(0, completedCount)
        self.onOpenUnitSwitcher = onOpenUnitSwitcher
        self.onOpenGuidebook = onOpenGuidebook
    }

    internal var body: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: world.id)
        let bannerShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        bannerContent
            .background {
                ZStack {
                    bannerShape
                        .fill(unitPalette.lip)
                        .offset(y: 4)
                    bannerShape
                        .fill(unitPalette.face)
                }
            }
            .padding(.bottom, 4)
    }

    private var bannerContent: some View {
        HStack(spacing: 0) {
            switcherZoneButton
                .overlay(alignment: .trailing) {
                    dividerHairline
                }
            guidebookZoneButton
        }
        .frame(minHeight: 70)
    }

    private var switcherZoneButton: some View {
        let stage = PathUnitVisualPalette.stageNumber(for: world.id)
        let eyebrow = "第 \(stage) 阶段，第 \(world.id.worldNumber) 单元"

        return Button(action: onOpenUnitSwitcher) {
            VStack(alignment: .leading, spacing: 3) {
                Text(eyebrow)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.white.opacity(0.92))
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .fixedSize(horizontal: false, vertical: true)

                Text(world.title)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.leading)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.99))
        .accessibilityLabel("\(eyebrow)，\(world.title)，已完成 \(completedCount) 课，共 \(world.chapters.count) 课")
        .accessibilityHint("轻点打开课程目录切换学习单元")
    }

    private var dividerHairline: some View {
        Rectangle()
            .fill(Color.black.opacity(0.16))
            .frame(width: 1.5)
            .padding(.vertical, 10)
            .accessibilityHidden(true)
    }

    private var guidebookZoneButton: some View {
        Button(action: onOpenGuidebook) {
            Image(systemName: "book.closed.fill")
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .foregroundStyle(Color.white)
                .frame(width: 54, minHeight: 70)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.95))
        .accessibilityLabel("打开\(world.title)单元指南")
        .accessibilityHint("轻点查看本单元学习目标与全部课程列表")
    }
}

/// Clean Unit Guidebook sheet displaying unit goal, mastery target, and direct 7-lesson syllabus.
internal struct UnitGuidebookSheetView: View {
    private let world: WorldSummary
    private let completedChapterIDs: Set<String>
    private let onLaunchChapter: @MainActor (ChapterIndexEntry) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        world: WorldSummary,
        completedChapterIDs: Set<String>,
        onLaunchChapter: @escaping @MainActor (ChapterIndexEntry) -> Void
    ) {
        self.world = world
        self.completedChapterIDs = completedChapterIDs
        self.onLaunchChapter = onLaunchChapter
    }

    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    unitGoalHeaderCard
                    syllabusSection
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .navigationTitle("单元指南")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") {
                        dismiss()
                    }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var unitGoalHeaderCard: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: world.id)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)
        let stage = PathUnitVisualPalette.stageNumber(for: world.id)
        let completedInUnit = world.chapters.filter { completedChapterIDs.contains($0.id) }.count
        let totalMinutes = world.chapters.reduce(0) { $0 + $1.estimatedMinutes }
        let badgeTitle = PathUnitVisualPalette.masteryBadgeTitle(for: world.id)
        let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(unitPalette.face)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: world.id.symbolName)
                            .font(.system(.headline, design: .rounded).weight(.semibold))
                            .foregroundStyle(Color.white)
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("第 \(stage) 阶段 · 第 \(world.id.worldNumber) 单元")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)

                    Text(world.title)
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Text(world.tagline)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Label("已完成 \(completedInUnit)/\(world.chapters.count) 课", systemImage: "checkmark.circle.fill")
                    .font(.system(.footnote, design: .rounded).weight(.medium))
                    .foregroundStyle(adaptiveAccent)

                Label("约 \(totalMinutes) 分钟", systemImage: "clock.fill")
                    .font(.system(.footnote, design: .rounded).weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "rosette")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(adaptiveAccent)
                    .accessibilityHidden(true)
                Text("学习目标：\(badgeTitle)")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(SharedDesignTokens.surfaceInset)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
    }

    private var syllabusSection: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: world.id)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("本单元课程")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            ForEach(Array(world.chapters.enumerated()), id: \.element.id) { index, chapter in
                guidebookLessonRow(
                    chapter: chapter,
                    index: index,
                    adaptiveAccent: adaptiveAccent
                )
            }
        }
    }

    private func guidebookLessonRow(
        chapter: ChapterIndexEntry,
        index: Int,
        adaptiveAccent: Color
    ) -> some View {
        let isCompleted = completedChapterIDs.contains(chapter.id)
        let rowShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return Button {
            dismiss()
            onLaunchChapter(chapter)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                ZStack {
                    Circle()
                        .fill(isCompleted ? PathUnitVisualPalette.completedGoldFace : SharedDesignTokens.surfaceInset)
                        .frame(width: 32, height: 32)
                    if isCompleted {
                        Image(systemName: "checkmark")
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .foregroundStyle(PathUnitVisualPalette.completedGoldInk)
                    } else {
                        Text("\(index + 1)")
                            .font(.system(.footnote, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(chapter.title)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("第 \(index + 1)/\(world.chapters.count) 课 · 约 \(chapter.estimatedMinutes) 分钟")
                        .font(SharedTypography.footnote)
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isCompleted ? adaptiveAccent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { rowShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { rowShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("第 \(index + 1) 课，\(chapter.title)，\(isCompleted ? "已完成" : "未完成")，约 \(chapter.estimatedMinutes) 分钟")
        .accessibilityHint("轻点开始学习本课")
    }
}
