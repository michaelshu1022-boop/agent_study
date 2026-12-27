import SwiftUI

/// Customized Knowledge-Mastery Note detail screen featuring topic emblem, real mastery stage,
/// `[通俗理解]` <-> structured `[协议检视器]` (`结构视图` / `原始报文`), interactive checkable checklist,
/// linked personal notes, bidirectional links, and 1-tap jump to source lesson or quick refresh.
public struct VaultCardDetailView: View {
    private static let codeSurface = Color(red: 0.078, green: 0.098, blue: 0.137)

    private let cardNumber: Int
    private let appState: AppStateStore

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var flipNamespace
    @State private var showsProtocolView = false
    @State private var showsRawProtocol = false
    @State private var checkedChecklistIndices: Set<Int> = []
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

        ArcSpaceFrameView(activePillar: pillar) { detailCanvas(entry: entry, palette: palette) }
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
            .sheet(isPresented: $isAIExplainPresented) { if let entry { AIExplainDrawerView(context: AIExplainContext(card: entry)) } }
            .sheet(isPresented: $isCollectionSheetPresented) { NoteCollectionSheetView(appState: appState, cardNumber: cardNumber) }
            .sheet(item: $editingNote) { note in
                PersonalNoteEditorView(note: note, appState: appState, onOpenCard: { target in
                    appState.selectPillar(target.pillar)
                    appState.push(.vaultCardDetail(target.cardNumber), on: appState.selectedTab)
                })
            }
            .task {
                if appState.vaultCards.isEmpty { await appState.loadInitialDataIfNeeded() }
                hasAttemptedInitialLoad = true
            }
    }

    private var onTerracottaForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }
    private func roundedShape(_ radius: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: radius, style: .continuous) }

    private func resolvedMasteryInfo(for entry: VaultCardCatalogEntry) -> (stage: CraftVaultStore.KnowledgeMasteryStage, score: Int?, needsRemediation: Bool) {
        let stage = CraftVaultStore.masteryStage(
            for: entry, completedChapterIDs: appState.completedChapterIDs,
            unlockedCardNumbers: appState.unlockedCardNumbers, masteredCardNumbers: appState.masteredCardNumbers,
            skillMasteryStates: appState.skillMasteryStates
        )
        let skill = appState.skillMasteryStates[LearningObjectiveCatalogBuilder.objectiveID(forChapterID: entry.chapterID)]
        let score: Int? = if let skill, skill.attemptCount > 0 { Int((skill.masteryScore * 100).rounded()) }
            else if stage == .mastered { 100 } else { nil }
        return (stage, score, skill?.needsRemediation ?? false)
    }

    private func detailNavigationTitle(for entry: VaultCardCatalogEntry?) -> String {
        let badge = entry?.card.formattedNumber ?? ((1...9).contains(cardNumber) ? "#0\(cardNumber)" : (cardNumber >= 10 ? "#\(cardNumber)" : "#--"))
        return "知识点 \(badge)"
    }

    private func aiExplainToolbarButton(for entry: VaultCardCatalogEntry) -> some View {
        let unitAccent = PathUnitVisualPalette.palette(for: entry.pillar).readableForeground(for: colorScheme)
        return Button { isAIExplainPresented = true } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "sparkles").font(SharedTypography.footnote.weight(.semibold))
                Text("解析").font(SharedTypography.footnote.weight(.semibold))
            }
            .foregroundStyle(unitAccent).padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("打开 \(entry.card.formattedNumber) 深度解析")
    }

    private func markdownShareButton(for entry: VaultCardCatalogEntry) -> some View {
        let info = resolvedMasteryInfo(for: entry)
        let markdown = CraftVaultStore.markdownExport(
            for: entry, masteryStage: info.stage, scorePercent: info.score, isFavorited: appState.isCardFavorited(entry.cardNumber)
        )
        let title = "\(entry.card.formattedNumber) \(entry.card.title)"
        return ShareLink(item: markdown, subject: Text(title), preview: SharePreview(title)) {
            Label("导出 Markdown", systemImage: "square.and.arrow.up").font(SharedTypography.subheadline.weight(.semibold))
        }
        .accessibilityLabel("导出 \(entry.card.formattedNumber) Markdown 笔记")
    }

    @ViewBuilder
    private func detailCanvas(entry: VaultCardCatalogEntry?, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isAwaiting = appState.isLoadingCurriculum || (appState.vaultCards.isEmpty && appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)
        if let entry {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    identityHeaderCard(for: entry, palette: palette)
                    dualFaceFlipCard(for: entry, palette: palette)
                    productionChecklistCard(for: entry)
                    if let tip = entry.evolutionTip { EvolutionTipCardView(tip: tip) }
                    linkedPersonalNotesCard(for: entry, palette: palette)
                    KnowledgeLinksStripView(
                        bundle: appState.knowledgeLinks(forCard: entry), appState: appState,
                        onSelectCard: { target in
                            appState.selectPillar(target.pillar)
                            appState.push(.vaultCardDetail(target.cardNumber), on: appState.selectedTab)
                        },
                        onSelectNote: { editingNote = $0 }
                    )
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.xl48).frame(maxWidth: 720, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar { lessonDeepLinkBar(for: entry) }
        } else if isAwaiting {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在加载知识点笔记…").font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(.vertical, SharedDesignTokens.Space.xs8)
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: 720).frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if appState.vaultCards.isEmpty {
            ContentUnavailableView {
                Label("知识点笔记暂不可用", systemImage: "exclamationmark.triangle.fill").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            } description: {
                Text(appState.curriculumLoadMessage ?? "本地课程知识库尚未加载，请重试。")
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).multilineTextAlignment(.center)
            } actions: {
                terracottaActionButton(title: "重新加载", symbolName: "arrow.clockwise", font: SharedTypography.subheadline.weight(.semibold), maxWidth: nil) {
                    Task { await appState.loadInitialDataIfNeeded(); hasAttemptedInitialLoad = true }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView("未找到该知识点", systemImage: "doc.questionmark", description: Text("请返回知识点列表重新选择有效条目。"))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func identityHeaderCard(for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let info = resolvedMasteryInfo(for: entry), chipShape = roundedShape(SharedDesignTokens.Radius.pill)
        let unitReadable = PathUnitVisualPalette.palette(for: entry.pillar).readableForeground(for: colorScheme)
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: CraftVaultStore.topicSymbol(for: entry), palette: palette, size: 46)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Text("\(entry.pillar.learningUnitLabel) · 第 \(entry.chapterCode) 课").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(unitReadable)
                            Spacer(minLength: SharedDesignTokens.Space.xxs4)
                            detailMasteryBadge(info: info, unitReadable: unitReadable)
                        }
                        Text(entry.card.title).font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                CraftSurfaceCardView(isInset: true) {
                    HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                        RoundedRectangle(cornerRadius: 2, style: .continuous).fill(unitReadable).frame(width: 4).accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            Text("核心洞察").font(SharedTypography.protocolBadge).foregroundStyle(unitReadable)
                            Text(entry.card.oneLineMantra).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                                .lineSpacing(4).fixedSize(horizontal: false, vertical: true)
                        }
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

    private func detailMasteryBadge(info: (stage: CraftVaultStore.KnowledgeMasteryStage, score: Int?, needsRemediation: Bool), unitReadable: Color) -> some View {
        let suffix = info.score.map { " \($0)%" } ?? ""
        switch info.stage {
        case .mastered: return SemanticStatusBadgeView(label: "已掌握", tone: .verified, systemImage: "checkmark.seal.fill")
        case .consolidating: return SemanticStatusBadgeView(label: "\(info.needsRemediation ? "待复盘" : "巩固中")\(suffix)", tone: .warning, systemImage: "arrow.triangle.2.circlepath")
        case .learning: return SemanticStatusBadgeView(label: "学习中\(suffix)", tone: .accent(unitReadable), systemImage: "book.pages.fill")
        case .notStarted: return SemanticStatusBadgeView(label: "未学习", tone: .neutral, systemImage: "circle.dashed")
        }
    }

    private func persistenceActionsRow(for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isFav = appState.isCardFavorited(entry.cardNumber), isMastered = appState.isCardMastered(entry.cardNumber)
        let colCount = appState.collectionIDs(forCardNumber: entry.cardNumber).count
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SharedDesignTokens.Space.xs8)) : AnyLayout(HStackLayout(spacing: SharedDesignTokens.Space.xs8))
        return layout {
            actionTogglePill(title: isMastered ? "已掌握" : "标记掌握", symbolName: isMastered ? "checkmark.seal.fill" : "checkmark.seal",
                             isActive: isMastered, accent: SharedDesignTokens.statusVerified) { Task { await appState.toggleMastery(cardNumber: entry.cardNumber) } }
                .sensoryFeedback(.success, trigger: isMastered)
            actionTogglePill(title: isFav ? "已收藏" : "收藏", symbolName: isFav ? "bookmark.fill" : "bookmark",
                             isActive: isFav, accent: SharedDesignTokens.accentTerracotta) { Task { await appState.toggleFavorite(cardNumber: entry.cardNumber) } }
                .sensoryFeedback(.selection, trigger: isFav)
            actionTogglePill(title: colCount > 0 ? "收藏夹·\(colCount)" : "收藏夹", symbolName: colCount > 0 ? "folder.fill" : "folder",
                             isActive: colCount > 0, accent: palette.accent) { isCollectionSheetPresented = true }
        }
    }

    private func dualFaceFlipCard(for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let trackShape = roundedShape(SharedDesignTokens.Radius.inset)
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: SharedDesignTokens.Space.xxs4)) : AnyLayout(HStackLayout(spacing: SharedDesignTokens.Space.xxs4))
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                layout {
                    flipSegmentButton("通俗理解", "text.quote", targetProtocol: false, palette: palette)
                    flipSegmentButton("协议检视", "slider.horizontal.3", targetProtocol: true, palette: palette)
                }
                .padding(SharedDesignTokens.Space.xxs4).background { trackShape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                if showsProtocolView {
                    protocolFaceContent(entry.card.protocolTemplate, palette: palette).transition(.opacity)
                } else {
                    CraftSurfaceCardView(isInset: true) {
                        Text(entry.card.plainSummary).font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(6).fixedSize(horizontal: false, vertical: true)
                    }.transition(.opacity)
                }
            }
        }
        .sensoryFeedback(.selection, trigger: showsProtocolView)
    }

    private func flipSegmentButton(_ title: String, _ symbolName: String, targetProtocol: Bool, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isSelected = showsProtocolView == targetProtocol, pillShape = roundedShape(SharedDesignTokens.Radius.pill)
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
                    if reduceMotion { pillShape.fill(SharedDesignTokens.surfaceCard) }
                    else { pillShape.fill(SharedDesignTokens.surfaceCard).matchedGeometryEffect(id: "vault-detail-flip-pill", in: flipNamespace) }
                }
            }
            .overlay { if isSelected { pillShape.strokeBorder(palette.accent, lineWidth: differentiateWithoutColor ? 2 : 1.5) } }
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("切换至\(title)").accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func protocolFaceContent(_ template: String, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let lang = CraftVaultStore.inferCodeLanguage(for: template), fields = Self.parseProtocolFields(from: template)
        let canShowStructured = fields.count >= 2, useStructured = canShowStructured && !showsRawProtocol
        let direction = Self.protocolDirectionMeta(for: lang.id)
        let pillShape = roundedShape(SharedDesignTokens.Radius.pill), wellShape = roundedShape(SharedDesignTokens.Radius.inset)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: direction.symbol).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(palette.accent)
                    Text("\(direction.label) · \(lang.badge)").font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
                }
                .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, 6)
                .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { pillShape.strokeBorder(palette.accent.opacity(0.35), lineWidth: 1) }
                Spacer(minLength: SharedDesignTokens.Space.xxs4)
                if canShowStructured {
                    Button { withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { showsRawProtocol.toggle() } } label: {
                        Label(useStructured ? "原始报文" : "结构视图", systemImage: useStructured ? "chevron.left.forwardslash.chevron.right" : "list.bullet.rectangle")
                            .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .padding(.horizontal, SharedDesignTokens.Space.xs8).frame(minHeight: 34)
                            .background { pillShape.fill(SharedDesignTokens.surfaceCard) }
                            .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
            }
            if useStructured {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(fields.enumerated()), id: \.offset) { _, row in
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                            Text(row.key).font(SharedTypography.protocolBadge).foregroundStyle(palette.accent)
                                .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, 3)
                                .background { roundedShape(6).fill(palette.accent.opacity(0.10)) }
                            Text(row.value).font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                        .background { wellShape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { wellShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    }
                }
            } else {
                ScrollView(.horizontal) {
                    Text(SyntaxHighlightFormatter.highlight(template, language: lang.id))
                        .font(SharedTypography.protocolCode).lineSpacing(5).fixedSize(horizontal: true, vertical: false)
                        .textSelection(.enabled).padding(.bottom, SharedDesignTokens.Space.xxs4)
                }
                .scrollIndicators(.visible).padding(SharedDesignTokens.Space.sm16).frame(maxWidth: .infinity, alignment: .leading)
                .background { wellShape.fill(Self.codeSurface) }.overlay { wellShape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1) }
            }
        }
        .sensoryFeedback(.selection, trigger: showsRawProtocol)
    }

    private func productionChecklistCard(for entry: VaultCardCatalogEntry) -> some View {
        let total = entry.card.productionChecklist.count, done = checkedChecklistIndices.count
        let allDone = total > 0 && done >= total, rowShape = roundedShape(SharedDesignTokens.Radius.inset)
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                adaptiveHeaderRow {
                    Text("工程上线核对清单").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                } trailing: {
                    SemanticStatusBadgeView(label: done > 0 ? "\(done)/\(total) 已核对" : "\(total) 项",
                                            tone: allDone ? .verified : .neutral, systemImage: allDone ? "checkmark.seal.fill" : "checklist")
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(entry.card.productionChecklist.enumerated()), id: \.offset) { index, item in
                        let isChecked = checkedChecklistIndices.contains(index)
                        Button {
                            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                                if !checkedChecklistIndices.insert(index).inserted { checkedChecklistIndices.remove(index) }
                            }
                        } label: {
                            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle").font(SharedTypography.cardTitle)
                                    .foregroundStyle(isChecked ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                                Text(item).font(SharedTypography.subheadline).foregroundStyle(isChecked ? SharedDesignTokens.inkSecondary : SharedDesignTokens.inkPrimary)
                                    .strikethrough(isChecked, color: SharedDesignTokens.inkSecondary).lineSpacing(4)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
                            .background { rowShape.fill(isChecked ? SharedDesignTokens.statusVerified.opacity(0.06) : SharedDesignTokens.surfaceInset) }.contentShape(.rect)
                        }
                        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("\(item)，\(isChecked ? "已核对" : "未核对")").accessibilityAddTraits(isChecked ? .isSelected : [])
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: done)
    }

    private func linkedPersonalNotesCard(for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let linkedNotes = appState.notes(forCardNumber: entry.cardNumber), shape = roundedShape(SharedDesignTokens.Radius.inset)
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                adaptiveHeaderRow {
                    Text("我的专属笔记").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                } trailing: {
                    Button {
                        editingNote = appState.createBlankNote(linkedPillar: entry.pillar, linkedChapterID: entry.chapterID,
                                                               linkedCardNumber: entry.cardNumber, defaultTitle: "\(entry.card.formattedNumber) \(entry.card.title) 笔记")
                    } label: {
                        Label("写笔记", systemImage: "plus").font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary).padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget).background { shape.fill(SharedDesignTokens.surfaceInset) }
                            .overlay { shape.strokeBorder(palette.accent.opacity(0.55), lineWidth: 1) }.contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
                if linkedNotes.isEmpty {
                    Text("还没有关联的个人笔记，点击右上角即可记录踩坑复盘或定制代码片段。")
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                } else {
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(linkedNotes) { note in
                            Button { editingNote = note } label: {
                                HStack(spacing: SharedDesignTokens.Space.compact12) {
                                    Image(systemName: "note.text").font(SharedTypography.subheadline).foregroundStyle(palette.accent).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(note.displayTitle).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
                                        if !note.plainTextSummary.isEmpty { Text(note.plainTextSummary).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1) }
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    Image(systemName: "chevron.right").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                                }
                                .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                                .frame(minHeight: SharedDesignTokens.minimumTapTarget).background { shape.fill(SharedDesignTokens.surfaceInset) }
                                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
                            }
                            .buttonStyle(TactilePressButtonStyle())
                        }
                    }
                }
            }
        }
    }

    private func lessonDeepLinkBar(for entry: VaultCardCatalogEntry) -> some View {
        let isUnlocked = appState.isPillarUnlocked(entry.pillar), shape = roundedShape(SharedDesignTokens.Radius.inset)
        let ctaTitle = isUnlocked ? (appState.isChapterCompleted(entry.chapterID) ? "复习第 \(entry.chapterCode) 课" : "去学第 \(entry.chapterCode) 课")
            : "前往解锁第 \(entry.pillar.learningOrderIndex + 1) 单元"
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            if isUnlocked {
                Button { appState.openFlashcardReview() } label: {
                    Label("闪卡巩固", systemImage: "rectangle.stack.fill").font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { shape.fill(SharedDesignTokens.surfaceCard) }.overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
            terracottaActionButton(title: ctaTitle, symbolName: isUnlocked ? "arrow.up.right.square.fill" : "lock.fill", font: SharedTypography.cardTitle, maxWidth: .infinity) {
                appState.selectPillar(entry.pillar)
                if appState.isPillarUnlocked(entry.pillar) { appState.push(.microLesson(CraftVaultStore.resolveChapterEntry(for: entry, in: appState.manifest)), on: appState.selectedTab) }
                else { appState.setPath([], for: .pathMap); appState.selectTab(.pathMap) }
            }
        }
        .frame(maxWidth: 720).frame(maxWidth: .infinity)
    }

    private func adaptiveHeaderRow<Leading: View, Trailing: View>(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { leading(); Spacer(minLength: SharedDesignTokens.Space.xs8); trailing() }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { leading(); trailing() }
        }
    }

    private func actionTogglePill(title: String, symbolName: String, isActive: Bool, accent: Color, action: @escaping @MainActor () -> Void) -> some View {
        let shape = roundedShape(SharedDesignTokens.Radius.inset)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName).font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isActive ? accent : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                Text(title).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8).frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
            .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isActive { shape.fill(accent.opacity(0.08)) } } }
            .overlay { shape.strokeBorder(isActive ? accent : SharedDesignTokens.borderHairline, lineWidth: isActive ? (differentiateWithoutColor ? 2 : 1.5) : 1) }
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func terracottaActionButton(title: String, symbolName: String, font: Font, maxWidth: CGFloat?, action: @escaping @MainActor () -> Void) -> some View {
        let shape = roundedShape(SharedDesignTokens.Radius.inset)
        return Button(action: action) {
            Label(title, systemImage: symbolName).font(font).foregroundStyle(onTerracottaForeground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16).frame(maxWidth: maxWidth, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect).background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private static func protocolDirectionMeta(for langID: String) -> (label: String, symbol: String) {
        switch langID {
        case "http": ("客户端 → 服务端", "arrow.left.arrow.right")
        case "json": ("协议负载", "curlybraces")
        case "python": ("运行逻辑", "terminal.fill")
        case "sql": ("数据查询", "tablecells.fill")
        case "bash": ("沙盒指令", "apple.terminal")
        default: ("结构契约", "slider.horizontal.3")
        }
    }

    private static func parseProtocolFields(from template: String) -> [(key: String, value: String)] {
        var rows: [(key: String, value: String)] = []
        let trimSet = CharacterSet(charactersIn: " \"',;")
        for raw in template.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty, !line.hasPrefix("{"), !line.hasPrefix("}"),
                  !line.hasPrefix("["), !line.hasPrefix("]"), !line.hasPrefix("#"), !line.hasPrefix("//") else { continue }
            let sep: Character? = line.contains(":") ? ":" : (line.contains("=") && !line.contains("==") ? "=" : nil)
            guard let sep, let idx = line.firstIndex(of: sep), idx != line.startIndex else { continue }
            let k = String(line[..<idx]).trimmingCharacters(in: trimSet)
            let v = String(line[line.index(after: idx)...]).trimmingCharacters(in: trimSet)
            if !k.isEmpty, !v.isEmpty, k.count <= 28, !k.contains(" "), !k.contains("(") { rows.append((k, v)) }
        }
        return rows
    }
}
