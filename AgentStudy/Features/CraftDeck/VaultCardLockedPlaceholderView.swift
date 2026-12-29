import SwiftUI

/// Serene defense-in-depth locked placeholder rendered inside `VaultCardDetailView`
/// whenever a knowledge card has not yet been learned, favorited, or linked by a personal note (`X-P1-4`).
internal struct VaultCardLockedPlaceholderView: View {
    private let entry: VaultCardCatalogEntry
    private let onGoToLesson: @MainActor () -> Void

    internal init(
        entry: VaultCardCatalogEntry,
        onGoToLesson: @escaping @MainActor () -> Void
    ) {
        self.entry = entry
        self.onGoToLesson = onGoToLesson
    }

    internal var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: entry.pillar.rawValue)
        let unitFace = PathUnitVisualPalette.palette(for: entry.pillar).face
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        ScrollView {
            CraftSurfaceCardView(isInset: false) {
                VStack(spacing: SharedDesignTokens.Space.sm16) {
                    RaycastSquircleIconView(
                        symbolName: "lock.fill",
                        palette: palette,
                        size: 52
                    )

                    SemanticStatusBadgeView(
                        label: "\(entry.pillar.learningUnitLabel) · 知识卡 \(entry.card.formattedNumber)",
                        tone: .neutral,
                        systemImage: "book.closed.fill"
                    )

                    Text("学习对应课程后解锁此知识点")
                        .font(SharedTypography.sectionTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("完成第 \(entry.chapterCode) 课「\(entry.chapterTitle)」后，本张知识点笔记与上线核对清单会自动沉淀到你的笔记库中。")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineSpacing(4)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)

                    Button(action: onGoToLesson) {
                        Label("前往第 \(entry.chapterCode) 课学习解锁", systemImage: "book.fill")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(Color.white)
                            .padding(.horizontal, SharedDesignTokens.Space.sm16)
                            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(unitFace) }
                            .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .padding(.top, SharedDesignTokens.Space.xs8)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, SharedDesignTokens.Space.sm16)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: 640)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
    }
}
