#if canImport(ActivityKit)
import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

/// Pure SwiftUI Live Activity and iPhone 17 4-State Dynamic Island
/// (`<= 160pt` Lock Screen / StandBy height cap, Always-On luminance-aware).
struct StudySessionLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StudySessionAttributes.self) { context in
            StudySessionLockScreenCardView(context: context)
        } dynamicIsland: { context in
            let palette = SharedDesignTokens.spacePalette(for: context.state.worldSpaceThemeID)
            let resumeURL = URL(string: "agentstudy://resume")

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: context.attributes.payload.pillar.symbolName)
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                        Text(context.attributes.payload.chapterCode)
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    StudyTimerLabelView(
                        endDate: context.state.endDate,
                        isPaused: context.state.isPaused,
                        accent: palette.accent,
                        pausedLabel: "暂停中"
                    )
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.payload.conciseTitle)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    StudyIslandExpandedBottomView(
                        state: context.state,
                        accent: palette.accent
                    )
                }
            } compactLeading: {
                Image(systemName: context.attributes.payload.pillar.symbolName)
                    .foregroundStyle(palette.accent)
                    .accessibilityLabel(context.attributes.payload.pillar.shortTitle)
            } compactTrailing: {
                Text("\(context.state.currentStep)/\(context.state.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(palette.accent)
            } minimal: {
                Image(systemName: context.attributes.payload.pillar.symbolName)
                    .foregroundStyle(palette.accent)
                    .accessibilityLabel(context.attributes.payload.pillar.shortTitle)
            }
            .keylineTint(palette.accent)
            .widgetURL(resumeURL)
        }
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
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ProgressView(value: state.progressFraction)
                .tint(accent)

            HStack(spacing: SharedDesignTokens.Space.xs8) {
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
                    .padding(.vertical, 6)
                    .background(Capsule().fill(accent.opacity(0.28)))
                    .overlay(Capsule().strokeBorder(accent, lineWidth: 1))
                }
                .buttonStyle(.plain)
                .invalidatableContent()
            }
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

    var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: context.state.worldSpaceThemeID)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: context.attributes.payload.pillar.symbolName)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)

                Text("\(context.attributes.payload.workflow.compactTag) · 第 \(context.attributes.payload.chapterCode) 课")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                StudyTimerLabelView(
                    endDate: context.state.endDate,
                    isPaused: context.state.isPaused,
                    accent: SharedDesignTokens.inkPrimary,
                    pausedLabel: "已暂停"
                )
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

                Text("进度 \(context.state.currentStep)/\(context.state.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxHeight: CGFloat(WidgetStudySnapshot.Budget.maxLockScreenHeightPoints))
        .opacity(isLuminanceReduced ? 0.72 : 1.0)
        .activityBackgroundTint(SharedDesignTokens.canvasPrimary)
        .activitySystemActionForegroundColor(palette.accent)
        .widgetURL(URL(string: "agentstudy://resume"))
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
