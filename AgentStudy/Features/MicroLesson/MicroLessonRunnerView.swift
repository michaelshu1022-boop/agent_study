import SwiftUI

/// Duolingo-style 4-step single-focus micro-lesson runner (`核心原理` → `快速自测` →
/// `动手练习` → `要点总结`). Features a sleek top linear progress header, step-back
/// navigation, one clear sticky bottom CTA per step, and clean coaching feedback.
public struct MicroLessonRunnerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var store: MicroLessonSessionStore
    @State private var isAIExplainPresented = false
    @State private var liveActivitySessionID = UUID().uuidString
    @State private var liveActivityEndDate = Date.now.addingTimeInterval(600)

    private let chapter: ChapterIndexEntry
    private let appState: AppStateStore
    private let liveActivityService = StudioPreferenceSyncService()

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
                lessonContentCanvas(palette: palette)
            }
        }
        .adaptiveNavigationBarHidden()
        .task(id: chapter.id) {
            await store.load(for: chapter)
            syncLiveActivity()
        }
        .onChange(of: store.currentLesson?.id) { _, _ in syncLiveActivity() }
        .onChange(of: store.activeStep) { _, _ in syncLiveActivity() }
        .onChange(of: store.activeFeedbackBanner?.id) { _, _ in playActiveBannerSound() }
        .onDisappear { endActiveLiveActivity() }
        .sheet(isPresented: $bindableStore.isShowingRemediationSheet, onDismiss: { store.handleRemediationSheetDismissed() }) {
            if let remediationCase = store.activeRemediationCase {
                remediationSheet(remediationCase: remediationCase)
            }
        }
        .sheet(isPresented: $bindableStore.isTakeawaySheetPresented) {
            if let lesson = store.currentLesson { takeawayView(lesson: lesson, isEmbedded: false) }
        }
        .sheet(isPresented: $isAIExplainPresented) {
            if let lesson = store.currentLesson {
                AIExplainDrawerView(context: AIExplainContext(lesson: lesson, chapterTitle: chapter.title))
            }
        }
    }

    private func remediationSheet(remediationCase: MistakeRemediationCase) -> some View {
        MistakeRemediationSheetView(
            remediationCase: remediationCase, itemIndex: store.currentMissedReviewNumber,
            totalItems: max(1, store.totalMissedReviewCount), sourceLabel: store.activeMissedReviewItem?.source.displayLabel,
            onComplete: { store.completeRemediationLoop(passedVerification: $0) },
            onSkip: { store.skipActiveMissedReview() }
        )
    }

    private func takeawayView(lesson: MicroLesson, isEmbedded: Bool) -> some View {
        MicroLessonTakeawaySheetView(
            lesson: lesson, nextChapter: store.nextChapterInWorld,
            isFavorited: store.isCurrentCardFavorited, isEmbedded: isEmbedded,
            onToggleFavorite: { Task { await store.toggleCurrentCardFavorite() } },
            onContinueNext: { _ in store.openNextChapterIfAvailable() },
            onReturnToMap: { dismiss() }
        )
    }

    private func topProgressHeader(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Button { dismiss() } label: {
                    Label("退出本课", systemImage: "xmark").labelStyle(.iconOnly)
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(TactilePressButtonStyle())
                if store.canGoToPreviousStep { previousStepButton }
                linearProgressBar(palette: palette)
                Text("\(store.currentStepNumber)/\(store.totalStepCount)")
                    .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1).fixedSize(horizontal: true, vertical: false)
                if store.currentLesson != nil { aiExplainTriggerButton }
                bookmarkButton
            }
            stepSubheaderRow(palette: palette)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.top, SharedDesignTokens.Space.xxs4)
        .padding(.bottom, 6)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        .background(SharedDesignTokens.canvasPrimary)
        .overlay(alignment: .bottom) {
            Rectangle().fill(SharedDesignTokens.borderHairline.opacity(0.65)).frame(height: 0.5)
        }
    }

    private func linearProgressBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let fillTint = (store.activeStep == .summary || store.hasPassedChallenge) ? SharedDesignTokens.statusVerified : palette.accent
        let fraction = max(0.08, min(1.0, store.stepProgressFraction))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Capsule().fill(fillTint).frame(width: max(12, proxy.size.width * fraction))
                    .overlay(alignment: .top) {
                        Capsule().fill(Color.white.opacity(0.24)).frame(height: 3).padding(.horizontal, 6).padding(.top, 2)
                    }
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.activeStep)
            }
        }
        .frame(height: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("课程进度")
        .accessibilityValue("第 \(store.currentStepNumber) 步，共 \(store.totalStepCount) 步，\(store.activeStep.title)")
    }

    private var bookmarkButton: some View {
        Button { Task { await store.toggleCurrentCardFavorite() } } label: {
            Label(store.isCurrentCardFavorited ? "取消收藏知识卡" : "收藏知识卡", systemImage: store.isCurrentCardFavorited ? "bookmark.fill" : "bookmark")
                .labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(store.isCurrentCardFavorited ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .sensoryFeedback(.selection, trigger: store.isCurrentCardFavorited)
    }

    private func stepSubheaderRow(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        HStack(spacing: 6) {
            Circle().fill(palette.accent).frame(width: 5, height: 5).accessibilityHidden(true)
            Text("\(chapter.pillar.learningUnitLabel) · \(chapter.code) ·")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)
            Text(store.activeStep.title)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
    }

    private var aiExplainTriggerButton: some View {
        let unitAccent = PathUnitVisualPalette.palette(for: chapter.pillar).readableForeground(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let isCompactIconOnly = dynamicTypeSize.isAccessibilitySize
        return Button { isAIExplainPresented = true } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkles")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .accessibilityHidden(true)
                if !isCompactIconOnly {
                    Text("AI 解析")
                        .font(SharedTypography.footnote.weight(.semibold))
                }
            }
            .foregroundStyle(unitAccent)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, isCompactIconOnly ? 7 : 9)
            .padding(.vertical, 5)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("打开 AI 解析")
        .accessibilityHint("查看本课的分步拆解、代码示例与常见误区")
    }

    private var previousStepButton: some View {
        Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { store.goToPreviousStep() }
        } label: {
            Label("上一步", systemImage: "chevron.left")
                .labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("返回上一步")
    }

    @ViewBuilder
    private func lessonContentCanvas(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        switch store.loadState {
        case .loading:
            VStack {
                CraftSurfaceCardView(isInset: true) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        ProgressView()
                        Text("正在载入第 \(chapter.code) 课内容…").font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: 720)
                Spacer()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            errorStateView(message: message)
        case .loaded(let lesson):
            steppedLessonScrollView(lesson: lesson, palette: palette)
        }
    }

    private func errorStateView(message: String) -> some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return ContentUnavailableView {
            Label("课程内容载入失败", systemImage: "exclamationmark.triangle.fill")
        } description: {
            Text(message)
        } actions: {
            Button { Task { await store.retryLoad() } } label: {
                Label("重新载入", systemImage: "arrow.clockwise")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(onPrimaryAccentForeground)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { buttonShape.fill(SharedDesignTokens.accentTerracotta) }
            }
            .buttonStyle(TactilePressButtonStyle())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func steppedLessonScrollView(
        lesson: MicroLesson,
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let hasBanner = store.activeFeedbackBanner != nil
        return ZStack(alignment: .bottom) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        Color.clear.frame(height: 0).id("step-top-anchor")
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                            activeStepContent(lesson: lesson, palette: palette)
                        }
                    }
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .padding(.top, SharedDesignTokens.Space.compact12)
                    .padding(.bottom, hasBanner ? 296 : SharedDesignTokens.Space.sm16)
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .adaptiveBottomActionBar(isPresented: !hasBanner) { stickyBottomActionBar(lesson: lesson) }
                .onChange(of: store.activeStep) { _, _ in
                    withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { proxy.scrollTo("step-top-anchor", anchor: .top) }
                }
            }

            if let banner = store.activeFeedbackBanner {
                celebrationBannerOverlay(banner: banner)
                    .transition(celebrationBannerTransition)
                    .zIndex(20)
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.activeFeedbackBanner?.id)
        .sensoryFeedback(trigger: store.activeFeedbackBanner?.id) { _, _ in
            guard let banner = store.activeFeedbackBanner else { return nil }
            return banner.isPassed ? .success : .warning
        }
    }

    @ViewBuilder
    private func celebrationBannerOverlay(banner: LessonFeedbackBannerPayload) -> some View {
        if banner.secondaryActionTitle != nil {
            DuolingoCelebrationBannerView(
                payload: banner,
                onPrimaryAction: { handleBannerContinue(banner) },
                onSecondaryAction: { handleBannerSecondary() }
            )
        } else {
            DuolingoCelebrationBannerView(
                payload: banner,
                onPrimaryAction: { handleBannerContinue(banner) }
            )
        }
    }

    @ViewBuilder
    private func activeStepContent(
        lesson: MicroLesson,
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        switch store.activeStep {
        case .concept:
            lessonTitleHeader(lesson: lesson)
            hookAndConceptView(lesson: lesson, palette: palette, mode: .conceptOnly)
        case .quickCheck:
            hookAndConceptView(lesson: lesson, palette: palette, mode: .quickCheckOnly)
        case .challenge:
            challengeStepView(lesson: lesson, palette: palette)
        case .summary:
            takeawayView(lesson: lesson, isEmbedded: true)
        }
    }

    private func challengeStepView(lesson: MicroLesson, palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        MicroLessonChallengeView(
            challenge: lesson.challenge, palette: palette, orderedItems: store.orderedChallengeItems,
            shuffledInlineTokens: store.shuffledInlineTokens, selectedItemIDs: store.selectedChallengeItemIDs,
            inlineBlankSelections: store.inlineBlankSelections, simSliderValues: store.simSliderValues,
            simEnabledToggles: store.simEnabledToggles, hasSubmitted: store.hasSubmittedChallenge,
            isPassed: store.hasPassedChallenge, isHistoricallyCompleted: store.isCurrentLessonCompleted,
            hasActiveInput: store.hasActiveChallengeInput,
            onSelectItem: { store.selectChallengeItem($0) },
            onAssignInlineBlank: { store.assignInlineBlank(blankID: $0, tokenID: $1) },
            onUpdateSimSlider: { store.updateSimSlider(id: $0, value: $1) },
            onToggleSimGuard: { store.toggleSimGuard(id: $0) },
            onResetSelection: { store.resetChallengeSelection() }
        )
    }

    private func hookAndConceptView(
        lesson: MicroLesson, palette: SharedDesignTokens.WorldSpacePalette, mode: CraftHookAndConceptView.DisplayMode
    ) -> some View {
        CraftHookAndConceptView(
            lesson: lesson, palette: palette, selectedQuickCheckIndex: store.selectedQuickCheckIndex, displayMode: mode,
            onSelectQuickCheck: { index in
                withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { store.selectQuickCheckOption(index) }
            },
            onResetQuickCheck: { store.resetQuickCheck() },
            onRunCodePreview: { store.markConceptInspected() }
        )
    }

    private func lessonTitleHeader(lesson: MicroLesson) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            if store.isCurrentLessonCompleted || store.hasPassedChallenge {
                SemanticStatusBadgeView(
                    label: "已完成 · 知识卡 \(lesson.vaultCard.formattedNumber)",
                    tone: .verified, systemImage: "checkmark.circle.fill"
                )
            }
            Text(lesson.title)
                .font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3).multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func stickyBottomActionBar(lesson: MicroLesson) -> some View {
        Group {
            switch store.activeStep {
            case .concept:
                primaryActionButton(title: "继续", isEnabled: true, useVerifiedFill: true) { advanceWithSpring() }
            case .quickCheck:
                primaryActionButton(title: "继续", isEnabled: true, useVerifiedFill: store.isQuickCheckAnswered) { advanceWithSpring() }
            case .challenge:
                challengeStepCTA
            case .summary:
                summaryStepCTA
            }
        }
        .frame(maxWidth: 720).frame(maxWidth: .infinity)
    }

    private var challengeStepCTA: some View {
        let canAdvance = store.canAdvanceFromChallenge
        let isEnabled = (canAdvance || store.canSubmitChallenge) && !store.isCompletingLesson
        return primaryActionButton(title: store.challengeSubmitButtonTitle, isEnabled: isEnabled, useVerifiedFill: canAdvance) {
            if canAdvance {
                Task { await store.advanceFromChallengeStep() }
            } else {
                let result = withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                    store.submitChallengeAttempt(bundledFlashcards: appState.flashcards)
                }
                if result?.isPassed == true, !store.hasPendingMissedReview {
                    Task { await store.persistLessonCompletionIfNeeded() }
                }
            }
        }
    }

    @ViewBuilder
    private var summaryStepCTA: some View {
        if let next = store.nextChapterInWorld {
            let nextButton = primaryActionButton(title: "继续下一课 · \(next.code)", isEnabled: true, useVerifiedFill: true) {
                store.openNextChapterIfAvailable()
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.compact12) { secondaryReturnButton; nextButton }
                VStack(spacing: SharedDesignTokens.Space.xs8) { nextButton; secondaryReturnButton }
            }
        } else {
            primaryActionButton(title: "完成", isEnabled: true, useVerifiedFill: true) { dismiss() }
        }
    }

    private var secondaryReturnButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button { dismiss() } label: {
            Text("返回课程").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func primaryActionButton(
        title: String, isEnabled: Bool, useVerifiedFill: Bool, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let fillColor: Color = useVerifiedFill ? SharedDesignTokens.statusVerified : SharedDesignTokens.accentTerracotta
        let activeForeground: Color = useVerifiedFill ? onVerifiedForeground : onPrimaryAccentForeground
        return Button(action: action) {
            Text(title)
                .font(SharedTypography.cardTitle).foregroundStyle(isEnabled ? activeForeground : SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                .background { shape.fill(isEnabled ? fillColor : SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(isEnabled ? fillColor : SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .disabled(!isEnabled).buttonStyle(TactilePressButtonStyle())
    }

    private func handleBannerContinue(_ banner: LessonFeedbackBannerPayload) {
        let shouldPersist = store.activeStep == .challenge && banner.isPassed && !store.hasPendingMissedReview
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { store.continueFromFeedbackBanner() }
        if shouldPersist { Task { await store.persistLessonCompletionIfNeeded() } }
    }

    private func handleBannerSecondary() {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { store.handleSecondaryBannerAction() }
    }

    private var celebrationBannerTransition: AnyTransition {
        reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity)
    }

    private func advanceWithSpring() {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { store.advanceStep() }
    }

    private func syncLiveActivity() {
        guard let lesson = store.currentLesson,
              UserDefaults.standard.object(forKey: "agentstudy.liveActivityAutoStart") as? Bool ?? true else { return }
        let session = FloatingStudyCapsuleSession(
            sessionID: liveActivitySessionID, pillar: chapter.pillar, workflow: .microLessonPomodoro,
            chapterCode: chapter.code, conciseTitle: lesson.title, currentStep: store.currentStepNumber,
            totalSteps: store.totalStepCount, endDate: liveActivityEndDate,
            isPaused: store.activeStep == .summary, statusCaption: store.activeStep.title
        )
        let service = liveActivityService
        Task { await service.startOrUpdateLiveActivity(for: session) }
    }

    private func endActiveLiveActivity() {
        let sessionID = liveActivitySessionID
        let service = liveActivityService
        let finalState: StudySessionProgressState? = store.activeStep == .summary
            ? StudySessionProgressState(
                currentStep: store.totalStepCount, totalSteps: store.totalStepCount, endDate: .now,
                isPaused: true, statusCaption: store.activeStep.title, worldSpaceThemeID: chapter.pillar.rawValue
            ) : nil
        Task { await service.endLiveActivity(sessionID: sessionID, finalState: finalState) }
    }

    private func playActiveBannerSound() {
        guard let banner = store.activeFeedbackBanner else { return }
        if !banner.isPassed {
            SoundEffectEngine.shared.play(.answerGentleMiss)
        } else if banner.comboCount >= 2 || banner.isRecovery {
            SoundEffectEngine.shared.play(.comboStreak, comboLevel: banner.comboCount)
        } else {
            SoundEffectEngine.shared.play(.answerCorrect)
        }
    }

    private var onVerifiedForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white }
    private var onPrimaryAccentForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }
}
