import SwiftUI

/// Customized Knowledge-Mastery Notes workspace (`知识点笔记`).
/// Displays strictly user-unlocked, completed, bookmarked, or noted knowledge points
/// alongside 4 primary filter pills (`全部已学 / 已掌握 / 待巩固 / 个人笔记`), unit-grouped bespoke cards,
/// and a serene Day-1 empty state guiding learners to complete Lesson 1.
public struct CraftVaultBrowserView: View {
    private enum PrimaryFilterPill: String, CaseIterable, Identifiable, Sendable {
        case allLearned, mastered, needsReview, personalNotes
        var id: String { rawValue }
        var meta: (title: String, symbol: String) {
            switch self {
            case .allLearned: ("全部已学", "books.vertical.fill")
            case .mastered: ("已掌握", "checkmark.seal.fill")
            case .needsReview: ("待巩固", "arrow.triangle.2.circlepath")
            case .personalNotes: ("个人笔记", "note.text")
            }
        }
        var title: String { meta.title }
        var symbolName: String { meta.symbol }
    }

    private let appState: AppStateStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @State private var vaultStore: CraftVaultStore
    @State private var selectedTab: PrimaryFilterPill = .allLearned
    @State private var selectedCollectionID: UUID?
    @State private var hasAttemptedInitialLoad = false
    @State private var isFilterSheetPresented = false
    @State private var isCollectionSheetPresented = false
    @State private var markdownSheetMode: MarkdownTransferSheetView.TransferMode?
    @State private var editingNote: PersonalNote?

    public init(appState: AppStateStore) {
        self.appState = appState
        let initialStore = CraftVaultStore()
        initialStore.sync(with: appState)
        _vaultStore = State(initialValue: initialStore)
    }

    public var body: some View {
        @Bindable var bindableVault = vaultStore

        ArcSpaceFrameView(activePillar: activeDisplayPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    headerSection
                    KnowledgeMasteryOverviewCard(
                        metrics: vaultStore.metrics, totalCatalogCount: totalCatalogCount,
                        activeStageHighlight: overviewHighlightStage,
                        onSelectMastered: { selectPrimaryPill(.mastered) },
                        onSelectConsolidating: { selectPrimaryPill(.needsReview) },
                        onSelectLearning: { selectPrimaryPill(.allLearned) }
                    )
                    primaryFilterPillRail
                    searchBar(query: $bindableVault.searchQuery)
                    if selectedTab == .personalNotes { personalCollectionRail }
                    else if hasActiveSecondaryFilters { activeFilterBanner }
                    if selectedTab == .personalNotes { personalNotesContentSection }
                    else { knowledgePointsContentSection }
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.xl48)
                .frame(maxWidth: horizontalSizeClass == .regular ? 1040 : .infinity, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .sheet(isPresented: $isFilterSheetPresented) {
            VaultFilterSheetView(
                vaultStore: vaultStore, activeAccent: activePalette.accent,
                onReset: { animateFilter { vaultStore.resetFilters(); selectedTab = .allLearned; selectedCollectionID = nil } },
                onDismiss: { isFilterSheetPresented = false }
            )
        }
        .sheet(isPresented: $isCollectionSheetPresented) { NoteCollectionSheetView(appState: appState) }
        .sheet(item: $markdownSheetMode) { MarkdownTransferSheetView(appState: appState, initialMode: $0, collectionID: selectedCollectionID) }
        .sheet(item: $editingNote) { PersonalNoteEditorView(note: $0, appState: appState, onOpenCard: { handleOpenDetail(for: $0) }) }
        .task { await appState.loadInitialDataIfNeeded(); vaultStore.sync(with: appState); hasAttemptedInitialLoad = true }
        .onChange(of: appState.vaultCards.count) { vaultStore.sync(with: appState) }
        .onChange(of: appState.completedChapterIDs) { vaultStore.sync(with: appState) }
        .onChange(of: appState.unlockedCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.favoriteCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.masteredCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.skillMasteryStates) { vaultStore.sync(with: appState) }
        .onChange(of: appState.personalNotes) { vaultStore.sync(with: appState) }
        .onChange(of: appState.noteCollections) {
            if let id = selectedCollectionID, !appState.noteCollections.contains(where: { $0.id == id }) { selectedCollectionID = nil }
        }
    }

    private var activeDisplayPillar: PillarID { vaultStore.selectedPillar ?? appState.activePillar }
    private var activePalette: SharedDesignTokens.WorldSpacePalette { SharedDesignTokens.spacePalette(for: activeDisplayPillar.rawValue) }
    private var onTerracottaForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }
    private var totalCatalogCount: Int { max(vaultStore.metrics.totalCount, appState.manifest?.totalChapters ?? 56) }

