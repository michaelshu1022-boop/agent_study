import SwiftUI

/// Progressive-disclosure settings sheet for the Review Desk (`闪卡复盘台`).
/// Keeps weekend freeze-shield snooze, daily anti-backlog quota progress, and
/// untimed accessibility options off the main single-focus review canvas.
public struct ReviewDeskSettingsSheetView: View {
    private let appState: AppStateStore
    private let todayFlashcardsCompleted: Int
    private let todayDrillsCompleted: Int
    private let onSetUntimedMode: @MainActor (Bool) -> Void
    private let onDismiss: @MainActor () -> Void

    @State private var snoozeEnabled: Bool
    @State private var untimedEnabled: Bool

    public init(
        appState: AppStateStore,
        todayFlashcardsCompleted: Int,
        todayDrillsCompleted: Int,
        isUntimedMode: Bool,
        onSetUntimedMode: @escaping @MainActor (Bool) -> Void,
        onDismiss: @escaping @MainActor () -> Void
    ) {
        self.appState = appState
        self.todayFlashcardsCompleted = todayFlashcardsCompleted
        self.todayDrillsCompleted = todayDrillsCompleted
        self.onSetUntimedMode = onSetUntimedMode
        self.onDismiss = onDismiss
        _snoozeEnabled = State(initialValue: appState.weekendShieldSnooze)
        _untimedEnabled = State(initialValue: isUntimedMode)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    dailyQuotaCard
                    weekendSnoozeCard
                    untimedAccessibilityCard
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("复盘台设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成", action: onDismiss)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .frame(
                            minWidth: SharedDesignTokens.minimumTapTarget,
                            minHeight: SharedDesignTokens.minimumTapTarget
                        )
                }
            }
        }
        .onChange(of: snoozeEnabled) { _, newValue in
            Task { await appState.setWeekendShieldSnooze(newValue) }
        }
        .onChange(of: untimedEnabled) { _, newValue in
            onSetUntimedMode(newValue)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var dailyQuotaCard: some View {
        let cardCount = min(DailyReviewLedger.maxDailyFlashcards, todayFlashcardsCompleted)
        let drillCount = min(DailyReviewLedger.maxDailyDrills, todayDrillsCompleted)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "gauge.with.dots.needle.33percent")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.accentTerracotta)
                        .accessibilityHidden(true)
                    Text("今日防积压配额")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }

                quotaProgressRow(
                    title: "核心避坑闪卡",
                    completed: cardCount,
                    total: DailyReviewLedger.maxDailyFlashcards
                )
                quotaProgressRow(
                    title: "30 秒故障复盘",
                    completed: drillCount,
                    total: DailyReviewLedger.maxDailyDrills
                )

                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    SemanticStatusBadgeView(
                        label: "连胜 \(appState.streakDays) 天",
                        tone: appState.streakDays > 0 ? .verified : .neutral,
                        systemImage: "flame.fill"
                    )
                    SemanticStatusBadgeView(
                        label: "护盾 \(appState.freezeShields)/\(StudyProgressSnapshot.maxFreezeShields)",
                        tone: appState.freezeShields > 0 ? .accent(SharedDesignTokens.accentTerracotta) : .neutral,
                        systemImage: "shield.fill"
                    )
                }
            }
        }
    }

    private func quotaProgressRow(title: String, completed: Int, total: Int) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack {
                Text(title)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text("\(completed) / \(total)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            ProgressView(value: Double(completed), total: Double(max(1, total)))
                .tint(SharedDesignTokens.accentTerracotta)
        }
    }

    private var weekendSnoozeCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Toggle(isOn: $snoozeEnabled) {
                    Label("周末免打扰护盾", systemImage: "moon.stars.fill")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .tint(SharedDesignTokens.accentTerracotta)

                Text("开启后，周六与周日暂停复盘不会中断连胜，也无需额外消耗护盾。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var untimedAccessibilityCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Toggle(isOn: $untimedEnabled) {
                    Label("无倒计时无障碍模式", systemImage: "figure.roll")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .tint(SharedDesignTokens.accentTerracotta)

                Text("开启后，进入故障复盘演练时取消倒计时压力，按个人节奏仔细拆解报错日志。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
