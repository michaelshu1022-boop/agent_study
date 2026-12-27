import SwiftUI

/// `我的` overview screen combining real `SkillMasteryState`-driven 9-unit mastery bars,
/// inline daily pace & pause settings, diagnostic re-entry, and clean links to Career & Widgets.
public struct ProfileOverviewScreenView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let injectedAppState: AppStateStore?

    @State private var isDiagnosticPresented = false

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

        return ArcSpaceFrameView(activePillar: appState.activePillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    headerRow(appState: appState)
                    overallProgressCard(summaries: summaries, appState: appState)
                    unitMasterySection(summaries: summaries, appState: appState)
                    TodayPacePickerCardView(appState: appState, showsDismissHeader: false)
                    quickLinksSection(appState: appState)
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
        .sheet(isPresented: $isDiagnosticPresented) {
            PlacementDiagnosticSheetView(appState: appState)
        }
    }

    private func headerRow(appState: AppStateStore) -> some View {
        let titleView = Text("我的")
            .font(SharedTypography.displayTitle)
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)

        let levelBadge = SemanticStatusBadgeView(
            label: appState.learnerProfile.experienceLevel.displayTitle,
            tone: .neutral,
            systemImage: "person.crop.circle.fill"
        )

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                titleView
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                levelBadge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleView
                levelBadge
            }
        }
    }

    private func overallProgressCard(
        summaries: [PillarMasterySummary],
        appState: AppStateStore
    ) -> some View {
        let totalChapters = max(1, appState.manifest?.totalChapters ?? 63)
        let completedChapters = appState.completedChapterIDs.count
        let averageMastery = summaries.isEmpty
            ? Double(completedChapters) / Double(totalChapters)
            : summaries.reduce(0.0) { $0 + $1.averageMasteryScore } / Double(summaries.count)
        let masteryPercent = Int(round(min(1, max(0, averageMastery)) * 100))
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar)
            .readableForeground(for: colorScheme)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("整体掌握度")
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary)

                        Text("\(masteryPercent)%")
                            .font(.system(.largeTitle, design: .rounded).weight(.bold))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }

                    Spacer()

                    SemanticStatusBadgeView(
                        label: "连胜 \(appState.streakDays) 天",
                        tone: .accent(PathUnitVisualPalette.streakForeground(for: colorScheme)),
                        systemImage: "flame.fill"
                    )
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(SharedDesignTokens.surfaceInset)
                        Capsule()
                            .fill(accent)
                            .frame(width: max(averageMastery > 0 ? 10 : 0, proxy.size.width * min(1, max(0, averageMastery))))
                            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: averageMastery)
                    }
                }
                .frame(height: 8)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.sm16) {
                        compactMetricLabel("已完成 \(completedChapters)/\(totalChapters) 课", systemImage: "checkmark.circle.fill")
                        compactMetricLabel("已掌握 \(appState.masteredCardNumbers.count) 张知识卡", systemImage: "bookmark.fill")
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        compactMetricLabel("已完成 \(completedChapters)/\(totalChapters) 课", systemImage: "checkmark.circle.fill")
                        compactMetricLabel("已掌握 \(appState.masteredCardNumbers.count) 张知识卡", systemImage: "bookmark.fill")
                    }
                }
            }
        }
    }

    private func compactMetricLabel(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(SharedTypography.footnote)
            .monospacedDigit()
            .foregroundStyle(SharedDesignTokens.inkSecondary)
    }

    private func unitMasterySection(
        summaries: [PillarMasterySummary],
        appState: AppStateStore
    ) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("9 个单元掌握进度")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .accessibilityAddTraits(.isHeader)

                VStack(spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(summaries) { summary in
                        unitMasteryRow(summary: summary, appState: appState)
                    }
                }
            }
        }
    }

    private func unitMasteryRow(
        summary: PillarMasterySummary,
        appState: AppStateStore
    ) -> some View {
        let accent = PathUnitVisualPalette.palette(for: summary.pillar)
            .readableForeground(for: colorScheme)
        let scoreFraction = min(1, max(0, summary.averageMasteryScore))
        let unitOrdinal = summary.pillar.learningOrderIndex + 1
        let examScore = appState.unitExamScores[summary.pillar]
        let statusMetric: String = if summary.isSkipped {
            "已跳级 · \(summary.masteryPercentage)%"
        } else if summary.examPassed, let examScore {
            "测验 \(examScore)% · \(summary.completedLessons)/\(summary.totalLessons) 课"
        } else {
            "\(summary.completedLessons)/\(summary.totalLessons) 课 · \(summary.masteryPercentage)%"
        }

        return Button {
            appState.selectPillar(summary.pillar)
            appState.selectTab(.pathMap)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: summary.pillar.symbolName)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(accent)
                        .frame(width: 18)
                        .accessibilityHidden(true)

                    Text("\(unitOrdinal). \(summary.pillar.shortTitle)")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(1)

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    Text(statusMetric)
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(
                            (summary.isSkipped || summary.examPassed)
                                ? SharedDesignTokens.statusVerified
                                : SharedDesignTokens.inkSecondary
                        )
                }

                GeometryReader { proxy in
                    ZStack(alignment: .leading) {
                        Capsule().fill(SharedDesignTokens.surfaceInset)
                        Capsule()
                            .fill(accent)
                            .frame(width: max(scoreFraction > 0 ? 8 : 0, proxy.size.width * scoreFraction))
                            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: scoreFraction)
                    }
                }
                .frame(height: 6)
            }
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.99))
        .accessibilityLabel(
            "\(summary.pillar.learningUnitLabel)，\(summary.pillar.shortTitle)，\(statusMetric)"
        )
        .accessibilityHint("轻点前往该单元继续学习")
    }

    private func quickLinksSection(appState: AppStateStore) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("更多工具")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            profileNavigationRow(
                title: "重新进行水平诊断",
                subtitle: "用 30 秒重新评估当前基础并更新推荐起点",
                symbolName: "slider.horizontal.3",
                accent: PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
            ) {
                isDiagnosticPresented = true
            }

            profileNavigationRow(
                title: "面试备考",
                subtitle: "能力维度自评、架构选型决策树与面试表达训练",
                symbolName: "briefcase.fill",
                accent: PathUnitVisualPalette.palette(for: .careerInterviewArena).readableForeground(for: colorScheme)
            ) {
                appState.push(.careerArena, on: appState.selectedTab)
            }

            profileNavigationRow(
                title: "小组件设置",
                subtitle: "自定义桌面小组件、灵动岛与学习悬浮窗",
                symbolName: "sparkles.rectangle.stack.fill",
                accent: PathUnitVisualPalette.palette(for: .skills).readableForeground(for: colorScheme)
            ) {
                appState.push(.customizationStudio, on: appState.selectedTab)
            }
        }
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
                            .fill(accent.opacity(0.12))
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
