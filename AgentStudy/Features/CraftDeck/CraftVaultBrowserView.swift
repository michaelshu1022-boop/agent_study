import SwiftUI

/// Personal Knowledge Workspace 2.0 on a borderless full-bleed canvas.
/// Unifies all 63 curriculum knowledge cards (`知识卡`) and structured user notes (`我的笔记`)
/// behind one search bar, a clean collection rail, and progressive-disclosure filters.
public struct CraftVaultBrowserView: View {
    private enum WorkspaceSegment: String, CaseIterable, Identifiable, Sendable {
        case knowledgeCards
        case personalNotes
        var id: String { rawValue }
    }

    private let appState: AppStateStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var segmentNamespace
    @State private var vaultStore: CraftVaultStore
    @State private var selectedSegment: WorkspaceSegment = .knowledgeCards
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
                    segmentSwitcherBar
                    searchBar(query: $bindableVault.searchQuery)
                    collectionFilterRail
                    if hasActiveCardFilters { activeFilterBanner }
                    if selectedSegment == .knowledgeCards { cardsContentSection } else { personalNotesContentSection }
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
                .frame(maxWidth: horizontalSizeClass == .regular ? 1040 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .sheet(isPresented: $isFilterSheetPresented) { filterSheetContent }
        .sheet(isPresented: $isCollectionSheetPresented) { NoteCollectionSheetView(appState: appState) }
        .sheet(item: $markdownSheetMode) { mode in
            MarkdownTransferSheetView(appState: appState, initialMode: mode, collectionID: selectedCollectionID)
        }
        .sheet(item: $editingNote) { note in
            PersonalNoteEditorView(
                note: note, appState: appState,
                onOpenCard: { handleOpenDetail(for: $0) }
            )
        }
        .task { await appState.loadInitialDataIfNeeded(); vaultStore.sync(with: appState); hasAttemptedInitialLoad = true }
        .onChange(of: appState.vaultCards.count) { vaultStore.sync(with: appState) }
        .onChange(of: appState.unlockedCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.favoriteCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.masteredCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.noteCollections) {
            if let id = selectedCollectionID, !appState.noteCollections.contains(where: { $0.id == id }) {
                selectedCollectionID = nil
            }
        }
    }

