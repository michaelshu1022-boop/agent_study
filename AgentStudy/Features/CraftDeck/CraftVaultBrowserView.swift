import SwiftUI

/// Full Craft Vault browser (`#01`–`#63`) wrapped in `ArcSpaceFrameView`.
/// Provides live off-body bilingual search, 9-world space filtering, 5 mastery/evolution
/// status filters, 9 canonical semantic tag chips, and an adaptive 1-col / 2-col `LazyVGrid`.
public struct CraftVaultBrowserView: View {
    private let appState: AppStateStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var filterNamespace
    @State private var vaultStore: CraftVaultStore
    @State private var hasAttemptedInitialLoad = false

    public init(appState: AppStateStore) {
        self.appState = appState
        let initialStore = CraftVaultStore()
        initialStore.sync(with: appState)
        _vaultStore = State(initialValue: initialStore)
    }

    public var body: some View {
        @Bindable var bindableVault = vaultStore
        let store = appState

        ArcSpaceFrameView(activePillar: activeBezelPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    headerSection
                    RaycastCommandBarView(
                        activePillar: activeBezelPillar,
                        resultCount: appState.manifest?.totalChapters ?? 63,
                        onActivate: { store.openCommandPalette() }
                    )
                    inlineSearchBar(query: $bindableVault.searchQuery)
                    filterShelfSection
                    vaultContentSection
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

    private var activeBezelPillar: PillarID { vaultStore.selectedPillar ?? appState.activePillar }

    private var activePalette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: activeBezelPillar.rawValue)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var gridColumns: [GridItem] {
        let item = GridItem(.flexible(), spacing: SharedDesignTokens.Space.compact12, alignment: .top)
        return (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize) ? [item, item] : [item]
    }

    private var headerSection: some View {
        let totalCards = max(vaultStore.metrics.totalCount, 63)
        let matchBadge = SemanticStatusBadgeView(
            label: "匹配 \(vaultStore.filteredCards.count) 张", tone: .neutral, systemImage: "books.vertical.fill"
        )
        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                headerTitleCluster(totalCards: totalCards)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                matchBadge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                headerTitleCluster(totalCards: totalCards)
                matchBadge
            }
        }
    }

    private func headerTitleCluster(totalCards: Int) -> some View {
        let metrics = vaultStore.metrics
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "sparkles")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(activePalette.accent)
                    .accessibilityHidden(true)
                Text("CRAFT VAULT · #01–#63")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Text("手账")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("已解锁 \(metrics.unlockedCount) / \(totalCards) 张 · 已收藏 \(metrics.favoriteCount) · 已掌握 \(metrics.masteredCount)")
                .font(SharedTypography.footnote)
                .monospacedDigit()
                .contentTransition(.numericText())
                .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: metrics)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func inlineSearchBar(query: Binding<String>) -> some View {
        let fieldShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "magnifyingglass")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)

            TextField("搜卡号 #07、协议关键字、演进版本或口诀…", text: query)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .accessibilityLabel("搜索随身手账卡")

            if !vaultStore.searchQuery.isEmpty {
                Button { vaultStore.clearSearchQuery() } label: {
                    Label("清空手账搜索词", systemImage: "xmark.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(SharedTypography.cardTitle)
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

    private var filterShelfSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ScrollView(.horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    filterChipButton(
                        title: "全部世界", symbolName: "globe.asia.australia.fill",
                        isSelected: vaultStore.selectedPillar == nil,
                        accent: SharedDesignTokens.accentTerracotta, matchedID: "vault-world-pill"
                    ) { animateFilter { vaultStore.selectPillar(nil) } }

                    ForEach(PillarID.allCases) { pillar in
                        filterChipButton(
                            title: "\(pillar.worldCode) \(pillar.shortTitle)", symbolName: pillar.symbolName,
                            isSelected: vaultStore.selectedPillar == pillar,
                            accent: SharedDesignTokens.spacePalette(for: pillar.rawValue).accent,
                            matchedID: "vault-world-pill"
                        ) { animateFilter { vaultStore.selectPillar(pillar) } }
                    }
                }
                .padding(.vertical, SharedDesignTokens.Space.xxs4)
            }
            .scrollIndicators(.hidden)
            .sensoryFeedback(.selection, trigger: vaultStore.selectedPillar)

            ScrollView(.horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(CraftVaultStore.StatusFilter.allCases) { status in
                        filterChipButton(
                            title: "\(status.title) \(vaultStore.count(for: status))",
                            symbolName: status.symbolName,
                            isSelected: vaultStore.selectedStatus == status,
                            accent: statusAccent(for: status),
                            matchedID: "vault-status-pill"
                        ) { animateFilter { vaultStore.selectStatus(status) } }
                    }
                }
                .padding(.vertical, SharedDesignTokens.Space.xxs4)
            }
            .scrollIndicators(.hidden)
            .sensoryFeedback(.selection, trigger: vaultStore.selectedStatus)

            tagFilterStrip
        }
    }

    private var tagFilterStrip: some View {
        let chipShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                if vaultStore.hasActiveFilters {
                    Button { animateFilter { vaultStore.resetFilters() } } label: {
                        Label("重置筛选", systemImage: "arrow.counterclockwise")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .contentShape(.rect)
                            .background { chipShape.fill(SharedDesignTokens.surfaceInset) }
                            .overlay { chipShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }

                ForEach(CraftVaultStore.canonicalTags, id: \.self) { tag in
                    filterChipButton(
                        title: tag, symbolName: "tag.fill",
                        isSelected: vaultStore.selectedTag == tag,
                        accent: activePalette.accent, matchedID: nil
                    ) { animateFilter { vaultStore.toggleTag(tag) } }
                }
            }
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: vaultStore.selectedTag)
    }

    private func filterChipButton(
        title: String, symbolName: String, isSelected: Bool, accent: Color, matchedID: String?,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
            .background {
                if isSelected, let matchedID, !reduceMotion {
                    shape.fill(SharedDesignTokens.surfaceCard)
                        .overlay { shape.fill(accent.opacity(0.08)) }
                        .matchedGeometryEffect(id: matchedID, in: filterNamespace)
                } else {
                    shape.fill(SharedDesignTokens.surfaceCard)
                        .overlay { if isSelected { shape.fill(accent.opacity(0.08)) } }
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? accent : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func statusAccent(for status: CraftVaultStore.StatusFilter) -> Color {
        switch status {
        case .all: activePalette.accent
        case .unlocked, .favorited: SharedDesignTokens.accentTerracotta
        case .mastered: SharedDesignTokens.statusVerified
        case .withEvolutionTip: SharedDesignTokens.statusWarning
        }
    }

    @ViewBuilder
    private var vaultContentSection: some View {
        let isAwaitingInitialCatalog = appState.isLoadingCurriculum
            || (appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)
        if appState.vaultCards.isEmpty && isAwaitingInitialCatalog {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在载入 63 张典藏手账卡…")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
            }
        } else if appState.vaultCards.isEmpty {
            unavailableActionCard(
                title: "手账卡库暂不可用", systemImage: "exclamationmark.triangle.fill",
                description: appState.curriculumLoadMessage ?? "本地 63 张典藏手账卡尚未载入，请重新载入本地课程。",
                buttonTitle: "重新载入本地课程",
                buttonSymbol: "arrow.clockwise", action: reloadCurriculum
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
                        primaryTerracottaButton(
                            title: "重置全部筛选", symbolName: "arrow.counterclockwise"
                        ) { animateFilter { vaultStore.resetFilters() } }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
            }
        } else {
            unavailableActionCard(
                title: "当前筛选下暂无手账卡", systemImage: "line.3.horizontal.decrease.circle",
                description: "可以放宽世界、状态或标签条件，或先完成对应微课来解锁更多典藏卡。",
                buttonTitle: "重置全部筛选", buttonSymbol: "arrow.counterclockwise"
            ) { animateFilter { vaultStore.resetFilters() } }
        }
    }

    private func unavailableActionCard(
        title: String, systemImage: String, description: String,
        buttonTitle: String, buttonSymbol: String, action: @escaping @MainActor () -> Void
    ) -> some View {
        CraftSurfaceCardView {
            ContentUnavailableView {
                Label(title, systemImage: systemImage)
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            } description: {
                Text(description)
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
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
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(onTerracottaForeground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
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
