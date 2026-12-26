import SwiftUI

/// Dedicated Practice Arena ("沙盒") tab hosting the 4 interactive protocol and
/// harness simulators inside the calibrated `ArcSpaceFrameView` bezel.
public struct PracticeArenaHostView: View {
    private let appState: AppStateStore

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var labSwitcherNamespace

    @State private var selectedLab: PracticeLabKind = .toxicSchemaAuditor

    public init(appState: AppStateStore) {
        self.appState = appState
    }

    public var body: some View {
        let store = appState
        let pillar = appState.activePillar
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)

        ArcSpaceFrameView(activePillar: pillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    headerRow(pillar: pillar, palette: palette)
                    RaycastCommandBarView(
                        activePillar: pillar,
                        resultCount: appState.manifest?.totalChapters ?? 63,
                        onActivate: { store.openCommandPalette() }
                    )
                    worldContextBanner(pillar: pillar, palette: palette)
                    labSwitcherBar(palette: palette)
                    activeLabDescriptionCard(palette: palette)
                    activeLabStage
                }
                .frame(maxWidth: 860, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
        }
        .adaptiveNavigationBarHidden()
        .sensoryFeedback(.selection, trigger: selectedLab)
    }

    private func headerRow(
        pillar: PillarID,
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .bottom, spacing: SharedDesignTokens.Space.compact12) {
                titleStack(pillar: pillar, accent: palette.accent)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                arenaCountBadge(accent: palette.accent)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                titleStack(pillar: pillar, accent: palette.accent)
                arenaCountBadge(accent: palette.accent)
            }
        }
    }

    private func titleStack(pillar: PillarID, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: pillar.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(pillar.actLabel)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            Text("协议与外骨骼沙盒")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func arenaCountBadge(accent: Color) -> some View {
        SemanticStatusBadgeView(
            label: "4 座交互实验室",
            tone: .accent(accent),
            systemImage: "slider.horizontal.3"
        )
    }

    private func worldContextBanner(
        pillar: PillarID,
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let recommended = PracticeLabKind.recommended(for: pillar)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(
                        symbolName: pillar.symbolName,
                        palette: palette,
                        size: 44
                    )

                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("\(pillar.worldCode) · \(pillar.shortTitle)")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text(pillar.conciseSummary)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                if recommended != selectedLab {
                    let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    Button {
                        selectLab(recommended)
                    } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: recommended.symbolName)
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(palette.accent)
                                .accessibilityHidden(true)
                            Text("切至本世界推荐：\(recommended.shortTitle)")
                                .font(SharedTypography.footnote.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background {
                            ZStack {
                                buttonShape.fill(SharedDesignTokens.surfaceCard)
                                buttonShape.fill(palette.accent.opacity(0.08))
                            }
                        }
                        .overlay {
                            buttonShape.strokeBorder(
                                palette.accent,
                                lineWidth: differentiateWithoutColor ? 2 : 1.5
                            )
                        }
                    }
                    .buttonStyle(TactilePressButtonStyle())
                }
            }
        }
    }

    private func labSwitcherBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(PracticeLabKind.allCases) { lab in
                    labSwitchPill(lab: lab, accent: palette.accent)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func labSwitchPill(lab: PracticeLabKind, accent: Color) -> some View {
        let isSelected = selectedLab == lab
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button {
            selectLab(lab)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: lab.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(lab.shortTitle)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background {
                if isSelected {
                    ZStack {
                        shape.fill(SharedDesignTokens.surfaceCard)
                        shape.fill(accent.opacity(0.08))
                    }
                    .matchedGeometryEffect(
                        id: reduceMotion ? "lab-selected-\(lab.id)" : "active-lab-pill",
                        in: labSwitcherNamespace
                    )
                } else {
                    shape.fill(SharedDesignTokens.surfaceCard)
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? accent : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("\(lab.fullTitle)，\(lab.subtitle)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func activeLabDescriptionCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(selectedLab.fullTitle)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Text(selectedLab.subtitle)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var activeLabStage: some View {
        switch selectedLab {
        case .toxicSchemaAuditor:
            ToxicSchemaAuditorLabView()
        case .packetCapsuleAssembler:
            PacketCapsuleAssemblerView()
        case .a2aTaskLifecycle:
            A2ATaskLifecycleSimView()
        case .harnessTraceScrubber:
            HarnessTraceScrubberLabView()
        }
    }

    private func selectLab(_ lab: PracticeLabKind) {
        guard selectedLab != lab else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedLab = lab
        }
    }
}
