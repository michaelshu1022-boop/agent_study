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
        colorScheme == .dark ? completedGoldFace : Color(red: 0.620, green: 0.435, blue: 0.000)
    }
    internal static func streakForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color(red: 1.000, green: 0.690, blue: 0.302) : Color(red: 0.710, green: 0.314, blue: 0.000)
    }
    internal static func progressBoltForeground(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color(red: 0.302, green: 0.710, blue: 1.000) : Color(red: 0.043, green: 0.424, blue: 0.722)
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r, green: g, blue: b)
    }

    internal static func palette(for pillar: PillarID) -> PathUnitVisualPalette {
        switch pillar {
        case .llmFoundations:
            return PathUnitVisualPalette(face: rgb(0.145, 0.470, 0.000), lip: rgb(0.102, 0.341, 0.000), darkForeground: rgb(0.486, 0.902, 0.180))
        case .agentCore:
            return PathUnitVisualPalette(face: rgb(0.114, 0.337, 0.784), lip: rgb(0.082, 0.251, 0.600), darkForeground: rgb(0.427, 0.651, 1.000))
        case .toolsEnvironment:
            return PathUnitVisualPalette(face: rgb(0.043, 0.424, 0.722), lip: rgb(0.031, 0.314, 0.541), darkForeground: rgb(0.302, 0.710, 1.000))
        case .memoryContext:
            return PathUnitVisualPalette(face: rgb(0.043, 0.459, 0.337), lip: rgb(0.027, 0.337, 0.247), darkForeground: rgb(0.298, 0.878, 0.682))
        case .agenticWorkflow:
            return PathUnitVisualPalette(face: rgb(0.663, 0.294, 0.024), lip: rgb(0.498, 0.216, 0.016), darkForeground: rgb(1.000, 0.690, 0.302))
        case .multiAgentSystems:
            return PathUnitVisualPalette(face: rgb(0.310, 0.275, 0.898), lip: rgb(0.231, 0.200, 0.710), darkForeground: rgb(0.600, 0.580, 1.000))
        case .evalReliability:
            return PathUnitVisualPalette(face: rgb(0.039, 0.451, 0.467), lip: rgb(0.027, 0.329, 0.341), darkForeground: rgb(0.247, 0.847, 0.871))
        case .productionEngineering:
            return PathUnitVisualPalette(face: rgb(0.741, 0.133, 0.282), lip: rgb(0.561, 0.094, 0.208), darkForeground: rgb(1.000, 0.478, 0.600))
        }
    }

    internal static func stageNumber(for pillar: PillarID) -> Int {
        pillar.learningStageIndex
    }

    internal static func nextPillar(after pillar: PillarID) -> PillarID? {
        let ordered = PillarID.learningOrder
        guard let index = ordered.firstIndex(of: pillar), index + 1 < ordered.count else { return nil }
        return ordered[index + 1]
    }

    internal static func previousPillar(before pillar: PillarID) -> PillarID? {
        let ordered = PillarID.learningOrder
        guard let index = ordered.firstIndex(of: pillar), index > 0 else { return nil }
        return ordered[index - 1]
    }

    internal static func masteryBadgeTitle(for pillar: PillarID) -> String {
        switch pillar {
        case .llmFoundations: "LLM 推理与结构化输出精通"
        case .agentCore: "Agent 核心循环与工具调用精通"
        case .toolsEnvironment: "MCP 与环境交互精通"
        case .memoryContext: "记忆架构与上下文工程精通"
        case .agenticWorkflow: "智能体工作流编排精通"
        case .multiAgentSystems: "多智能体协同与协议精通"
        case .evalReliability: "Agent 评估与可靠性精通"
        case .productionEngineering: "生产级 Agent 工程认证"
        }
    }
}

