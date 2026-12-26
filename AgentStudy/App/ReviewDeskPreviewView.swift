import SwiftUI

/// Fourth-tab Review Desk (`闪卡复盘台`) delivering interactive tap-to-flip recall
/// across all 9 worlds' bundled flashcards with direct micro-lesson deep-links.
public struct ReviewDeskPreviewView: View {
    private let appState: AppStateStore

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .headline) private var squircleSize: CGFloat = 40

    @State private var currentIndex = 0
    @State private var isFlipped = false
    @State private var hasAttemptedLoad = false

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    private var cards: [FlashcardItem] { appState.flashcards }
    private var safeIndex: Int { cards.isEmpty ? 0 : ((currentIndex % cards.count) + cards.count) % cards.count }
    private var currentCard: FlashcardItem? { cards.isEmpty ? nil : cards[safeIndex] }
    private var activeDisplayPillar: PillarID { currentCard?.pillar ?? appState.activePillar }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: activeDisplayPillar.rawValue)
        let store = appState

        return ArcSpaceFrameView(activePillar: activeDisplayPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    headerSection(palette: palette)
                    RaycastCommandBarView(
                        activePillar: activeDisplayPillar,
                        resultCount: appState.manifest?.totalChapters ?? 63,
                        onActivate: { store.openCommandPalette() }
                    )
                    deckStageSection(palette: palette)
                }
                .frame(maxWidth: horizontalSizeClass == .regular ? 740 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .task {
            await appState.loadInitialDataIfNeeded()
            alignToPillarIfNeeded(appState.activePillar)
            hasAttemptedLoad = true
        }
        .onChange(of: appState.activePillar) { _, newPillar in
            alignToPillarIfNeeded(newPillar)
        }
    }

    private func headerSection(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let titleCluster = VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "rectangle.stack.fill").font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent).accessibilityHidden(true)
                Text("REVIEW DESK · 9 WORLDS").font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            Text("闪卡复盘台").font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)
            Text("精选九大世界 \(max(cards.count, 18)) 张高频避坑卡 · 轻点卡片翻转核对协议锚点")
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }

        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let counter = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "square.stack.3d.up.fill").font(SharedTypography.footnote)
                .foregroundStyle(palette.accent).accessibilityHidden(true)
            Text("第 \(safeIndex + 1) / \(cards.count) 张").font(SharedTypography.protocolBadge)
                .monospacedDigit().contentTransition(.numericText()).foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("当前第 \(safeIndex + 1) 张，共 \(cards.count) 张复盘闪卡")

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                titleCluster; Spacer(minLength: SharedDesignTokens.Space.xs8)
                if !cards.isEmpty { counter }
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleCluster
                if !cards.isEmpty { counter }
            }
        }
    }

    @ViewBuilder
    private func deckStageSection(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        if cards.isEmpty && (appState.isLoadingCurriculum || !hasAttemptedLoad) {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在载入九大世界核心复盘闪卡…")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
        } else if let card = currentCard {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                flashcardCanvas(card: card, palette: palette)
                navigationControlBar
                chapterDeepLinkCard(for: card)
            }
        } else {
            emptyStateCard
        }
    }

    private var emptyStateCard: some View {
        let ctaShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView {
            VStack(spacing: SharedDesignTokens.Space.sm16) {
                ContentUnavailableView(
                    "暂无可复盘闪卡",
                    systemImage: "rectangle.stack.badge.minus",
                    description: Text(appState.curriculumLoadMessage ?? "本地复盘闪卡尚未载入，请重新读取课程资源。")
                )
                Button {
                    Task {
                        await appState.loadInitialDataIfNeeded()
                        alignToPillarIfNeeded(appState.activePillar)
                    }
                } label: {
                    Text("重新载入复盘闪卡").font(SharedTypography.cardTitle).foregroundStyle(onTerracottaForeground)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { ctaShape.fill(SharedDesignTokens.accentTerracotta) }
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private func flashcardCanvas(card: FlashcardItem, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let borderColor: Color = isFlipped
            ? palette.accent
            : (differentiateWithoutColor ? SharedDesignTokens.inkPrimary.opacity(0.45) : .clear)
        let transition: AnyTransition = reduceMotion
            ? .opacity
            : .asymmetric(insertion: .opacity.combined(with: .scale(scale: 0.96)), removal: .opacity)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { isFlipped.toggle() }
        } label: {
            CraftSurfaceCardView(isInset: false) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    cardMetaHeader(card: card, palette: palette)
                    Group {
                        if isFlipped {
                            backFaceContent(card: card, palette: palette)
                        } else {
                            frontFaceContent(card: card, palette: palette)
                        }
                    }
                    .id(isFlipped)
                    .transition(transition)
                }
            }
            .overlay { cardShape.strokeBorder(borderColor, lineWidth: isFlipped ? 1.5 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .sensoryFeedback(.selection, trigger: isFlipped)
        .accessibilityLabel(
            isFlipped
                ? "要点与协议锚点：\(card.takeaway)，协议锚点 \(card.protocolHint)"
                : "问题卡面：\(card.prompt)"
        )
        .accessibilityHint(isFlipped ? "轻点切回问题卡面" : "轻点翻转查看工程要点与协议锚点")
    }

    private func cardMetaHeader(card: FlashcardItem, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let faceBadge = SemanticStatusBadgeView(
            label: isFlipped ? "要点与协议锚点" : "问题卡面",
            tone: isFlipped ? .verified : .neutral,
            systemImage: isFlipped ? "checkmark.seal.fill" : "questionmark.circle.fill"
        )
        let originCluster = HStack(spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(
                symbolName: card.pillar.symbolName, palette: palette, size: min(max(squircleSize, 34), 48)
            )
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text("\(card.pillar.worldCode) · \(card.pillar.shortTitle)")
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("第 \(card.chapterCode) 节 · \(card.pillar.actLabel)")
                    .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                originCluster; Spacer(minLength: SharedDesignTokens.Space.xs8); faceBadge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                originCluster; faceBadge
            }
        }
    }

    private func frontFaceContent(card: FlashcardItem, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
            Text(card.prompt).font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            infoStripRow(
                symbolName: "hand.tap.fill", text: "轻点卡片翻转查看工程要点与协议锚点",
                font: SharedTypography.footnote, textColor: SharedDesignTokens.inkSecondary,
                fillColor: SharedDesignTokens.surfaceInset, accent: palette.accent
            )
        }
    }

    private func backFaceContent(card: FlashcardItem, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text(card.prompt).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            CraftSurfaceCardView(isInset: true) {
                Text(card.takeaway).font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(5).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            infoStripRow(
                symbolName: "terminal.fill", text: card.protocolHint,
                font: SharedTypography.protocolCode, textColor: SharedDesignTokens.inkPrimary,
                fillColor: SharedDesignTokens.surfaceCard, accent: palette.accent
            )
        }
    }

    private func infoStripRow(
        symbolName: String, text: String, font: Font,
        textColor: Color, fillColor: Color, accent: Color
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbolName).font(SharedTypography.footnote).foregroundStyle(accent).accessibilityHidden(true)
            Text(text).font(font).foregroundStyle(textColor).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(fillColor) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var navigationControlBar: some View {
        let progressText = Text("第 \(safeIndex + 1) / \(cards.count) 张")
            .font(SharedTypography.protocolBadge).monospacedDigit().contentTransition(.numericText())
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityLabel("复盘进度，第 \(safeIndex + 1) 张，共 \(cards.count) 张")

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    progressText
                    stepButton(title: "上一张", systemImage: "chevron.left", leadingIcon: true, delta: -1, expandsWidth: true)
                    stepButton(title: "下一张", systemImage: "chevron.right", leadingIcon: false, delta: 1, expandsWidth: true)
                }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        stepButton(title: "上一张", systemImage: "chevron.left", leadingIcon: true, delta: -1)
                        Spacer(minLength: SharedDesignTokens.Space.xs8); progressText; Spacer(minLength: SharedDesignTokens.Space.xs8)
                        stepButton(title: "下一张", systemImage: "chevron.right", leadingIcon: false, delta: 1)
                    }
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        progressText
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            stepButton(title: "上一张", systemImage: "chevron.left", leadingIcon: true, delta: -1)
                            stepButton(title: "下一张", systemImage: "chevron.right", leadingIcon: false, delta: 1)
                        }
                    }
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        progressText
                        stepButton(title: "上一张", systemImage: "chevron.left", leadingIcon: true, delta: -1, expandsWidth: true)
                        stepButton(title: "下一张", systemImage: "chevron.right", leadingIcon: false, delta: 1, expandsWidth: true)
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: currentIndex)
    }

    private func stepButton(
        title: String,
        systemImage: String,
        leadingIcon: Bool,
        delta: Int,
        expandsWidth: Bool = false
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button { stepCard(by: delta) } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                if leadingIcon { Image(systemName: systemImage).font(SharedTypography.footnote.weight(.semibold)).accessibilityHidden(true) }
                Text(title).font(SharedTypography.cardTitle).fixedSize(horizontal: false, vertical: true)
                if !leadingIcon { Image(systemName: systemImage).font(SharedTypography.footnote.weight(.semibold)).accessibilityHidden(true) }
            }
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .frame(
                minWidth: SharedDesignTokens.minimumTapTarget,
                maxWidth: expandsWidth ? .infinity : nil,
                minHeight: SharedDesignTokens.minimumTapTarget
            )
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("\(title)复盘闪卡")
    }

    @ViewBuilder
    private func chapterDeepLinkCard(for card: FlashcardItem) -> some View {
        if let chapter = resolvedChapter(for: card) {
            let cardBadge = chapter.vaultCardNumber < 10 ? "#0\(chapter.vaultCardNumber)" : "#\(chapter.vaultCardNumber)"
            let ctaLabel = appState.isChapterCompleted(chapter.id) ? "重温第 \(chapter.code) 节微课实战" : "直达第 \(chapter.code) 节微课实战"
            let ctaShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

            CraftSurfaceCardView(isInset: true) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("关联微课章节 · 预计 \(chapter.estimatedMinutes) 分钟 · 手账卡 \(cardBadge)")
                            .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text("\(chapter.code) \(chapter.title)")
                            .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        appState.selectPillar(chapter.pillar)
                        appState.push(.microLesson(chapter), on: .reviewClinic)
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Text(ctaLabel).font(SharedTypography.cardTitle)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                            Image(systemName: "arrow.right.circle.fill").font(SharedTypography.cardTitle).accessibilityHidden(true)
                        }
                        .foregroundStyle(onTerracottaForeground)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .padding(.horizontal, SharedDesignTokens.Space.sm16)
                        .background { ctaShape.fill(SharedDesignTokens.accentTerracotta) }
                        .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .accessibilityLabel("前往第 \(chapter.code) 节微课：\(chapter.title)")
                }
            }
        }
    }

    private func resolvedChapter(for card: FlashcardItem) -> ChapterIndexEntry? {
        appState.manifest?.worlds.first(where: { $0.id == card.pillar })?.chapters.first(where: { $0.code == card.chapterCode })
    }

    private func alignToPillarIfNeeded(_ pillar: PillarID) {
        guard !cards.isEmpty, currentCard?.pillar != pillar else { return }
        if let matchIndex = cards.firstIndex(where: { $0.pillar == pillar }) {
            currentIndex = matchIndex
            isFlipped = false
        }
    }

    private func stepCard(by delta: Int) {
        guard !cards.isEmpty else { return }
        let nextIndex = (safeIndex + delta + cards.count) % cards.count
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            currentIndex = nextIndex
            isFlipped = false
        }
        appState.selectPillar(cards[nextIndex].pillar)
    }
}
