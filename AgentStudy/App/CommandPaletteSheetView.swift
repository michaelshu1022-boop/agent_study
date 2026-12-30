import SwiftUI

/// Global `⌘K` search sheet querying the off-main-thread `CurriculumRepository`
/// across all 7 units, 56 lessons, 56 knowledge cards, and 56 bundled review flashcards.
public struct CommandPaletteSheetView: View {
    private static let quickQueries = ["Reflection", "MCP", "Evals", "CodeAct", "LangGraph", "A2A", "#01", "OWASP", "面试", "小组件"]
    private static let careerArenaTriggerTerms = ["面试", "求职", "评估", "雷达", "Swarm", "Copilot"]
    private static let customizationStudioTriggerTerms = ["小组件", "组件", "灵动岛", "设置", "动效", "Lottie", "外观", "锁屏", "悬浮窗"]

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .headline) private var rowIconSize: CGFloat = 34

    @State private var query = ""
    @State private var quickQueryTrigger = 0
    @State private var results: [CommandSearchResult] = []
    @State private var isSearching = false

    private let appState: AppStateStore

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var matchesCareerArenaAction: Bool {
        let current = trimmedQuery
        guard !current.isEmpty else { return false }
        return Self.careerArenaTriggerTerms.contains { term in
            current.localizedStandardContains(term) || term.localizedStandardContains(current)
        }
    }

    private var matchesCustomizationStudioAction: Bool {
        let current = trimmedQuery
        guard !current.isEmpty else { return false }
        return Self.customizationStudioTriggerTerms.contains { term in
            current.localizedStandardContains(term) || term.localizedStandardContains(current)
        }
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                searchInputField
                if trimmedQuery.isEmpty { quickQueryStrip }
                if matchesCareerArenaAction { careerArenaDirectActionButton }
                if matchesCustomizationStudioAction { customizationStudioDirectActionButton }
                resultsSummaryHeader
                resultsContent
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.top, SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .appSensoryFeedback(.selection, trigger: quickQueryTrigger)
            .navigationTitle("全局搜索")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .task(id: query) {
                isSearching = true
                if appState.manifest == nil {
                    await appState.loadInitialDataIfNeeded()
                }
                let matched = await appState.search(query: query)
                guard !Task.isCancelled else { return }
                withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                    results = matched
                    isSearching = false
                }
            }
        }
    }

    private var searchInputField: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderColor = differentiateWithoutColor
            ? SharedDesignTokens.inkPrimary.opacity(0.45)
            : SharedDesignTokens.borderHairline

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)

            TextField("搜索课程、知识卡 #01、Reflection、MCP、Evals 或闪卡…", text: $query)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)

            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Label("清空搜索关键词", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .frame(
                            minWidth: SharedDesignTokens.minimumTapTarget,
                            minHeight: SharedDesignTokens.minimumTapTarget
                        )
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
        .padding(.leading, SharedDesignTokens.Space.compact12)
        .padding(.trailing, query.isEmpty ? SharedDesignTokens.Space.compact12 : SharedDesignTokens.Space.xxs4)
        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
        .background { shape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { shape.strokeBorder(borderColor, lineWidth: differentiateWithoutColor ? 1.5 : 1) }
    }

    private var quickQueryStrip: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Self.quickQueries, id: \.self) { token in
                    quickQueryChip(token)
                }
            }
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    private func quickQueryChip(_ token: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return Button {
            query = token
            quickQueryTrigger += 1
        } label: {
            Text(token)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(
                    minWidth: SharedDesignTokens.minimumTapTarget,
                    minHeight: SharedDesignTokens.minimumTapTarget
                )
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("快捷搜索 \(token)")
    }

    private var careerArenaDirectActionButton: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.productionEngineering.rawValue)
        return directActionButton(
            symbolName: "briefcase.fill",
            palette: palette,
            title: "进入面试备考",
            subtitle: "能力评估 · 架构选型 · 面试练习",
            a11yLabel: "进入面试备考，查看能力评估、架构选型决策树与面试练习",
            a11yHint: "轻点立即进入面试备考",
            destination: .careerArena
        )
    }

    private var customizationStudioDirectActionButton: some View {
        let palette = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue)
        return directActionButton(
            symbolName: "sparkles.rectangle.stack.fill",
            palette: palette,
            title: "进入小组件设置",
            subtitle: "桌面与锁屏小组件 · 灵动岛样式 · 动效预览",
            a11yLabel: "进入小组件设置，自定义桌面小组件、灵动岛与学习悬浮窗",
            a11yHint: "轻点立即进入小组件设置",
            destination: .customizationStudio
        )
    }

    private func directActionButton(
        symbolName: String,
        palette: SharedDesignTokens.WorldSpacePalette,
        title: String,
        subtitle: String,
        a11yLabel: String,
        a11yHint: String,
        destination: AppDestination
    ) -> some View {
        let clampedIconSize = min(max(rowIconSize, 32), 44)
        return Button {
            appState.push(destination, on: appState.selectedTab)
            dismiss()
        } label: {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: symbolName, palette: palette, size: clampedIconSize)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text(title)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(subtitle)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Image(systemName: "chevron.right")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11yLabel)
        .accessibilityHint(a11yHint)
    }

    private var resultsSummaryHeader: some View {
        HStack {
            Text(trimmedQuery.isEmpty ? "推荐直达 · \(results.count) 项" : "匹配结果 · \(results.count) 项")
                .font(SharedTypography.footnote)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            Spacer()
        }
    }

    @ViewBuilder
    private var resultsContent: some View {
        if isSearching && results.isEmpty {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在检索全部 7 个单元、56 节课程与 56 张复习闪卡…")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
        } else if results.isEmpty {
            if !trimmedQuery.isEmpty {
                ContentUnavailableView.search(text: trimmedQuery)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ContentUnavailableView(
                    "暂未载入检索索引",
                    systemImage: "magnifyingglass",
                    description: Text("请关闭窗口稍后重试，或先在学习页加载本地课程。")
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(results) { item in
                        resultRow(item)
                    }
                }
                .padding(.bottom, SharedDesignTokens.Space.md24)
            }
            .scrollIndicators(.hidden)
        }
    }

    private func resultRow(_ item: CommandSearchResult) -> some View {
        let palette = SharedDesignTokens.spacePalette(for: item.pillar.rawValue)
        let clampedIconSize = min(max(rowIconSize, 32), 44)
        let badgeView = SemanticStatusBadgeView(
            label: item.badge,
            tone: .neutral,
            systemImage: symbolName(for: item.kind)
        )
        let leadingContent = HStack(spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(symbolName: item.pillar.symbolName, palette: palette, size: clampedIconSize)
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(item.title)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(item.subtitle)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        return Button {
            handleSelection(item)
        } label: {
            CraftSurfaceCardView {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        leadingContent
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        badgeView
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        leadingContent
                        badgeView
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(kindLabel(for: item.kind))，\(item.title)，\(item.subtitle)，\(item.badge)")
        .accessibilityHint("轻点立即跳转")
    }

    private func handleSelection(_ item: CommandSearchResult) {
        switch item.kind {
        case .world:
            appState.selectPillar(item.pillar)
            appState.selectTab(.pathMap)
            appState.setPath([], for: .pathMap)
        case .chapter:
            appState.selectTab(.pathMap)
            if let chapter = resolveChapter(for: item) {
                appState.selectPillar(chapter.pillar)
                if appState.isPillarUnlocked(chapter.pillar) {
                    appState.push(.microLesson(chapter), on: .pathMap)
                } else {
                    appState.setPath([], for: .pathMap)
                }
            }
        case .vaultCard(let cardNumber):
            if appState.isCardAccessibleInNotes(cardNumber) {
                appState.selectTab(.craftVault)
                appState.push(.vaultCardDetail(cardNumber), on: .craftVault)
            } else if let chapter = appState.manifest?.worlds.flatMap(\.chapters).first(where: { $0.vaultCardNumber == cardNumber }) ?? resolveChapter(for: item) {
                appState.openChapterRespectingLock(chapter)
            } else {
                appState.selectTab(.craftVault)
                appState.setPath([], for: .craftVault)
            }
        case .flashcard:
            appState.openFlashcardReview()
        }
        dismiss()
    }

    private func resolveChapter(for item: CommandSearchResult) -> ChapterIndexEntry? {
        let chapters = appState.manifest?.worlds.flatMap(\.chapters) ?? []
        if let exact = chapters.first(where: { $0.id == item.id || "chapter-\($0.id)" == item.id }) {
            return exact
        }
        if let leadingCode = item.title.split(whereSeparator: \.isWhitespace).first.map(String.init),
           let byCode = chapters.first(where: { $0.pillar == item.pillar && $0.code == leadingCode }) {
            return byCode
        }
        return appState.manifest?.worlds.first(where: { $0.id == item.pillar })?.chapters.first
    }

    private func symbolName(for kind: CommandSearchResult.Kind) -> String {
        switch kind {
        case .world: "book.closed.fill"
        case .chapter: "doc.text.fill"
        case .vaultCard: "bookmark.fill"
        case .flashcard: "rectangle.stack.fill"
        }
    }

    private func kindLabel(for kind: CommandSearchResult.Kind) -> String {
        switch kind {
        case .world: "单元"
        case .chapter: "课程"
        case .vaultCard: "知识卡"
        case .flashcard: "闪卡"
        }
    }
}
