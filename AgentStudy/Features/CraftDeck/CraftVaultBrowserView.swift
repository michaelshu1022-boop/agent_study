import SwiftUI

/// Knowledge Notes browser (`#01`–`#63`) on a full-bleed canvas.
/// Provides a single clean search bar, a slim 3-segment scope bar (`全部` / `已解锁` / `收藏`),
/// a progressive-disclosure filter sheet for Units (`第 1–9 单元`) & Tags, and an adaptive grid.
public struct CraftVaultBrowserView: View {
    private let appState: AppStateStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var scopeNamespace
    @State private var vaultStore: CraftVaultStore
    @State private var hasAttemptedInitialLoad = false
    @State private var isFilterSheetPresented = false

    private static let primaryScopes: [CraftVaultStore.StatusFilter] = [.all, .unlocked, .favorited]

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
                    searchBar(query: $bindableVault.searchQuery)
                    slimFilterBar
                    if hasSecondarySheetFilters { activeFilterBanner }
                    notesContentSection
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
        .task {
            await appState.loadInitialDataIfNeeded()
            vaultStore.sync(with: appState)
            hasAttemptedInitialLoad = true
        }
        .onChange(of: appState.vaultCards.count) { vaultStore.sync(with: appState) }
        .onChange(of: appState.unlockedCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.favoriteCardNumbers) { vaultStore.sync(with: appState) }
        .onChange(of: appState.masteredCardNumbers) { vaultStore.sync(with: appState) }
    }

    private var activeDisplayPillar: PillarID { vaultStore.selectedPillar ?? appState.activePillar }
    private var activePalette: SharedDesignTokens.WorldSpacePalette { SharedDesignTokens.spacePalette(for: activeDisplayPillar.rawValue) }
    private var onTerracottaForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }

    private var gridColumns: [GridItem] {
        let item = GridItem(.flexible(), spacing: SharedDesignTokens.Space.compact12, alignment: .top)
        return (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize) ? [item, item] : [item]
    }

    private var secondaryFilterCount: Int {
        (vaultStore.selectedPillar != nil ? 1 : 0)
            + (vaultStore.selectedTag != nil ? 1 : 0)
            + ((vaultStore.selectedStatus == .mastered || vaultStore.selectedStatus == .withEvolutionTip) ? 1 : 0)
    }

    private var hasSecondarySheetFilters: Bool { secondaryFilterCount > 0 }

    private var headerSection: some View {
        let totalCards = max(vaultStore.metrics.totalCount, 63)
        return HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.compact12) {
            Text("知识笔记")
                .font(SharedTypography.displayTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Text("已解锁 \(vaultStore.metrics.unlockedCount) / \(totalCards) 张")
                .font(SharedTypography.footnote.weight(.medium)).monospacedDigit().contentTransition(.numericText())
                .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: vaultStore.metrics)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    private func searchBar(query: Binding<String>) -> some View {
        let fieldShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "magnifyingglass")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
            TextField("搜索知识点、协议名或关键词", text: query)
                .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
                .submitLabel(.search).accessibilityLabel("搜索知识笔记")
            if !vaultStore.searchQuery.isEmpty {
                Button { vaultStore.clearSearchQuery() } label: {
                    Label("清空搜索词", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly).font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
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

    private var slimFilterBar: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: SharedDesignTokens.Space.xs8))
            : AnyLayout(HStackLayout(spacing: SharedDesignTokens.Space.xs8))
        return layout { scopeSegmentedPicker; filterSheetTriggerButton }
            .sensoryFeedback(.selection, trigger: vaultStore.selectedStatus)
    }

    private var scopeSegmentedPicker: some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(Self.primaryScopes) { scope in
                let isSelected = vaultStore.selectedStatus == scope
                Button { animateFilter { vaultStore.selectStatus(scope) } } label: {
                    Text(scope.title)
                        .font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: 38).contentShape(.rect)
                        .background {
                            if isSelected {
                                let fill = pillShape.fill(SharedDesignTokens.surfaceCard)
                                    .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                                if reduceMotion { fill } else { fill.matchedGeometryEffect(id: "notes-scope-pill", in: scopeNamespace) }
                            }
                        }
                }
                .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(SharedDesignTokens.Space.xxs4).frame(minHeight: SharedDesignTokens.minimumTapTarget)
        .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var filterSheetTriggerButton: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isActive = hasSecondarySheetFilters
        let labelText = isActive ? "筛选 · \(secondaryFilterCount)" : "筛选"
        return Button { isFilterSheetPresented = true } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "slider.horizontal.3")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isActive ? activePalette.accent : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                Text(labelText)
                    .font(SharedTypography.footnote.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { pillShape.fill(SharedDesignTokens.surfaceCard).overlay { if isActive { pillShape.fill(activePalette.accent.opacity(0.08)) } } }
            .overlay { pillShape.strokeBorder(isActive ? activePalette.accent : SharedDesignTokens.borderHairline, lineWidth: isActive ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isActive ? "打开筛选，当前已启用 \(secondaryFilterCount) 项条件" : "按单元和标签筛选")
    }

    private var activeFilterBanner: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        var labels: [String] = []
        if let pillar = vaultStore.selectedPillar { labels.append("\(pillar.learningUnitLabel) · \(pillar.shortTitle)") }
        if let tag = vaultStore.selectedTag { labels.append(tag) }
        if vaultStore.selectedStatus == .mastered || vaultStore.selectedStatus == .withEvolutionTip { labels.append(vaultStore.selectedStatus.title) }
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(labels.joined(separator: " · "))
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
            Spacer(minLength: SharedDesignTokens.Space.xxs4)
            Button { animateFilter { vaultStore.resetFilters() } } label: {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(SharedDesignTokens.accentTerracotta)
                        .accessibilityHidden(true)
                    Text("清除").foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .font(SharedTypography.footnote.weight(.semibold))
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { pillShape.strokeBorder(SharedDesignTokens.accentTerracotta.opacity(0.45), lineWidth: 1) }
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private var filterSheetContent: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    unitFilterSection
                    tagFilterSection
                    extraStatusSection
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("筛选知识笔记").navigationBarTitleDisplayMode(.inline)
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

    private var unitFilterSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("按单元筛选").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: SharedDesignTokens.Space.xs8)], spacing: SharedDesignTokens.Space.xs8) {
                sheetOptionChip(title: "全部单元", isSelected: vaultStore.selectedPillar == nil, accent: SharedDesignTokens.accentTerracotta) {
                    animateFilter { vaultStore.selectPillar(nil) }
                }
                ForEach(PillarID.learningOrder) { pillar in
                    sheetOptionChip(
                        title: "\(pillar.learningUnitLabel) · \(pillar.shortTitle)",
                        isSelected: vaultStore.selectedPillar == pillar,
                        accent: SharedDesignTokens.spacePalette(for: pillar.rawValue).accent
                    ) { animateFilter { vaultStore.selectPillar(pillar) } }
                }
            }
        }
    }

    private var tagFilterSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("按知识标签筛选").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 108), spacing: SharedDesignTokens.Space.xs8)], spacing: SharedDesignTokens.Space.xs8) {
                ForEach(CraftVaultStore.canonicalTags, id: \.self) { tag in
                    sheetOptionChip(title: tag, isSelected: vaultStore.selectedTag == tag, accent: activePalette.accent) {
                        animateFilter { vaultStore.toggleTag(tag) }
                    }
                }
            }
        }
    }

    private var extraStatusSection: some View {
        let extras: [CraftVaultStore.StatusFilter] = [.mastered, .withEvolutionTip]
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("其他条件").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(extras) { status in
                    let isSelected = vaultStore.selectedStatus == status
                    let accent = status == .mastered ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
                    sheetOptionChip(title: "\(status.title) (\(vaultStore.count(for: status)))", isSelected: isSelected, accent: accent) {
                        animateFilter { vaultStore.selectStatus(isSelected ? .all : status) }
                    }
                }
            }
        }
    }

    private func sheetOptionChip(
        title: String, isSelected: Bool, accent: Color, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            Text(title)
                .font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary).lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isSelected { shape.fill(accent.opacity(0.10)) } } }
                .overlay { shape.strokeBorder(isSelected ? accent : SharedDesignTokens.borderHairline, lineWidth: isSelected ? 1.5 : 1) }
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var notesContentSection: some View {
        let isAwaitingCatalog = appState.isLoadingCurriculum
            || (appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)
        if appState.vaultCards.isEmpty && isAwaitingCatalog {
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
        } else if vaultStore.filteredCards.isEmpty {
            emptyFilterResultSection
        } else {
            LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(vaultStore.filteredCards) { entry in
                    VaultCardRowView(
                        entry: entry,
                        masteryLevel: appState.masteryLevel(for: entry.cardNumber),
                        isFavorited: appState.isCardFavorited(entry.cardNumber),
                        onOpenDetail: { handleOpenDetail(for: entry) },
                        onToggleFavorite: { handleToggleFavorite(cardNumber: entry.cardNumber) }
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var emptyFilterResultSection: some View {
        if !vaultStore.trimmedSearchQuery.isEmpty {
            CraftSurfaceCardView {
                VStack(spacing: SharedDesignTokens.Space.compact12) {
                    ContentUnavailableView.search(text: vaultStore.trimmedSearchQuery)
                    if vaultStore.hasActiveFilters {
                        primaryTerracottaButton(title: "重置筛选", symbolName: "arrow.counterclockwise") {
                            animateFilter { vaultStore.resetFilters() }
                        }
                    }
                }
                .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.xs8)
            }
        } else {
            unavailableActionCard(
                title: "当前筛选下暂无知识卡", systemImage: "line.3.horizontal.decrease.circle",
                description: "可以放宽单元、状态或标签条件，或先完成对应课程来解锁更多知识卡。",
                buttonTitle: "重置筛选", buttonSymbol: "arrow.counterclockwise"
            ) { animateFilter { vaultStore.resetFilters() } }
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
            } actions: {
                primaryTerracottaButton(title: buttonTitle, symbolName: buttonSymbol, action: action)
            }
            .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.xs8)
        }
    }

    private func primaryTerracottaButton(
        title: String, symbolName: String, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            Label(title, systemImage: symbolName)
                .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func animateFilter(_ mutation: () -> Void) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), mutation)
    }

    private func reloadCurriculum() {
        Task { await appState.loadInitialDataIfNeeded(); vaultStore.sync(with: appState); hasAttemptedInitialLoad = true }
    }

    private func handleOpenDetail(for entry: VaultCardCatalogEntry) {
        appState.selectPillar(entry.pillar)
        appState.push(.vaultCardDetail(entry.cardNumber), on: .craftVault)
    }

    private func handleToggleFavorite(cardNumber: Int) {
        Task { await appState.toggleFavorite(cardNumber: cardNumber); vaultStore.sync(with: appState) }
    }
}
