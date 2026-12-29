import SwiftUI

/// Centered WYSIWYG live preview stage inside the 10-Mood Panda Streak Studio.
/// Showcases the full-bleed widget stage at top + crisp 10 circular velvety-matte
/// Panda mood selector badges (`5 × 2` grid) below with spring & breathing motion.
public struct StudioPreviewStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var pillNamespace

    private let store: CustomizationStudioStore
    private let onOpenCapsuleDestination: @MainActor () -> Void

    private static let moodGridColumns: [GridItem] = [
        GridItem(.adaptive(minimum: 58), spacing: 8)
    ]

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

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    stageTopHeader
                    stageSubModePills
                    liveStageCanvas
                }
            }

            if store.topLevelMode == .widget {
                pandaCircularMoodGridCard
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.selectedStageMode)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.selectedIslandState)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.activePreviewMood)
    }

    private var stageTopHeader: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(store.topLevelMode == .widget ? "桌面小组件" : store.selectedStageMode.displayTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            if store.topLevelMode == .widget {
                SemanticStatusBadgeView(
                    label: store.activePreviewMood.displayName,
                    tone: .accent(colorScheme == .dark ? activeMoodTheme.glowColor : activeMoodTheme.topColor),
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
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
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

                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text(store.activeCapsuleSession == nil ? "在真实灵动岛体验实时学习进度" : "灵动岛预览运行中，可随时关闭")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    livePreviewToggleButton(
                        startTitle: "启动灵动岛预览",
                        stopTitle: "关闭灵动岛预览"
                    )
                }
            }
        case .floatingCapsule:
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text("在 iPad 上随时悬浮显示当前学习进度")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                livePreviewToggleButton(
                    startTitle: "实时预览",
                    stopTitle: "关闭预览"
                )
            }
        }
    }

    private func livePreviewToggleButton(startTitle: String, stopTitle: String) -> some View {
        Button {
            if store.activeCapsuleSession == nil {
                store.startSampleCapsuleSession()
            } else {
                store.dismissCapsuleSession()
            }
        } label: {
            Text(store.activeCapsuleSession == nil ? startTitle : stopTitle)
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
        .padding(.vertical, SharedDesignTokens.Space.sm16)
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, minHeight: 204)
        .background {
            let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                if store.topLevelMode == .widget {
                    shape.fill(activeMoodTheme.glowColor.opacity(0.11))
                } else {
                    shape.fill(palette.bezelGradient.opacity(0.12))
                }
            }
        }
    }

    private var pandaCircularMoodGridCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("今日心情状态")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text(moodGridSubtitle)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.82)
                    }

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    autoFollowTogglePill
                }

                LazyVGrid(columns: Self.moodGridColumns, spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(PandaStreakMood.allCases) { mood in
                        circularMoodBadgeButton(for: mood)
                    }
                }
                .padding(.top, 2)
            }
        }
    }

    private var autoFollowTogglePill: some View {
        let isAuto = store.isAutoFollowMood
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.toggleAutoFollowMood(!isAuto)
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: isAuto ? "checkmark.circle.fill" : "circle")
                    .font(SharedTypography.footnote.weight(.bold))
                    .foregroundStyle(isAuto ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text("自动跟随")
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

    private func circularMoodBadgeButton(for mood: PandaStreakMood) -> some View {
        let isSelected = store.activePreviewMood == mood
        let chipTheme = PandaStreakVisualPalette.theme(for: mood)

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.selectPreviewMood(mood)
            }
        } label: {
            VStack(spacing: 5) {
                ZStack {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: isSelected
                                    ? [chipTheme.topColor.opacity(0.28), chipTheme.glowColor.opacity(0.22)]
                                    : [chipTheme.glowColor.opacity(0.16), chipTheme.topColor.opacity(0.08)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 50, height: 50)

                    Image(mood.assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 42, height: 42)
                        .accessibilityHidden(true)
                }
                .overlay(
                    Circle()
                        .strokeBorder(
                            isSelected ? chipTheme.topColor : SharedDesignTokens.borderHairline.opacity(0.65),
                            lineWidth: isSelected ? 2.5 : 1
                        )
                )
                .shadow(
                    color: isSelected ? chipTheme.topColor.opacity(0.28) : .clear,
                    radius: 6,
                    y: 2
                )
                .scaleEffect(isSelected ? 1.05 : 1.0)

                Text(mood.shortBadgeLabel)
                    .font(.system(size: 11, weight: isSelected ? .bold : .medium, design: .rounded))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.72)
            }
            .frame(maxWidth: .infinity, minHeight: 74)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("预览熊猫表情：\(mood.displayName)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var moodGridSubtitle: String {
        if store.isAutoFollowMood {
            return store.selectedPreviewMood == store.resolvedAutoMood
                ? "自动跟随你的真实学习连胜"
                : "正在试看「\(store.activePreviewMood.displayName)」，桌面仍自动跟随"
        }
        return "已固定试看，轻点底部同步到桌面"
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
}
