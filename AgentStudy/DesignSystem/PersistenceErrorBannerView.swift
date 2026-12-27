import SwiftUI

/// Non-intrusive global banner surfacing local persistence failures with explicit retry and dismiss controls.
public struct PersistenceErrorBannerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let message: String
    private let isRetrying: Bool
    private let onRetry: @MainActor () -> Void
    private let onDismiss: @MainActor () -> Void

    public init(
        message: String,
        isRetrying: Bool,
        onRetry: @escaping @MainActor () -> Void,
        onDismiss: @escaping @MainActor () -> Void
    ) {
        self.message = message
        self.isRetrying = isRetrying
        self.onRetry = onRetry
        self.onDismiss = onDismiss
    }

    public var body: some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderColor = differentiateWithoutColor
            ? SharedDesignTokens.statusWarning
            : SharedDesignTokens.statusWarning.opacity(0.55)

        HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.statusWarning)
                .accessibilityHidden(true)

            Text(message)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            retryButton

            dismissButton
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .background {
            ZStack {
                cardShape.fill(SharedDesignTokens.surfaceCard)
                cardShape.fill(SharedDesignTokens.statusWarning.opacity(0.08))
            }
        }
        .overlay {
            cardShape.strokeBorder(borderColor, lineWidth: differentiateWithoutColor ? 1.5 : 1)
        }
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: isRetrying)
        .accessibilityElement(children: .contain)
    }

    private var retryButton: some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button {
            onRetry()
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                if isRetrying {
                    ProgressView()
                        .controlSize(.small)
                        .tint(SharedDesignTokens.inkPrimary)
                }
                Text(isRetrying ? "正在保存" : "重试保存")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: true, vertical: false)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .background(buttonShape.fill(SharedDesignTokens.statusWarning.opacity(0.16)))
            .overlay(buttonShape.strokeBorder(SharedDesignTokens.statusWarning.opacity(0.70), lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isRetrying)
        .accessibilityLabel(isRetrying ? "正在重试保存学习进度" : "重试保存学习进度")
        .accessibilityHint("重新将当前学习进度写入本地存储")
    }

    private var dismissButton: some View {
        Button {
            onDismiss()
        } label: {
            Image(systemName: "xmark")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("关闭保存失败提示")
    }
}
