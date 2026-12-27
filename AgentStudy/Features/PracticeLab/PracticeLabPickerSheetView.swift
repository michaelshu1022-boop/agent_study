import SwiftUI

/// Collapsible visual lab switcher sheet grouping the 6 interactive labs into two scannable
/// categories with per-lab themed squircle emblems and recommended-for-unit badges.
public struct PracticeLabPickerSheetView: View {
    private let selectedLab: PracticeLabKind
    private let recommendedLab: PracticeLabKind
    private let activePillar: PillarID
    private let onSelect: @MainActor (PracticeLabKind) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private static let coreProtocolLabs: [PracticeLabKind] = [
        .toxicSchemaAuditor,
        .packetCapsuleAssembler,
        .a2aTaskLifecycle,
        .harnessTraceScrubber
    ]

    private static let paradigmAndReplayLabs: [PracticeLabKind] = [
        .agentParadigmLab,
        .incidentReplayDesk
    ]

    public init(
        selectedLab: PracticeLabKind,
        recommendedLab: PracticeLabKind,
        activePillar: PillarID,
        onSelect: @escaping @MainActor (PracticeLabKind) -> Void
    ) {
        self.selectedLab = selectedLab
        self.recommendedLab = recommendedLab
        self.activePillar = activePillar
        self.onSelect = onSelect
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: activePillar.rawValue)

        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                sheetHeader
                labGroupSection(
                    title: "核心协议与运行控制 (4)",
                    labs: Self.coreProtocolLabs,
                    accent: palette.accent
                )
                labGroupSection(
                    title: "架构与故障排查 (2)",
                    labs: Self.paradigmAndReplayLabs,
                    accent: palette.accent
                )
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .scrollIndicators(.hidden)
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(SharedDesignTokens.Radius.card)
        .presentationBackground(SharedDesignTokens.canvasPrimary)
    }

    private var sheetHeader: some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text("切换练习专题")
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Text("当前单元：\(activePillar.learningUnitLabel) · \(activePillar.shortTitle)")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Button(action: handleDismiss) {
                Label("关闭专题列表", systemImage: "xmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private func labGroupSection(
        title: String,
        labs: [PracticeLabKind],
        accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(title)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(labs) { lab in
                    labOptionRow(lab: lab, accent: accent)
                }
            }
        }
    }

    private func labOptionRow(lab: PracticeLabKind, accent: Color) -> some View {
        let isSelected = lab == selectedLab
        let isRecommended = lab == recommendedLab
        let labPalette = palette(for: lab)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        return Button { chooseLab(lab) } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(symbolName: lab.symbolName, palette: labPalette, size: 42)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Text(lab.fullTitle)
                                .font(SharedTypography.cardTitle)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            if isRecommended {
                                recommendedBadge(accent: accent)
                            }
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            Text(lab.fullTitle)
                                .font(SharedTypography.cardTitle)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            if isRecommended {
                                recommendedBadge(accent: accent)
                            }
                        }
                    }

                    Text(lab.subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    if isSelected { shape.fill(accent.opacity(0.08)) }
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
        .accessibilityLabel("\(lab.fullTitle)，\(lab.subtitle)\(isRecommended ? "，本单元推荐" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func palette(for lab: PracticeLabKind) -> SharedDesignTokens.WorldSpacePalette {
        switch lab {
        case .toxicSchemaAuditor:
            return SharedDesignTokens.spacePalette(for: PillarID.toolsEnvironment.rawValue)
        case .packetCapsuleAssembler:
            return SharedDesignTokens.spacePalette(for: PillarID.llmFoundations.rawValue)
        case .a2aTaskLifecycle:
            return SharedDesignTokens.spacePalette(for: PillarID.multiAgentSystems.rawValue)
        case .harnessTraceScrubber:
            return SharedDesignTokens.spacePalette(for: PillarID.evalReliability.rawValue)
        case .agentParadigmLab:
            return SharedDesignTokens.spacePalette(for: PillarID.agenticWorkflow.rawValue)
        case .incidentReplayDesk:
            return SharedDesignTokens.spacePalette(for: PillarID.productionEngineering.rawValue)
        }
    }

    private func recommendedBadge(accent: Color) -> some View {
        SemanticStatusBadgeView(
            label: "本单元推荐",
            tone: .accent(accent),
            systemImage: "sparkles"
        )
    }

    private func chooseLab(_ lab: PracticeLabKind) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            onSelect(lab)
        }
        dismiss()
    }

    private func handleDismiss() { dismiss() }
}
