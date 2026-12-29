#if canImport(ActivityKit)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Pure SwiftUI Live Activity and 4-State Dynamic Island featuring our velvety-matte
/// Panda companion and glowing circular progress ring (`<= 160pt` Lock Screen height cap,
/// Always-On luminance-aware, zero UIKit/Lottie).
struct StudySessionLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StudySessionAttributes.self) { context in
            StudySessionLockScreenCardView(context: context)
        } dynamicIsland: { context in
            let palette = SharedDesignTokens.spacePalette(for: context.state.worldSpaceThemeID)
            let destinationURL = context.attributes.payload.deepLinkURL ?? URL(string: "agentstudy://resume")
            let pandaAsset = pandaAssetName(for: context.state)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(pandaAsset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 42, height: 42)
                        .accessibilityHidden(true)
                }

                DynamicIslandExpandedRegion(.trailing) {
                    StudyProgressRingView(
                        progress: context.state.progressFraction,
                        accent: palette.accent,
                        size: 38,
                        lineWidth: 4
                    )
                    .environment(\.colorScheme, .dark)
                }

                DynamicIslandExpandedRegion(.center) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(context.attributes.payload.conciseTitle)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                        Text("第 \(context.state.currentStep)/\(context.state.totalSteps) 步")
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(palette.accent)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .environment(\.colorScheme, .dark)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    StudyIslandExpandedBottomView(
                        state: context.state,
                        accent: palette.accent
                    )
                    .environment(\.colorScheme, .dark)
                }
            } compactLeading: {
                Image(pandaAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
                    .accessibilityLabel("熊猫学习伴侣")
            } compactTrailing: {
                HStack(spacing: 4) {
                    Text("\(context.state.currentStep)/\(context.state.totalSteps)")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(palette.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    StudyProgressRingView(
                        progress: context.state.progressFraction,
                        accent: palette.accent,
                        size: 16,
                        lineWidth: 2.5
                    )
                }
                .environment(\.colorScheme, .dark)
            } minimal: {
                ZStack {
                    StudyProgressRingView(
                        progress: context.state.progressFraction,
                        accent: palette.accent,
                        size: 24,
                        lineWidth: 2
                    )
                    Image(pandaAsset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                }
                .environment(\.colorScheme, .dark)
                .accessibilityLabel("学习进度 第 \(context.state.currentStep)/\(context.state.totalSteps) 步")
            }
            .keylineTint(palette.accent)
            .widgetURL(destinationURL)
        }
    }

    private func pandaAssetName(for state: StudySessionProgressState) -> String {
        if state.isPaused {
            return PandaStreakMood.missed2Days.assetName
        }
        if state.progressFraction >= 0.75 {
            return PandaStreakMood.weekBlaze.assetName
        }
        return PandaStreakMood.day1Spark.assetName
    }
}

private struct StudyProgressRingView: View {
    let progress: Double
    let accent: Color
    let size: CGFloat
    let lineWidth: CGFloat

    var body: some View {
        let clamped = min(max(progress, 0.06), 1.0)
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    accent,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

private struct StudyIslandExpandedBottomView: View {
    private let state: StudySessionProgressState
    private let accent: Color

    init(state: StudySessionProgressState, accent: Color) {
        self.state = state
        self.accent = accent
    }

    var body: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            if state.showTimer {
                StudyTimerLabelView(
                    endDate: state.endDate,
                    isPaused: state.isPaused,
                    accent: accent,
                    pausedLabel: "已暂停"
                )

                Text("·")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(Color.white.opacity(0.45))
            }

            Text(state.statusCaption)
                .font(SharedTypography.footnote)
                .foregroundStyle(Color.white.opacity(0.84))
                .lineLimit(1)

            Spacer(minLength: SharedDesignTokens.Space.xs8)

            Button(intent: ToggleStudyPauseControlIntent()) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: state.isPaused ? "play.fill" : "pause.fill")
                        .font(SharedTypography.footnote)
                        .accessibilityHidden(true)
                    Text(state.isPaused ? "继续" : "暂停")
                        .font(SharedTypography.protocolBadge)
                }
                .foregroundStyle(Color.white)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, 8)
                .background(Capsule().fill(accent.opacity(0.28)))
                .overlay(Capsule().strokeBorder(accent, lineWidth: 1))
                .frame(
                    minWidth: SharedDesignTokens.minimumTapTarget,
                    minHeight: SharedDesignTokens.minimumTapTarget
                )
                .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .invalidatableContent()
        }
        .padding(.top, SharedDesignTokens.Space.xxs4)
    }
}

private struct StudySessionLockScreenCardView: View {
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    private let context: ActivityViewContext<StudySessionAttributes>

    init(context: ActivityViewContext<StudySessionAttributes>) {
        self.context = context
    }

    private var pandaAsset: String {
        if context.state.isPaused {
            return PandaStreakMood.missed2Days.assetName
        }
        if context.state.progressFraction >= 0.75 {
            return PandaStreakMood.weekBlaze.assetName
        }
        return PandaStreakMood.day1Spark.assetName
    }

    var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: context.state.worldSpaceThemeID)

        HStack(spacing: SharedDesignTokens.Space.compact12) {
            Image(pandaAsset)
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("\(context.attributes.payload.workflow.compactTag) · 第 \(context.attributes.payload.chapterCode) 课")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    if context.state.showTimer {
                        StudyTimerLabelView(
                            endDate: context.state.endDate,
                            isPaused: context.state.isPaused,
                            accent: SharedDesignTokens.inkPrimary,
                            pausedLabel: "已暂停"
                        )
                    }
                }

                Text(context.attributes.payload.conciseTitle)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)

                ProgressView(value: context.state.progressFraction)
                    .tint(palette.accent)

                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text(context.state.statusCaption)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    Text("第 \(context.state.currentStep)/\(context.state.totalSteps) 步")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(palette.accent)
                }
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxHeight: CGFloat(WidgetStudySnapshot.Budget.maxLockScreenHeightPoints))
        .opacity(isLuminanceReduced ? 0.72 : 1.0)
        .activityBackgroundTint(SharedDesignTokens.canvasPrimary)
        .activitySystemActionForegroundColor(palette.accent)
        .widgetURL(context.attributes.payload.deepLinkURL ?? URL(string: "agentstudy://resume"))
    }
}

private struct StudyTimerLabelView: View {
    private let endDate: Date
    private let isPaused: Bool
    private let accent: Color
    private let pausedLabel: String

    init(
        endDate: Date,
        isPaused: Bool,
        accent: Color,
        pausedLabel: String = "已暂停"
    ) {
        self.endDate = endDate
        self.isPaused = isPaused
        self.accent = accent
        self.pausedLabel = pausedLabel
    }

    var body: some View {
        let now = Date.now
        if isPaused {
            Text(pausedLabel)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accent)
        } else if endDate > now {
            Text(timerInterval: now...max(now, endDate), countsDown: true)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accent)
                .monospacedDigit()
        } else {
            Text("即将完成")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accent)
        }
    }
}
#endif
