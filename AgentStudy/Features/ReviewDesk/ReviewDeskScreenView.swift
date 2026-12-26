import SwiftUI

/// Single-Visual-Focus FSRS Flashcard Review Desk (`闪卡复盘台`).
/// Keeps one primary action focus per state (flip CTA before reveal; 3-rating FSRS dock after reveal)
/// and moves secondary preferences into `ReviewDeskSettingsSheetView`.
public struct ReviewDeskScreenView: View {
    private let appState: AppStateStore
    private let onLaunchFaultDrill: @MainActor () -> Void
    private let onOpenCareerArena: @MainActor () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .headline) private var entrySymbolWidth: CGFloat = 28
    @State private var store = ReviewDeskStore()

    public init(
        appState: AppStateStore,
        onLaunchFaultDrill: @escaping @MainActor () -> Void = {},
        onOpenCareerArena: @escaping @MainActor () -> Void = {}
    ) {
        self.appState = appState
        self.onLaunchFaultDrill = onLaunchFaultDrill
        self.onOpenCareerArena = onOpenCareerArena
    }

    private var activeDisplayPillar: PillarID {
        store.currentCard?.pillar ?? appState.activePillar
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    public var body: some View {
        @Bindable var bindableStore = store
        let palette = SharedDesignTokens.spacePalette(for: activeDisplayPillar.rawValue)

        ArcSpaceFrameView(activePillar: activeDisplayPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    compactHeaderBar(palette: palette)
                    primaryStageSection(palette: palette)
                    secondaryEntrySection
                }
                .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar { primaryBottomActionDock }
        }
        .adaptiveNavigationBarHidden()
        .sensoryFeedback(.selection, trigger: store.flipTriggerCount)
        .sensoryFeedback(.success, trigger: store.ratingTriggerCount)
        .task {
            await appState.loadInitialDataIfNeeded()
            store.refresh(from: appState)
        }
        .onChange(of: appState.flashcards.count) { _, _ in store.refresh(from: appState) }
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

    private func compactHeaderBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let titleBlock = VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text("闪卡复盘台")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)
            Text("每日上限 5 张 · 零积压间隔复盘")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }

        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let controlsCluster = HStack(spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text("今日 \(store.displayedCompletedFlashcards)/\(store.dailyFlashcardQuota)")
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
            .accessibilityLabel("今日已完成 \(store.displayedCompletedFlashcards) 张，共 \(store.dailyFlashcardQuota) 张复盘配额")

            Button { store.openSettings() } label: {
                Label("复盘台设置", systemImage: "gearshape")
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

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                titleBlock
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                controlsCluster
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleBlock
                controlsCluster
            }
        }
    }

    @ViewBuilder
    private func primaryStageSection(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        if appState.flashcards.isEmpty && (appState.isLoadingCurriculum || !store.hasLoadedInitialDeck) {
            CraftSurfaceCardView(isInset: true) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    ProgressView()
                    Text("正在整理今日防积压复盘队列…")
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
            dailyCompleteCard(palette: palette)
        }
    }

    private func feedbackBanner(message: String, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "waveform.path.ecg")
                .font(SharedTypography.footnote)
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(message)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func dailyCompleteCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let heading = store.isFlashcardQuotaComplete ? "今日 5 张闪卡已清空" : "当前无到期复盘卡"
        let detail = store.isDailyGoalComplete
            ? "今日 5 张避坑闪卡与 1 局故障复盘全部达成，记忆曲线已妥善锁定，放心休息。"
            : "今日闪卡配额已收工，无积压焦虑。可顺手完成 1 局 30 秒故障复盘，或去演武场体检能力雷达。"

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: "checkmark.seal.fill", palette: palette, size: 40)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text(heading).font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text("待复习队列 0 张 · 连胜 \(appState.streakDays) 天")
                            .font(SharedTypography.footnote).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
                Text(detail).font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var primaryBottomActionDock: some View {
        if store.currentCard != nil {
            if store.isCardFlipped {
                ratingDock
            } else {
                primaryTerracottaButton(title: "翻转核对要点", systemImage: "arrow.triangle.2.circlepath") {
                    store.revealBackFace()
                }
            }
        } else if store.todayCompletedDrills < store.dailyDrillQuota {
            primaryTerracottaButton(title: "开启 1 局 30 秒故障复盘", systemImage: "bolt.shield.fill", action: onLaunchFaultDrill)
        } else {
            primaryTerracottaButton(title: "进入就业实战演武场", systemImage: "briefcase.fill", action: onOpenCareerArena)
        }
    }

    private var ratingDock: some View {
        let buttons = ForEach(FSRSReviewRating.allCases) { rating in ratingButton(for: rating) }
        return Group {
            if dynamicTypeSize.isAccessibilitySize { VStack(spacing: SharedDesignTokens.Space.xs8) { buttons } }
            else { HStack(spacing: SharedDesignTokens.Space.xs8) { buttons } }
        }
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: store.isCardFlipped)
    }

    private func ratingButton(for rating: FSRSReviewRating) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isPrimaryChoice = rating == .good3d
        let accent: Color = switch rating {
        case .again10m: SharedDesignTokens.statusFault
        case .good3d: SharedDesignTokens.accentTerracotta
        case .easy14d: SharedDesignTokens.statusVerified
        }

        return Button { Task { await store.submitRating(rating, using: appState) } } label: {
            VStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: rating.systemImage).font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isPrimaryChoice ? onTerracottaForeground : accent).accessibilityHidden(true)
                Text(rating.title).font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isPrimaryChoice ? onTerracottaForeground : SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            .padding(SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(isPrimaryChoice ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(isPrimaryChoice ? Color.clear : accent.opacity(0.45), lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(store.isSubmittingRating)
        .accessibilityLabel("\(rating.title)，\(rating.subtitle)")
    }

    private func primaryTerracottaButton(title: String, systemImage: String, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: systemImage).font(SharedTypography.cardTitle).accessibilityHidden(true)
                Text(title).font(SharedTypography.cardTitle).fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(onTerracottaForeground)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .background { shape.fill(SharedDesignTokens.accentTerracotta) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var secondaryEntrySection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("延伸实战入口")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            secondaryEntryRow(
                title: "开启 1 局 30 秒故障复盘",
                subtitle: "今日配额 \(store.displayedCompletedDrills)/\(store.dailyDrillQuota) · 真实线上事故排雷",
                systemImage: "bolt.shield.fill",
                action: onLaunchFaultDrill
            )
            secondaryEntryRow(
                title: "进入就业实战演武场 · L0–L3 雷达",
                subtitle: "九维能力评估、框架选型决策树与 SCORE/STAR 面试演练",
                systemImage: "briefcase.fill",
                action: onOpenCareerArena
            )
        }
    }

    private func secondaryEntryRow(title: String, subtitle: String, systemImage: String, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: systemImage)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.accentTerracotta)
                    .frame(minWidth: entrySymbolWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text(title)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}
