import SwiftUI

/// Visual `练习` Hub presenting tactile Flashcard Review (`闪卡`) and all 9 Play-to-Learn
/// Interactive Engineering Labs (`实验`), toggling `appState.isImmersivePracticeActive`
/// when inside an active workspace so the floating TabBar never obstructs bottom action CTAs.
public struct PracticeHubScreenView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Namespace private var segmentNamespace

    private let injectedAppState: AppStateStore?
    @State private var isShowingWorkspace = false

    private static let visibleSegments: [PracticeHubSegment] = [.flashcardReview, .interactiveLabs]

    public init(appState: AppStateStore? = nil) {
        self.injectedAppState = appState
    }

    private var resolvedAppState: AppStateStore? { injectedAppState ?? environmentAppState }
    private var onTerracottaForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }

    private var gridColumns: [GridItem] {
        let item = GridItem(.flexible(), spacing: SharedDesignTokens.Space.compact12, alignment: .top)
        return (horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize) ? [item, item] : [item]
    }

    public var body: some View {
        if let appState = resolvedAppState { hubScaffold(appState: appState) } else { Color.clear }
    }

    private func hubScaffold(appState: AppStateStore) -> some View {
        ArcSpaceFrameView(activePillar: appState.activePillar) {
            if isShowingWorkspace {
                VStack(spacing: 0) {
                    workspaceTopBar(appState: appState)
                    activeSegmentContent(appState: appState)
                }
            } else {
                practiceHubOverview(appState: appState)
            }
        }
        .adaptiveNavigationBarHidden()
        .sensoryFeedback(.selection, trigger: appState.selectedPracticeSegment)
        .task { await appState.loadInitialDataIfNeeded() }
        .onAppear {
            if appState.pendingPracticeLabID != nil {
                appState.selectedPracticeSegment = .interactiveLabs
                isShowingWorkspace = true
            }
            appState.isImmersivePracticeActive = isShowingWorkspace
        }
        .onDisappear {
            appState.isImmersivePracticeActive = false
        }
        .onChange(of: isShowingWorkspace) { _, showing in
            appState.isImmersivePracticeActive = showing
        }
        .onChange(of: appState.isImmersivePracticeActive) { _, active in
            if !active && isShowingWorkspace {
                isShowingWorkspace = false
            }
        }
        .onChange(of: appState.pendingPracticeLabID) { _, newValue in
            if newValue != nil {
                withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                    appState.selectedPracticeSegment = .interactiveLabs
                    isShowingWorkspace = true
                    appState.isImmersivePracticeActive = true
                }
            }
        }
    }

    // MARK: - Visual Practice Hub Overview

    private func practiceHubOverview(appState: AppStateStore) -> some View {
        let plan = appState.dailyLearningPlan
        let ledger = DailyReviewLedger.active(from: appState.dailyReviewLedger, dayKey: AppStateStore.dayKey(for: .now))
        let dueCount = plan.dueReviewCount
        let dailyCap = appState.effectiveDailyReviewCap(overdueCount: dueCount)
        let todayDrills = ledger.completedDrillCount
        let recommendedLab = PracticeLabKind.recommended(for: appState.activePillar)

        return ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                overviewHeader(masteredCount: appState.masteredCardNumbers.count)
                flashcardHeroCard(appState: appState, dueCount: dueCount, todayCompleted: ledger.completedFlashcardIDs.count, dailyCap: dailyCap)

                if plan.weakObjectiveCount > 0 {
                    weakPointsBannerCard(appState: appState, weakCount: plan.weakObjectiveCount)
                }

                playToLearnLabsSection(
                    appState: appState,
                    recommendedLab: recommendedLab,
                    todayDrills: todayDrills
                )

                careerArenaBannerCard(appState: appState)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.top, SharedDesignTokens.Space.sm16)
            .padding(.bottom, SharedDesignTokens.Space.lg32)
            .frame(maxWidth: horizontalSizeClass == .regular ? 960 : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }

    private func overviewHeader(masteredCount: Int) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let pill = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: "checkmark.seal.fill").font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.statusVerified).accessibilityHidden(true)
            Text("已掌握 \(masteredCount) 项").font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
        .background { pillShape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        .accessibilityElement(children: .combine)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                Text("专项练习").font(SharedTypography.displayTitle).foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                pill
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("专项练习").font(SharedTypography.displayTitle).foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)
                pill
            }
        }
    }

    private func flashcardHeroCard(appState: AppStateStore, dueCount: Int, todayCompleted: Int, dailyCap: Int) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let ctaShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let progress = dailyCap > 0 ? min(1.0, Double(todayCompleted) / Double(dailyCap)) : 0
        let heroPalette = SharedDesignTokens.WorldSpacePalette(
            bezelStart: SharedDesignTokens.accentTerracotta, bezelEnd: SharedDesignTokens.accentTerracotta.opacity(0.8), accent: SharedDesignTokens.accentTerracotta
        )
        let isGoalMet = todayCompleted >= dailyCap && dueCount == 0
        let ctaTitle = dueCount > 0 ? "开始复习" : (todayCompleted > 0 ? "再练一组" : "进入闪卡")

        return Button { enterWorkspace(.flashcardReview, appState: appState) } label: {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: "rectangle.stack.fill", palette: heroPalette, size: 48)
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Text("每日间隔复习").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.accentTerracotta)
                            Spacer(minLength: SharedDesignTokens.Space.xxs4)
                            SemanticStatusBadgeView(
                                label: dueCount > 0 ? "待复习 \(dueCount) 张" : (isGoalMet ? "今日已达标" : "随时可练"),
                                tone: dueCount > 0 ? .warning : (isGoalMet ? .verified : .neutral),
                                systemImage: dueCount > 0 ? "clock.fill" : "checkmark.seal.fill"
                            )
                        }
                        Text("闪卡间隔复习").font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text("按记忆曲线抽取核心概念与协议要点，3 分钟完成当日巩固")
                            .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                            .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    }
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    HStack {
                        Text("今日进度 \(todayCompleted) / \(dailyCap) 张")
                            .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        HStack(spacing: SharedDesignTokens.Space.xxs4) {
                            Text(ctaTitle).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                            Image(systemName: "arrow.right").font(SharedTypography.footnote.weight(.bold))
                                .foregroundStyle(onTerracottaForeground).accessibilityHidden(true)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
                        .background { ctaShape.fill(SharedDesignTokens.accentTerracotta) }
                    }

                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule(style: .continuous).fill(SharedDesignTokens.surfaceInset)
                            Capsule(style: .continuous)
                                .fill(isGoalMet ? SharedDesignTokens.statusVerified : SharedDesignTokens.accentTerracotta)
                                .frame(width: max(progress > 0 ? 10 : 0, geo.size.width * progress), height: 7)
                        }
                    }
                    .frame(height: 7).accessibilityHidden(true)
                }
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: .infinity, alignment: .leading)
            .background {
                ZStack {
                    cardShape.fill(SharedDesignTokens.surfaceCard)
                    cardShape.fill(LinearGradient(colors: [SharedDesignTokens.accentTerracotta.opacity(0.07), .clear], startPoint: .topLeading, endPoint: .bottomTrailing))
                }
            }
            .overlay {
                cardShape.strokeBorder(
                    dueCount > 0 ? SharedDesignTokens.accentTerracotta.opacity(differentiateWithoutColor ? 0.85 : 0.35) : SharedDesignTokens.borderHairline,
                    lineWidth: differentiateWithoutColor && dueCount > 0 ? 1.5 : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("闪卡间隔复习，今日进度 \(todayCompleted) 除以 \(dailyCap) 张，待复习 \(dueCount) 张")
    }

    private func weakPointsBannerCard(appState: AppStateStore, weakCount: Int) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let warnPalette = SharedDesignTokens.WorldSpacePalette(
            bezelStart: SharedDesignTokens.statusWarning, bezelEnd: SharedDesignTokens.statusWarning.opacity(0.8), accent: SharedDesignTokens.statusWarning
        )
        return Button { enterWorkspace(.flashcardReview, appState: appState) } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(symbolName: "arrow.triangle.2.circlepath", palette: warnPalette, size: 40)
                VStack(alignment: .leading, spacing: 3) {
                    Text("薄弱知识点待巩固 · \(weakCount) 项").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("优先复盘最近答错或掌握度偏低的核心考点").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { ZStack { cardShape.fill(SharedDesignTokens.surfaceCard); cardShape.fill(SharedDesignTokens.statusWarning.opacity(0.06)) } }
            .overlay { cardShape.strokeBorder(SharedDesignTokens.statusWarning.opacity(differentiateWithoutColor ? 0.85 : 0.40), lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func playToLearnLabsSection(
        appState: AppStateStore,
        recommendedLab: PracticeLabKind,
        todayDrills: Int
    ) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("边玩边练 · 9 大工程实验")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    SemanticStatusBadgeView(
                        label: todayDrills > 0 ? "今日通关 \(todayDrills) 次" : "点击即玩",
                        tone: todayDrills > 0 ? .verified : .neutral,
                        systemImage: todayDrills > 0 ? "checkmark.circle.fill" : "gamecontroller.fill"
                    )
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("边玩边练 · 9 大工程实验")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .accessibilityAddTraits(.isHeader)
                    SemanticStatusBadgeView(
                        label: todayDrills > 0 ? "今日通关 \(todayDrills) 次" : "点击即玩",
                        tone: todayDrills > 0 ? .verified : .neutral,
                        systemImage: todayDrills > 0 ? "checkmark.circle.fill" : "gamecontroller.fill"
                    )
                }
            }

            LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(PracticeLabKind.allCases) { lab in
                    labLaunchCard(
                        lab: lab,
                        isRecommended: lab == recommendedLab,
                        appState: appState
                    )
                }
            }
        }
    }

    private func labLaunchCard(
        lab: PracticeLabKind,
        isRecommended: Bool,
        appState: AppStateStore
    ) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let palette = SharedDesignTokens.spacePalette(for: lab.primaryPillar.rawValue)
        let readableAccent = PathUnitVisualPalette.palette(for: lab.primaryPillar).readableForeground(for: colorScheme)

        return Button { launchLab(lab, appState: appState) } label: {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: lab.symbolName, palette: palette, size: 42)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        if isRecommended {
                            SemanticStatusBadgeView(label: "推荐", tone: .accent(readableAccent), systemImage: "sparkles")
                        }
                        SemanticStatusBadgeView(label: lab.gameTag, tone: .accent(readableAccent))
                    }
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(lab.fullTitle)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: SharedDesignTokens.Space.xxs4)
                        Image(systemName: "play.circle.fill")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(readableAccent)
                            .accessibilityHidden(true)
                    }
                    Text(lab.subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineSpacing(3)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    cardShape.fill(SharedDesignTokens.surfaceCard)
                    if isRecommended {
                        cardShape.fill(palette.accent.opacity(0.05))
                    }
                }
            }
            .overlay {
                cardShape.strokeBorder(
                    isRecommended ? palette.accent.opacity(differentiateWithoutColor ? 0.85 : 0.4) : SharedDesignTokens.borderHairline,
                    lineWidth: isRecommended ? 1.5 : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(lab.fullTitle)，玩法：\(lab.gameTag)\(isRecommended ? "，推荐" : "")，\(lab.subtitle)")
    }

    private func careerArenaBannerCard(appState: AppStateStore) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let palette = SharedDesignTokens.spacePalette(for: PillarID.planningMultiAgent.rawValue)
        let badge = appState.careerSelfAuditIDs.isEmpty ? "能力自检" : "已自检 \(appState.careerSelfAuditIDs.count) 项"

        return Button {
            appState.isImmersivePracticeActive = false
            appState.push(.careerArena, on: .practiceLab)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(symbolName: "briefcase.fill", palette: palette, size: 42)
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text("工程面试备考").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        SemanticStatusBadgeView(
                            label: badge,
                            tone: appState.careerSelfAuditIDs.isEmpty ? .neutral : .verified
                        )
                    }
                    Text("能力维度评估、架构选型决策树与高频追问演练")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel("工程面试备考，\(badge)，能力维度评估、架构选型决策树与高频追问演练")
    }

    // MARK: - Active Focused Workspace Bar & Content

    private func workspaceTopBar(appState: AppStateStore) -> some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let dueCount = appState.dailyLearningPlan.dueReviewCount

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button { exitWorkspace(appState: appState) } label: {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left").font(SharedTypography.footnote.weight(.bold))
                    Text("练习").font(SharedTypography.footnote.weight(.semibold)).lineLimit(1)
                }
                .foregroundStyle(SharedDesignTokens.inkPrimary).padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .background { trackShape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("返回专项练习中心")

            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                ForEach(Self.visibleSegments) { segment in
                    compactSegmentButton(
                        segment: segment, isSelected: appState.selectedPracticeSegment == segment,
                        accent: accent, showsDueDot: segment == .flashcardReview && dueCount > 0, appState: appState
                    )
                }
            }
            .padding(SharedDesignTokens.Space.xxs4)
            .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .frame(maxWidth: horizontalSizeClass == .regular ? 820 : .infinity).frame(maxWidth: .infinity)
        .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.vertical, SharedDesignTokens.Space.xs8)
        .background(SharedDesignTokens.canvasPrimary)
    }

    private func compactSegmentButton(
        segment: PracticeHubSegment, isSelected: Bool, accent: Color, showsDueDot: Bool, appState: AppStateStore
    ) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let shortLabel = segment == .flashcardReview ? "闪卡" : "实验"
        return Button { selectSegment(segment, appState: appState) } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Text(shortLabel).font(.system(.footnote, design: .rounded).weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary).lineLimit(1)
                if showsDueDot { Circle().fill(SharedDesignTokens.accentTerracotta).frame(width: 6, height: 6).accessibilityHidden(true) }
            }
            .frame(maxWidth: .infinity, minHeight: 36).contentShape(.rect)
            .background {
                if isSelected {
                    let pill = pillShape.fill(SharedDesignTokens.surfaceCard)
                        .overlay { pillShape.strokeBorder(differentiateWithoutColor ? accent : SharedDesignTokens.borderHairline, lineWidth: differentiateWithoutColor ? 1.5 : 1) }
                    if reduceMotion { pill } else { pill.matchedGeometryEffect(id: "practice-hub-segment", in: segmentNamespace) }
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle()).accessibilityLabel(segment.displayTitle).accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func activeSegmentContent(appState: AppStateStore) -> some View {
        if appState.selectedPracticeSegment == .flashcardReview {
            ReviewDeskScreenView(
                appState: appState, isEmbeddedInPracticeHub: true,
                onLaunchFaultDrill: { appState.requestPracticeLab("incidentReplayDesk", pillar: .productionEngineering) },
                onOpenCareerArena: {
                    appState.isImmersivePracticeActive = false
                    appState.push(.careerArena, on: .practiceLab)
                }
            )
        } else {
            PracticeArenaHostView(appState: appState, isEmbeddedInPracticeHub: true)
        }
    }

    private func launchLab(_ lab: PracticeLabKind, appState: AppStateStore) {
        appState.requestPracticeLab(lab.rawValue, pillar: lab.primaryPillar)
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            appState.selectedPracticeSegment = .interactiveLabs
            isShowingWorkspace = true
            appState.isImmersivePracticeActive = true
        }
    }

    private func enterWorkspace(_ segment: PracticeHubSegment, appState: AppStateStore) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            appState.selectedPracticeSegment = segment
            isShowingWorkspace = true
            appState.isImmersivePracticeActive = true
        }
    }

    private func exitWorkspace(appState: AppStateStore) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            isShowingWorkspace = false
            appState.isImmersivePracticeActive = false
        }
    }

    private func selectSegment(_ segment: PracticeHubSegment, appState: AppStateStore) {
        guard appState.selectedPracticeSegment != segment else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            appState.selectedPracticeSegment = segment
        }
    }
}
