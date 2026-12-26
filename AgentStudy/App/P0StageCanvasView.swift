import SwiftUI

/// Primary `Arc × Raycast` workspace canvas rendered inside `ArcSpaceFrameView`.
/// Displays real decoded curriculum worlds, 63 micro-chapters, and starter FSRS flashcards.
public struct P0StageCanvasView: View {
    private let appState: AppStateStore
    private let activeTab: PrimaryTab
    private let showsCompactWorldStrip: Bool

    public init(
        appState: AppStateStore,
        activeTab: PrimaryTab,
        showsCompactWorldStrip: Bool
    ) {
        self.appState = appState
        self.activeTab = activeTab
        self.showsCompactWorldStrip = showsCompactWorldStrip
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                headerRow
                RaycastCommandBarView(
                    activePillar: appState.activePillar,
                    resultCount: appState.manifest?.totalChapters ?? 63,
                    onActivate: appState.openCommandPalette
                )

                if showsCompactWorldStrip {
                    compactWorldSwitcher
                }

                activeWorldBanner
                tabSpecificContent
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .scrollIndicators(.hidden)
    }

    private var headerRow: some View {
        let palette = SharedDesignTokens.spacePalette(for: appState.activePillar.rawValue)

        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(appState.activePillar.actLabel)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(palette.accent)
                Text(activeTab.title)
                    .font(SharedTypography.displayTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }

            Spacer()

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                metricPill(symbol: "flame.fill", value: "\(appState.streakDays) 天", tint: SharedDesignTokens.accentTerracotta)
                metricPill(symbol: "shield.lefthalf.filled", value: "\(appState.freezeShields)", tint: palette.accent)
            }
        }
    }

    private func metricPill(symbol: String, value: String, tint: Color) -> some View {
        let shape = Capsule()
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: symbol)
                .font(SharedTypography.footnote)
                .foregroundStyle(tint)
            Text(value)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .frame(minHeight: 32)
        .background(shape.fill(SharedDesignTokens.surfaceCard))
        .overlay(shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1))
    }

    private var compactWorldSwitcher: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(PillarID.allCases) { pillar in
                    let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
                    let isSelected = appState.activePillar == pillar
                    let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

                    Button {
                        appState.selectPillar(pillar)
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: pillar.symbolName)
                                .foregroundStyle(isSelected ? Color.white : palette.accent)
                            Text(pillar.shortTitle)
                                .font(SharedTypography.subheadline.weight(.semibold))
                                .foregroundStyle(isSelected ? Color.white : SharedDesignTokens.inkPrimary)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(shape.fill(isSelected ? palette.accent : SharedDesignTokens.surfaceCard))
                        .overlay(shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: isSelected ? 0 : 1))
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .accessibilityLabel("切换至 \(pillar.worldCode) \(pillar.shortTitle)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var activeWorldBanner: some View {
        let pillar = appState.activePillar
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)

        return CraftSurfaceCardView {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(symbolName: pillar.symbolName, palette: palette, size: 46)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("\(pillar.worldCode) · \(pillar.shortTitle)")
                        .font(SharedTypography.sectionTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text(pillar.conciseSummary)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
        }
    }

    @ViewBuilder
    private var tabSpecificContent: some View {
        if let errorText = appState.curriculumLoadMessage {
            CraftSurfaceCardView(isInset: true) {
                Text(errorText)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.statusFault)
            }
        } else if activeTab == .reviewClinic {
            flashcardPreviewList
        } else if let world = appState.activeWorldSummary {
            chapterList(for: world)
        } else {
            CraftSurfaceCardView(isInset: true) {
                ProgressView("正在载入本地 63 节课程索引…")
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
        }
    }

    private func chapterList(for world: WorldSummary) -> some View {
        let palette = SharedDesignTokens.spacePalette(for: world.id.rawValue)

        return LazyVStack(spacing: SharedDesignTokens.Space.compact12) {
            ForEach(world.chapters) { chapter in
                NavigationLink(value: AppDestination.chapterPreview(chapter)) {
                    CraftSurfaceCardView {
                        HStack(spacing: SharedDesignTokens.Space.compact12) {
                            Text(chapter.code)
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(palette.accent)
                                .frame(width: 38, alignment: .leading)

                            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                                Text(chapter.title)
                                    .font(SharedTypography.cardTitle)
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .multilineTextAlignment(.leading)

                                Text("手账卡 #\(String(format: "%02d", chapter.vaultCardNumber)) · \(chapter.vaultCardTitle) · 约 \(chapter.estimatedMinutes) 分钟")
                                    .font(SharedTypography.footnote)
                                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                                    .lineLimit(2)
                            }

                            Spacer(minLength: SharedDesignTokens.Space.xs8)

                            Image(systemName: "chevron.right")
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                        }
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    }
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private var flashcardPreviewList: some View {
        LazyVStack(spacing: SharedDesignTokens.Space.compact12) {
            ForEach(appState.flashcards) { card in
                let palette = SharedDesignTokens.spacePalette(for: card.pillar.rawValue)
                CraftSurfaceCardView {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        HStack {
                            Text(card.protocolHint)
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(palette.accent)
                            Spacer()
                            Text("第 \(card.chapterCode) 节")
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                        }
                        Text(card.prompt)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text(card.takeaway)
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }
            }
        }
    }
}