    private var overviewHighlightStage: CraftVaultStore.KnowledgeMasteryStage? {
        switch selectedTab {
        case .mastered: .mastered
        case .needsReview: .consolidating
        case .allLearned: vaultStore.selectedStatus == .allLearned ? .learning : nil
        case .personalNotes: nil
        }
    }

    private var gridColumns: [GridItem] {
        let item = GridItem(.flexible(), spacing: SharedDesignTokens.Space.compact12, alignment: .top)
        return (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize) ? [item, item] : [item]
    }

    private var displayedGroups: [CraftVaultStore.UnitCardGroup] {
        guard let selectedCollectionID else { return vaultStore.groupedFilteredCards }
        let allowed = appState.cardNumbers(inCollection: selectedCollectionID)
        return vaultStore.groupedFilteredCards.compactMap { group in
            let subset = group.entries.filter { allowed.contains($0.cardNumber) }
            guard !subset.isEmpty else { return nil }
            return CraftVaultStore.UnitCardGroup(
                pillar: group.pillar, entries: subset,
                masteredInUnit: group.masteredInUnit, totalInUnit: group.totalInUnit
            )
        }
    }

    private var displayedNotes: [PersonalNote] {
        appState.searchPersonalNotes(query: vaultStore.searchQuery, collectionID: selectedCollectionID, pillar: nil)
    }

    private var hasActiveSecondaryFilters: Bool { vaultStore.secondaryFilterCount > 0 || selectedCollectionID != nil }

    private var isZeroProgressDefaultState: Bool {
        selectedTab == .allLearned && vaultStore.selectedStatus == .allLearned
            && vaultStore.accessibleCardCount == 0 && vaultStore.trimmedSearchQuery.isEmpty && !hasActiveSecondaryFilters
    }