/// Sticky vibrant Duolingo-style unit banner pinned beneath the top status bar.
/// Left zone opens the Stage & Unit Directory sheet; right book icon opens the Unit Guidebook.
internal struct WorldHeaderBannerCardView: View {
    private let world: WorldSummary
    private let completedCount: Int
    private let isUnlocked: Bool
    private let isSkipped: Bool
    private let examScore: Int?
    private let onOpenUnitSwitcher: @MainActor () -> Void
    private let onOpenGuidebook: @MainActor () -> Void

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    internal init(
        world: WorldSummary,
        completedCount: Int,
        isUnlocked: Bool = true,
        isSkipped: Bool = false,
        examScore: Int? = nil,
        onOpenUnitSwitcher: @escaping @MainActor () -> Void,
        onOpenGuidebook: @escaping @MainActor () -> Void
    ) {
        self.world = world
        self.completedCount = max(0, completedCount)
        self.isUnlocked = isUnlocked
        self.isSkipped = isSkipped
        self.examScore = examScore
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
        let englishEyebrow = world.id.englishSubtitle
        let tierBadge = world.id.tierBadgeTitle
        let headlineTitle = "\(world.id.learningUnitLabel) · \(world.title)"

        return Button(action: onOpenUnitSwitcher) {
            VStack(alignment: .leading, spacing: 5) {
                Text(headlineTitle)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(Color.white)
                    .multilineTextAlignment(.leading)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        statusBadgePill(tierBadge)
                        eyebrowText(englishEyebrow)
                            .fixedSize(horizontal: true, vertical: false)
                        if let statusBadgeText { statusBadgePill(statusBadgeText) }
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            statusBadgePill(tierBadge)
                            if let statusBadgeText { statusBadgePill(statusBadgeText) }
                        }
                        eyebrowText(englishEyebrow)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: 70, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.99))
        .accessibilityLabel(switcherAccessibilityLabel(headline: headlineTitle, englishEyebrow: englishEyebrow, tierBadge: tierBadge))
        .accessibilityHint("轻点打开课程路线图切换学习单元")
    }

    private var statusBadgeText: String? {
        if isSkipped { return "已跳级通过" }
        if let examScore { return "掌握度 \(examScore)%" }
        return isUnlocked ? nil : "待解锁"
    }

    private func eyebrowText(_ text: String) -> some View {
        Text(text)
            .font(.system(.footnote, design: .rounded).weight(.semibold))
            .foregroundStyle(Color.white.opacity(0.92))
            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
    }

    private func statusBadgePill(_ text: String) -> some View {
        Text(text)
            .font(.system(.caption2, design: .rounded).weight(.bold))
            .foregroundStyle(Color.white)
            .lineLimit(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background { Capsule().fill(Color.black.opacity(0.22)) }
            .fixedSize(horizontal: true, vertical: false)
    }

    private func switcherAccessibilityLabel(headline: String, englishEyebrow: String, tierBadge: String) -> String {
        let suffix = statusBadgeText.map { "，\($0)" } ?? ""
        return "\(headline)，\(englishEyebrow)，\(tierBadge)\(suffix)，已完成 \(completedCount) 课，共 \(world.chapters.count) 课"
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
                .frame(minWidth: 54, maxWidth: 54, minHeight: 70)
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
    private let isUnitUnlocked: Bool
    private let onLaunchChapter: @MainActor (ChapterIndexEntry) -> Void
    private let onStartSkipExam: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    internal init(
        world: WorldSummary, completedChapterIDs: Set<String>, isUnitUnlocked: Bool = true,
        onLaunchChapter: @escaping @MainActor (ChapterIndexEntry) -> Void,
        onStartSkipExam: (@MainActor () -> Void)? = nil
    ) {
        self.world = world; self.completedChapterIDs = completedChapterIDs
        self.isUnitUnlocked = isUnitUnlocked; self.onLaunchChapter = onLaunchChapter
        self.onStartSkipExam = onStartSkipExam
    }

    internal var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    unitGoalHeaderCard
                    if !isUnitUnlocked { lockedUnitUnlockCard }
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
                    Button("完成") { dismiss() }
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
                    Text("\(world.id.englishSubtitle) · \(world.id.tierBadgeTitle)")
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
                guidebookLessonRow(chapter: chapter, index: index, adaptiveAccent: adaptiveAccent)
            }
        }
    }

    private var lockedUnitUnlockCard: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: world.id)
        let cardShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let buttonShape = RoundedRectangle(cornerRadius: 12, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "lock.fill")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                Text("当前单元处于预览状态，完成前置单元或通过跳级测验即可开启学习。")
                    .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button {
                if let onStartSkipExam { onStartSkipExam() } else { dismiss() }
            } label: {
                Label("跳级测验解锁", systemImage: "bolt.shield.fill")
                    .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { ZStack { buttonShape.fill(unitPalette.lip).offset(y: 3); buttonShape.fill(unitPalette.face) } }
                    .padding(.bottom, 3).contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
            .accessibilityLabel("参加跳级测验解锁\(world.id.learningUnitLabel)")
            .accessibilityHint("通过跳级测验即可立即解锁本单元全部课程")
        }
        .padding(SharedDesignTokens.Space.sm16)
        .background { cardShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
    }

    @ViewBuilder
    private func guidebookLessonRow(chapter: ChapterIndexEntry, index: Int, adaptiveAccent: Color) -> some View {
        let isCompleted = completedChapterIDs.contains(chapter.id)
        let rowContent = guidebookLessonRowContent(chapter: chapter, index: index, isCompleted: isCompleted, adaptiveAccent: adaptiveAccent)

        if isUnitUnlocked {
            Button {
                dismiss(); onLaunchChapter(chapter)
            } label: { rowContent }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("第 \(index + 1) 课，\(chapter.title)，\(isCompleted ? "已完成" : "未完成")，约 \(chapter.estimatedMinutes) 分钟")
            .accessibilityHint("轻点开始学习本课")
        } else {
            rowContent
                .accessibilityElement(children: .combine)
                .accessibilityLabel("第 \(index + 1) 课，\(chapter.title)，待解锁，约 \(chapter.estimatedMinutes) 分钟")
                .accessibilityHint("通过跳级测验或完成前置单元后可学习本课")
        }
    }

    private func guidebookLessonRowContent(chapter: ChapterIndexEntry, index: Int, isCompleted: Bool, adaptiveAccent: Color) -> some View {
        let rowShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            ZStack {
                Circle().fill(isCompleted ? PathUnitVisualPalette.completedGoldFace : SharedDesignTokens.surfaceInset).frame(width: 32, height: 32)
                if isCompleted {
                    Image(systemName: "checkmark").font(.system(.footnote, design: .rounded).weight(.bold)).foregroundStyle(PathUnitVisualPalette.completedGoldInk)
                } else {
                    Text("\(index + 1)").font(.system(.footnote, design: .rounded).weight(.bold)).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(chapter.title)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(isUnitUnlocked ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Text("第 \(index + 1)/\(world.chapters.count) 课 · 约 \(chapter.estimatedMinutes) 分钟")
                    .font(SharedTypography.footnote).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Image(systemName: isUnitUnlocked ? "chevron.right" : "lock.fill")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(isUnitUnlocked && isCompleted ? adaptiveAccent : SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
        .background { rowShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { rowShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
        .contentShape(.rect)
    }
}
