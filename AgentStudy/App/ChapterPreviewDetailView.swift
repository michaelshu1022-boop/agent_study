import SwiftUI

/// Detailed preview view for a single finely split micro-chapter opened from the
/// world list or `⌘K` Command Palette during the P0 foundation milestone.
public struct ChapterPreviewDetailView: View {
    private let chapter: ChapterIndexEntry

    public init(chapter: ChapterIndexEntry) {
        self.chapter = chapter
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: chapter.pillar.rawValue)

        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                CraftSurfaceCardView {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                        HStack(spacing: SharedDesignTokens.Space.compact12) {
                            RaycastSquircleIconView(
                                symbolName: chapter.pillar.symbolName,
                                palette: palette,
                                size: 44
                            )
                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(chapter.pillar.worldCode) · 第 \(chapter.code) 节")
                                    .font(SharedTypography.protocolBadge)
                                    .foregroundStyle(palette.accent)
                                Text("预计学习时长 \(chapter.estimatedMinutes) 分钟")
                                    .font(SharedTypography.footnote)
                                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                            }
                        }

                        Text(chapter.title)
                            .font(SharedTypography.sectionTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)

                        Text("对应手账收藏卡 #\(String(format: "%02d", chapter.vaultCardNumber))：《\(chapter.vaultCardTitle)》")
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        Text("核心检索关键词")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)

                        Text(chapter.keywords.joined(separator: "  ·  "))
                            .font(SharedTypography.protocolCode)
                            .foregroundStyle(palette.accent)
                    }
                }

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        Text("当前版本说明（P0 底座）")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)

                        Text("本节章节索引、手账卡编号与全局检索已就绪；完整的 Craft 积木正文、报文抓包抽屉与交互演练题库将按计划在 P1 至 P3 阶段陆续载入。")
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
        .navigationTitle("第 \(chapter.code) 节")
        .navigationBarTitleDisplayMode(.inline)
    }
}
