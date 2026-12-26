import SwiftUI

/// Signature Raycast-inspired top command trigger bar (`⌘K`) providing instant access
/// to all 9 worlds, 63 chapters, and flashcards with a guaranteed >= 44pt tap target.
public struct RaycastCommandBarView: View {
    private let activePillar: PillarID
    private let resultCount: Int
    private let onActivate: @MainActor () -> Void

    public init(
        activePillar: PillarID,
        resultCount: Int,
        onActivate: @escaping @MainActor () -> Void
    ) {
        self.activePillar = activePillar
        self.resultCount = resultCount
        self.onActivate = onActivate
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: activePillar.rawValue)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        Button(action: onActivate) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "magnifyingglass")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(palette.accent)

                Text("搜协议、报错码、章节或面试题…")
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)

                Spacer(minLength: SharedDesignTokens.Space.xs8)

                Text("⌘K")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, SharedDesignTokens.Space.xs8)
                    .padding(.vertical, SharedDesignTokens.Space.xxs4)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                            .strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                    )
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background(shape.fill(SharedDesignTokens.surfaceCard))
            .overlay(shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1))
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("全局指令面板，快速检索全部 \(resultCount) 节微课与避坑闪卡")
        .accessibilityHint("轻点或按 Command 加 K 打开搜索")
    }
}
