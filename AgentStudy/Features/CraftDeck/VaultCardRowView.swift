import SwiftUI

/// Visually customized Knowledge-Mastery Note card tailored to each curriculum knowledge point.
/// Displays a topic-specific unit emblem, mastery status badge, tailored core insight,
/// syntax-highlighted engineering template preview, personal note indicator, and 1-tap source lesson link.
public struct VaultCardRowView: View {
    private static let codeSurface = Color(red: 0.078, green: 0.098, blue: 0.137)
    private static let codeBadgeText = Color(red: 0.675, green: 0.745, blue: 0.847)

    private let entry: VaultCardCatalogEntry
    private let masteryStage: CraftVaultStore.KnowledgeMasteryStage
    private let masteryScorePercent: Int?
    private let needsRemediation: Bool
    private let isFavorited: Bool
    private let personalNoteCount: Int
    private let latestNoteTitle: String?
    private let isPreviewMode: Bool
    private let isLessonCompleted: Bool
    private let onOpenDetail: @MainActor () -> Void
    private let onToggleFavorite: @MainActor () -> Void
    private let onOpenLesson: @MainActor () -> Void
    private let onOpenNote: @MainActor () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(
        entry: VaultCardCatalogEntry,
        masteryStage: CraftVaultStore.KnowledgeMasteryStage,
        masteryScorePercent: Int? = nil,
        needsRemediation: Bool = false,
        isFavorited: Bool,
        personalNoteCount: Int = 0,
        latestNoteTitle: String? = nil,
        isPreviewMode: Bool = false,
        isLessonCompleted: Bool = false,
        onOpenDetail: @escaping @MainActor () -> Void,
        onToggleFavorite: @escaping @MainActor () -> Void,
        onOpenLesson: @escaping @MainActor () -> Void = {},
        onOpenNote: @escaping @MainActor () -> Void = {}
    ) {
        self.entry = entry; self.masteryStage = masteryStage
        self.masteryScorePercent = masteryScorePercent; self.needsRemediation = needsRemediation
        self.isFavorited = isFavorited; self.personalNoteCount = personalNoteCount
        self.latestNoteTitle = latestNoteTitle; self.isPreviewMode = isPreviewMode
        self.isLessonCompleted = isLessonCompleted; self.onOpenDetail = onOpenDetail
        self.onToggleFavorite = onToggleFavorite; self.onOpenLesson = onOpenLesson
        self.onOpenNote = onOpenNote
    }

