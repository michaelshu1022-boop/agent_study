import SwiftUI

/// Streamlined `我的 / 成长档案` screen with 3 focused sections:
/// 1. Compact Learner Card (3 core stats + top-right Settings gear button)
/// 2. Seven-Axis Competency Radar (`MasteryRadarCardView`)
/// 3. Three sleek action rows (`实战项目清单` / `职业演武场` / `桌面小组件定制`)
public struct ProfileOverviewScreenView: View {
    private enum ToolSheet: String, Identifiable {
        case pace
        case diagnostic
        case curriculumUpdate
        var id: String { rawValue }
    }

    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let injectedAppState: AppStateStore?

    @State private var isSettingsSheetPresented = false
    @State private var activeToolSheet: ToolSheet?
    @State private var pendingToolSheet: ToolSheet?
    @State private var shouldPushStudioAfterSettings = false
    @State private var isGoalPausedDraft = false
    @AppStorage("agentstudy.liveActivityAutoStart") private var isLiveActivityAutoStartEnabled = true

    public init(appState: AppStateStore? = nil) {
        self.injectedAppState = appState
    }

    private var resolvedAppState: AppStateStore? {
        injectedAppState ?? environmentAppState
    }

    public var body: some View {
        if let appState = resolvedAppState {
            profileScaffold(appState: appState)
        } else {
            Color.clear
        }
    }

