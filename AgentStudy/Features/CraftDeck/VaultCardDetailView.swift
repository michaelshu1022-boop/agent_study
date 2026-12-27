import SwiftUI

/// Knowledge Note detail screen featuring `[通俗理解]` <-> `[协议模板]` view switching,
/// bookmark/mastery/collection actions, linked personal notes, bidirectional knowledge links,
/// Markdown export, checklist, optional `EvolutionTipCardView`, and lock-safe lesson deep-link.
public struct VaultCardDetailView: View {
    private let cardNumber: Int
    private let appState: AppStateStore

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var flipNamespace
    @State private var showsProtocolView = false
    @State private var hasAttemptedInitialLoad = false
    @State private var isCollectionSheetPresented = false
    @State private var editingNote: PersonalNote?
    @State private var isAIExplainPresented = false

    public init(cardNumber: Int, appState: AppStateStore) {
        self.cardNumber = cardNumber
        self.appState = appState
    }

    public var body: some View {
        let entry = appState.vaultCards.first { $0.cardNumber == cardNumber }
        let pillar = entry?.pillar ?? appState.activePillar
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)

        ArcSpaceFrameView(activePillar: pillar) {
            detailCanvas(entry: entry, palette: palette)
        }
        .navigationTitle(detailNavigationTitle(for: entry))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let entry {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    aiExplainToolbarButton(for: entry)
                    markdownShareButton(for: entry)
                }
            }
        }
        .sheet(isPresented: $isAIExplainPresented) {
            if let entry { AIExplainDrawerView(context: AIExplainContext(card: entry)) }
        }
        .sheet(isPresented: $isCollectionSheetPresented) {
            NoteCollectionSheetView(appState: appState, cardNumber: cardNumber)
        }
        .sheet(item: $editingNote) { note in
            PersonalNoteEditorView(
                note: note, appState: appState,
                onOpenCard: { target in
                    appState.selectPillar(target.pillar)
                    appState.push(.vaultCardDetail(target.cardNumber), on: appState.selectedTab)
                }
            )
        }
        .task {
            if appState.vaultCards.isEmpty { await appState.loadInitialDataIfNeeded() }
            hasAttemptedInitialLoad = true
        }
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func roundedShape(_ radius: CGFloat) -> RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }

    private func detailNavigationTitle(for entry: VaultCardCatalogEntry?) -> String {
        let badge = entry?.card.formattedNumber
            ?? ((1...9).contains(cardNumber) ? "#0\(cardNumber)" : (cardNumber >= 10 ? "#\(cardNumber)" : "#--"))
        return "知识卡 \(badge)"
    }

    private func aiExplainToolbarButton(for entry: VaultCardCatalogEntry) -> some View {
        let unitAccent = PathUnitVisualPalette.palette(for: entry.pillar).readableForeground(for: colorScheme)
        return Button { isAIExplainPresented = true } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "sparkles").font(SharedTypography.footnote.weight(.semibold))
                Text("AI 解析").font(SharedTypography.footnote.weight(.semibold))
            }
            .foregroundStyle(unitAccent)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("打开 \(entry.card.formattedNumber) AI 解析")
        .accessibilityHint("查看该知识卡的分步拆解、协议示例与常见误区")
    }

    private func markdownShareButton(for entry: VaultCardCatalogEntry) -> some View {
        let markdown = CraftVaultStore.markdownExport(
            for: entry,
            masteryLevel: appState.masteryLevel(for: entry.cardNumber),
            isFavorited: appState.isCardFavorited(entry.cardNumber)
        )
        let title = "\(entry.card.formattedNumber) \(entry.card.title)"
        return ShareLink(item: markdown, subject: Text(title), preview: SharePreview(title)) {
            Label("导出 Markdown", systemImage: "square.and.arrow.up")
                .font(SharedTypography.subheadline.weight(.semibold))
        }
        .accessibilityLabel("导出 \(entry.card.formattedNumber) Markdown 笔记")
    }

    @ViewBuilder
    private func detailCanvas(
        entry: VaultCardCatalogEntry?, palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let isAwaitingCatalog = appState.isLoadingCurriculum
            || (appState.vaultCards.isEmpty && appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)

        if let entry {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    identityHeaderCard(for: entry, palette: palette)
                    dualFaceFlipCard(for: entry, palette: palette)
                    productionChecklistCard(for: entry)
                    if let tip = entry.evolutionTip { EvolutionTipCardView(tip: tip) }
                    linkedPersonalNotesCard(for: entry, palette: palette)
                    KnowledgeLinksStripView(
                        bundle: appState.knowledgeLinks(forCard: entry),
                        appState: appState,
                        onSelectCard: { target in
                            appState.selectPillar(target.pillar)
                            appState.push(.vaultCardDetail(target.cardNumber), on: appState.selectedTab)
                        },
                        onSelectNote: { editingNote = $0 }
                    )
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
                .frame(maxWidth: 720, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar { lessonDeepLinkBar(for: entry) }
        } else if isAwaitingCatalog {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在加载知识卡…").font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, SharedDesignTokens.Space.xs8)
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: 720).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if appState.vaultCards.isEmpty {
            ContentUnavailableView {
                Label("知识笔记暂不可用", systemImage: "exclamationmark.triangle.fill")
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            } description: {
                Text(appState.curriculumLoadMessage ?? "本地 63 张知识卡尚未加载，请重试。")
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).multilineTextAlignment(.center)
            } actions: {
                terracottaActionButton(
                    title: "重新加载", symbolName: "arrow.clockwise",
                    font: SharedTypography.subheadline.weight(.semibold), maxWidth: nil
                ) { Task { await appState.loadInitialDataIfNeeded(); hasAttemptedInitialLoad = true } }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView(
                "未找到该知识卡", systemImage: "doc.questionmark",
                description: Text("请返回知识笔记列表重新选择有效的 #01–#63 知识卡。")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func identityHeaderCard(
        for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let mastery = appState.masteryLevel(for: entry.cardNumber)
        let masteryTone: SemanticStatusTone = mastery == .mastered ? .verified : .neutral
        let chipShape = roundedShape(SharedDesignTokens.Radius.pill)
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                adaptiveHeaderRow {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: entry.pillar.symbolName)
                            .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(palette.accent).accessibilityHidden(true)
                        Text("\(entry.pillar.learningUnitLabel) · \(entry.pillar.shortTitle) · 第 \(entry.chapterCode) 课")
                            .font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } trailing: {
                    SemanticStatusBadgeView(label: mastery.displayTitle, tone: masteryTone, systemImage: mastery.symbolName)
                }

                Text(entry.card.title)
                    .font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("核心要点").font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary)
                        Text(entry.card.oneLineMantra)
                            .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                    }
                }

                if !entry.card.tags.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            ForEach(Array(entry.card.tags.enumerated()), id: \.offset) { _, tag in
                                Text(tag).font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary)
                                    .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, SharedDesignTokens.Space.xxs4)
                                    .background { chipShape.fill(SharedDesignTokens.surfaceInset) }
                                    .overlay { chipShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }

                persistenceActionsRow(for: entry, palette: palette)
            }
        }
    }

    private func persistenceActionsRow(
        for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let isFavorited = appState.isCardFavorited(entry.cardNumber)
        let isMastered = appState.isCardMastered(entry.cardNumber)
        let collectionCount = appState.collectionIDs(forCardNumber: entry.cardNumber).count
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: SharedDesignTokens.Space.xs8))
            : AnyLayout(HStackLayout(spacing: SharedDesignTokens.Space.xs8))
        return layout {
            actionTogglePill(
                title: isFavorited ? "已收藏" : "收藏", symbolName: isFavorited ? "bookmark.fill" : "bookmark",
                isActive: isFavorited, accent: SharedDesignTokens.accentTerracotta
            ) { Task { await appState.toggleFavorite(cardNumber: entry.cardNumber) } }
                .sensoryFeedback(.selection, trigger: isFavorited)
            actionTogglePill(
                title: isMastered ? "已掌握" : "标记掌握", symbolName: isMastered ? "checkmark.seal.fill" : "checkmark.seal",
                isActive: isMastered, accent: SharedDesignTokens.statusVerified
            ) { Task { await appState.toggleMastery(cardNumber: entry.cardNumber) } }
                .sensoryFeedback(.success, trigger: isMastered)
            actionTogglePill(
                title: collectionCount > 0 ? "收藏夹·\(collectionCount)" : "收藏夹",
                symbolName: collectionCount > 0 ? "folder.fill" : "folder",
                isActive: collectionCount > 0, accent: palette.accent
            ) { isCollectionSheetPresented = true }
        }
    }

    private func linkedPersonalNotesCard(
        for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let linkedNotes = appState.notes(forCardNumber: entry.cardNumber)
        let shape = roundedShape(SharedDesignTokens.Radius.inset)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                adaptiveHeaderRow {
                    Text("我的关联笔记").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                } trailing: {
                    Button {
                        editingNote = appState.createBlankNote(
                            linkedPillar: entry.pillar, linkedChapterID: entry.chapterID,
                            linkedCardNumber: entry.cardNumber,
                            defaultTitle: "\(entry.card.formattedNumber) \(entry.card.title) 笔记"
                        )
                    } label: {
                        Label("记一条笔记", systemImage: "plus")
                            .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(SharedDesignTokens.surfaceInset) }
                            .overlay { shape.strokeBorder(palette.accent.opacity(0.55), lineWidth: 1) }.contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }

                if linkedNotes.isEmpty {
                    Text("还没有关联笔记，随时记录你的实战踩坑、代码片段或复盘要点。")
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(linkedNotes) { note in
                            Button { editingNote = note } label: {
                                HStack(spacing: SharedDesignTokens.Space.compact12) {
                                    Image(systemName: "note.text")
                                        .font(SharedTypography.subheadline).foregroundStyle(palette.accent).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(note.displayTitle).font(SharedTypography.subheadline.weight(.semibold))
                                            .foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
                                        if !note.plainTextSummary.isEmpty {
                                            Text(note.plainTextSummary).font(SharedTypography.footnote)
                                                .foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
                                        }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Image(systemName: "chevron.right").font(SharedTypography.footnote.weight(.semibold))
                                        .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                                }
                                .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
                            }
                            .buttonStyle(TactilePressButtonStyle())
                        }
                    }
                }
            }
        }
    }

    private func adaptiveHeaderRow<Leading: View, Trailing: View>(
        @ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { leading(); Spacer(minLength: SharedDesignTokens.Space.xs8); trailing() }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { leading(); trailing() }
        }
    }

    private func actionTogglePill(
        title: String, symbolName: String, isActive: Bool, accent: Color, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = roundedShape(SharedDesignTokens.Radius.inset)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isActive ? accent : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                Text(title).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
            .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isActive { shape.fill(accent.opacity(0.08)) } } }
            .overlay { shape.strokeBorder(isActive ? accent : SharedDesignTokens.borderHairline, lineWidth: isActive ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func dualFaceFlipCard(
        for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let trackShape = roundedShape(SharedDesignTokens.Radius.inset)
        let switcherLayout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: SharedDesignTokens.Space.xxs4))
            : AnyLayout(HStackLayout(spacing: SharedDesignTokens.Space.xxs4))
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                switcherLayout {
                    flipSegmentButton("通俗理解", "text.quote", targetProtocol: false, palette: palette)
                    flipSegmentButton("协议模板", "chevron.left.forwardslash.chevron.right", targetProtocol: true, palette: palette)
                }
                .padding(SharedDesignTokens.Space.xxs4)
                .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                CraftSurfaceCardView(isInset: true) {
                    if showsProtocolView {
                        protocolFaceContent(entry.card.protocolTemplate).transition(.opacity)
                    } else {
                        Text(entry.card.plainSummary)
                            .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(6).fixedSize(horizontal: false, vertical: true).transition(.opacity)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: showsProtocolView)
    }

    private func flipSegmentButton(
        _ title: String, _ symbolName: String, targetProtocol: Bool, palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let isSelected = showsProtocolView == targetProtocol
        let pillShape = roundedShape(SharedDesignTokens.Radius.pill)
        return Button {
            guard showsProtocolView != targetProtocol else { return }
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { showsProtocolView = targetProtocol }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbolName).font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? palette.accent : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                Text(title).font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
            .background {
                if isSelected {
                    if reduceMotion { pillShape.fill(SharedDesignTokens.surfaceCard) } else {
                        pillShape.fill(SharedDesignTokens.surfaceCard).matchedGeometryEffect(id: "vault-detail-flip-pill", in: flipNamespace)
                    }
                }
            }
            .overlay { if isSelected { pillShape.strokeBorder(palette.accent, lineWidth: differentiateWithoutColor ? 2 : 1.5) } }
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("切换至\(title)").accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func protocolFaceContent(_ template: String) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("左右滑动查看完整代码").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
            ScrollView(.horizontal) {
                Text(template)
                    .font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4).fixedSize(horizontal: true, vertical: false)
                    .textSelection(.enabled).padding(.bottom, SharedDesignTokens.Space.xxs4)
            }
            .scrollIndicators(.visible)
        }
    }

    private func productionChecklistCard(for entry: VaultCardCatalogEntry) -> some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                adaptiveHeaderRow {
                    Text("上线核对清单").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                } trailing: {
                    SemanticStatusBadgeView(label: "\(entry.card.productionChecklist.count) 项", tone: .neutral, systemImage: "checklist")
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(Array(entry.card.productionChecklist.enumerated()), id: \.offset) { _, item in
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.statusVerified).accessibilityHidden(true)
                            Text(item)
                                .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary)
                                .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    private func lessonDeepLinkBar(for entry: VaultCardCatalogEntry) -> some View {
        let isUnlocked = appState.isPillarUnlocked(entry.pillar)
        let unlockedTitle = appState.isChapterCompleted(entry.chapterID)
            ? "复习第 \(entry.chapterCode) 课" : "学习第 \(entry.chapterCode) 课"
        let ctaTitle = isUnlocked ? unlockedTitle : "前往解锁第 \(entry.pillar.learningOrderIndex + 1) 单元"
        let symbolName = isUnlocked ? "arrow.up.right.square.fill" : "lock.fill"
        return terracottaActionButton(
            title: ctaTitle, symbolName: symbolName, font: SharedTypography.cardTitle, maxWidth: 720
        ) {
            appState.selectPillar(entry.pillar)
            if appState.isPillarUnlocked(entry.pillar) {
                let chapter = CraftVaultStore.resolveChapterEntry(for: entry, in: appState.manifest)
                appState.push(.microLesson(chapter), on: appState.selectedTab)
            } else {
                appState.setPath([], for: .pathMap)
                appState.selectTab(.pathMap)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func terracottaActionButton(
        title: String, symbolName: String, font: Font, maxWidth: CGFloat?, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = roundedShape(SharedDesignTokens.Radius.inset)
        return Button(action: action) {
            Label(title, systemImage: symbolName)
                .font(font).foregroundStyle(onTerracottaForeground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .frame(maxWidth: maxWidth, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}
