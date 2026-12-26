import SwiftUI

/// Progressive-disclosure configuration sheet keeping world-palette overrides, surface finishes,
/// Dynamic Island & iPadOS 17.7 switches, and Track B memory/payload budgets off the main fold.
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
                    hardwareBudgetSection
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
            .background(SharedDesignTokens.canvasPrimary)
            .navigationTitle("细节定制")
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
                Text("组件表面材质")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Text("iOS 26 自动呈现液态玻璃高光，iPadOS 17.7 优雅回退至研习纸感。")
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
                                .foregroundStyle(isSelected ? palette.accent : SharedDesignTokens.inkPrimary)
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
                    Text("世界空间配色")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Spacer()
                    Button {
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                            store.selectAccentWorld(nil)
                        }
                    } label: {
                        Text(store.draftPreference.accentWorldKey == nil ? "正在跟随当前世界" : "恢复跟随当前世界")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(palette.accent)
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
        let isSelected = store.draftPreference.accentWorldKey == pillar.rawValue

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
        .accessibilityLabel("锁定组件配色为\(pillar.shortTitle)")
    }

    private func deviceBehaviorSection(
        showTimerInIsland: Binding<Bool>,
        showFloatingCapsuleOnPad: Binding<Bool>
    ) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("双设备实况与胶囊开关")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Toggle("灵动岛显示实时倒计时", isOn: showTimerInIsland)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .tint(SharedDesignTokens.accentTerracotta)

                Toggle("iPadOS 17.7 启用应用内悬浮学习胶囊", isOn: showFloatingCapsuleOnPad)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .tint(SharedDesignTokens.accentTerracotta)
            }
        }
    }

    private var hardwareBudgetSection: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("扩展性能与内存硬守卫")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                budgetRow(
                    label: "Widget 扩展常驻内存上限",
                    value: "< \(WidgetStudySnapshot.Budget.maxExtensionRAMMegabytes) MB（零 Lottie / 零 UIKit）"
                )
                budgetRow(
                    label: "ActivityKit 实况载荷上限",
                    value: "<= \(WidgetStudySnapshot.Budget.maxActivityPayloadBytes) B（约 2.5 KB）"
                )
                budgetRow(
                    label: "App Group 原子快照上限",
                    value: "<= \(WidgetStudySnapshot.Budget.maxSnapshotBytes) B（16 KB）"
                )
                budgetRow(
                    label: "锁屏实况卡片高度上限",
                    value: "<= \(Int(WidgetStudySnapshot.Budget.maxLockScreenHeightPoints)) pt"
                )
            }
        }
    }

    private func budgetRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
            Text(label)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Text(value)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.trailing)
        }
    }
}