    private var activeDisplayPillar: PillarID { vaultStore.selectedPillar ?? appState.activePillar }
    private var activePalette: SharedDesignTokens.WorldSpacePalette { SharedDesignTokens.spacePalette(for: activeDisplayPillar.rawValue) }
    private var onTerracottaForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }
    private var gridColumns: [GridItem] {
        let item = GridItem(.flexible(), spacing: SharedDesignTokens.Space.compact12, alignment: .top)
        return (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize) ? [item, item] : [item]
    }
    private var displayedCards: [VaultCardCatalogEntry] {
        guard let selectedCollectionID else { return vaultStore.filteredCards }
        let allowed = appState.cardNumbers(inCollection: selectedCollectionID)
        return vaultStore.filteredCards.filter { allowed.contains($0.cardNumber) }
    }
    private var displayedNotes: [PersonalNote] { appState.searchPersonalNotes(query: vaultStore.searchQuery, collectionID: selectedCollectionID, pillar: nil) }
    private var cardFilterCount: Int { (vaultStore.selectedPillar != nil ? 1 : 0) + (vaultStore.selectedTag != nil ? 1 : 0) + (vaultStore.selectedStatus != .all ? 1 : 0) }
    private var hasActiveCardFilters: Bool { selectedSegment == .knowledgeCards && cardFilterCount > 0 }

    private var headerSection: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text("知识笔记").font(SharedTypography.displayTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: SharedDesignTokens.Space.xs8)

            Button { createNewPersonalNote() } label: {
                Label("新建笔记", systemImage: "plus")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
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
            .accessibilityLabel("管理收藏夹与 Markdown 导入导出")
        }
    }

    private var segmentSwitcherBar: some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let cardTotal = max(vaultStore.metrics.totalCount, 63)

        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(WorkspaceSegment.allCases) { segment in
                let isSelected = selectedSegment == segment
                let title = segment == .knowledgeCards ? "知识卡 · \(cardTotal)" : "我的笔记 · \(appState.personalNotes.count)"
                Button { animateFilter { selectedSegment = segment } } label: {
                    Text(title)
                        .font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular)).monospacedDigit()
                        .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                        .background {
                            if isSelected {
                                let fill = pillShape.fill(SharedDesignTokens.surfaceCard)
                                    .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                                if reduceMotion { fill } else { fill.matchedGeometryEffect(id: "workspace-seg-pill", in: segmentNamespace) }
                            }
                        }
                }
                .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(SharedDesignTokens.Space.xxs4).frame(minHeight: SharedDesignTokens.minimumTapTarget)
        .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .sensoryFeedback(.selection, trigger: selectedSegment)
    }

    private func searchBar(query: Binding<String>) -> some View {
        let fieldShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "magnifyingglass").font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
            TextField("搜索知识卡、个人笔记或代码片段", text: query)
                .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .submitLabel(.search).accessibilityLabel("搜索知识卡和个人笔记")
            if !vaultStore.searchQuery.isEmpty {
                Button { vaultStore.clearSearchQuery() } label: {
                    Label("清空搜索词", systemImage: "xmark.circle.fill").labelStyle(.iconOnly)
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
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

    private var collectionFilterRail: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                filterChip("全部", isSelected: selectedCollectionID == nil, accent: activePalette.accent) {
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
                if selectedSegment == .knowledgeCards {
                    let isFilterActive = cardFilterCount > 0
                    filterChip(isFilterActive ? "筛选 · \(cardFilterCount)" : "筛选", symbolName: "slider.horizontal.3", isSelected: isFilterActive, accent: activePalette.accent) {
                        isFilterSheetPresented = true
                    }
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func filterChip(
        _ title: String, symbolName: String? = nil, isSelected: Bool, accent: Color, fullWidth: Bool = false,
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
            .padding(.horizontal, fullWidth ? SharedDesignTokens.Space.xs8 : SharedDesignTokens.Space.compact12)
            .frame(maxWidth: fullWidth ? .infinity : nil, minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isSelected { shape.fill(accent.opacity(0.09)) } } }
            .overlay { shape.strokeBorder(isSelected ? accent : SharedDesignTokens.borderHairline, lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var activeFilterBanner: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        var labels: [String] = []
        if vaultStore.selectedStatus != .all { labels.append(vaultStore.selectedStatus.title) }
        if let pillar = vaultStore.selectedPillar { labels.append("\(pillar.learningUnitLabel) · \(pillar.shortTitle)") }
        if let tag = vaultStore.selectedTag { labels.append(tag) }
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(labels.joined(separator: " · ")).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
            Spacer(minLength: SharedDesignTokens.Space.xxs4)
            Button { animateFilter { vaultStore.resetFilters(); selectedCollectionID = nil } } label: {
                Text("清除").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                    .overlay { pillShape.strokeBorder(SharedDesignTokens.accentTerracotta.opacity(0.45), lineWidth: 1) }
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    @ViewBuilder
    private var cardsContentSection: some View {
        let isAwaiting = appState.isLoadingCurriculum || (appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)
        if appState.vaultCards.isEmpty && isAwaiting {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在加载 63 张知识卡…").font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, SharedDesignTokens.Space.xs8)
            }
        } else if appState.vaultCards.isEmpty {
            unavailableActionCard(
                title: "知识笔记暂不可用", systemImage: "exclamationmark.triangle.fill",
                description: appState.curriculumLoadMessage ?? "本地 63 张知识卡尚未加载，请重试。",
                buttonTitle: "重新加载", buttonSymbol: "arrow.clockwise", action: reloadCurriculum
            )
        } else if displayedCards.isEmpty {
            unavailableActionCard(
                title: "当前筛选下暂无知识卡", systemImage: "line.3.horizontal.decrease.circle",
                description: "可以放宽收藏夹、单元或搜索条件，或完成课程解锁更多卡片。",
                buttonTitle: "重置筛选", buttonSymbol: "arrow.counterclockwise"
            ) { animateFilter { vaultStore.resetFilters(); selectedCollectionID = nil } }
        } else {
            LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(displayedCards) { entry in
                    VaultCardRowView(
                        entry: entry, masteryLevel: appState.masteryLevel(for: entry.cardNumber),
                        isFavorited: appState.isCardFavorited(entry.cardNumber),
                        onOpenDetail: { handleOpenDetail(for: entry) },
                        onToggleFavorite: { handleToggleFavorite(cardNumber: entry.cardNumber) }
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
                    Text("支持标题、正文、代码片段、待办清单与课程摘录，还能双向关联知识卡并导出 Markdown。")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    primaryTerracottaButton(title: "新建第一篇笔记", symbolName: "plus") { createNewPersonalNote() }
                    Button { markdownSheetMode = .importMarkdown } label: {
                        Text("导入 Markdown").font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
                .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.compact12)
            }
        } else if displayedNotes.isEmpty {
            unavailableActionCard(
                title: "没有匹配的个人笔记", systemImage: "magnifyingglass",
                description: "试试更换搜索关键词，或切换到「全部」查看所有个人笔记。",
                buttonTitle: "重置筛选", buttonSymbol: "arrow.counterclockwise"
            ) { animateFilter { vaultStore.clearSearchQuery(); selectedCollectionID = nil } }
        } else {
            LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(displayedNotes) { note in personalNoteCard(note) }
            }
        }
    }

    private func personalNoteCard(_ note: PersonalNote) -> some View {
        let accent = note.linkedPillar.map { SharedDesignTokens.spacePalette(for: $0.rawValue).accent }
            ?? SharedDesignTokens.accentTerracotta
        let badgeColor = note.linkedPillar.map {
            PathUnitVisualPalette.palette(for: $0).readableForeground(for: colorScheme)
        } ?? SharedDesignTokens.inkSecondary
        let totalTodos = note.openTodoCount + note.completedTodoCount
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        return Button { editingNote = note } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                RoundedRectangle(cornerRadius: 3, style: .continuous).fill(accent)
                    .frame(width: 4, height: 42).padding(.top, 2).accessibilityHidden(true)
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
                    Text(note.updatedAt.formatted(date: .abbreviated, time: .omitted))
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var filterSheetContent: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    sheetSection("按状态筛选", minWidth: 100) {
                        ForEach(CraftVaultStore.StatusFilter.allCases) { status in
                            filterChip(status.title, isSelected: vaultStore.selectedStatus == status, accent: activePalette.accent, fullWidth: true) {
                                animateFilter { vaultStore.selectStatus(status) }
                            }
                        }
                    }
                    sheetSection("按单元筛选", minWidth: 150) {
                        filterChip("全部单元", isSelected: vaultStore.selectedPillar == nil, accent: SharedDesignTokens.accentTerracotta, fullWidth: true) {
                            animateFilter { vaultStore.selectPillar(nil) }
                        }
                        ForEach(PillarID.learningOrder) { pillar in
                            filterChip("\(pillar.learningUnitLabel) · \(pillar.shortTitle)", isSelected: vaultStore.selectedPillar == pillar, accent: SharedDesignTokens.spacePalette(for: pillar.rawValue).accent, fullWidth: true) {
                                animateFilter { vaultStore.selectPillar(pillar) }
                            }
                        }
                    }
                    sheetSection("按标签筛选", minWidth: 108) {
                        ForEach(CraftVaultStore.canonicalTags, id: \.self) { tag in
                            filterChip(tag, isSelected: vaultStore.selectedTag == tag, accent: activePalette.accent, fullWidth: true) {
                                animateFilter { vaultStore.toggleTag(tag) }
                            }
                        }
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("筛选知识卡").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if vaultStore.hasActiveFilters {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("重置") { animateFilter { vaultStore.resetFilters() } }.foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { isFilterSheetPresented = false }.font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }

    private func sheetSection<Content: View>(_ title: String, minWidth: CGFloat, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: minWidth), spacing: SharedDesignTokens.Space.xs8)], spacing: SharedDesignTokens.Space.xs8) { content() }
        }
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
            Label(title, systemImage: symbolName)
                .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16).frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func animateFilter(_ mutation: () -> Void) { withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), mutation) }

    private func createNewPersonalNote() {
        let initialPillar = selectedSegment == .knowledgeCards ? vaultStore.selectedPillar : nil
        var note = appState.createBlankNote(linkedPillar: initialPillar)
        if let selectedCollectionID { note.collectionIDs.insert(selectedCollectionID) }
        editingNote = note
    }

    private func reloadCurriculum() { Task { await appState.loadInitialDataIfNeeded(); vaultStore.sync(with: appState); hasAttemptedInitialLoad = true } }
    private func handleOpenDetail(for entry: VaultCardCatalogEntry) { appState.selectPillar(entry.pillar); appState.push(.vaultCardDetail(entry.cardNumber), on: .craftVault) }
    private func handleToggleFavorite(cardNumber: Int) { Task { await appState.toggleFavorite(cardNumber: cardNumber); vaultStore.sync(with: appState) } }
}