    private func profileScaffold(appState: AppStateStore) -> some View {
        let summaries = appState.pillarMasterySummaries
        let unlockedPillars = Set(PillarID.learningOrder.filter { appState.isPillarUnlocked($0) })

        return ArcSpaceFrameView(activePillar: appState.activePillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    compactLearnerSection(summaries: summaries, appState: appState)

                    MasteryRadarCardView(
                        summaries: summaries,
                        attemptCount: appState.attemptRecords.count,
                        unlockedPillars: unlockedPillars,
                        activePillar: appState.activePillar
                    )

                    compactActionRowsSection(appState: appState)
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
        .task {
            await appState.loadInitialDataIfNeeded()
        }
        .onAppear {
            isGoalPausedDraft = appState.learnerProfile.isGoalPaused
        }
        .onChange(of: appState.learnerProfile.isGoalPaused) { _, newValue in
            if isGoalPausedDraft != newValue { isGoalPausedDraft = newValue }
        }
        .onChange(of: isGoalPausedDraft) { _, newValue in
            if newValue != appState.learnerProfile.isGoalPaused {
                Task { await appState.setGoalPaused(newValue) }
            }
        }
        .sheet(isPresented: $isSettingsSheetPresented, onDismiss: {
            if let next = pendingToolSheet {
                pendingToolSheet = nil
                activeToolSheet = next
            } else if shouldPushStudioAfterSettings {
                shouldPushStudioAfterSettings = false
                appState.push(.customizationStudio, on: appState.selectedTab)
            }
        }) {
            profileSettingsSheet(appState: appState)
        }
        .sheet(item: $activeToolSheet) { sheet in
            switch sheet {
            case .pace:
                StudyPacePickerSheetView(appState: appState, showsDismissHeader: true)
            case .diagnostic:
                PandaPlacementOnboardingView(appState: appState, isFirstLaunchFlow: false)
            case .curriculumUpdate:
                CurriculumUpdateSheetView(activePillar: appState.activePillar)
            }
        }
    }

    // MARK: - Section 1: Compact Learner Card

    private func compactLearnerSection(summaries: [PillarMasterySummary], appState: AppStateStore) -> some View {
        let totalChapters = max(1, appState.manifest?.totalChapters ?? 56)
        let completedChapters = appState.completedChapterIDs.count
        let averageMastery = summaries.isEmpty
            ? Double(completedChapters) / Double(totalChapters)
            : summaries.reduce(0.0) { $0 + $1.averageMasteryScore } / Double(summaries.count)
        let masteryPercent = Int((min(1, max(0, averageMastery)) * 100).rounded())
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let gearShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("成长档案")
                        .font(SharedTypography.displayTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(appState.learnerProfile.experienceLevel.displayTitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Button {
                    isSettingsSheetPresented = true
                } label: {
                    Label("学习设置", systemImage: "gearshape")
                        .labelStyle(.iconOnly)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { gearShape.fill(SharedDesignTokens.surfaceCard) }
                        .overlay { gearShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("打开学习设置")
                .accessibilityHint("调整每日学习节奏、检查课程包更新或进入小组件工坊")
            }

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.compact12) {
                            statCell(
                                value: "\(appState.streakDays) 天",
                                label: "连胜天数",
                                symbol: "flame.fill",
                                tint: PathUnitVisualPalette.streakForeground(for: colorScheme)
                            )
                            statCell(
                                value: "\(completedChapters)/\(totalChapters)",
                                label: "已完成课程",
                                symbol: "checkmark.circle.fill",
                                tint: accent
                            )
                            statCell(
                                value: "\(masteryPercent)%",
                                label: "掌握度",
                                symbol: "chart.bar.fill",
                                tint: SharedDesignTokens.statusVerified
                            )
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                            statRow(value: "\(appState.streakDays) 天", label: "连胜天数", symbol: "flame.fill", tint: PathUnitVisualPalette.streakForeground(for: colorScheme))
                            statRow(value: "\(completedChapters)/\(totalChapters)", label: "已完成课程", symbol: "checkmark.circle.fill", tint: accent)
                            statRow(value: "\(masteryPercent)%", label: "掌握度", symbol: "chart.bar.fill", tint: SharedDesignTokens.statusVerified)
                        }
                    }

                    ZStack(alignment: .leading) {
                        Capsule().fill(SharedDesignTokens.surfaceInset)
                        Rectangle()
                            .fill(accent)
                            .scaleEffect(x: min(1, max(0, averageMastery)), y: 1, anchor: .leading)
                            .clipShape(Capsule())
                    }
                    .frame(height: 6)
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: averageMastery)
                }
            }
        }
    }

    // MARK: - Section 3: Compact Action Rows (3 sleek rows)

    private func compactActionRowsSection(appState: AppStateStore) -> some View {
        let totalProjects = max(1, CapstoneProjectCatalog.allProjects.count)
        let verifiedCount = appState.verifiedCapstoneCount
        let completedChecks = appState.totalCompletedCapstoneChecks
        let totalChecks = max(1, appState.totalCapstoneChecks)
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            profileActionRow(
                title: "实战项目清单（\(totalProjects) 个）",
                subtitle: "已达标 \(verifiedCount)/\(totalProjects) · 验收清单 \(completedChecks)/\(totalChecks)",
                symbolName: "hammer.fill",
                accent: accent
            ) {
                appState.push(.buildProjectsHub, on: appState.selectedTab)
            }

            profileActionRow(
                title: "职业演武场",
                subtitle: "能力维度自评 · 架构选型决策树 · 面试演练",
                symbolName: "briefcase.fill",
                accent: PathUnitVisualPalette.palette(for: .productionEngineering).readableForeground(for: colorScheme)
            ) {
                appState.push(.careerArena, on: appState.selectedTab)
            }

            profileActionRow(
                title: "桌面小组件定制",
                subtitle: "桌面与锁屏小组件 · 灵动岛与悬浮学习胶囊",
                symbolName: "sparkles.rectangle.stack.fill",
                accent: PathUnitVisualPalette.palette(for: .toolUseMcp).readableForeground(for: colorScheme)
            ) {
                appState.push(.customizationStudio, on: appState.selectedTab)
            }
        }
    }

    // MARK: - Lightweight Settings Sheet

    private func profileSettingsSheet(appState: AppStateStore) -> some View {
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let isSoundEnabled = SoundEffectEngine.shared.isEnabled
        let paceSubtitle = appState.learnerProfile.isGoalPaused
            ? "当前：目标已暂停（不中断连胜）"
            : "当前：每日 \(appState.learnerProfile.dailyPace.title) · \(appState.learnerProfile.dailyPace.subtitle)"

        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    profileActionRow(
                        title: "每日学习节奏",
                        subtitle: paceSubtitle,
                        symbolName: "clock.fill",
                        accent: accent
                    ) {
                        pendingToolSheet = .pace
                        isSettingsSheetPresented = false
                    }

                    CraftSurfaceCardView(isInset: true) {
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            Toggle(isOn: $isGoalPausedDraft) {
                                Text("暂停今日目标（不中断连胜）")
                                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .tint(accent)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)

                            Text(
                                isGoalPausedDraft
                                    ? "今日目标已暂停，随时可以恢复，当前连胜记录会完整保留。"
                                    : "日程忙碌时可先暂停目标，按自己的节奏学习，不会扣分或清零进度。"
                            )
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        }
                    }

                    CraftSurfaceCardView(isInset: true) {
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                            settingsToggleRow(
                                title: "学习音效",
                                subtitle: "答题、翻卡与通关清脆音效，自动遵循静音开关",
                                symbolName: "speaker.wave.2.fill",
                                accent: accent,
                                isOn: Binding(
                                    get: { isSoundEnabled },
                                    set: { enabled in
                                        SoundEffectEngine.shared.setEnabled(enabled)
                                        if enabled {
                                            SoundEffectEngine.shared.play(.answerCorrect)
                                        }
                                    }
                                )
                            )

                            Divider()
                                .overlay(SharedDesignTokens.borderHairline)

                            settingsToggleRow(
                                title: "灵动岛自动联动",
                                subtitle: "微课学习时自动同步灵动岛与锁屏实时进度",
                                symbolName: "platter.filled.top.iphone",
                                accent: PathUnitVisualPalette.palette(for: .toolUseMcp).readableForeground(for: colorScheme),
                                isOn: $isLiveActivityAutoStartEnabled
                            )
                        }
                    }

                    profileActionRow(
                        title: "课程包更新检查",
                        subtitle: "查看离线课程包基线版本与可选远端更新",
                        symbolName: "shippingbox.fill",
                        accent: PathUnitVisualPalette.palette(for: .planningMultiAgent).readableForeground(for: colorScheme)
                    ) {
                        pendingToolSheet = .curriculumUpdate
                        isSettingsSheetPresented = false
                    }

                    profileActionRow(
                        title: "重新进行水平诊断",
                        subtitle: appState.learnerProfile.hasCompletedOnboardingDiagnostic
                            ? "已完成基础评估，可随时重新校准学习起点"
                            : "用 30 秒评估当前基础并推荐合适起点",
                        symbolName: "slider.horizontal.3",
                        accent: accent
                    ) {
                        pendingToolSheet = .diagnostic
                        isSettingsSheetPresented = false
                    }

                    profileActionRow(
                        title: "桌面小组件工坊",
                        subtitle: "自定义桌面小组件、灵动岛与学习悬浮窗",
                        symbolName: "sparkles.rectangle.stack.fill",
                        accent: PathUnitVisualPalette.palette(for: .toolUseMcp).readableForeground(for: colorScheme)
                    ) {
                        shouldPushStudioAfterSettings = true
                        isSettingsSheetPresented = false
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("学习设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { isSettingsSheetPresented = false }
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func settingsToggleRow(
        title: String,
        subtitle: String,
        symbolName: String,
        accent: Color,
        isOn: Binding<Bool>
    ) -> some View {
        Toggle(isOn: isOn) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: symbolName)
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 34, height: 34)
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(accent.opacity(colorScheme == .dark ? 0.14 : 0.09))
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(accent)
        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
    }

    // MARK: - Reusable Primitives

    private func statCell(value: String, label: String, symbol: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: symbol)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(tint)
                    .accessibilityHidden(true)
                Text(value)
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)
            }
            Text(label)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label)，\(value)")
    }

    private func statRow(value: String, label: String, symbol: String, tint: Color) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: symbol)
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(label)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Text(value)
                .font(.system(.subheadline, design: .rounded).weight(.bold))
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label)，\(value)")
    }

    private func profileActionRow(
        title: String,
        subtitle: String,
        symbolName: String,
        accent: Color,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: symbolName)
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                    .foregroundStyle(accent)
                    .frame(width: 34, height: 34)
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(accent.opacity(colorScheme == .dark ? 0.14 : 0.09))
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }
}
