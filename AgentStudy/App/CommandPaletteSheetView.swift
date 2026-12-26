import SwiftUI

/// Raycast-inspired `⌘K` Command Palette querying the off-main-thread `CurriculumRepository`
/// across all 9 worlds, 63 micro-lessons, 63 Craft Vault cards, and bundled review flashcards.
public struct CommandPaletteSheetView: View {
    private static let quickQueries = ["MCP", "A2A", "LangGraph", "DeepSeek", "Swarm", "Copilot", "#01", "CaMeL", "面试", "组件工坊"]
    private static let careerArenaTriggerTerms = ["面试", "演武场", "雷达", "Swarm", "Copilot"]
    private static let customizationStudioTriggerTerms = ["组件", "灵动岛", "工坊", "动效", "Lottie", "皮肤", "锁屏", "胶囊"]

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
            .sensoryFeedback(.selection, trigger: quickQueryTrigger)
            .navigationTitle("全局指令面板")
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

            TextField("搜协议、手账 #01、LangGraph、DeepSeek 或闪卡…", text: $query)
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
        let palette = SharedDesignTokens.spacePalette(for: PillarID.careerInterviewArena.rawValue)
        return directActionButton(
            symbolName: "briefcase.fill",
            palette: palette,
            title: "进入就业实战演武场",
            subtitle: "L0–L3 九维能力雷达 · Swarm / Copilot 范式选型 · 面试复盘",
            a11yLabel: "进入就业实战演武场，查看能力雷达、范式选型决策树与面试复盘",
            a11yHint: "轻点立即进入就业实战演武场",
            destination: .careerArena
        )
    }

    private var customizationStudioDirectActionButton: some View {
        let palette = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue)
        return directActionButton(
            symbolName: "sparkles.rectangle.stack.fill",
            palette: palette,
            title: "进入组件与灵动岛工坊",
            subtitle: "小中大与锁屏组件 · iPhone 17 灵动岛四态 · Lottie 微动效预览",
            a11yLabel: "进入组件与灵动岛工坊，定制小组件、灵动岛与悬浮胶囊",
            a11yHint: "轻点立即进入组件与灵动岛工坊",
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
                    Text("正在检索 9 大世界、63 节微课与复盘闪卡…")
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
                    description: Text("请关闭面板稍后重试，或先在星图页载入本地课程。")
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
        appState.selectPillar(item.pillar)
        switch item.kind {
        case .world:
            appState.selectTab(.pathMap)
            appState.setPath([], for: .pathMap)
        case .chapter:
            appState.selectTab(.pathMap)
            if let chapter = resolveChapter(for: item) {
                appState.push(.microLesson(chapter), on: .pathMap)
            }
        case .vaultCard(let cardNumber):
            appState.selectTab(.craftVault)
            appState.push(.vaultCardDetail(cardNumber), on: .craftVault)
        case .flashcard:
            appState.selectTab(.reviewClinic)
            appState.setPath([], for: .reviewClinic)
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
        case .world: "map.fill"
        case .chapter: "book.pages.fill"
        case .vaultCard: "books.vertical.fill"
        case .flashcard: "rectangle.stack.fill"
        }
    }

    private func kindLabel(for kind: CommandSearchResult.Kind) -> String {
        switch kind {
        case .world: "世界"
        case .chapter: "微课"
        case .vaultCard: "手账"
        case .flashcard: "闪卡"
        }
    }
}
