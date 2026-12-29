import SwiftUI

/// Single-Visual-Focus Flashcard Review screen (`闪卡复习`).
/// Shows ONLY the centered 3D flashcard and bottom CTA during active review,
/// separating extended drills (`故障排查练习` / `面试备考`) into a clean top toggle and post-quota state.
public struct ReviewDeskScreenView: View {
    private let appState: AppStateStore
    private let isEmbeddedInPracticeHub: Bool
    private let onLaunchFaultDrill: @MainActor () -> Void
    private let onOpenCareerArena: @MainActor () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var modeNamespace
    @ScaledMetric(relativeTo: .headline) private var entrySymbolWidth: CGFloat = 28
    @State private var store = ReviewDeskStore()

    public init(
        appState: AppStateStore,
        isEmbeddedInPracticeHub: Bool = false,
        onLaunchFaultDrill: @escaping @MainActor () -> Void = {},
        onOpenCareerArena: @escaping @MainActor () -> Void = {}
    ) {
        self.appState = appState
        self.isEmbeddedInPracticeHub = isEmbeddedInPracticeHub
        self.onLaunchFaultDrill = onLaunchFaultDrill
        self.onOpenCareerArena = onOpenCareerArena
    }

    private var activeDisplayPillar: PillarID {
        store.currentCard?.pillar ?? appState.activePillar
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var hasBottomActionDock: Bool {
        store.selectedMode == .todayReview && (store.currentCard != nil || !appState.flashcards.isEmpty)
    }

    public var body: some View {
        @Bindable var bindableStore = store
        let palette = SharedDesignTokens.spacePalette(for: activeDisplayPillar.rawValue)

        ArcSpaceFrameView(activePillar: activeDisplayPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    if isEmbeddedInPracticeHub {
                        embeddedUtilityBar(palette: palette)
                    } else {
                        compactHeaderBar(palette: palette)
                        modeSegmentedControl
                    }
                    activeContentSection(palette: palette)
                }
                .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, isEmbeddedInPracticeHub ? SharedDesignTokens.Space.xs8 : SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.xl48)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar(isPresented: hasBottomActionDock) { bottomActionDock }
        }
        .adaptiveNavigationBarHidden()
        .appSensoryFeedback(.selection, trigger: store.flipTriggerCount)
        .appSensoryFeedback(.success, trigger: store.ratingTriggerCount)
        .task {
            await appState.loadInitialDataIfNeeded()
            store.refresh(from: appState)
            startWeakDrillIfRequested()
        }
        .onAppear { startWeakDrillIfRequested() }
        .onChange(of: appState.pendingReviewStartsWeakDrill) { _, _ in startWeakDrillIfRequested() }
        .onChange(of: appState.flashcards.count) { _, _ in store.refresh(from: appState) }
        .onChange(of: appState.fsrsCardStates) { _, _ in store.refresh(from: appState) }
        .onChange(of: appState.dailyReviewLedger) { _, _ in store.refresh(from: appState) }
        .onChange(of: appState.untimedFaultDrillMode) { _, newValue in store.setUntimedAccessibilityMode(newValue) }
        .sheet(isPresented: $bindableStore.isSettingsSheetPresented) {
            ReviewDeskSettingsSheetView(
                appState: appState,
                todayFlashcardsCompleted: store.todayCompletedFlashcards,
                todayDrillsCompleted: store.todayCompletedDrills,
                isUntimedMode: store.untimedAccessibilityMode,
                onSetUntimedMode: { enabled in
                    store.setUntimedAccessibilityMode(enabled)
                    appState.setUntimedFaultDrillMode(enabled)
                },
                onDismiss: { store.dismissSettings() }
            )
        }
    }

    private func embeddedUtilityBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let progress = progressPill(palette: palette)
        let toggle = embeddedModeToggleButton(palette: palette)
        let settings = settingsButton

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                progress
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                toggle
                settings
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    progress
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    settings
                }
                toggle
            }
        }
    }

    private func embeddedModeToggleButton(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isExtended = store.selectedMode == .extendedPractice
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let labelText = isExtended ? "返回今日复习" : "扩展练习"
        let symbolName = isExtended ? "arrow.uturn.backward" : "sparkles"

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.selectMode(isExtended ? .todayReview : .extendedPractice)
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isExtended ? palette.accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(labelText)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay {
                shape.strokeBorder(
                    isExtended ? palette.accent.opacity(0.6) : SharedDesignTokens.borderHairline,
                    lineWidth: 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(labelText)
        .accessibilityHint(isExtended ? "返回今日闪卡复习队列" : "切换至再练一组、故障排查练习与面试备考")
    }

    private func progressPill(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let progressText = store.isExtraPracticeRound
            ? "加练剩余 \(store.extraRoundRemainingCount) 张"
            : "今日 \(store.displayedCompletedFlashcards) / \(store.dailyFlashcardQuota)"

        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "checkmark.circle.fill")
                .font(SharedTypography.footnote)
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text(progressText)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .background { badgeShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { badgeShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            store.isExtraPracticeRound
                ? "加练剩余 \(store.extraRoundRemainingCount) 张"
                : "今日已完成 \(store.displayedCompletedFlashcards) 张，目标 \(store.dailyFlashcardQuota) 张"
        )
    }

    private var settingsButton: some View {
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button { store.openSettings() } label: {
            Label("复习设置", systemImage: "gearshape")
                .labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { badgeShape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { badgeShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func compactHeaderBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let controlsCluster = HStack(spacing: SharedDesignTokens.Space.xs8) {
            progressPill(palette: palette)
            settingsButton
        }

        let titleText = Text("闪卡复习")
            .font(SharedTypography.displayTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                titleText
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                controlsCluster
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleText
                controlsCluster
            }
        }
    }

    private var modeSegmentedControl: some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(ReviewDeskStore.DeskMode.allCases) { mode in
                let isSelected = store.selectedMode == mode
                Button {
                    withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { store.selectMode(mode) }
                } label: {
                    Text(mode.title)
                        .font(SharedTypography.subheadline.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                        .background {
                            if isSelected {
                                let fill = pillShape.fill(SharedDesignTokens.surfaceCard)
                                    .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                                if reduceMotion { fill } else { fill.matchedGeometryEffect(id: "review-mode-pill", in: modeNamespace) }
                            }
                        }
                }
                .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    @ViewBuilder
    private func activeContentSection(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        switch store.selectedMode {
        case .todayReview:
            todayReviewStage(palette: palette)
        case .extendedPractice:
            extendedPracticeSection
        }
    }

    @ViewBuilder
    private func todayReviewStage(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        if appState.flashcards.isEmpty && (appState.isLoadingCurriculum || !store.hasLoadedInitialDeck) {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在准备今日复习闪卡…")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
        } else if let card = store.currentCard {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Flashcard3DStageView(
                    card: card,
                    cardState: appState.fsrsCardStates[card.id],
                    isFlipped: store.isCardFlipped,
                    onToggleFlip: { store.toggleFlip() }
                )
                if let feedback = store.lastFeedbackMessage {
                    feedbackBanner(message: feedback, accent: palette.accent)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                dailyCompleteCard(palette: palette)
                extendedPracticeSection
            }
        }
    }

    private func feedbackBanner(message: String, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "checkmark.circle")
                .font(SharedTypography.footnote).foregroundStyle(accent).accessibilityHidden(true)
            Text(message)
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func dailyCompleteCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let heading = store.isFlashcardQuotaComplete ? "今日复习已完成" : "当前暂无到期闪卡"
        let quota = store.dailyFlashcardQuota
        let detail = store.isDailyGoalComplete
            ? "今日 \(quota) 张核心闪卡与故障排查练习均已完成，可以放心休息或继续巩固。"
            : "今日 \(quota) 张闪卡目标已完成。你可以再练一组闪卡，或继续做一次故障排查与面试备考。"

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: "checkmark.seal.fill", palette: palette, size: 40)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text(heading).font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text("已完成 \(store.displayedCompletedFlashcards) / \(store.dailyFlashcardQuota) 张 · 连胜 \(appState.streakDays) 天")
                            .font(SharedTypography.footnote).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
                Text(detail).font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var bottomActionDock: some View {
        if store.selectedMode == .todayReview {
            Group {
                if store.currentCard != nil {
                    if store.isCardFlipped {
                        ratingDock
                    } else {
                        primaryTerracottaButton(title: "查看答案", systemImage: "eye.fill") {
                            SoundEffectEngine.shared.play(.cardFlip)
                            store.revealBackFace()
                        }
                    }
                } else if !appState.flashcards.isEmpty {
                    primaryTerracottaButton(title: "再练一组", systemImage: "arrow.clockwise") {
                        store.startExtraPracticeRound(using: appState)
                    }
                }
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity)
            .frame(maxWidth: .infinity)
        }
    }

    private var ratingDock: some View {
        let buttons = ForEach(FSRSReviewRating.allCases) { rating in ratingButton(for: rating) }
        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: SharedDesignTokens.Space.xs8) { buttons }
            } else {
                HStack(spacing: SharedDesignTokens.Space.xs8) { buttons }
            }
        }
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: store.isCardFlipped)
    }

    private func startWeakDrillIfRequested() {
        guard !appState.reviewableFlashcards.isEmpty, appState.consumePendingReviewStartsWeakDrill() else { return }
        store.startWeakPointsPracticeRound(using: appState)
    }

    private func handleRatingTap(_ rating: FSRSReviewRating) {
        guard !store.isSubmittingRating, store.currentCard != nil else { return }
        Task {
            await store.submitRating(rating, using: appState)
            let cue: StudySoundEffect = switch rating {
            case .again10m: .answerGentleMiss
            case .good3d, .easy14d: store.currentCard == nil ? .lessonComplete : .answerCorrect
            }
            SoundEffectEngine.shared.play(cue)
        }
    }

    private func ratingButton(for rating: FSRSReviewRating) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isPrimaryChoice = rating == .good3d
        let accent: Color = switch rating {
        case .again10m: SharedDesignTokens.statusFault
        case .good3d: SharedDesignTokens.accentTerracotta
        case .easy14d: SharedDesignTokens.statusVerified
        }
        let shortLabel: String = switch rating {
        case .again10m: "重来"
        case .good3d: "记得"
        case .easy14d: "熟练"
        }
        let intervalLabel = store.currentCard.map { card in
            FSRSSchedulerService.previewIntervalLabel(cardID: card.id, current: appState.fsrsCardStates[card.id], rating: rating)
        } ?? rating.subtitle

        return Button { handleRatingTap(rating) } label: {
            VStack(spacing: 3) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: rating.systemImage).font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(isPrimaryChoice ? onTerracottaForeground : accent).accessibilityHidden(true)
                    Text(shortLabel).font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(isPrimaryChoice ? onTerracottaForeground : SharedDesignTokens.inkPrimary).lineLimit(1)
                }
                Text(intervalLabel).font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(isPrimaryChoice ? onTerracottaForeground.opacity(0.84) : SharedDesignTokens.inkSecondary).lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background { shape.fill(isPrimaryChoice ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(isPrimaryChoice ? Color.clear : accent.opacity(0.45), lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).disabled(store.isSubmittingRating)
        .accessibilityLabel("\(shortLabel)，\(intervalLabel)后复习")
    }

    private func primaryTerracottaButton(title: String, systemImage: String, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: systemImage).font(SharedTypography.cardTitle).accessibilityHidden(true)
                Text(title).font(SharedTypography.cardTitle).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(onTerracottaForeground)
            .frame(maxWidth: .infinity, minHeight: 52)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .background { shape.fill(SharedDesignTokens.accentTerracotta) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var extendedPracticeSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            if store.selectedMode == .extendedPractice && !appState.flashcards.isEmpty {
                extendedPracticeRow(
                    title: "再练一组",
                    subtitle: "按记忆曲线抽取 \(store.dailyFlashcardQuota) 张重点闪卡继续巩固",
                    systemImage: "rectangle.stack.fill"
                ) {
                    store.startExtraPracticeRound(using: appState)
                }
            }
            extendedPracticeRow(
                title: "故障排查练习",
                subtitle: "今日进度 \(store.displayedCompletedDrills)/\(store.dailyDrillQuota) · 分析典型线上故障并选择修复方案",
                systemImage: "bolt.shield.fill",
                action: onLaunchFaultDrill
            )
            extendedPracticeRow(
                title: "面试备考",
                subtitle: "能力维度评估、架构选型决策树与面试表达练习",
                systemImage: "briefcase.fill",
                action: onOpenCareerArena
            )
        }
    }

    private func extendedPracticeRow(title: String, subtitle: String, systemImage: String, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: systemImage)
                    .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.accentTerracotta)
                    .frame(minWidth: entrySymbolWidth).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text(title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}
