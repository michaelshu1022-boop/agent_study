import SwiftUI

/// Centered WYSIWYG live preview stage inside the 10-Mood Panda Streak Studio.
/// Shows contextual size/state pills strictly for the active top-level mode, a scrollable
/// 10-Mood Panda Selector Strip + auto-follow toggle in Widget mode, and a compact
/// `LottieMotionView` preview strip without cluttering the stage.
public struct StudioPreviewStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pillNamespace

    private let store: CustomizationStudioStore
    private let onOpenCapsuleDestination: @MainActor () -> Void

    private struct MoodCategoryGroup: Identifiable {
        let id: String
        let title: String
        let moods: [PandaStreakMood]
    }

    public init(
        store: CustomizationStudioStore,
        onOpenCapsuleDestination: @escaping @MainActor () -> Void = {}
    ) {
        self.store = store
        self.onOpenCapsuleDestination = onOpenCapsuleDestination
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: store.effectiveThemeKey)
    }

    private var activeMoodTheme: PandaStreakTheme {
        PandaStreakVisualPalette.theme(for: store.activePreviewMood)
    }

    private var moodGroups: [MoodCategoryGroup] {
        let all = PandaStreakMood.allCases
        return [
            MoodCategoryGroup(
                id: "active-milestone",
                title: "连胜里程碑",
                moods: all.filter { $0.category == .activeMilestone }
            ),
            MoodCategoryGroup(
                id: "urgency-shield",
                title: "提醒与护盾",
                moods: all.filter { $0.category == .urgencyAndShield }
            ),
            MoodCategoryGroup(
                id: "broken",
                title: "中断重燃",
                moods: all.filter { $0.category == .broken }
            ),
            MoodCategoryGroup(
                id: "inactive",
                title: "失联表情",
                moods: all.filter { $0.category == .inactive }
            )
        ]
    }

    public var body: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                stageTopHeader
                stageSubModePills
                liveStageCanvas
                if store.topLevelMode == .widget {
                    pandaMoodControlPanel
                }
                motionPreviewStrip
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.selectedStageMode)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.selectedIslandState)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.activePreviewMood)
    }

    private var stageTopHeader: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(store.selectedStageMode.displayTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            if store.topLevelMode == .widget {
                SemanticStatusBadgeView(
                    label: store.activePreviewMood.displayName,
                    tone: .accent(activeMoodTheme.topColor),
                    systemImage: store.activePreviewMood.symbolName
                )
            } else {
                SemanticStatusBadgeView(
                    label: store.effectivePillar.shortTitle,
                    tone: .accent(palette.accent),
                    systemImage: store.effectivePillar.symbolName
                )
            }
        }
    }

    @ViewBuilder
    private var stageSubModePills: some View {
        switch store.topLevelMode {
        case .widget:
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(CustomizationStudioStore.widgetStageModes) { mode in
                    stagePillButton(
                        title: shortWidgetTitle(for: mode),
                        accessibilityTitle: "预览\(mode.displayTitle)",
                        isSelected: store.selectedStageMode == mode
                    ) {
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                            store.selectStageMode(mode)
                        }
                    }
                }
            }
        case .dynamicIsland:
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(DynamicIslandPreviewState.allCases) { state in
                    stagePillButton(
                        title: state.displayTitle,
                        accessibilityTitle: "预览灵动岛\(state.displayTitle)",
                        isSelected: store.selectedIslandState == state
                    ) {
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                            store.selectIslandState(state)
                        }
                    }
                }
            }
        case .floatingCapsule:
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text("在 iPad 上随时悬浮显示当前学习进度")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Button {
                    if store.activeCapsuleSession == nil {
                        store.startSampleCapsuleSession()
                    } else {
                        store.dismissCapsuleSession()
                    }
                } label: {
                    Text(store.activeCapsuleSession == nil ? "实时预览" : "关闭预览")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .fill(SharedDesignTokens.surfaceInset)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .strokeBorder(palette.accent.opacity(0.45), lineWidth: 1)
                        )
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private var liveStageCanvas: some View {
        Group {
            switch store.topLevelMode {
            case .widget:
                StudioWidgetPreviewCards(
                    stageMode: store.selectedStageMode,
                    snapshot: store.previewSnapshot,
                    mood: store.activePreviewMood,
                    streakDays: store.previewStreakDays,
                    missedDays: store.previewMissedDays,
                    previousStreak: store.previewPreviousStreak,
                    isAutoFollow: store.isAutoFollowMood,
                    motionAsset: store.selectedMotionAsset,
                    motionReplayTick: store.motionReplayTick,
                    moodPulseTick: store.moodPulseTick,
                    onCycleMood: {
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                            store.cyclePreviewMood()
                        }
                    }
                )
            case .dynamicIsland:
                StudioDynamicIslandPreviewView(
                    islandState: store.selectedIslandState,
                    session: store.previewCapsuleSession,
                    showTimer: store.draftPreference.showTimerInIsland,
                    themeKey: store.effectiveThemeKey,
                    onSelectWorkflow: { store.selectWorkflow($0) }
                )
            case .floatingCapsule:
                FloatingStudyCapsuleView(
                    session: store.previewCapsuleSession,
                    onAdvanceStep: { store.advanceCapsuleStep() },
                    onTogglePause: { store.toggleCapsulePause() },
                    onOpenDestination: onOpenCapsuleDestination,
                    onDismiss: { store.dismissCapsuleSession() }
                )
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, minHeight: 212)
        .background {
            let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                if store.topLevelMode == .widget {
                    shape.fill(activeMoodTheme.glowColor.opacity(0.14))
                } else {
                    shape.fill(palette.bezelGradient.opacity(0.14))
                }
            }
        }
    }

    private var pandaMoodControlPanel: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("10 种连胜熊猫表情")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text(store.isAutoFollowMood ? "当前按你的真实学习状态自动切换" : "已固定试看表情，同步后将展示在桌面")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(2)
                        .minimumScaleFactor(0.85)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                autoFollowTogglePill
            }

            moodSelectorStrip
        }
    }

    private var autoFollowTogglePill: some View {
        let isAuto = store.isAutoFollowMood
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.toggleAutoFollowMood(!isAuto)
            }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isAuto ? "checkmark.circle.fill" : "circle")
                    .font(SharedTypography.footnote.weight(.bold))
                    .foregroundStyle(isAuto ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text("自动跟随真实状态")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isAuto ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background(
                Capsule()
                    .fill(isAuto ? SharedDesignTokens.surfaceCard : SharedDesignTokens.surfaceInset)
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        isAuto ? SharedDesignTokens.statusVerified.opacity(0.65) : SharedDesignTokens.borderHairline,
                        lineWidth: isAuto ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isAuto ? "自动跟随真实状态：已开启" : "自动跟随真实状态：已关闭")
        .accessibilityHint("开启后桌面小组件将按每日学习与连胜状态自动演化")
    }

    private var moodSelectorStrip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(moodGroups) { group in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(group.title)
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(SharedDesignTokens.surfaceInset))

                            HStack(spacing: SharedDesignTokens.Space.xs8) {
                                ForEach(group.moods) { mood in
                                    moodChipButton(for: mood)
                                }
                            }
                        }
                    }
                }
                .padding(.vertical, 2)
            }
            .onChange(of: store.activePreviewMood) { _, newMood in
                withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                    proxy.scrollTo(newMood, anchor: .center)
                }
            }
        }
    }

    private func moodChipButton(for mood: PandaStreakMood) -> some View {
        let isSelected = store.activePreviewMood == mood
        let chipTheme = PandaStreakVisualPalette.theme(for: mood)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.selectPreviewMood(mood)
            }
        } label: {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: chipTheme.gradientColors,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 54, height: 54)

                    Image(mood.assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 46, height: 46)
                        .accessibilityHidden(true)
                }
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(
                            isSelected ? chipTheme.badgeTint : Color.clear,
                            lineWidth: isSelected ? 2.5 : 0
                        )
                )
                .scaleEffect(isSelected ? 1.04 : 1.0)

                Text(mood.shortBadgeLabel)
                    .font(.caption2.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }
            .frame(minWidth: 66, minHeight: 82)
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .fill(isSelected ? SharedDesignTokens.surfaceCard : SharedDesignTokens.surfaceInset.opacity(0.65))
            )
            .overlay(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .strokeBorder(
                        isSelected ? chipTheme.topColor.opacity(0.65) : SharedDesignTokens.borderHairline,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(TactilePressButtonStyle())
        .id(mood)
        .accessibilityLabel("预览熊猫表情：\(mood.displayName)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var motionPreviewStrip: some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            LottieMotionView(
                asset: store.selectedMotionAsset,
                themeKey: store.effectiveThemeKey,
                playbackTrigger: store.motionReplayTick,
                size: 44,
                accessibilityLabel: "动效预览：\(store.selectedMotionAsset.displayTitle)"
            )

            VStack(alignment: .leading, spacing: 2) {
                Text("配套氛围动效")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Text(store.selectedMotionAsset.displayTitle)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }

            Spacer(minLength: SharedDesignTokens.Space.xs8)

            Button {
                cycleMotionAsset()
            } label: {
                Label("切换", systemImage: "arrow.triangle.2.circlepath")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("切换下一个动效")

            Button {
                store.triggerMotionPreview()
            } label: {
                Image(systemName: "play.fill")
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(palette.accent)
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("重播当前动效")
        }
    }

    private func stagePillButton(
        title: String,
        accessibilityTitle: String,
        isSelected: Bool,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background {
                    if isSelected {
                        let selectedShape = RoundedRectangle(
                            cornerRadius: SharedDesignTokens.Radius.inset,
                            style: .continuous
                        )
                        let pill = selectedShape
                            .fill(SharedDesignTokens.surfaceCard)
                            .overlay(selectedShape.strokeBorder(palette.accent.opacity(0.5), lineWidth: 1))
                        if reduceMotion {
                            pill
                        } else {
                            pill.matchedGeometryEffect(id: "studioStageSubPill", in: pillNamespace)
                        }
                    } else {
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    }
                }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(accessibilityTitle)
    }

    private func shortWidgetTitle(for mode: StudioPreviewStageMode) -> String {
        switch mode {
        case .widgetSmall: "小号"
        case .widgetMedium: "中号"
        case .widgetLarge: "中号"
        case .lockScreen: "锁屏"
        case .dynamicIsland: "灵动岛"
        case .padFloatingCapsule: "悬浮窗"
        }
    }

    private func cycleMotionAsset() {
        let all = LottieMotionAsset.allCases
        guard let currentIndex = all.firstIndex(of: store.selectedMotionAsset) else {
            store.triggerMotionPreview()
            return
        }
        let nextIndex = (currentIndex + 1) % all.count
        store.selectMotionAsset(all[nextIndex])
    }
}
