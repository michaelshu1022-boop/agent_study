import SwiftUI

/// Streamlined Knowledge-Mastery Note detail screen matching the micro-lesson editorial rhythm:
/// 1) Core Knowledge Point Card (number, mastery status, one-line memory anchor, numbered breakdown),
/// 2) Personal Notes workspace (create & open linked notes),
/// 3) Interactive Production Checklist + bidirectional links + concise mastery action bar.
public struct VaultCardDetailView: View {
    private let cardNumber: Int
    private let appState: AppStateStore

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @State private var hasAttemptedInitialLoad = false
    @State private var isCollectionSheetPresented = false
    @State private var editingNote: PersonalNote?
    @State private var isAIExplainPresented = false
    @State private var linkedLesson: MicroLesson?

    public init(cardNumber: Int, appState: AppStateStore) {
        self.cardNumber = cardNumber
        self.appState = appState
    }

    public var body: some View {
        let entry = appState.vaultCards.first { $0.cardNumber == cardNumber }
        let isAccessible = entry.map { appState.isCardAccessibleInNotes($0.cardNumber) } ?? false
        let pillar = entry?.pillar ?? appState.activePillar
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)

        ArcSpaceFrameView(activePillar: pillar) { detailCanvas(entry: entry, isAccessible: isAccessible, palette: palette) }
            .navigationTitle(detailNavigationTitle(for: entry))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if let entry, isAccessible {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        aiExplainToolbarButton(for: entry)
                        favoriteToolbarButton(for: entry)
                        markdownShareButton(for: entry)
                    }
                }
            }
            .sheet(isPresented: $isAIExplainPresented) { if let entry, isAccessible { AIExplainDrawerView(context: AIExplainContext(card: entry, linkedLesson: linkedLesson)).id(linkedLesson?.id ?? "") } }
            .sheet(isPresented: $isCollectionSheetPresented) { NoteCollectionSheetView(appState: appState, cardNumber: cardNumber) }
            .sheet(item: $editingNote) { note in
                PersonalNoteEditorView(note: note, appState: appState, onOpenCard: { target in
                    appState.push(.vaultCardDetail(target.cardNumber), on: appState.selectedTab)
                })
            }
            .task(id: "\(cardNumber)-\(isAccessible)") {
                if appState.vaultCards.isEmpty { await appState.loadInitialDataIfNeeded() }
                hasAttemptedInitialLoad = true
                guard let resolved = appState.vaultCards.first(where: { $0.cardNumber == cardNumber }),
                      appState.isCardAccessibleInNotes(resolved.cardNumber) else { linkedLesson = nil; return }
                guard linkedLesson?.id != resolved.chapterID else { return }
                let loaded = try? await appState.loadLesson(for: CraftVaultStore.resolveChapterEntry(for: resolved, in: appState.manifest))
                if !Task.isCancelled { linkedLesson = loaded }
            }
    }

    private var onPrimaryActionForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }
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

    // MARK: - Top Toolbar Controls

    private func aiExplainToolbarButton(for entry: VaultCardCatalogEntry) -> some View {
        let unitAccent = PathUnitVisualPalette.palette(for: entry.pillar).readableForeground(for: colorScheme)
        return Button { isAIExplainPresented = true } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "sparkles").font(SharedTypography.footnote.weight(.semibold))
                Text("AI 解析").font(SharedTypography.footnote.weight(.semibold))
            }
            .foregroundStyle(unitAccent).padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("打开 \(entry.card.formattedNumber) AI 深度解析")
    }

    private func favoriteToolbarButton(for entry: VaultCardCatalogEntry) -> some View {
        let isFav = appState.isCardFavorited(entry.cardNumber)
        return Button { Task { await appState.toggleFavorite(cardNumber: entry.cardNumber) } } label: {
            Label(isFav ? "取消收藏 \(entry.card.formattedNumber)" : "收藏 \(entry.card.formattedNumber)",
                  systemImage: isFav ? "bookmark.fill" : "bookmark")
                .labelStyle(.iconOnly).font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(isFav ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).appSensoryFeedback(.selection, trigger: isFav)
    }

    private func markdownShareButton(for entry: VaultCardCatalogEntry) -> some View {
        let info = resolvedMasteryInfo(for: entry)
        let markdown = CraftVaultStore.markdownExport(
            for: entry, masteryStage: info.stage, scorePercent: info.score, isFavorited: appState.isCardFavorited(entry.cardNumber)
        )
        let title = "\(entry.card.formattedNumber) \(entry.card.title)"
        return ShareLink(item: markdown, subject: Text(title), preview: SharePreview(title)) {
            Label("导出 Markdown", systemImage: "square.and.arrow.up").labelStyle(.iconOnly).font(SharedTypography.subheadline.weight(.semibold))
        }
        .accessibilityLabel("导出 \(entry.card.formattedNumber) Markdown 笔记")
    }

    // MARK: - Detail Canvas

    @ViewBuilder
    private func detailCanvas(entry: VaultCardCatalogEntry?, isAccessible: Bool, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isAwaiting = appState.isLoadingCurriculum || (appState.vaultCards.isEmpty && appState.curriculumLoadMessage == nil && !hasAttemptedInitialLoad)
        if let entry, !isAccessible {
            VaultCardLockedPlaceholderView(entry: entry) {
                appState.openChapterRespectingLock(CraftVaultStore.resolveChapterEntry(for: entry, in: appState.manifest))
            }
        } else if let entry {
            let unitReadable = PathUnitVisualPalette.palette(for: entry.pillar).readableForeground(for: colorScheme)
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    coreKnowledgeCard(for: entry, palette: palette, unitReadable: unitReadable)
                    linkedPersonalNotesCard(for: entry, palette: palette, unitReadable: unitReadable)
                    productionChecklistCard(for: entry, unitReadable: unitReadable)
                    if let tip = entry.evolutionTip { EvolutionTipCardView(tip: tip) }
                    KnowledgeLinksStripView(
                        bundle: appState.knowledgeLinks(forCard: entry), appState: appState,
                        onSelectCard: { target in
                            appState.push(.vaultCardDetail(target.cardNumber), on: appState.selectedTab)
                        },
                        onSelectNote: { editingNote = $0 }
                    )
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.xl48).frame(maxWidth: 720, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar { bottomMasteryBar(for: entry) }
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
                primaryActionButton(title: "重新加载", symbolName: "arrow.clockwise", fill: SharedDesignTokens.accentTerracotta, foreground: onPrimaryActionForeground, maxWidth: nil) {
                    Task { await appState.loadInitialDataIfNeeded(); hasAttemptedInitialLoad = true }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            ContentUnavailableView("未找到该知识点", systemImage: "doc.questionmark", description: Text("请返回知识点列表重新选择有效条目。"))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Section 1: Core Knowledge Point Card

    private func coreKnowledgeCard(for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette, unitReadable: Color) -> some View {
        let info = resolvedMasteryInfo(for: entry), cardShape = roundedShape(SharedDesignTokens.Radius.card)
        let summaryPoints = EditorialTextEngine.splitSummaryBreakdown(entry.card.plainSummary)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: CraftVaultStore.topicSymbol(for: entry), palette: palette, size: 44)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        adaptiveHeaderRow {
                            Text("\(entry.pillar.learningUnitLabel) · 第 \(entry.chapterCode) 课")
                                .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(unitReadable)
                        } trailing: {
                            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                                SemanticStatusBadgeView(label: "知识卡 \(entry.card.formattedNumber)", tone: .accent(unitReadable), systemImage: "rectangle.stack.fill")
                                detailMasteryBadge(info: info, unitReadable: unitReadable)
                            }
                        }
                        Text(entry.card.title).font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(3).fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                oneLineMemoryAnchor(mantra: entry.card.oneLineMantra, palette: palette, unitReadable: unitReadable)

                if !summaryPoints.isEmpty {
                    structuredBreakdownSection(points: summaryPoints, palette: palette, unitReadable: unitReadable)
                } else if !entry.card.plainSummary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    Text(EditorialTextEngine.parseInlineSpans(entry.card.plainSummary, accentColor: unitReadable))
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(5.5).fixedSize(horizontal: false, vertical: true)
                }

                tagsAndCollectionStrip(for: entry, unitReadable: unitReadable)
            }
        }
        .overlay { cardShape.strokeBorder(palette.accent.opacity(0.28), lineWidth: 1) }
    }

    private func oneLineMemoryAnchor(mantra: String, palette: SharedDesignTokens.WorldSpacePalette, unitReadable: Color) -> some View {
        let stripShape = roundedShape(SharedDesignTokens.Radius.inset)
        return HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous).fill(unitReadable).frame(width: 3.5).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "sparkle").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(unitReadable).accessibilityHidden(true)
                    Text("核心要点 · 一句记住").font(SharedTypography.protocolBadge).foregroundStyle(unitReadable)
                }
                Text(EditorialTextEngine.parseInlineSpans(mantra, accentColor: unitReadable))
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4.5).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12).frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                stripShape.fill(SharedDesignTokens.surfaceInset)
                stripShape.fill(palette.accent.opacity(colorScheme == .dark ? 0.14 : 0.08))
            }
        }
        .overlay { stripShape.strokeBorder(palette.accent.opacity(0.24), lineWidth: 1) }
    }

    private func structuredBreakdownSection(points: [EditorialSummaryPoint], palette: SharedDesignTokens.WorldSpacePalette, unitReadable: Color) -> some View {
        let badgeShape = roundedShape(6)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("知识拆解").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)
            VStack(alignment: .leading, spacing: 12) {
                ForEach(points) { point in
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(format: "%02d", point.id + 1))
                            .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(unitReadable)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background { badgeShape.fill(palette.accent.opacity(colorScheme == .dark ? 0.18 : 0.10)) }
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 3) {
                            if let lead = point.lead {
                                Text(EditorialTextEngine.parseInlineSpans(lead, accentColor: unitReadable))
                                    .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text(EditorialTextEngine.parseInlineSpans(point.body, accentColor: unitReadable))
                                .font(SharedTypography.subheadline)
                                .foregroundStyle(point.lead == nil ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                                .lineSpacing(5.5).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private func tagsAndCollectionStrip(for entry: VaultCardCatalogEntry, unitReadable: Color) -> some View {
        let chipShape = roundedShape(SharedDesignTokens.Radius.pill)
        let colCount = appState.collectionIDs(forCardNumber: entry.cardNumber).count

        return ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Button { isCollectionSheetPresented = true } label: {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: colCount > 0 ? "folder.fill" : "folder").font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(colCount > 0 ? unitReadable : SharedDesignTokens.inkSecondary)
                        Text(colCount > 0 ? "收藏夹 · \(colCount)" : "加入收藏夹").font(SharedTypography.protocolBadge)
                            .foregroundStyle(colCount > 0 ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    }
                    .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, 5)
                    .background { chipShape.fill(colCount > 0 ? unitReadable.opacity(0.10) : SharedDesignTokens.surfaceInset) }
                    .overlay { chipShape.strokeBorder(colCount > 0 ? unitReadable.opacity(0.45) : SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())

                ForEach(Array(entry.card.tags.enumerated()), id: \.offset) { _, tag in
                    Text(tag).font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, 5)
                        .background { chipShape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { chipShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                }
            }
        }
        .scrollIndicators(.hidden)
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

    // MARK: - Section 2: Personal Notes

    private func linkedPersonalNotesCard(for entry: VaultCardCatalogEntry, palette: SharedDesignTokens.WorldSpacePalette, unitReadable: Color) -> some View {
        let linkedNotes = appState.notes(forCardNumber: entry.cardNumber), shape = roundedShape(SharedDesignTokens.Radius.inset)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                adaptiveHeaderRow {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "note.text").font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(unitReadable).accessibilityHidden(true)
                        Text("我的专属笔记").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        if !linkedNotes.isEmpty {
                            Text("\(linkedNotes.count) 篇").font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(unitReadable)
                                .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, 3)
                                .background { roundedShape(SharedDesignTokens.Radius.pill).fill(palette.accent.opacity(0.12)) }
                        }
                    }
                } trailing: {
                    Button { openNewLinkedNote(for: entry) } label: {
                        Label("写笔记", systemImage: "square.and.pencil").font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(onPrimaryActionForeground).padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget).background { shape.fill(SharedDesignTokens.accentTerracotta) }.contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }

                if linkedNotes.isEmpty {
                    Button { openNewLinkedNote(for: entry) } label: {
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                            Image(systemName: "pencil.line").font(SharedTypography.cardTitle).foregroundStyle(unitReadable).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text("沉淀你的专属思考").font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                                Text("点击写下自己的理解、踩坑复盘或实践心得，会自动关联到本知识点。")
                                    .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                                    .lineSpacing(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .padding(SharedDesignTokens.Space.compact12).frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
                        .background { shape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { shape.strokeBorder(palette.accent.opacity(0.28), lineWidth: 1) }.contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                } else {
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(linkedNotes) { note in
                            Button { editingNote = note } label: {
                                HStack(spacing: SharedDesignTokens.Space.compact12) {
                                    Image(systemName: "note.text").font(SharedTypography.subheadline).foregroundStyle(unitReadable).accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(note.displayTitle).font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
                                        if !note.plainTextSummary.isEmpty {
                                            Text(note.plainTextSummary).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(2)
                                        }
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

    private func openNewLinkedNote(for entry: VaultCardCatalogEntry) {
        editingNote = appState.createBlankNote(
            linkedPillar: entry.pillar, linkedChapterID: entry.chapterID,
            linkedCardNumber: entry.cardNumber, defaultTitle: "\(entry.card.formattedNumber) \(entry.card.title) 笔记"
        )
    }

    // MARK: - Section 3: Production Checklist

    private func productionChecklistCard(for entry: VaultCardCatalogEntry, unitReadable: Color) -> some View {
        let checkedIndices = appState.checkedChecklistIndices(forCardNumber: entry.cardNumber)
        let total = entry.card.productionChecklist.count, done = checkedIndices.count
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
                        let isChecked = checkedIndices.contains(index)
                        Button {
                            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                                Task { await appState.toggleChecklistItem(cardNumber: entry.cardNumber, index: index) }
                            }
                        } label: {
                            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle").font(SharedTypography.cardTitle)
                                    .foregroundStyle(isChecked ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                                Text(EditorialTextEngine.parseInlineSpans(item, accentColor: unitReadable))
                                    .font(SharedTypography.subheadline).foregroundStyle(isChecked ? SharedDesignTokens.inkSecondary : SharedDesignTokens.inkPrimary)
                                    .strikethrough(isChecked, color: SharedDesignTokens.inkSecondary).lineSpacing(4)
                                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
                            .background { rowShape.fill(isChecked ? SharedDesignTokens.statusVerified.opacity(0.06) : SharedDesignTokens.surfaceInset) }
                            .overlay { if isChecked && differentiateWithoutColor { rowShape.strokeBorder(SharedDesignTokens.statusVerified.opacity(0.5), lineWidth: 1) } }
                            .contentShape(.rect)
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .accessibilityLabel("\(item)，\(isChecked ? "已核对" : "未核对")").accessibilityAddTraits(isChecked ? .isSelected : [])
                    }
                }
            }
        }
        .appSensoryFeedback(.selection, trigger: done)
    }

    // MARK: - Concise Bottom Mastery Action Bar

    private func bottomMasteryBar(for entry: VaultCardCatalogEntry) -> some View {
        let isMastered = appState.isCardMastered(entry.cardNumber), isUnlocked = appState.isPillarUnlocked(entry.pillar)
        let shape = roundedShape(SharedDesignTokens.Radius.inset)
        let lessonTitle = isUnlocked ? (appState.isChapterCompleted(entry.chapterID) ? "复习第 \(entry.chapterCode) 课" : "去学第 \(entry.chapterCode) 课")
            : "前往第 \(entry.pillar.learningOrderIndex + 1) 单元"

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button {
                if appState.isPillarUnlocked(entry.pillar) {
                    appState.push(.microLesson(CraftVaultStore.resolveChapterEntry(for: entry, in: appState.manifest)), on: appState.selectedTab)
                } else {
                    appState.selectPillar(entry.pillar); appState.setPath([], for: .pathMap); appState.selectTab(.pathMap)
                }
            } label: {
                Label(lessonTitle, systemImage: isUnlocked ? "book.fill" : "lock.fill")
                    .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())

            primaryActionButton(
                title: isMastered ? "已掌握" : "标记已掌握",
                symbolName: isMastered ? "checkmark.seal.fill" : "checkmark.seal",
                fill: isMastered ? SharedDesignTokens.statusVerified : SharedDesignTokens.accentTerracotta,
                foreground: isMastered ? (colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white) : onPrimaryActionForeground,
                maxWidth: .infinity
            ) {
                Task { await appState.toggleMastery(cardNumber: entry.cardNumber) }
            }
            .appSensoryFeedback(.success, trigger: isMastered)
        }
        .frame(maxWidth: 720).frame(maxWidth: .infinity)
    }

    private func adaptiveHeaderRow<Leading: View, Trailing: View>(@ViewBuilder leading: () -> Leading, @ViewBuilder trailing: () -> Trailing) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) { leading(); Spacer(minLength: SharedDesignTokens.Space.xs8); trailing() }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { leading(); trailing() }
        }
    }

    private func primaryActionButton(title: String, symbolName: String, fill: Color, foreground: Color, maxWidth: CGFloat?, action: @escaping @MainActor () -> Void) -> some View {
        let shape = roundedShape(SharedDesignTokens.Radius.inset)
        return Button(action: action) {
            Label(title, systemImage: symbolName).font(SharedTypography.cardTitle).foregroundStyle(foreground)
                .padding(.horizontal, SharedDesignTokens.Space.sm16).frame(maxWidth: maxWidth, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect).background { shape.fill(fill) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}