    private var headerSection: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let title = Text("知识点笔记").font(SharedTypography.displayTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            .fixedSize(horizontal: true, vertical: false).accessibilityAddTraits(.isHeader)
        let actions = HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button { createNewPersonalNote() } label: {
                Label("记笔记", systemImage: "plus")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.accentTerracotta) }.contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())

            Menu {
                Button { isCollectionSheetPresented = true } label: { Label("管理收藏夹", systemImage: "folder.badge.gearshape") }
                Button { markdownSheetMode = .exportMarkdown } label: { Label("Markdown 导入 / 导出", systemImage: "doc.text") }
            } label: {
                Label("更多操作", systemImage: "ellipsis.circle").labelStyle(.iconOnly)
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
            }
            .accessibilityLabel("更多知识笔记操作")
        }

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { title; Spacer(minLength: SharedDesignTokens.Space.xs8); actions }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { title; actions }
        }
    }

    private var primaryFilterPillRail: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(PrimaryFilterPill.allCases) { pill in
                    let count = badgeCount(for: pill)
                    let label = count > 0 ? "\(pill.title) · \(count)" : pill.title
                    filterChip(label, symbolName: pill.symbolName, isSelected: selectedTab == pill, accent: pillAccent(for: pill)) {
                        selectPrimaryPill(pill)
                    }
                }
                if selectedTab != .personalNotes {
                    let count = vaultStore.secondaryFilterCount + (selectedCollectionID != nil ? 1 : 0)
                    filterChip(count > 0 ? "筛选 · \(count)" : "筛选", symbolName: "slider.horizontal.3", isSelected: count > 0, accent: activePalette.accent) {
                        isFilterSheetPresented = true
                    }
                }
            }
        }
        .scrollIndicators(.hidden).appSensoryFeedback(.selection, trigger: selectedTab)
    }

    private func badgeCount(for pill: PrimaryFilterPill) -> Int {
        switch pill {
        case .allLearned: vaultStore.accessibleCardCount
        case .mastered: vaultStore.metrics.masteredCount
        case .needsReview: vaultStore.metrics.needsReviewCount
        case .personalNotes: appState.personalNotes.count
        }
    }

    private func pillAccent(for pill: PrimaryFilterPill) -> Color {
        switch pill {
        case .allLearned: SharedDesignTokens.accentTerracotta
        case .mastered: SharedDesignTokens.statusVerified
        case .needsReview: SharedDesignTokens.statusWarning
        case .personalNotes: activePalette.accent
        }
    }

    private func searchBar(query: Binding<String>) -> some View {
        let fieldShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "magnifyingglass").font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
            TextField("搜索已学知识点、洞察或个人笔记", text: query)
                .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .submitLabel(.search).accessibilityLabel("搜索已学知识点和个人笔记")
            if !vaultStore.searchQuery.isEmpty {
                Button { vaultStore.clearSearchQuery() } label: {
                    Label("清空搜索词", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
        .padding(.leading, SharedDesignTokens.Space.compact12)
        .padding(.trailing, vaultStore.searchQuery.isEmpty ? SharedDesignTokens.Space.compact12 : SharedDesignTokens.Space.xxs4)
        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
        .background { fieldShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { fieldShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var personalCollectionRail: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                filterChip("全部笔记", isSelected: selectedCollectionID == nil, accent: activePalette.accent) {
                    animateFilter { selectedCollectionID = nil }
                }
                ForEach(appState.noteCollections) { collection in
                    let accent = collection.pillarAccent.map { SharedDesignTokens.spacePalette(for: $0.rawValue).accent }
                        ?? SharedDesignTokens.accentTerracotta
                    filterChip(collection.name, symbolName: collection.iconSymbol, isSelected: selectedCollectionID == collection.id, accent: accent) {
                        animateFilter { selectedCollectionID = (selectedCollectionID == collection.id) ? nil : collection.id }
                    }
                }
                filterChip("+ 收藏夹", isSelected: false, accent: SharedDesignTokens.inkSecondary) { isCollectionSheetPresented = true }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var activeFilterBanner: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        var labels: [String] = []
        if vaultStore.selectedStatus == .favorited || vaultStore.selectedStatus == .withEvolutionTip {
            labels.append(vaultStore.selectedStatus.title)
        }
        if let pillar = vaultStore.selectedPillar { labels.append("\(pillar.learningUnitLabel) · \(pillar.shortTitle)") }
        if let tag = vaultStore.selectedTag { labels.append(tag) }
        if let cid = selectedCollectionID, let col = appState.noteCollections.first(where: { $0.id == cid }) { labels.append("收藏夹：\(col.name)") }
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(labels.joined(separator: " · ")).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
            Spacer(minLength: SharedDesignTokens.Space.xxs4)
            Button { animateFilter { vaultStore.resetFilters(); selectedTab = .allLearned; selectedCollectionID = nil } } label: {
                Text("清除").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                    .overlay { pillShape.strokeBorder(SharedDesignTokens.accentTerracotta.opacity(0.45), lineWidth: 1) }
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    @ViewBuilder
    private var knowledgePointsContentSection: some View {
        let isAwaiting = appState.isLoadingCurriculum || (appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)
        if appState.vaultCards.isEmpty && isAwaiting {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在整理专属知识笔记…").font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, SharedDesignTokens.Space.xs8)
            }
        } else if appState.vaultCards.isEmpty {
            unavailableActionCard(
                title: "知识点笔记暂不可用", systemImage: "exclamationmark.triangle.fill",
                description: appState.curriculumLoadMessage ?? "本地课程知识库尚未加载，请重试。",
                buttonTitle: "重新加载", buttonSymbol: "arrow.clockwise", action: reloadCurriculum
            )
        } else if isZeroProgressDefaultState {
            sereneZeroProgressCard
        } else if displayedGroups.isEmpty {
            emptyFilteredKnowledgeCard
        } else {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                ForEach(displayedGroups) { group in unitGroupSection(group: group) }
            }
        }
    }

    private var sereneZeroProgressCard: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(spacing: SharedDesignTokens.Space.sm16) {
                RaycastSquircleIconView(
                    symbolName: "text.book.closed.fill",
                    palette: SharedDesignTokens.spacePalette(for: PillarID.llmFoundations.rawValue),
                    size: 52
                )
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("你的专属知识笔记库").font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("学完第 1 课后，你的专属知识笔记会自动沉淀在这里，随学习进度逐步收录核心洞察、专属笔记与上线核对清单。")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineSpacing(5).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                }
                primaryTerracottaButton(title: "前往课程开始学习", symbolName: "book.fill") { jumpToCoursesTab() }
            }
            .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.sm16)
        }
    }

    private var emptyFilteredKnowledgeCard: some View {
        if hasActiveSecondaryFilters || !vaultStore.trimmedSearchQuery.isEmpty {
            return unavailableActionCard(
                title: "当前筛选下暂无已学知识点", systemImage: "line.3.horizontal.decrease.circle",
                description: "可以重置筛选条件，回到已解锁沉淀的知识点列表。",
                buttonTitle: "重置筛选", buttonSymbol: "arrow.counterclockwise"
            ) { animateFilter { vaultStore.resetFilters(); selectedTab = .allLearned; selectedCollectionID = nil } }
        }
        let isMastered = selectedTab == .mastered, isReview = selectedTab == .needsReview
        let title = isMastered ? "还没有标记已掌握的知识点" : (isReview ? "当前没有待巩固的知识点" : "暂未沉淀知识点笔记")
        let desc = isMastered ? "学完课程后可在知识点详情页标记「已掌握」，或通过闪卡间隔复习稳固记忆。"
            : (isReview ? "已学知识点都已稳固掌握，可以前往课程继续探索下一课。" : "学完第 1 课后，你的专属知识笔记会自动沉淀在这里。")
        return unavailableActionCard(
            title: title, systemImage: isReview ? "checkmark.seal.fill" : "book.closed.fill",
            description: desc, buttonTitle: "前往课程", buttonSymbol: "book.fill"
        ) { jumpToCoursesTab() }
    }

    private func unitGroupSection(group: CraftVaultStore.UnitCardGroup) -> some View {
        let unitReadable = PathUnitVisualPalette.palette(for: group.pillar).readableForeground(for: colorScheme)
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: group.pillar.symbolName).font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(unitReadable).accessibilityHidden(true)
                Text("\(group.pillar.learningUnitLabel) · \(group.pillar.shortTitle)")
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text("已掌握 \(group.masteredInUnit)/\(group.totalInUnit)")
                    .font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, 4)
                    .background { badgeShape.fill(SharedDesignTokens.surfaceInset) }
            }
            LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(group.entries) { entry in
                    let linkedNotes = appState.notes(forCardNumber: entry.cardNumber)
                    VaultCardRowView(
                        entry: entry, masteryStage: vaultStore.masteryStage(for: entry.cardNumber),
                        masteryScorePercent: vaultStore.masteryScorePercent(for: entry.cardNumber),
                        needsRemediation: vaultStore.needsRemediation(for: entry.cardNumber),
                        isFavorited: appState.isCardFavorited(entry.cardNumber),
                        personalNoteCount: linkedNotes.count, latestNoteTitle: linkedNotes.first?.displayTitle,
                        isPreviewMode: false, isLessonCompleted: appState.isChapterCompleted(entry.chapterID),
                        onOpenDetail: { handleOpenDetail(for: entry) },
                        onToggleFavorite: { handleToggleFavorite(cardNumber: entry.cardNumber) },
                        onOpenLesson: { handleOpenLesson(for: entry) },
                        onOpenNote: { handleOpenOrCreateNote(for: entry, existingNotes: linkedNotes) }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var personalNotesContentSection: some View {
        if appState.personalNotes.isEmpty {
            CraftSurfaceCardView {
                VStack(spacing: SharedDesignTokens.Space.sm16) {
                    Image(systemName: "note.text.badge.plus").font(.largeTitle)
                        .foregroundStyle(SharedDesignTokens.accentTerracotta).accessibilityHidden(true)
                    Text("记录你的第一篇工程笔记").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("支持标题、正文、代码片段、待办清单与课程摘录，还能双向关联知识点并导出 Markdown。")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    primaryTerracottaButton(title: "新建第一篇笔记", symbolName: "plus") { createNewPersonalNote() }
                    Button { markdownSheetMode = .importMarkdown } label: {
                        Text("导入 Markdown").font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary).frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
                .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.compact12)
            }
        } else if displayedNotes.isEmpty {
            unavailableActionCard(
                title: "没有匹配的个人笔记", systemImage: "magnifyingglass",
                description: "试试更换搜索关键词，或切换到「全部笔记」查看所有个人记录。",
                buttonTitle: "重置筛选", buttonSymbol: "arrow.counterclockwise"
            ) { animateFilter { vaultStore.clearSearchQuery(); selectedCollectionID = nil } }
        } else {
            LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(displayedNotes) { note in PersonalNoteSummaryCard(note: note) { editingNote = note } }
            }
        }
    }

    private func filterChip(
        _ title: String, symbolName: String? = nil, isSelected: Bool, accent: Color,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                if let symbolName {
                    Image(systemName: symbolName).font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                }
                Text(title).font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isSelected { shape.fill(accent.opacity(0.09)) } } }
            .overlay { shape.strokeBorder(isSelected ? accent : SharedDesignTokens.borderHairline, lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func unavailableActionCard(
        title: String, systemImage: String, description: String,
        buttonTitle: String, buttonSymbol: String, action: @escaping @MainActor () -> Void
    ) -> some View {
        CraftSurfaceCardView {
            ContentUnavailableView {
                Label(title, systemImage: systemImage).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            } description: {
                Text(description).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            } actions: { primaryTerracottaButton(title: buttonTitle, symbolName: buttonSymbol, action: action) }
            .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.xs8)
        }
    }

    private func primaryTerracottaButton(title: String, symbolName: String, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            Label(title, systemImage: symbolName).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16).frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func animateFilter(_ mutation: () -> Void) { withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), mutation) }

    private func selectPrimaryPill(_ pill: PrimaryFilterPill) {
        animateFilter {
            selectedTab = pill; if pill != .personalNotes { selectedCollectionID = nil }
            switch pill {
            case .allLearned: vaultStore.selectStatus(.allLearned)
            case .mastered: vaultStore.selectStatus(.mastered)
            case .needsReview: vaultStore.selectStatus(.needsReview)
            case .personalNotes: break
            }
        }
    }

    private func createNewPersonalNote() {
        var note = appState.createBlankNote(linkedPillar: selectedTab != .personalNotes ? vaultStore.selectedPillar : nil)
        if let selectedCollectionID { note.collectionIDs.insert(selectedCollectionID) }
        editingNote = note
    }

    private func jumpToCoursesTab() {
        appState.setPath([], for: .pathMap)
        appState.selectTab(.pathMap)
    }

    private func reloadCurriculum() { Task { await appState.loadInitialDataIfNeeded(); vaultStore.sync(with: appState); hasAttemptedInitialLoad = true } }
    private func handleOpenDetail(for entry: VaultCardCatalogEntry) { appState.push(.vaultCardDetail(entry.cardNumber), on: .craftVault) }
    private func handleToggleFavorite(cardNumber: Int) { Task { await appState.toggleFavorite(cardNumber: cardNumber); vaultStore.sync(with: appState) } }
    private func handleOpenLesson(for entry: VaultCardCatalogEntry) { appState.openChapterRespectingLock(CraftVaultStore.resolveChapterEntry(for: entry, in: appState.manifest)) }

    private func handleOpenOrCreateNote(for entry: VaultCardCatalogEntry, existingNotes: [PersonalNote]) {
        if let latest = existingNotes.first { editingNote = latest } else {
            editingNote = appState.createBlankNote(
                linkedPillar: entry.pillar, linkedChapterID: entry.chapterID, linkedCardNumber: entry.cardNumber,
                defaultTitle: "\(entry.card.formattedNumber) \(entry.card.title) 笔记"
            )
        }
    }
}
