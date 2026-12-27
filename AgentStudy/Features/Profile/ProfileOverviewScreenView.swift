import SwiftUI

/// `我的 / 成长档案` overview screen combining a calm growth summary header,
/// real 7-axis `MasteryRadarCardView`, 3-stage `StageMilestoneProgressCardView`,
/// personal knowledge & practice asset links, and zero-guilt learning settings.
public struct ProfileOverviewScreenView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let injectedAppState: AppStateStore?

    @State private var isDiagnosticPresented = false
    @State private var isPaceSheetPresented = false
    @State private var isCurriculumUpdatePresented = false
    @State private var isGoalPausedDraft = false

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
                    growthHeaderSection(summaries: summaries, appState: appState)
                    MasteryRadarCardView(
                        summaries: summaries,
                        attemptCount: appState.attemptRecords.count,
                        unlockedPillars: unlockedPillars,
                        activePillar: appState.activePillar
                    )
                    StageMilestoneProgressCardView(
                        summaries: summaries,
                        unlockedPillars: unlockedPillars,
                        skippedPillars: appState.skippedUnitPillars,
                        unitExamScores: appState.unitExamScores,
                        onSelectUnit: { pillar in
                            appState.selectPillar(pillar)
                            appState.setPath([], for: .pathMap)
                            appState.selectTab(.pathMap)
                        }
                    )
                    learningAssetsSection(appState: appState)
                    settingsAndToolsSection(appState: appState)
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
            if isGoalPausedDraft != newValue {
                isGoalPausedDraft = newValue
            }
        }
        .onChange(of: isGoalPausedDraft) { _, newValue in
            if newValue != appState.learnerProfile.isGoalPaused {
                Task { await appState.setGoalPaused(newValue) }
            }
        }
        .sheet(isPresented: $isDiagnosticPresented) {
            PandaPlacementOnboardingView(appState: appState, isFirstLaunchFlow: false)
        }
        .sheet(isPresented: $isPaceSheetPresented) {
            StudyPacePickerSheetView(appState: appState, showsDismissHeader: true)
        }
        .sheet(isPresented: $isCurriculumUpdatePresented) {
            CurriculumUpdateSheetView(activePillar: appState.activePillar)
        }
    }

    private func growthHeaderSection(
        summaries: [PillarMasterySummary],
        appState: AppStateStore
    ) -> some View {
        let totalChapters = max(1, appState.manifest?.totalChapters ?? 56)
        let completedChapters = appState.completedChapterIDs.count
        let averageMastery = summaries.isEmpty
            ? Double(completedChapters) / Double(totalChapters)
            : summaries.reduce(0.0) { $0 + $1.averageMasteryScore } / Double(summaries.count)
        let masteryPercent = Int((min(1, max(0, averageMastery)) * 100).rounded())
        let paceLabel = appState.learnerProfile.isGoalPaused ? "目标已暂停" : appState.learnerProfile.dailyPace.title
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            headerTitleBar(appState: appState, paceLabel: paceLabel)

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.compact12) {
                            compactStatCell(
                                value: "\(completedChapters)/\(totalChapters) 课",
                                label: "已完成课程",
                                symbol: "checkmark.circle.fill",
                                tint: accent
                            )
                            compactStatCell(
                                value: "\(appState.streakDays) 天",
                                label: "连续学习",
                                symbol: "flame.fill",
                                tint: PathUnitVisualPalette.streakForeground(for: colorScheme)
                            )
                            compactStatCell(
                                value: "\(masteryPercent)%",
                                label: "平均掌握度",
                                symbol: "chart.bar.fill",
                                tint: SharedDesignTokens.statusVerified
                            )
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                            compactStatRow(value: "\(completedChapters)/\(totalChapters) 课", label: "已完成课程", symbol: "checkmark.circle.fill", tint: accent)
                            compactStatRow(value: "\(appState.streakDays) 天", label: "连续学习", symbol: "flame.fill", tint: PathUnitVisualPalette.streakForeground(for: colorScheme))
                            compactStatRow(value: "\(masteryPercent)%", label: "平均掌握度", symbol: "chart.bar.fill", tint: SharedDesignTokens.statusVerified)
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

    private func headerTitleBar(appState: AppStateStore, paceLabel: String) -> some View {
        let titleStack = VStack(alignment: .leading, spacing: 2) {
            Text("成长档案")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            Text(appState.learnerProfile.experienceLevel.displayTitle)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }

        let pacePill = Button {
            isPaceSheetPresented = true
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: appState.learnerProfile.isGoalPaused ? "pause.circle.fill" : "clock.fill")
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(paceLabel)
                    .font(.system(.footnote, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { Capsule().fill(SharedDesignTokens.surfaceCard) }
            .overlay { Capsule().strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("每日学习节奏，当前 \(paceLabel)")
        .accessibilityHint("轻点调整每日学习时长或暂停今日目标")

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                titleStack
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                pacePill
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleStack
                pacePill
            }
        }
    }

    private func compactStatCell(
        value: String,
        label: String,
        symbol: String,
        tint: Color
    ) -> some View {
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

    private func compactStatRow(
        value: String,
        label: String,
        symbol: String,
        tint: Color
    ) -> some View {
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

    private func learningAssetsSection(appState: AppStateStore) -> some View {
        let passedExamUnits = PillarID.learningOrder.filter {
            appState.skippedUnitPillars.contains($0)
                || (appState.unitExamScores[$0] ?? 0) >= UnitExamMode.unitMastery.passingPercentage
        }.count
        let masteredFlashcards = appState.fsrsCardStates.values.filter {
            $0.repetitions > 0 && $0.intervalDays >= 3 && !$0.needsLessonReview
        }.count
        let notesSubtitle = "\(appState.personalNotes.count) 篇笔记 · \(appState.noteCollections.count) 个收藏夹"
        let practiceSubtitle = "已通过 \(passedExamUnits)/\(PillarID.learningOrder.count) 项单元测验 · 已熟练 \(masteredFlashcards) 张闪卡"

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            sectionTitle("学习资产与成果")
            capstoneProjectsCard(appState: appState)
            profileNavigationRow(
                title: "个人知识空间", subtitle: notesSubtitle, symbolName: "text.book.closed.fill",
                accent: PathUnitVisualPalette.palette(for: .llmFoundations).readableForeground(for: colorScheme)
            ) {
                appState.setPath([], for: .craftVault)
                appState.selectTab(.craftVault)
            }
            profileNavigationRow(
                title: "实战与能力检验", subtitle: practiceSubtitle, symbolName: "checkmark.shield.fill",
                accent: PathUnitVisualPalette.palette(for: .evalsErrorAnalysis).readableForeground(for: colorScheme)
            ) {
                appState.setPath([], for: .practiceLab)
                appState.selectTab(.practiceLab)
            }
        }
    }

    private func capstoneProjectsCard(appState: AppStateStore) -> some View {
        let totalProjects = max(1, CapstoneProjectCatalog.allProjects.count)
        let verifiedCount = appState.verifiedCapstoneCount
        let completedChecks = appState.totalCompletedCapstoneChecks
        let totalChecks = max(1, appState.totalCapstoneChecks)
        let ratio = min(1.0, max(0.0, Double(completedChecks) / Double(totalChecks)))
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let badgeTone: SemanticStatusTone = verifiedCount == totalProjects ? .verified : (completedChecks > 0 ? .accent(accent) : .neutral)
        let barTint = verifiedCount == totalProjects ? SharedDesignTokens.statusVerified : accent
        let badge = SemanticStatusBadgeView(
            label: "已达标 \(verifiedCount)/\(totalProjects)",
            tone: badgeTone,
            systemImage: verifiedCount == totalProjects ? "checkmark.seal.fill" : "checklist"
        )
        let titleCluster = HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "hammer.fill").font(.system(.headline, design: .rounded).weight(.semibold))
                .foregroundStyle(accent).accessibilityHidden(true)
            Text("实战项目").font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }

        return Button { appState.push(.buildProjectsHub, on: appState.selectedTab) } label: {
            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                            titleCluster; Spacer(minLength: SharedDesignTokens.Space.xs8); badge
                            Image(systemName: "chevron.right").font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { titleCluster; badge }
                    }
                    Text("已完成 \(completedChecks)/\(totalChecks) 项验收清单 · \(totalProjects) 个单元可交付 Agent 工程项目")
                        .font(SharedTypography.footnote).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                    ZStack(alignment: .leading) {
                        Capsule().fill(SharedDesignTokens.surfaceInset)
                        Rectangle().fill(barTint).scaleEffect(x: ratio, y: 1, anchor: .leading).clipShape(Capsule())
                    }
                    .frame(height: 6).animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: ratio)
                }
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("实战项目，已达标 \(verifiedCount)/\(totalProjects) 个项目，已完成 \(completedChecks)/\(totalChecks) 项验收清单")
        .accessibilityHint("轻点查看 \(totalProjects) 个单元的可交付 Agent 实战项目与验收标准")
    }

    private func settingsAndToolsSection(appState: AppStateStore) -> some View {
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let paceSubtitle = appState.learnerProfile.isGoalPaused
            ? "当前：目标已暂停（不中断连胜）"
            : "当前：每日 \(appState.learnerProfile.dailyPace.title) · \(appState.learnerProfile.dailyPace.subtitle)"
        let diagnosticSubtitle = appState.learnerProfile.hasCompletedOnboardingDiagnostic
            ? "已完成基础评估，可随时重新校准起点"
            : "用 30 秒评估当前基础并推荐学习起点"

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            sectionTitle("学习设置与工具")

            profileNavigationRow(
                title: "每日学习节奏",
                subtitle: paceSubtitle,
                symbolName: "clock.fill",
                accent: accent
            ) {
                isPaceSheetPresented = true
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

            profileNavigationRow(
                title: "重新进行水平诊断",
                subtitle: diagnosticSubtitle,
                symbolName: "slider.horizontal.3",
                accent: accent
            ) {
                isDiagnosticPresented = true
            }

            profileNavigationRow(
                title: "就业能力档案",
                subtitle: "能力维度自评、架构选型决策树与面试表达训练",
                symbolName: "briefcase.fill",
                accent: PathUnitVisualPalette.palette(for: .productionEngineering).readableForeground(for: colorScheme)
            ) {
                appState.push(.careerArena, on: appState.selectedTab)
            }

            profileNavigationRow(
                title: "小组件与灵动岛工坊",
                subtitle: "自定义桌面小组件、灵动岛与学习悬浮窗",
                symbolName: "sparkles.rectangle.stack.fill",
                accent: PathUnitVisualPalette.palette(for: .toolUseMcp).readableForeground(for: colorScheme)
            ) {
                appState.push(.customizationStudio, on: appState.selectedTab)
            }

            profileNavigationRow(
                title: "课程包版本",
                subtitle: "离线课程包基线信息与可选远端更新检查",
                symbolName: "shippingbox.fill",
                accent: PathUnitVisualPalette.palette(for: .planningMultiAgent).readableForeground(for: colorScheme)
            ) {
                isCurriculumUpdatePresented = true
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text)
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private func profileNavigationRow(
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
                    .frame(width: 32, height: 32)
                    .background {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(accent.opacity(colorScheme == .dark ? 0.12 : 0.08))
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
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
