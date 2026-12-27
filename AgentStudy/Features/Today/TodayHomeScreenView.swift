import SwiftUI

/// Duolingo-minimal single-focus `今日` home screen.
/// Above the fold: compact header (streak + pace), optional skippable diagnostic card,
/// ONE dominant Hero CTA (`开始今日学习`), and at most 2 compact secondary rows.
public struct TodayHomeScreenView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let injectedAppState: AppStateStore?
    @State private var isPaceSheetPresented = false
    @State private var isDiagnosticPresented = false

    public init(appState: AppStateStore? = nil) { self.injectedAppState = appState }
    private var resolvedAppState: AppStateStore? { injectedAppState ?? environmentAppState }

    public var body: some View {
        if let appState = resolvedAppState {
            todayScaffold(appState: appState)
        } else {
            Color.clear
        }
    }

    private func todayScaffold(appState: AppStateStore) -> some View {
        let plan = appState.dailyLearningPlan
        let planPillar = plan.primaryTask?.pillar ?? appState.activePillar

        return ArcSpaceFrameView(activePillar: planPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    compactHeader(plan: plan, appState: appState)
                    if appState.learnerProfile.shouldOfferQuickDiagnostic {
                        diagnosticPromptCard(appState: appState)
                    }
                    primaryHeroCard(plan: plan, planPillar: planPillar, appState: appState)
                    secondaryTasksSection(plan: plan, appState: appState)
                }
                .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.xl48)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .task { await appState.loadInitialDataIfNeeded() }
        .sheet(isPresented: $isPaceSheetPresented) {
            TodayPacePickerCardView(appState: appState, showsDismissHeader: true)
        }
        .sheet(isPresented: $isDiagnosticPresented) {
            PlacementDiagnosticSheetView(appState: appState)
        }
    }

    private func compactHeader(plan: DailyLearningPlan, appState: AppStateStore) -> some View {
        let titleView = Text("今日学习")
            .font(.system(.title2, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)
        let paceText = plan.isGoalPaused ? "已暂停" : plan.pace.title
        let trailingControls = HStack(spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "flame.fill")
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(PathUnitVisualPalette.streakForeground(for: colorScheme))
                    .accessibilityHidden(true)
                Text("\(appState.streakDays) 天")
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .monospacedDigit().contentTransition(.numericText())
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { Capsule().fill(SharedDesignTokens.surfaceCard) }
            .overlay { Capsule().strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("已连续学习 \(appState.streakDays) 天")

            Button { isPaceSheetPresented = true } label: {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: plan.isGoalPaused ? "pause.circle.fill" : "clock.fill")
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                    Text(paceText)
                        .font(.system(.footnote, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Image(systemName: "chevron.down")
                        .font(.system(.caption2, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                }
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .background { Capsule().fill(SharedDesignTokens.surfaceCard) }
                .overlay { Capsule().strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("每日学习节奏，当前 \(paceText)")
            .accessibilityHint("轻点调整每日目标时长或暂停今日目标")
        }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                titleView; Spacer(minLength: SharedDesignTokens.Space.xs8); trailingControls
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { titleView; trailingControls }
        }
    }

    private func diagnosticPromptCard(appState: AppStateStore) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let startButton = Button { isDiagnosticPresented = true } label: {
            Text("开始 30 秒诊断")
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                .contentShape(.rect)
        }.buttonStyle(TactilePressButtonStyle())

        let skipButton = Button { Task { await appState.skipOnboardingDiagnostic() } } label: {
            Text("跳过")
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
        }.buttonStyle(TactilePressButtonStyle())

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                SemanticStatusBadgeView(label: "可选快速定位", tone: .neutral, systemImage: "slider.horizontal.3")
                Text("花 30 秒了解你的 Agent 基础，为你推荐最合适的学习起点。")
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) { startButton; skipButton }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { startButton; skipButton }
                }
            }
        }
    }

    private func primaryHeroCard(plan: DailyLearningPlan, planPillar: PillarID, appState: AppStateStore) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: planPillar)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)

        return CraftSurfaceCardView {
            if plan.isGoalPaused {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    SemanticStatusBadgeView(label: "目标已暂停", tone: .neutral, systemImage: "pause.circle.fill")
                    Text("今日目标已暂停 · 随时按自己节奏恢复学习")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    Text("你的学习记录和连胜都会完整保留，准备好时随时恢复即可。")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    tactilePrimaryCTA(title: "恢复目标", symbolName: "play.fill", unitPalette: unitPalette) {
                        Task { await appState.setGoalPaused(false) }
                    }
                }
            } else {
                let primaryTask = plan.primaryTask
                let fraction = min(1, max(0, plan.completionFraction))
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        SemanticStatusBadgeView(
                            label: primaryTask?.badgeLabel ?? "\(planPillar.learningUnitLabel) · 今日重点",
                            tone: .accent(adaptiveAccent),
                            systemImage: planPillar.symbolName
                        )
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        Text("约 \(primaryTask?.estimatedMinutes ?? 4) 分钟")
                            .font(SharedTypography.footnote).monospacedDigit()
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        Text(primaryTask?.title ?? "继续你的 Agent 学习路径")
                            .font(.system(.title3, design: .rounded).weight(.bold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                        Text(primaryTask?.subtitle ?? planPillar.conciseSummary)
                            .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    dailyProgressBar(plan: plan, fraction: fraction, tint: adaptiveAccent)
                    tactilePrimaryCTA(title: "开始今日学习", symbolName: "arrow.right", unitPalette: unitPalette) {
                        handleTaskAction(primaryTask, fallbackPillar: planPillar, appState: appState)
                    }
                }
            }
        }
    }

    private func dailyProgressBar(plan: DailyLearningPlan, fraction: Double, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(plan.isDailyTargetMet ? "今日目标已达成" : "今日进度")
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(plan.isDailyTargetMet ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                Spacer()
                Text("\(plan.completedMinutesToday) / \(plan.targetMinutes) 分钟")
                    .font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(SharedDesignTokens.surfaceInset)
                    Capsule()
                        .fill(plan.isDailyTargetMet ? SharedDesignTokens.statusVerified : tint)
                        .frame(width: max(fraction > 0 ? 10 : 0, proxy.size.width * fraction))
                        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: fraction)
                }
            }
            .frame(height: 6)
        }
    }

    private func tactilePrimaryCTA(
        title: String,
        symbolName: String,
        unitPalette: PathUnitVisualPalette,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(title).font(.system(.headline, design: .rounded).weight(.bold))
                Image(systemName: symbolName).font(.system(.subheadline, design: .rounded).weight(.bold)).accessibilityHidden(true)
            }
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity, minHeight: 50)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .background { ZStack { shape.fill(unitPalette.lip).offset(y: 4); shape.fill(unitPalette.face) } }
            .padding(.bottom, 4).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
    }

    private func secondaryTasksSection(plan: DailyLearningPlan, appState: AppStateStore) -> some View {
        let tasks = Array(plan.secondaryTasks.prefix(2))
        let reviewAccent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let recommendedLab = PracticeLabKind.recommended(for: appState.activePillar)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            if !tasks.isEmpty {
                ForEach(tasks) { task in
                    let accent = task.kind == .weakPointRemediation
                        ? SharedDesignTokens.statusWarning
                        : PathUnitVisualPalette.palette(for: task.pillar).readableForeground(for: colorScheme)
                    secondaryRow(title: task.title, subtitle: task.subtitle, symbolName: taskSymbolName(for: task), accent: accent) {
                        handleTaskAction(task, fallbackPillar: task.pillar, appState: appState)
                    }
                }
            } else {
                secondaryRow(
                    title: "到期复习",
                    subtitle: plan.dueReviewCount > 0 ? "\(plan.dueReviewCount) 张闪卡待复习" : "当前暂无到期闪卡，可随时加练",
                    symbolName: "rectangle.stack.fill", accent: reviewAccent
                ) { appState.openFlashcardReview() }
                secondaryRow(
                    title: "薄弱点巩固",
                    subtitle: "推荐练习：\(recommendedLab.fullTitle)",
                    symbolName: "target", accent: SharedDesignTokens.statusWarning
                ) { appState.requestPracticeLab(recommendedLab.rawValue, pillar: appState.activePillar) }
            }
        }
    }

    private func secondaryRow(
        title: String, subtitle: String, symbolName: String, accent: Color, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: symbolName)
                    .font(.system(.headline, design: .rounded).weight(.semibold)).foregroundStyle(accent)
                    .frame(width: 32, height: 32)
                    .background { RoundedRectangle(cornerRadius: 8, style: .continuous).fill(accent.opacity(0.12)) }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(subtitle).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Image(systemName: "chevron.right").font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func taskSymbolName(for task: DailyPlanTask) -> String {
        switch task.kind {
        case .continueLesson: "book.fill"
        case .dueReview: "rectangle.stack.fill"
        case .weakPointRemediation: "target"
        case .unitMilestoneExam: "rosette"
        case .placementDiagnostic: "slider.horizontal.3"
        }
    }

    private func handleTaskAction(_ task: DailyPlanTask?, fallbackPillar: PillarID, appState: AppStateStore) {
        guard let task else {
            appState.selectPillar(fallbackPillar); appState.selectTab(.pathMap); return
        }
        switch task.kind {
        case .dueReview:
            appState.openFlashcardReview()
        case .placementDiagnostic:
            isDiagnosticPresented = true
        case .continueLesson, .weakPointRemediation:
            if let chapterID = task.chapterID,
               let chapter = appState.manifest?.worlds.flatMap(\.chapters).first(where: { $0.id == chapterID }) {
                appState.openChapterFromToday(chapter)
            } else if task.kind == .weakPointRemediation {
                appState.requestPracticeLab(PracticeLabKind.recommended(for: task.pillar).rawValue, pillar: task.pillar)
            } else {
                appState.selectPillar(task.pillar); appState.selectTab(.pathMap)
            }
        case .unitMilestoneExam:
            appState.selectPillar(task.pillar); appState.selectTab(.pathMap)
        }
    }
}
