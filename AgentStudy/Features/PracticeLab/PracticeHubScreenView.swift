import SwiftUI

/// Visual `练习` Hub presenting tactile practice mode cards with custom squircle emblems,
/// live FSRS due / mastery indicators, and generous breathing room, transitioning smoothly
/// into focused Flashcard Review (`闪卡复习`), Interactive Labs (`互动实验`), or Free Playground (`自由实验`).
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
        .onAppear { if appState.pendingPracticeLabID != nil { isShowingWorkspace = true } }
        .onChange(of: appState.pendingPracticeLabID) { _, newValue in
            if newValue != nil {
                withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { isShowingWorkspace = true }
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
        let unitReadable = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)

        return ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                overviewHeader(masteredCount: appState.masteredCardNumbers.count)
                flashcardHeroCard(appState: appState, dueCount: dueCount, todayCompleted: ledger.completedFlashcardIDs.count, dailyCap: dailyCap)

                if plan.weakObjectiveCount > 0 {
                    weakPointsBannerCard(appState: appState, weakCount: plan.weakObjectiveCount)
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    Text("实战与拓展").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)

                    LazyVGrid(columns: gridColumns, spacing: SharedDesignTokens.Space.compact12) {
                        practiceModeCard(
                            title: "互动工程实验", subtitle: "6 个协议与运行时仿真实验，在沙盒中动手排障",
                            badgeLabel: "推荐 · \(recommendedLab.shortTitle)", badgeTone: .accent(unitReadable), badgeSymbol: "sparkles",
                            symbolName: "wrench.and.screwdriver.fill",
                            palette: SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue)
                        ) { enterWorkspace(.interactiveLabs, appState: appState) }

                        practiceModeCard(
                            title: "线上故障排查", subtitle: "还原 8 个典型生产事故现场，做出稳妥修复决策",
                            badgeLabel: todayDrills > 0 ? "今日已完成 \(todayDrills) 次" : "8 个实战案例",
                            badgeTone: todayDrills > 0 ? .verified : .neutral,
                            badgeSymbol: todayDrills > 0 ? "checkmark.circle.fill" : "stopwatch.fill",
                            symbolName: "bolt.shield.fill",
                            palette: SharedDesignTokens.spacePalette(for: PillarID.productionEngineering.rawValue)
                        ) {
                            appState.requestPracticeLab("incidentReplayDesk", pillar: .productionEngineering)
                            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { isShowingWorkspace = true }
                        }

                        practiceModeCard(
                            title: "自由架构实验", subtitle: "自由组合开放协议与协作范式，实时生成工程蓝图",
                            badgeLabel: "协议 × 范式",
                            badgeTone: .accent(PathUnitVisualPalette.palette(for: .evalsErrorAnalysis).readableForeground(for: colorScheme)),
                            badgeSymbol: "slider.horizontal.3", symbolName: "cpu.fill",
                            palette: SharedDesignTokens.spacePalette(for: PillarID.evalsErrorAnalysis.rawValue)
                        ) { enterWorkspace(.playground, appState: appState) }

                        practiceModeCard(
                            title: "工程面试备考", subtitle: "能力维度评估、架构选型决策树与高频追问演练",
                            badgeLabel: appState.careerSelfAuditIDs.isEmpty ? "能力自检" : "已自检 \(appState.careerSelfAuditIDs.count) 项",
                            badgeTone: appState.careerSelfAuditIDs.isEmpty ? .neutral : .verified,
                            badgeSymbol: "briefcase.fill", symbolName: "briefcase.fill",
                            palette: SharedDesignTokens.spacePalette(for: PillarID.planningMultiAgent.rawValue)
                        ) { appState.push(.careerArena, on: .practiceLab) }
                    }
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.sm16)
            .padding(.bottom, SharedDesignTokens.Space.lg32)
            .frame(maxWidth: horizontalSizeClass == .regular ? 960 : .infinity, alignment: .leading).frame(maxWidth: .infinity)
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

    private func practiceModeCard(
        title: String, subtitle: String, badgeLabel: String, badgeTone: SemanticStatusTone,
        badgeSymbol: String, symbolName: String, palette: SharedDesignTokens.WorldSpacePalette,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        return Button(action: action) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: symbolName, palette: palette, size: 44)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    SemanticStatusBadgeView(label: badgeLabel, tone: badgeTone, systemImage: badgeSymbol)
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Spacer(minLength: SharedDesignTokens.Space.xxs4)
                        Image(systemName: "chevron.right").font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                    }
                    Text(subtitle).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineSpacing(3).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(SharedDesignTokens.Space.sm16).frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { cardShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { cardShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityElement(children: .combine).accessibilityLabel("\(title)，\(badgeLabel)，\(subtitle)")
    }

    // MARK: - Active Focused Workspace Bar & Content

    private func workspaceTopBar(appState: AppStateStore) -> some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let dueCount = appState.dailyLearningPlan.dueReviewCount

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button { exitWorkspace() } label: {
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
                ForEach(PracticeHubSegment.allCases) { segment in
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
        let shortLabel: String = switch segment {
        case .flashcardReview: "闪卡"
        case .interactiveLabs: "实验"
        case .playground: "自由"
        }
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
        switch appState.selectedPracticeSegment {
        case .flashcardReview:
            ReviewDeskScreenView(
                appState: appState, isEmbeddedInPracticeHub: true,
                onLaunchFaultDrill: { appState.requestPracticeLab("incidentReplayDesk", pillar: .productionEngineering) },
                onOpenCareerArena: { appState.push(.careerArena, on: .practiceLab) }
            )
        case .interactiveLabs:
            PracticeArenaHostView(appState: appState, isEmbeddedInPracticeHub: true)
        case .playground:
            LearningPlaygroundView(appState: appState, isEmbeddedInPracticeHub: true)
        }
    }

    private func enterWorkspace(_ segment: PracticeHubSegment, appState: AppStateStore) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            appState.selectedPracticeSegment = segment; isShowingWorkspace = true
        }
    }

    private func exitWorkspace() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { isShowingWorkspace = false }
    }

    private func selectSegment(_ segment: PracticeHubSegment, appState: AppStateStore) {
        guard appState.selectedPracticeSegment != segment else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { appState.selectedPracticeSegment = segment }
    }
}
