import SwiftUI

/// Live WYSIWYG preview of all four iPhone 17 Dynamic Island & Lock Screen Live Activity states
/// (`Compact` / `Minimal` / `Expanded` / `Lock Screen <= 160pt`) with real-time workflow switching.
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

    private var islandContainerSurface: Color {
        SharedDesignTokens.canvasPrimary
    }

    private var islandPrimaryInk: Color {
        SharedDesignTokens.inkPrimary
    }

    private var islandSecondaryInk: Color {
        SharedDesignTokens.inkSecondary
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
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: session.pillar.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(session.workflow.compactTag)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(islandPrimaryInk)
            }

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                if showTimer {
                    timerBadge(ink: islandPrimaryInk)
                }
                Text("\(session.currentStep)/\(session.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .background(Capsule().fill(islandContainerSurface))
        .overlay(Capsule().strokeBorder(palette.accent.opacity(0.42), lineWidth: 1))
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("灵动岛紧凑态预览：\(session.workflow.compactTag)，第 \(session.currentStep) 步共 \(session.totalSteps) 步")
    }

    private var minimalIslandPill: some View {
        HStack(spacing: SharedDesignTokens.Space.sm16) {
            Capsule()
                .fill(islandContainerSurface)
                .frame(width: 96, height: 34)
                .overlay {
                    Text(session.workflow.compactTag)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(islandSecondaryInk)
                }

            ZStack {
                Circle()
                    .fill(islandContainerSurface)
                    .frame(width: 36, height: 36)
                Circle()
                    .strokeBorder(palette.accent, lineWidth: 1.5)
                    .frame(width: 36, height: 36)
                Image(systemName: session.pillar.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
            }
        }
        .environment(\.colorScheme, .dark)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("灵动岛极简态预览：\(session.pillar.shortTitle)")
    }

    private var expandedIslandCard: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: session.pillar.symbolName)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text("\(session.workflow.compactTag) · \(session.chapterCode)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(islandSecondaryInk)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if showTimer {
                    timerBadge(ink: islandPrimaryInk)
                }
            }

            Text(session.conciseTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(islandPrimaryInk)
                .lineLimit(1)

            ProgressView(value: session.progressFraction)
                .tint(palette.accent)

            HStack {
                Text(session.statusCaption)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(islandSecondaryInk)
                    .lineLimit(1)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text("\(session.currentStep)/\(session.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(palette.accent)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 344, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.frame, style: .continuous)
                .fill(islandContainerSurface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.frame, style: .continuous)
                .strokeBorder(palette.accent.opacity(0.45), lineWidth: 1)
        )
        .environment(\.colorScheme, .dark)
    }

    private var lockScreenLiveActivityCard: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: session.pillar.symbolName)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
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
                Text("\(session.currentStep)/\(session.totalSteps)")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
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
