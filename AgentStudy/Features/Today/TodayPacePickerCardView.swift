import SwiftUI

/// Daily learning pace selector (`5 分钟` / `15 分钟` / `30 分钟`) and zero-guilt goal pause switch.
/// Reusable both as a modal sheet from `TodayHomeScreenView` and inline inside `ProfileOverviewScreenView`.
public struct TodayPacePickerCardView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let injectedAppState: AppStateStore?
    private let showsDismissHeader: Bool

    @State private var isPausedDraft: Bool = false

    public init(appState: AppStateStore? = nil, showsDismissHeader: Bool = true) {
        self.injectedAppState = appState
        self.showsDismissHeader = showsDismissHeader
    }

    private var resolvedAppState: AppStateStore? {
        injectedAppState ?? environmentAppState
    }

    public var body: some View {
        if let appState = resolvedAppState {
            paceContainer(appState: appState)
        } else {
            Color.clear
        }
    }

    @ViewBuilder
    private func paceContainer(appState: AppStateStore) -> some View {
        if showsDismissHeader {
            NavigationStack {
                ScrollView {
                    paceContent(appState: appState)
                        .padding(SharedDesignTokens.Space.sm16)
                }
                .scrollIndicators(.hidden)
                .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
                .navigationTitle("每日学习节奏")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("完成") {
                            dismiss()
                        }
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    }
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        } else {
            paceContent(appState: appState)
        }
    }

    private func paceContent(appState: AppStateStore) -> some View {
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar)
            .readableForeground(for: colorScheme)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            if !showsDismissHeader {
                Text("每日学习节奏")
                    .font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .accessibilityAddTraits(.isHeader)
            }

            VStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(DailyPaceOption.allCases) { option in
                    paceOptionRow(
                        option: option,
                        isSelected: appState.learnerProfile.dailyPace == option,
                        accent: accent,
                        appState: appState
                    )
                }
            }
            .animation(
                SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
                value: appState.learnerProfile.dailyPace
            )

            pauseGoalCard(accent: accent)
        }
        .onAppear {
            isPausedDraft = appState.learnerProfile.isGoalPaused
        }
        .onChange(of: appState.learnerProfile.isGoalPaused) { _, newValue in
            if isPausedDraft != newValue {
                isPausedDraft = newValue
            }
        }
        .onChange(of: isPausedDraft) { _, newValue in
            if newValue != appState.learnerProfile.isGoalPaused {
                Task {
                    await appState.setGoalPaused(newValue)
                }
            }
        }
    }

    private func paceOptionRow(
        option: DailyPaceOption,
        isSelected: Bool,
        accent: Color,
        appState: AppStateStore
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeColor = isSelected ? accent : SharedDesignTokens.borderHairline
        let strokeWidth: CGFloat = isSelected ? (differentiateWithoutColor ? 2.5 : 2) : 1

        return Button {
            Task {
                await appState.updateDailyPace(option)
            }
        } label: {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(option.title)
                            .font(.system(.headline, design: .rounded).weight(.bold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)

                        Text(option.shortLabel)
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                            .padding(.horizontal, SharedDesignTokens.Space.xs8)
                            .padding(.vertical, 2)
                            .background {
                                Capsule().fill(SharedDesignTokens.surfaceInset)
                            }
                    }

                    Text(option.subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    if isSelected {
                        shape.fill(accent.opacity(0.08))
                    }
                }
            }
            .overlay {
                shape.strokeBorder(strokeColor, lineWidth: strokeWidth)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("\(option.title)，\(option.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func pauseGoalCard(accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Toggle(isOn: $isPausedDraft) {
                    Text("暂停今日目标（不中断连胜）")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .tint(accent)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)

                Text(
                    isPausedDraft
                        ? "今日目标已暂停，随时可以恢复，当前连胜记录会完整保留。"
                        : "日程忙碌时可以先暂停目标，按自己的节奏学习，不会扣分或清零进度。"
                )
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
