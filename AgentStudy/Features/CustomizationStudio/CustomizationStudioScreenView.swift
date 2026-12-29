import SwiftUI

/// Single-Focus 10-Mood Panda Streak Widget & Dynamic Island Studio (`组件工坊`).
/// 4-step hierarchy:
/// 1. Compact 3-segment mode switcher (`小组件` / `灵动岛` / `悬浮窗`)
/// 2. Live WYSIWYG preview stage (`StudioPreviewStageView`: full-bleed widget card + 10 circular velvety-matte Panda mood badges)
/// 3. Focus picker (`连胜熊猫` / `继续学习` / `快速复习`) + 1 secondary `"高级设置"` sheet trigger
/// 4. Sticky `.adaptiveBottomActionBar` with one Primary CTA (`"同步到小组件"`).
public struct CustomizationStudioScreenView: View {
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var modeSegmentNamespace

    private let appState: AppStateStore
    @State private var store: CustomizationStudioStore

    @MainActor
    public init(appState: AppStateStore, studioStore: CustomizationStudioStore? = nil) {
        self.appState = appState
        self._store = State(initialValue: studioStore ?? CustomizationStudioStore(appState: appState))
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: store.effectiveThemeKey)
    }

    private var onTerracottaInk: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    public var body: some View {
        @Bindable var bindableStore = store

        ArcSpaceFrameView(activePillar: store.effectivePillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    compactModeSwitcher
                    StudioPreviewStageView(
                        store: store,
                        onOpenCapsuleDestination: {
                            appState.selectTab(.pathMap)
                        }
                    )
                    firstPrinciplesFocusCard
                }
                .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
            }
            .scrollIndicators(.hidden)
            .adaptiveBottomActionBar { primarySyncActionBar }
        }
        .navigationTitle("组件工坊")
        .navigationBarTitleDisplayMode(.inline)
        .appSensoryFeedback(.selection, trigger: store.selectionFeedbackTick)
        .appSensoryFeedback(.success, trigger: store.syncFeedbackTick)
        .task {
            await appState.loadInitialDataIfNeeded()
        }
        .onDisappear {
            store.dismissStudioPreviewSessionIfNeeded()
        }
        .sheet(isPresented: $bindableStore.isAdvancedSheetPresented) {
            StudioAdvancedConfigSheetView(store: store)
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
    }

    private var compactModeSwitcher: some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(CustomizationStudioStore.TopLevelStudioMode.allCases) { mode in
                let isSelected = store.topLevelMode == mode
                Button {
                    withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                        store.selectTopLevelMode(mode)
                    }
                } label: {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: mode.symbolName)
                            .font(SharedTypography.footnote)
                            .accessibilityHidden(true)
                        Text(mode.displayTitle)
                            .font(SharedTypography.subheadline.weight(.semibold))
                    }
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background {
                        if isSelected {
                            let pillShape = RoundedRectangle(
                                cornerRadius: SharedDesignTokens.Radius.inset,
                                style: .continuous
                            )
                            let pill = pillShape
                                .fill(SharedDesignTokens.surfaceCard)
                                .overlay(pillShape.strokeBorder(palette.accent.opacity(0.45), lineWidth: 1))
                            if reduceMotion {
                                pill
                            } else {
                                pill.matchedGeometryEffect(id: "studioTopModeSegment", in: modeSegmentNamespace)
                            }
                        }
                    }
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("切换预览模式：\(mode.displayTitle)")
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
                .strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        )
    }

    private var firstPrinciplesFocusCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .firstTextBaseline) {
                    Text("小组件默认模式")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text(store.isAutoFollowMood ? "自动跟随" : store.activePreviewMood.shortBadgeLabel)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }

                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(WidgetStudySnapshot.FocusActionMode.allCases) { mode in
                        focusOptionButton(for: mode)
                    }
                }

                Button {
                    store.isAdvancedSheetPresented = true
                } label: {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "slider.horizontal.3")
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                        Text("高级设置")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                        Spacer()
                        Text("外观 · 主题色 · 开关")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                        Image(systemName: "chevron.right")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private func focusOptionButton(for mode: WidgetStudySnapshot.FocusActionMode) -> some View {
        let isSelected = store.draftPreference.focusMode == mode
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.selectFocusMode(mode)
            }
        } label: {
            VStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: mode.symbolName)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(isSelected ? palette.accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(shortFocusLabel(for: mode))
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 8)
            .background(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .fill(isSelected ? SharedDesignTokens.surfaceCard : SharedDesignTokens.surfaceInset)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .strokeBorder(
                        isSelected ? palette.accent : SharedDesignTokens.borderHairline,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("设置小组件默认模式为\(mode.displayTitle)")
    }

    private var primarySyncActionBar: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(store.saveStatusCaption)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)

            Button {
                Task {
                    await store.applyAndSyncNow()
                }
            } label: {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: store.isSyncing ? "arrow.triangle.2.circlepath" : "checkmark.circle.fill")
                        .font(SharedTypography.cardTitle)
                        .accessibilityHidden(true)
                    Text(store.isSyncing ? "正在同步..." : "同步到小组件")
                        .font(SharedTypography.cardTitle)
                }
                .foregroundStyle(onTerracottaInk)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 4)
                .background(
                    RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                        .fill(SharedDesignTokens.accentTerracotta)
                )
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(store.isSyncing)
        }
        .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity)
    }

    private func shortFocusLabel(for mode: WidgetStudySnapshot.FocusActionMode) -> String {
        switch mode {
        case .streakCompanion: "连胜熊猫"
        case .nextLesson: "继续学习"
        case .quickReview30s: "快速复习"
        }
    }
}