    public var body: some View {
        let spacePalette = SharedDesignTokens.spacePalette(for: entry.pillar.rawValue)
        let unitReadable = PathUnitVisualPalette.palette(for: entry.pillar).readableForeground(for: colorScheme)
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                Button(action: onOpenDetail) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                        identityRow(spacePalette: spacePalette, unitReadable: unitReadable)
                        statusAndInsightBlock(unitReadable: unitReadable)
                        codePreviewWell
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityElement(children: .combine)
                .accessibilityLabel(openCardAccessibilityLabel)
                .accessibilityHint("轻点查看定制知识点笔记、完整代码模板与核对清单")

                favoriteToggleButton
            }
            Divider().overlay(SharedDesignTokens.borderHairline.opacity(0.65))
            quickActionsFooter(unitReadable: unitReadable)
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { cardShape.strokeBorder(cardBorderColor(unitReadable: unitReadable), lineWidth: cardBorderWidth) }
    }

    private func identityRow(spacePalette: SharedDesignTokens.WorldSpacePalette, unitReadable: Color) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(symbolName: CraftVaultStore.topicSymbol(for: entry), palette: spacePalette, size: 40)
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text(entry.card.formattedNumber).font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(unitReadable)
                    Text("第 \(entry.chapterCode) 课 · \(entry.pillar.shortTitle)").font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
                }
                Text(entry.card.title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func statusAndInsightBlock(unitReadable: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                masteryPill(unitReadable: unitReadable)
                if entry.hasEvolutionTip {
                    SemanticStatusBadgeView(label: "版本变更", tone: .warning, systemImage: "clock.arrow.2.circlepath")
                }
                Spacer(minLength: 0)
            }
            Text(entry.card.oneLineMantra)
                .font(SharedTypography.subheadline.weight(.medium)).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3).multilineTextAlignment(.leading)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? 4 : 2)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func masteryPill(unitReadable: Color) -> some View {
        if isPreviewMode { return SemanticStatusBadgeView(label: "第 1 单元预览", tone: .accent(unitReadable), systemImage: "eye.fill") }
        let suffix = masteryScorePercent.map { " · \($0)%" } ?? ""
        switch masteryStage {
        case .mastered: return SemanticStatusBadgeView(label: "已掌握", tone: .verified, systemImage: "checkmark.seal.fill")
        case .consolidating:
            return SemanticStatusBadgeView(
                label: needsRemediation ? "待复盘\(suffix)" : "巩固中\(suffix)", tone: .warning,
                systemImage: needsRemediation ? "exclamationmark.circle.fill" : "arrow.triangle.2.circlepath"
            )
        case .learning: return SemanticStatusBadgeView(label: "学习中\(suffix)", tone: .accent(unitReadable), systemImage: "book.pages.fill")
        case .notStarted: return SemanticStatusBadgeView(label: "未学习", tone: .neutral, systemImage: "circle.dashed")
        }
    }

    @ViewBuilder
    private var codePreviewWell: some View {
        let preview = CraftVaultStore.codePreviewSnippet(for: entry.card.protocolTemplate, maxLines: 2)
        if !preview.isEmpty {
            let lang = CraftVaultStore.inferCodeLanguage(for: entry.card.protocolTemplate)
            let wellShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text(lang.badge).font(SharedTypography.protocolBadge).foregroundStyle(Self.codeBadgeText)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("核对清单 \(entry.card.productionChecklist.count) 项")
                        .font(SharedTypography.footnote).monospacedDigit().foregroundStyle(Self.codeBadgeText)
                }
                Text(SyntaxHighlightFormatter.highlight(preview, language: lang.id))
                    .font(SharedTypography.codeBlock).lineSpacing(3)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 3 : 2)
                    .multilineTextAlignment(.leading).frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
            .background { wellShape.fill(Self.codeSurface) }
            .overlay { wellShape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1) }
        }
    }

    private func quickActionsFooter(unitReadable: Color) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let noteLabel = personalNoteCount > 0
            ? (latestNoteTitle.map { "笔记(\(personalNoteCount)) · \($0)" } ?? "我的笔记 · \(personalNoteCount)")
            : "记个人笔记"
        let lessonLabel = isLessonCompleted ? "复习第 \(entry.chapterCode) 课" : "第 \(entry.chapterCode) 课"

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                noteActionButton(label: noteLabel, unitReadable: unitReadable, pillShape: pillShape)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                lessonActionButton(label: lessonLabel, unitReadable: unitReadable, pillShape: pillShape)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                noteActionButton(label: noteLabel, unitReadable: unitReadable, pillShape: pillShape)
                lessonActionButton(label: lessonLabel, unitReadable: unitReadable, pillShape: pillShape)
            }
        }
    }

    private func noteActionButton(label: String, unitReadable: Color, pillShape: RoundedRectangle) -> some View {
        Button(action: onOpenNote) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: personalNoteCount > 0 ? "note.text" : "square.and.pencil")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(personalNoteCount > 0 ? unitReadable : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                Text(label).font(SharedTypography.footnote.weight(personalNoteCount > 0 ? .semibold : .regular))
                    .foregroundStyle(personalNoteCount > 0 ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8).frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { pillShape.fill(personalNoteCount > 0 ? unitReadable.opacity(0.09) : SharedDesignTokens.surfaceInset) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(personalNoteCount > 0 ? "查看关联的 \(personalNoteCount) 篇个人笔记" : "为该知识点新建个人笔记")
    }

    private func lessonActionButton(label: String, unitReadable: Color, pillShape: RoundedRectangle) -> some View {
        Button(action: onOpenLesson) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Text(label).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(unitReadable).lineLimit(1)
                Image(systemName: "arrow.up.right").font(SharedTypography.footnote.weight(.bold)).foregroundStyle(unitReadable).accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { pillShape.fill(unitReadable.opacity(0.10)) }
            .overlay { pillShape.strokeBorder(unitReadable.opacity(0.32), lineWidth: 1) }.contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("跳转至\(label)")
    }

    private var favoriteToggleButton: some View {
        Button(action: onToggleFavorite) {
            Label(isFavorited ? "取消收藏 \(entry.card.formattedNumber)" : "收藏 \(entry.card.formattedNumber)",
                  systemImage: isFavorited ? "bookmark.fill" : "bookmark")
                .labelStyle(.iconOnly).font(SharedTypography.cardTitle)
                .foregroundStyle(isFavorited ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).sensoryFeedback(.selection, trigger: isFavorited)
    }

    private func cardBorderColor(unitReadable: Color) -> Color {
        if masteryStage == .mastered && differentiateWithoutColor { return SharedDesignTokens.statusVerified }
        if needsRemediation { return SharedDesignTokens.statusWarning.opacity(differentiateWithoutColor ? 0.85 : 0.45) }
        if isPreviewMode { return unitReadable.opacity(0.28) }
        return SharedDesignTokens.borderHairline
    }

    private var cardBorderWidth: CGFloat {
        (differentiateWithoutColor && (masteryStage == .mastered || needsRemediation)) ? 1.5 : 1
    }

    private var openCardAccessibilityLabel: String {
        var parts = [entry.card.formattedNumber, entry.card.title, entry.pillar.shortTitle, "第 \(entry.chapterCode) 课"]
        parts.append(isPreviewMode ? "第 1 单元基础预览" : masteryStage.displayTitle)
        if let score = masteryScorePercent { parts.append("掌握度 \(score)%") }
        if personalNoteCount > 0 { parts.append("已关联 \(personalNoteCount) 篇个人笔记") }
        if isFavorited { parts.append("已收藏") }
        parts.append(entry.card.oneLineMantra)
        return parts.joined(separator: "，")
    }
}

/// Visual Mastery Overview Header card displaying real `已掌握 / 巩固中 / 学习中` progress.
internal struct KnowledgeMasteryOverviewCard: View {
    let metrics: CraftVaultStore.ProgressMetrics
    let totalCatalogCount: Int
    let activeStageHighlight: CraftVaultStore.KnowledgeMasteryStage?
    let onSelectMastered: @MainActor () -> Void
    let onSelectConsolidating: @MainActor () -> Void
    let onSelectLearning: @MainActor () -> Void

    var body: some View {
        let total = max(1, totalCatalogCount)
        let mRatio = Double(metrics.masteredCount) / Double(total)
        let cRatio = Double(metrics.consolidatingCount) / Double(total)
        let lRatio = Double(metrics.learningCount) / Double(total)

        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                    Text("已掌握知识点进度").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("\(metrics.learnedCount) / \(totalCatalogCount) 已学")
                        .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                GeometryReader { geo in
                    let w = max(0, geo.size.width)
                    ZStack(alignment: .leading) {
                        Capsule(style: .continuous).fill(SharedDesignTokens.surfaceInset)
                        HStack(spacing: 0) {
                            if mRatio > 0 { Rectangle().fill(SharedDesignTokens.statusVerified).frame(width: w * mRatio, height: 8) }
                            if cRatio > 0 { Rectangle().fill(SharedDesignTokens.statusWarning).frame(width: w * cRatio, height: 8) }
                            if lRatio > 0 { Rectangle().fill(SharedDesignTokens.accentTerracotta).frame(width: w * lRatio, height: 8) }
                        }
                        .clipShape(Capsule(style: .continuous))
                    }
                }
                .frame(height: 8).accessibilityHidden(true)
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    metricTile("已掌握", metrics.masteredCount, SharedDesignTokens.statusVerified, "checkmark.seal.fill",
                               isActive: activeStageHighlight == .mastered, action: onSelectMastered)
                    metricTile("巩固中", metrics.consolidatingCount, SharedDesignTokens.statusWarning, "arrow.triangle.2.circlepath",
                               isActive: activeStageHighlight == .consolidating, action: onSelectConsolidating)
                    metricTile("学习中", metrics.learningCount, SharedDesignTokens.accentTerracotta, "book.pages.fill",
                               isActive: activeStageHighlight == .learning, action: onSelectLearning)
                }
            }
        }
    }

    private func metricTile(
        _ title: String, _ count: Int, _ tint: Color, _ symbol: String, isActive: Bool,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: symbol).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(tint).accessibilityHidden(true)
                    Text(title).font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
                }
                Text("\(count)").font(.system(.title3, design: .rounded).weight(.bold)).monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary).contentTransition(.numericText())
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceInset).overlay { if isActive { shape.fill(tint.opacity(0.08)) } } }
            .overlay { shape.strokeBorder(isActive ? tint.opacity(0.55) : SharedDesignTokens.borderHairline, lineWidth: isActive ? 1.5 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("\(title) \(count) 个知识点")
    }
}

