import SwiftUI

/// Extracted settings sheet for `ProfileOverviewScreenView` offering pace, pause, sound,
/// haptics (`X-P1-8`), Live Activity auto-start, diagnostic recalibration, and confirmed progress reset.
internal struct ProfileSettingsSheetView: View {
    private let appState: AppStateStore
    @Binding private var isGoalPausedDraft: Bool
    private let onOpenPace: @MainActor () -> Void
    private let onOpenCurriculumUpdate: @MainActor () -> Void
    private let onOpenDiagnostic: @MainActor () -> Void
    private let onOpenStudio: @MainActor () -> Void
    private let onDismiss: @MainActor () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @AppStorage("agentstudy.liveActivityAutoStart") private var isLiveActivityAutoStartEnabled = true
    @State private var isResetAlertPresented = false
    @State private var isResettingProgress = false
    @State private var hapticsPreviewTick = 0

    internal init(
        appState: AppStateStore,
        isGoalPausedDraft: Binding<Bool>,
        onOpenPace: @escaping @MainActor () -> Void,
        onOpenCurriculumUpdate: @escaping @MainActor () -> Void,
        onOpenDiagnostic: @escaping @MainActor () -> Void,
        onOpenStudio: @escaping @MainActor () -> Void,
        onDismiss: @escaping @MainActor () -> Void
    ) {
        self.appState = appState
        self._isGoalPausedDraft = isGoalPausedDraft
        self.onOpenPace = onOpenPace
        self.onOpenCurriculumUpdate = onOpenCurriculumUpdate
        self.onOpenDiagnostic = onOpenDiagnostic
        self.onOpenStudio = onOpenStudio
        self.onDismiss = onDismiss
    }

    internal var body: some View {
        let accent = PathUnitVisualPalette.palette(for: appState.activePillar).readableForeground(for: colorScheme)
        let isSoundEnabled = SoundEffectEngine.shared.isEnabled
        let isHapticsEnabled = HapticFeedbackPreferences.shared.isEnabled
        let paceSubtitle = appState.learnerProfile.isGoalPaused
            ? "当前：目标已暂停（不中断连胜）"
            : "当前：每日 \(appState.learnerProfile.dailyPace.title) · \(appState.learnerProfile.dailyPace.subtitle)"

        return NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    settingsActionRow(
                        title: "每日学习节奏",
                        subtitle: paceSubtitle,
                        symbolName: "clock.fill",
                        accent: accent,
                        action: onOpenPace
                    )

                    pauseGoalCard(accent: accent)

                    feedbackAndActivityCard(
                        accent: accent,
                        isSoundEnabled: isSoundEnabled,
                        isHapticsEnabled: isHapticsEnabled
                    )

                    settingsActionRow(
                        title: "课程包更新检查",
                        subtitle: "查看离线课程包基线版本与可选远端更新",
                        symbolName: "shippingbox.fill",
                        accent: PathUnitVisualPalette.palette(for: .planningMultiAgent).readableForeground(for: colorScheme),
                        action: onOpenCurriculumUpdate
                    )

                    settingsActionRow(
                        title: "重新进行水平诊断",
                        subtitle: appState.learnerProfile.hasCompletedOnboardingDiagnostic
                            ? "已完成基础评估，可随时重新校准学习起点"
                            : "用 30 秒评估当前基础并推荐合适起点",
                        symbolName: "slider.horizontal.3",
                        accent: accent,
                        action: onOpenDiagnostic
                    )

                    settingsActionRow(
                        title: "桌面小组件工坊",
                        subtitle: "自定义桌面小组件、灵动岛与学习悬浮窗",
                        symbolName: "sparkles.rectangle.stack.fill",
                        accent: PathUnitVisualPalette.palette(for: .toolUseMcp).readableForeground(for: colorScheme),
                        action: onOpenStudio
                    )

                    resetProgressRow
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("学习设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onDismiss)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .disabled(isResettingProgress)
                }
            }
            .alert("重置全部学习进度？", isPresented: $isResetAlertPresented) {
                Button("取消", role: .cancel) {}
                Button("确认重置", role: .destructive) {
                    handleConfirmReset()
                }
            } message: {
                Text("将清空已完成课程、连胜天数、闪卡复习记忆、单元测验、实验通关与实战验收进度。你写下的个人笔记和收藏夹会完整保留。")
            }
        }
        .appSensoryFeedback(.selection, trigger: hapticsPreviewTick)
        .interactiveDismissDisabled(isResettingProgress)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private func pauseGoalCard(accent: Color) -> some View {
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
    }

    private func feedbackAndActivityCard(
        accent: Color,
        isSoundEnabled: Bool,
        isHapticsEnabled: Bool
    ) -> some View {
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
                    title: "触感反馈",
                    subtitle: "答题、翻卡与切换控件时的轻柔震动反馈",
                    symbolName: "hand.tap.fill",
                    accent: PathUnitVisualPalette.palette(for: .reflectionPattern).readableForeground(for: colorScheme),
                    isOn: Binding(
                        get: { isHapticsEnabled },
                        set: { enabled in
                            HapticFeedbackPreferences.shared.setEnabled(enabled)
                            if enabled {
                                hapticsPreviewTick += 1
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
    }

    private var resetProgressRow: some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let dangerTint = SharedDesignTokens.statusFault

        return Button {
            isResetAlertPresented = true
        } label: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "arrow.counterclockwise.circle.fill")
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                    .foregroundStyle(dangerTint)
                    .frame(width: 34, height: 34)
                    .background {
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(dangerTint.opacity(colorScheme == .dark ? 0.16 : 0.10))
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(isResettingProgress ? "正在重置学习进度…" : "重置学习进度")
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(dangerTint)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("清空课程、连胜、闪卡、测验与实验进度（保留个人笔记）")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                if isResettingProgress {
                    ProgressView()
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(dangerTint.opacity(0.35), lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isResettingProgress)
        .accessibilityLabel("重置学习进度")
        .accessibilityHint("需二次确认，清空学习记录但保留个人笔记")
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

    private func settingsActionRow(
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

    private func handleConfirmReset() {
        guard !isResettingProgress else { return }
        isResettingProgress = true
        Task {
            await appState.resetAllLearningProgress()
            isResettingProgress = false
            onDismiss()
        }
    }
}
