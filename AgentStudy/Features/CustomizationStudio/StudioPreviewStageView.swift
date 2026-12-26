import SwiftUI

/// Centered WYSIWYG live preview stage inside the Customization Studio.
/// Shows contextual size/state pills strictly for the active top-level mode and embeds a compact
/// `LottieMotionView` preview chip so learners verify motion and palette without leaving the stage.
public struct StudioPreviewStageView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pillNamespace

    private let store: CustomizationStudioStore
    private let onOpenCapsuleDestination: @MainActor () -> Void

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

    public var body: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                stageTopHeader
                stageSubModePills
                liveStageCanvas
                motionPreviewStrip
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.selectedStageMode)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.selectedIslandState)
    }

    private var stageTopHeader: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(store.selectedStageMode.displayTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            SemanticStatusBadgeView(
                label: store.effectivePillar.shortTitle,
                tone: .accent(palette.accent),
                systemImage: store.effectivePillar.symbolName
            )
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
                    flashcard: store.activePreviewFlashcard,
                    isFlipped: store.previewCardFlipped,
                    onToggleFlip: { store.togglePreviewFlashcardFlip() }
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
        .frame(maxWidth: .infinity, minHeight: 224)
        .background {
            let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
            ZStack {
                shape.fill(SharedDesignTokens.surfaceInset)
                shape.fill(palette.bezelGradient.opacity(0.14))
            }
        }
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
                Text("交互动效预览")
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
        case .widgetLarge: "大号"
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
