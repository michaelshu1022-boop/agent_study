import SwiftUI

/// Live WYSIWYG preview of all four Dynamic Island & Lock Screen Live Activity states
/// (`Compact` / `Minimal` / `Expanded` / `Lock Screen <= 160pt`), featuring our velvety-matte
/// Panda companion and glowing circular progress ring matching `StudySessionLiveActivityWidget`.
public struct StudioDynamicIslandPreviewView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let islandState: DynamicIslandPreviewState
    private let session: FloatingStudyCapsuleSession
    private let showTimer: Bool
    private let themeKey: String
    private let onSelectWorkflow: @MainActor (StudyActivityWorkflow) -> Void

    public init(
        islandState: DynamicIslandPreviewState,
        session: FloatingStudyCapsuleSession,
        showTimer: Bool,
        themeKey: String,
        onSelectWorkflow: @escaping @MainActor (StudyActivityWorkflow) -> Void
    ) {
        self.islandState = islandState
        self.session = session
        self.showTimer = showTimer
        self.themeKey = themeKey
        self.onSelectWorkflow = onSelectWorkflow
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: themeKey)
    }

    private var pandaAssetName: String {
        if session.isPaused {
            return PandaStreakMood.missed2Days.assetName
        }
        if session.progressFraction >= 0.75 {
            return PandaStreakMood.weekBlaze.assetName
        }
        return PandaStreakMood.day1Spark.assetName
    }

    public var body: some View {
        VStack(spacing: SharedDesignTokens.Space.sm16) {
            previewSurface
                .frame(maxWidth: .infinity, minHeight: 154)
                .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: islandState)

            workflowSelectorStrip
        }
    }

    @ViewBuilder
    private var previewSurface: some View {
        switch islandState {
        case .compact:
            compactIslandPill
        case .minimal:
            minimalIslandPill
        case .expanded:
            expandedIslandCard
        case .lockScreen:
            lockScreenLiveActivityCard
        }
    }

    private var compactIslandPill: some View {
        HStack(spacing: SharedDesignTokens.Space.md24) {
            Image(pandaAssetName)
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)

            Text("第 \(session.currentStep)/\(session.totalSteps) 步")
                .font(.system(size: 13, weight: .bold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(palette.accent)
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            progressRing(size: 24, lineWidth: 3)
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.vertical, 8)
        .background(Capsule().fill(Color.black))
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.14), lineWidth: 1))
        .environment(\.colorScheme, .dark)
        .shadow(color: Color.black.opacity(0.24), radius: 10, y: 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("灵动岛紧凑态预览：第 \(session.currentStep) 步共 \(session.totalSteps) 步")
    }

    private var minimalIslandPill: some View {
        HStack(spacing: SharedDesignTokens.Space.sm16) {
            Capsule()
                .fill(Color.black)
                .frame(width: 104, height: 34)
                .overlay {
                    Text(session.workflow.compactTag)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(Color.white.opacity(0.75))
                }

            ZStack {
                Circle()
                    .fill(Color.black)
                    .frame(width: 38, height: 38)
                progressRing(size: 34, lineWidth: 2.5)
                Image(pandaAssetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 24, height: 24)
            }
        }
        .environment(\.colorScheme, .dark)
        .shadow(color: Color.black.opacity(0.22), radius: 8, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("灵动岛极简态预览：\(session.pillar.shortTitle)")
    }

    private var expandedIslandCard: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                Image(pandaAssetName)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 46, height: 46)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(session.conciseTitle)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    Text("第 \(session.currentStep)/\(session.totalSteps) 步")
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                }

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                progressRing(size: 40, lineWidth: 4.5)
            }

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                if showTimer {
                    timerBadge(ink: palette.accent)
                    Text("·")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(Color.white.opacity(0.4))
                }
                Text(session.statusCaption)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(Color.white.opacity(0.82))
                    .lineLimit(1)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(session.workflow.compactTag)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(Color.white.opacity(0.75))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color.white.opacity(0.14)))
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 344, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(Color.black)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
        )
        .environment(\.colorScheme, .dark)
        .shadow(color: Color.black.opacity(0.28), radius: 14, y: 6)
    }

    private var lockScreenLiveActivityCard: some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            Image(pandaAssetName)
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("\(session.workflow.compactTag) · 第 \(session.chapterCode) 课")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    if showTimer {
                        timerBadge(ink: SharedDesignTokens.inkPrimary, pausedInk: SharedDesignTokens.inkPrimary)
                    }
                }

                Text(session.conciseTitle)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(1)

                ProgressView(value: session.progressFraction)
                    .tint(palette.accent)

                HStack {
                    Text(session.statusCaption)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("第 \(session.currentStep)/\(session.totalSteps) 步")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(palette.accent)
                }
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 344, maxHeight: 152, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
                .fill(SharedDesignTokens.surfaceCard)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
                .strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        )
    }

    private func progressRing(size: CGFloat, lineWidth: CGFloat) -> some View {
        let clamped = min(max(session.progressFraction, 0.08), 1.0)
        return ZStack {
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: clamped)
                .stroke(
                    palette.accent,
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private var workflowSelectorStrip: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            ForEach(FloatingStudyCapsuleSession.supportedWorkflows, id: \.rawValue) { workflow in
                let isSelected = session.workflow == workflow
                Button {
                    onSelectWorkflow(workflow)
                } label: {
                    Text(workflow.compactTag)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .fill(isSelected ? SharedDesignTokens.surfaceCard : SharedDesignTokens.surfaceInset)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .strokeBorder(
                                    isSelected ? palette.accent.opacity(0.55) : SharedDesignTokens.borderHairline,
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("切换灵动岛场景：\(FloatingStudyCapsuleSession.workflowDisplayTitle(for: workflow))")
            }
        }
    }

    @ViewBuilder
    private func timerBadge(ink: Color, pausedInk: Color = SharedDesignTokens.statusWarning) -> some View {
        if session.isPaused {
            Text("已暂停")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(pausedInk)
        } else {
            let now = Date.now
            Text(timerInterval: now...max(now, session.endDate), countsDown: true)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(ink)
        }
    }
}