/// Tactile card for a user-authored `PersonalNote` inside the Knowledge Notes workspace.
internal struct PersonalNoteSummaryCard: View {
    let note: PersonalNote
    let onOpen: @MainActor () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let accent = note.linkedPillar.map { SharedDesignTokens.spacePalette(for: $0.rawValue).accent } ?? SharedDesignTokens.accentTerracotta
        let badgeColor = note.linkedPillar.map { PathUnitVisualPalette.palette(for: $0).readableForeground(for: colorScheme) } ?? SharedDesignTokens.inkSecondary
        let totalTodos = note.openTodoCount + note.completedTodoCount
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        Button(action: onOpen) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(accent).frame(width: 4, height: 42).padding(.top, 2).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        if let pillar = note.linkedPillar {
                            Text(pillar.shortTitle).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
                        }
                        if let num = note.linkedCardNumber {
                            Text(num < 10 ? "#0\(num)" : "#\(num)").font(SharedTypography.protocolBadge).foregroundStyle(badgeColor)
                        }
                        Spacer(minLength: SharedDesignTokens.Space.xxs4)
                        if totalTodos > 0 {
                            Text("待办 \(note.completedTodoCount)/\(totalTodos)")
                                .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.statusVerified)
                        }
                    }
                    Text(note.displayTitle).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading).lineLimit(2)
                    if !note.plainTextSummary.isEmpty {
                        Text(note.plainTextSummary).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                            .multilineTextAlignment(.leading).lineLimit(2)
                    }
                    Text(note.updatedAt.formatted(date: .abbreviated, time: .omitted)).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}

