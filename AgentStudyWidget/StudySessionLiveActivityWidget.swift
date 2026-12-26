#if canImport(ActivityKit)
import ActivityKit
import SwiftUI
import WidgetKit

/// Pure SwiftUI Live Activity and Dynamic Island widget (`zero UIKit`,
/// `<= 160pt` Lock Screen card height, Always-On luminance-aware).
struct StudySessionLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: StudySessionAttributes.self) { context in
            StudySessionLockScreenCardView(context: context)
        } dynamicIsland: { context in
            let palette = SharedDesignTokens.spacePalette(for: context.state.worldSpaceThemeID)

            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    HStack(spacing: 6) {
                        Image(systemName: context.attributes.payload.pillar.symbolName)
                            .foregroundStyle(palette.accent)
                        Text(context.attributes.payload.chapterCode)
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(Color.white)
                    }
                }

                DynamicIslandExpandedRegion(.trailing) {
                    StudyTimerLabelView(
                        endDate: context.state.endDate,
                        isPaused: context.state.isPaused,
                        accent: palette.accent
                    )
                }

                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.payload.conciseTitle)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                }

                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 6) {
                        ProgressView(value: context.state.progressFraction)
                            .tint(palette.accent)
                        HStack {
                            Text(context.state.statusCaption)
                                .font(SharedTypography.footnote)
                                .foregroundStyle(Color.white.opacity(0.82))
                                .lineLimit(1)
                            Spacer()
                            Text("\(context.state.currentStep)/\(context.state.totalSteps)")
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(palette.accent)
                        }
                    }
                    .padding(.top, 4)
                }
            } compactLeading: {
                Image(systemName: context.attributes.payload.pillar.symbolName)
                    .foregroundStyle(palette.accent)
            } compactTrailing: {
                Text("\(context.state.currentStep)/\(context.state.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(palette.accent)
            } minimal: {
                Image(systemName: context.attributes.payload.pillar.symbolName)
                    .foregroundStyle(palette.accent)
            }
            .keylineTint(palette.accent)
        }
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

                Text("\(context.attributes.payload.workflow.compactTag) · 第 \(context.attributes.payload.chapterCode) 节")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Spacer()

                StudyTimerLabelView(
                    endDate: context.state.endDate,
                    isPaused: context.state.isPaused,
                    accent: SharedDesignTokens.inkPrimary
                )
            }

            Text(context.attributes.payload.conciseTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1)

            ProgressView(value: context.state.progressFraction)
                .tint(palette.accent)

            HStack {
                Text(context.state.statusCaption)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
                Spacer()
                Text("进度 \(context.state.currentStep)/\(context.state.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .opacity(isLuminanceReduced ? 0.72 : 1.0)
        .activityBackgroundTint(SharedDesignTokens.canvasPrimary)
        .activitySystemActionForegroundColor(palette.accent)
    }
}

private struct StudyTimerLabelView: View {
    private let endDate: Date
    private let isPaused: Bool
    private let accent: Color

    init(endDate: Date, isPaused: Bool, accent: Color) {
        self.endDate = endDate
        self.isPaused = isPaused
        self.accent = accent
    }

    var body: some View {
        if isPaused {
            Text("已暂停")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accent)
        } else if endDate > Date.now {
            Text(timerInterval: Date.now...endDate, countsDown: true)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accent)
                .monospacedDigit()
        } else {
            Text("待收尾")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(accent)
        }
    }
}
#endif
