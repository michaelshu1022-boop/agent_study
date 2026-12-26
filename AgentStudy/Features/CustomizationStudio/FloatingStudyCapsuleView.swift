import SwiftUI

/// iPad in-app Floating Study Window (`学习悬浮窗`).
/// Mirrors Dynamic Island's glanceable progress, live countdown, and 1-tap controls
/// without device-model sniffing or hardcoded home-indicator insets.
public struct FloatingStudyCapsuleView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @State private var isExpanded: Bool = false

    private let session: FloatingStudyCapsuleSession
    private let onAdvanceStep: @MainActor () -> Void
    private let onTogglePause: @MainActor () -> Void
    private let onOpenDestination: @MainActor () -> Void
    private let onDismiss: @MainActor () -> Void

    public init(
        session: FloatingStudyCapsuleSession,
        onAdvanceStep: @escaping @MainActor () -> Void,
        onTogglePause: @escaping @MainActor () -> Void,
        onOpenDestination: @escaping @MainActor () -> Void,
        onDismiss: @escaping @MainActor () -> Void
    ) {
        self.session = session
        self.onAdvanceStep = onAdvanceStep
        self.onTogglePause = onTogglePause
        self.onOpenDestination = onOpenDestination
        self.onDismiss = onDismiss
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: session.pillar.rawValue)
    }

    private var onTerracottaInk: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            compactHeaderRow
            slimProgressBar
            if isExpanded {
                expandedControlDrawer
                    .transition(reduceMotion ? .opacity : .move(edge: .top).combined(with: .opacity))
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.vertical, SharedDesignTokens.Space.compact12)
        .adaptiveFloatingChrome(cornerRadius: SharedDesignTokens.Radius.card)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: isExpanded)
        .accessibilityElement(children: .contain)
    }

    private var compactHeaderRow: some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            Button {
                withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(
                        symbolName: session.pillar.symbolName,
                        palette: palette,
                        size: 36
                    )
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            HStack(spacing: 4) {
                                Circle()
                                    .fill(palette.accent)
                                    .frame(width: 6, height: 6)
                                    .accessibilityHidden(true)
                                Text(session.workflow.compactTag)
                                    .font(SharedTypography.protocolBadge)
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                            }
                            Text("第 \(session.chapterCode) 课")
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                        }
                        Text(session.conciseTitle)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    timerAndStepSummary
                }
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isExpanded ? "收起学习悬浮窗详情" : "展开学习悬浮窗详情")

            Button(action: onTogglePause) {
                Image(systemName: session.isPaused ? "play.fill" : "pause.fill")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(palette.accent)
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel(session.isPaused ? "继续当前学习计时" : "暂停当前学习计时")
        }
    }

    private var timerAndStepSummary: some View {
        VStack(alignment: .trailing, spacing: 2) {
            if session.isPaused {
                HStack(spacing: 4) {
                    Image(systemName: "pause.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(SharedDesignTokens.statusWarning)
                        .accessibilityHidden(true)
                    Text("已暂停")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            } else {
                let now = Date.now
                Text(timerInterval: now...max(now, session.endDate), countsDown: true)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            Text("\(session.currentStep)/\(session.totalSteps) 步")
                .font(SharedTypography.footnote)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
    }

    private var slimProgressBar: some View {
        ProgressView(value: session.progressFraction)
            .tint(palette.accent)
            .accessibilityLabel("当前学习进度")
            .accessibilityValue("第 \(session.currentStep) 步，共 \(session.totalSteps) 步")
    }

    private var expandedControlDrawer: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text(session.statusCaption)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Button(action: onOpenDestination) {
                    Label("继续学习", systemImage: "arrow.up.forward.app.fill")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(onTerracottaInk)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .fill(SharedDesignTokens.accentTerracotta)
                        )
                }
                .buttonStyle(TactilePressButtonStyle())

                Button(action: onAdvanceStep) {
                    Label("下一步", systemImage: "forward.end.fill")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .fill(SharedDesignTokens.surfaceInset)
                        )
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("推进学习悬浮窗到下一步")

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .frame(
                            minWidth: SharedDesignTokens.minimumTapTarget,
                            minHeight: SharedDesignTokens.minimumTapTarget
                        )
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .fill(SharedDesignTokens.surfaceInset)
                        )
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("关闭学习悬浮窗")
            }
        }
    }
}