/// Secondary filter sheet for Knowledge Mastery Notes (scope, unit, and dynamic tags).
internal struct VaultFilterSheetView: View {
    let vaultStore: CraftVaultStore
    let activeAccent: Color
    let onReset: @MainActor () -> Void
    let onDismiss: @MainActor () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    section("按掌握与收藏范围", minWidth: 108) {
                        ForEach(CraftVaultStore.StatusFilter.allCases) { status in
                            chip(status.title, isSelected: vaultStore.selectedStatus == status, accent: activeAccent) {
                                animate { vaultStore.selectStatus(status) }
                            }
                        }
                    }
                    section("按单元筛选", minWidth: 150) {
                        chip("全部单元", isSelected: vaultStore.selectedPillar == nil, accent: SharedDesignTokens.accentTerracotta) {
                            animate { vaultStore.selectPillar(nil) }
                        }
                        ForEach(PillarID.learningOrder) { pillar in
                            chip("\(pillar.learningUnitLabel) · \(pillar.shortTitle)", isSelected: vaultStore.selectedPillar == pillar,
                                 accent: SharedDesignTokens.spacePalette(for: pillar.rawValue).accent) {
                                animate { vaultStore.selectPillar(pillar) }
                            }
                        }
                    }
                    section("按标签筛选", minWidth: 108) {
                        ForEach(vaultStore.availableTags, id: \.self) { tag in
                            chip(tag, isSelected: vaultStore.selectedTag == tag, accent: activeAccent) {
                                animate { vaultStore.toggleTag(tag) }
                            }
                        }
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("筛选知识点").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if vaultStore.hasActiveFilters {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("重置", action: onReset).foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onDismiss).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }

    private func section<Content: View>(_ title: String, minWidth: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: minWidth), spacing: SharedDesignTokens.Space.xs8)], spacing: SharedDesignTokens.Space.xs8) { content() }
        }
    }

    private func chip(_ title: String, isSelected: Bool, accent: Color, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            Text(title).font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary).lineLimit(1)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isSelected { shape.fill(accent.opacity(0.09)) } } }
                .overlay { shape.strokeBorder(isSelected ? accent : SharedDesignTokens.borderHairline, lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func animate(_ mutation: () -> Void) { withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), mutation) }
}

/// Motivating Day-1 empty state card shown before the learner completes their first lesson.
internal struct KnowledgeZeroProgressCard: View {
    let totalCatalogCount: Int
    let onStartFirstUnit: @MainActor () -> Void
    let onBrowseAll: @MainActor () -> Void

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let onTerracotta = colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary

        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(
                        symbolName: "book.pages.fill",
                        palette: SharedDesignTokens.spacePalette(for: PillarID.llmFoundations.rawValue),
                        size: 44
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        Text("每完成一课，自动沉淀专属笔记").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text("记录核心洞察、可复用代码模板与上线核对清单").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
                Text("完成课程学习或闪卡巩固后，系统会在这里按单元追踪每个知识点的掌握度，随时回看或补充你自己的工程笔记。")
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Button(action: onStartFirstUnit) {
                        Label("前往第 1 单元开始学习", systemImage: "play.fill")
                            .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(onTerracotta)
                            .padding(.horizontal, SharedDesignTokens.Space.sm16).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(SharedDesignTokens.accentTerracotta) }.contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    Button(action: onBrowseAll) {
                        Text("全部 \(totalCatalogCount) 项").font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary).padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
            }
        }
    }
}
