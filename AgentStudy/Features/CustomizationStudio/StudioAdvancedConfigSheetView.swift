import SwiftUI

/// Progressive-disclosure configuration sheet for widget appearance,
/// unit color theme, and Dynamic Island / iPad floating window toggles.
public struct StudioAdvancedConfigSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let store: CustomizationStudioStore

    public init(store: CustomizationStudioStore) {
        self.store = store
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: store.effectiveThemeKey)
    }

    public var body: some View {
        @Bindable var bindableStore = store

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    surfaceFinishSection
                    worldAccentSection
                    deviceBehaviorSection(
                        showTimerInIsland: $bindableStore.draftPreference.showTimerInIsland,
                        showFloatingCapsuleOnPad: $bindableStore.draftPreference.showFloatingCapsuleOnPad
                    )
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("高级设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .font(SharedTypography.cardTitle)
                }
            }
        }
        .onChange(of: store.draftPreference.showTimerInIsland) { _, _ in
            store.markPreferenceEdited()
        }
        .onChange(of: store.draftPreference.showFloatingCapsuleOnPad) { _, _ in
            store.markPreferenceEdited()
        }
    }

    private var surfaceFinishSection: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("外观风格")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Text("应用于锁屏组件与辅助卡片质感；连胜熊猫桌面小组件自动采用全出血表情渐变背景。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(WidgetStudySnapshot.SurfaceFinish.allCases) { finish in
                        let isSelected = store.draftPreference.surfaceFinish == finish
                        Button {
                            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                                store.selectSurfaceFinish(finish)
                            }
                        } label: {
                            Text(finish.displayTitle)
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                                .background(
                                    RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                        .fill(isSelected ? SharedDesignTokens.surfaceCard : SharedDesignTokens.surfaceInset)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                        .strokeBorder(
                                            isSelected ? palette.accent : SharedDesignTokens.borderHairline,
                                            lineWidth: 1
                                        )
                                )
                        }
                        .buttonStyle(TactilePressButtonStyle())
                    }
                }
            }
        }
    }

    private var worldAccentSection: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack {
                    Text("课程主题色")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Spacer()
                    Button {
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                            store.selectAccentWorld(nil)
                        }
                    } label: {
                        Text(store.draftPreference.accentWorldKey == nil ? "跟随当前单元" : "恢复跟随当前单元")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    }
                    .buttonStyle(.plain)
                }

                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 136), spacing: SharedDesignTokens.Space.xs8)],
                    spacing: SharedDesignTokens.Space.xs8
                ) {
                    ForEach(PillarID.allCases) { pillar in
                        worldAccentButton(for: pillar)
                    }
                }
            }
        }
    }

    private func worldAccentButton(for pillar: PillarID) -> some View {
        let itemPalette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let resolvedAccentPillar = store.draftPreference.accentWorldKey.flatMap { PillarID.migrating(rawValue: $0) }
        let isSelected = resolvedAccentPillar == pillar

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                store.selectAccentWorld(pillar.rawValue)
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Circle()
                    .fill(itemPalette.accent)
                    .frame(width: 12, height: 12)
                    .accessibilityHidden(true)
                Text(pillar.shortTitle)
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .fill(isSelected ? SharedDesignTokens.surfaceCard : SharedDesignTokens.surfaceInset)
            )
            .overlay(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .strokeBorder(
                        isSelected ? itemPalette.accent : SharedDesignTokens.borderHairline,
                        lineWidth: isSelected ? 1.5 : 1
                    )
            )
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("固定小组件主题色为\(pillar.shortTitle)")
    }

    private func deviceBehaviorSection(
        showTimerInIsland: Binding<Bool>,
        showFloatingCapsuleOnPad: Binding<Bool>
    ) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("灵动岛与悬浮窗")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Toggle("灵动岛显示学习倒计时", isOn: showTimerInIsland)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .tint(SharedDesignTokens.accentTerracotta)

                Toggle("在 iPad 上启用学习悬浮窗", isOn: showFloatingCapsuleOnPad)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .tint(SharedDesignTokens.accentTerracotta)
            }
        }
    }
}
