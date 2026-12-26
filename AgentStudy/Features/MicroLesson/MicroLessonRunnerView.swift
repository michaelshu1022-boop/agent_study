import SwiftUI

/// Primary Craft Tactile Brick micro-lesson engine screen (Contract 3 entry point).
/// Hosts the 6-segment progress strip, full editorial lesson brick stack, scroll-to-protocol-drawer
/// handoff, sticky thumb-zone CTA via `.adaptiveBottomActionBar`, and collision-free coaching &
/// takeaway modal sheets.
public struct MicroLessonRunnerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var store: MicroLessonSessionStore

    private let chapter: ChapterIndexEntry
    private let appState: AppStateStore

    public init(chapter: ChapterIndexEntry, appState: AppStateStore) {
        self.chapter = chapter
        self.appState = appState
        _store = State(initialValue: MicroLessonSessionStore(chapter: chapter, appState: appState))
    }

    public var body: some View {
        @Bindable var bindableStore = store
        let palette = SharedDesignTokens.spacePalette(for: chapter.pillar.rawValue)

        ArcSpaceFrameView(activePillar: chapter.pillar) {
            VStack(spacing: 0) {
                topProgressHeader(palette: palette)
                lessonContentCanvas(
                    palette: palette,
                    isProtocolDrawerExpanded: $bindableStore.isProtocolDrawerExpanded
                )
            }
        }
        .navigationTitle("\(chapter.code) · \(chapter.pillar.shortTitle)")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: chapter.id) {
            await store.load(for: chapter)
        }
        .sheet(item: $bindableStore.coachingResult, onDismiss: {
            store.handleCoachingSheetDismissed()
        }) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: chapter.pillar,
                protocolReferenceTitle: store.currentLesson?.protocolDrawer.protocolLabel,
                primaryActionTitle: "铸造并收下 \(store.currentFormattedCardNumber) 手账卡",
                onRetry: { store.retryChallengeFromCoaching() },
                onPrimaryAction: {
                    store.prepareTakeawayFromCoaching()
                    Task { await store.persistLessonCompletionIfNeeded() }
                },
                onInspectProtocol: {
                    withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                        store.openProtocolDrawerFromCoaching()
                    }
                }
            )
        }
        .sheet(isPresented: $bindableStore.isTakeawaySheetPresented) {
            if let lesson = store.currentLesson {
                MicroLessonTakeawaySheetView(
                    lesson: lesson,
                    nextChapter: store.nextChapterInWorld,
                    isFavorited: store.isCurrentCardFavorited,
                    onToggleFavorite: { Task { await store.toggleCurrentCardFavorite() } },
                    onContinueNext: { _ in store.openNextChapterIfAvailable() },
                    onReturnToMap: { dismiss() }
                )
            }
        }
    }

    private func topProgressHeader(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("\(chapter.pillar.worldCode) · 第 \(chapter.code) 节")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("阶段 \(store.completedSegmentCount)/\(store.totalSegmentCount) · \(store.highestReachedSegment.shortTitle)")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Button {
                    Task { await store.toggleCurrentCardFavorite() }
                } label: {
                    Label(
                        store.isCurrentCardFavorited ? "取消收藏手账卡" : "收藏手账卡",
                        systemImage: store.isCurrentCardFavorited ? "bookmark.fill" : "bookmark"
                    )
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(
                        store.isCurrentCardFavorited ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary
                    )
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .sensoryFeedback(.selection, trigger: store.isCurrentCardFavorited)
            }

            sixSegmentProgressStrip(palette: palette)
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        .background(SharedDesignTokens.surfaceCard)
        .overlay(alignment: .bottom) {
            Rectangle().fill(SharedDesignTokens.borderHairline).frame(height: 1)
        }
    }

    private func sixSegmentProgressStrip(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isAllComplete = store.completedSegmentCount >= store.totalSegmentCount
        let activeColor = isAllComplete ? SharedDesignTokens.statusVerified : palette.accent

        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(MicroLessonSessionStore.LessonSegment.allCases) { segment in
                Capsule()
                    .fill(segment <= store.highestReachedSegment ? activeColor : SharedDesignTokens.borderHairline)
                    .frame(height: 5)
                    .animation(
                        SharedDesignTokens.standardSpring(reduceMotion: reduceMotion),
                        value: store.highestReachedSegment
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("本节微课六段进度")
        .accessibilityValue("已完成 \(store.completedSegmentCount) / \(store.totalSegmentCount) 段，当前阶段：\(store.highestReachedSegment.shortTitle)")
    }

    @ViewBuilder
    private func lessonContentCanvas(
        palette: SharedDesignTokens.WorldSpacePalette,
        isProtocolDrawerExpanded: Binding<Bool>
    ) -> some View {
        switch store.loadState {
        case .loading:
            loadingStateView
        case .failed(let message):
            errorStateView(message: message, palette: palette)
        case .loaded(let lesson):
            loadedLessonScrollView(
                lesson: lesson,
                palette: palette,
                isProtocolDrawerExpanded: isProtocolDrawerExpanded
            )
        }
    }

    private var loadingStateView: some View {
        VStack {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在载入第 \(chapter.code) 节微课积木…")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: 720)
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func errorStateView(message: String, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return ContentUnavailableView {
            Label("微课积木载入受阻", systemImage: "exclamationmark.triangle.fill")
        } description: {
            Text(message)
        } actions: {
            Button {
                Task { await store.retryLoad() }
            } label: {
                Label("重新载入微课", systemImage: "arrow.clockwise")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(onTerracottaForeground)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { buttonShape.fill(SharedDesignTokens.accentTerracotta) }
            }
            .buttonStyle(TactilePressButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func loadedLessonScrollView(
        lesson: MicroLesson,
        palette: SharedDesignTokens.WorldSpacePalette,
        isProtocolDrawerExpanded: Binding<Bool>
    ) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    lessonEditorialHeader(lesson: lesson, palette: palette)

                    CraftHookAndConceptView(
                        hookBlock: lesson.hookBlock,
                        estimatedMinutes: lesson.estimatedMinutes,
                        tags: lesson.tags,
                        quickCheck: lesson.quickCheck,
                        palette: palette,
                        selectedQuickCheckIndex: store.selectedQuickCheckIndex,
                        onSelectQuickCheck: { store.selectQuickCheckOption($0) },
                        onResetQuickCheck: { store.resetQuickCheck() }
                    ) {
                        DualPerspectiveCardView(
                            conceptBlock: lesson.conceptBlock,
                            palette: palette,
                            onPerspectiveExplored: { store.markConceptInspected() }
                        )
                    }

                    ProtocolTraceDrawerView(
                        drawer: lesson.protocolDrawer,
                        palette: palette,
                        isExpanded: isProtocolDrawerExpanded,
                        onExpanded: { store.markSegmentReached(.protocolDrawer) }
                    )
                    .id("protocol-drawer-anchor")

                    MicroLessonChallengeView(
                        challenge: lesson.challenge,
                        selectionMode: store.challengeSelectionMode,
                        palette: palette,
                        selectedItemIDs: store.selectedChallengeItemIDs,
                        isPassed: store.hasPassedChallenge,
                        isHistoricallyCompleted: store.isCurrentLessonCompleted,
                        onSelectItem: { store.selectChallengeItem($0) },
                        onResetSelection: { store.resetChallengeSelection() }
                    )
                }
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar {
                stickyThumbActionBar(lesson: lesson)
            }
            .onChange(of: store.protocolDrawerFocusTrigger) { _, _ in
                withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                    proxy.scrollTo("protocol-drawer-anchor", anchor: .top)
                }
            }
        }
    }

    private func lessonEditorialHeader(lesson: MicroLesson, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let showCompleted = store.isCurrentLessonCompleted || store.hasPassedChallenge
        let worldTag = Text("\(lesson.pillar.worldCode) · \(lesson.code)")
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
        let masteredBadge = SemanticStatusBadgeView(
            label: "已掌握 \(lesson.vaultCard.formattedNumber)",
            tone: .verified,
            systemImage: "checkmark.seal.fill"
        )

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    worldTag
                    if showCompleted { masteredBadge }
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    worldTag
                    if showCompleted { masteredBadge }
                }
            }

            Text(lesson.title)
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stickyThumbActionBar(lesson: MicroLesson) -> some View {
        let isReady = store.hasPassedChallenge
        let isEnabled = isReady || store.canSubmitChallenge
        let statusLine = isReady
            ? "实战演练已通关"
            : store.challengeSelectionMode.counterLabel(selectedCount: store.selectedChallengeItemIDs.count)
        let statusView = Text(statusLine)
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(isReady ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
        let ctaButton = primaryCTAButton(
            title: primaryCTATitle(for: lesson, isReadyToOpenVault: isReady),
            isEnabled: isEnabled,
            fillColor: isReady ? SharedDesignTokens.statusVerified : SharedDesignTokens.accentTerracotta,
            isReadyToOpenVault: isReady
        )

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                statusView
                ctaButton
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                statusView
                ctaButton
            }
        }
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
    }

    private func primaryCTAButton(
        title: String,
        isEnabled: Bool,
        fillColor: Color,
        isReadyToOpenVault: Bool
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let activeForeground: Color = colorScheme == .dark
            ? SharedDesignTokens.canvasPrimary
            : (isReadyToOpenVault ? Color.white : SharedDesignTokens.inkPrimary)
        return Button {
            if isReadyToOpenVault {
                Task { await store.completeLessonAndPresentTakeaway() }
            } else if store.submitChallengeAttempt()?.isPassed == true {
                Task { await store.persistLessonCompletionIfNeeded() }
            }
        } label: {
            Text(title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(isEnabled ? activeForeground : SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(isEnabled ? fillColor : SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(isEnabled ? fillColor : SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .disabled(!isEnabled || store.isCompletingLesson)
        .buttonStyle(TactilePressButtonStyle())
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func primaryCTATitle(for lesson: MicroLesson, isReadyToOpenVault: Bool) -> String {
        if isReadyToOpenVault { return "查看并收下 \(lesson.vaultCard.formattedNumber) 手账卡" }
        if store.selectedChallengeItemIDs.isEmpty { return store.challengeSelectionMode.emptySubmitPrompt }
        return store.challengeSelectionMode.submitButtonTitle(for: lesson.challenge.archetype)
    }
}
