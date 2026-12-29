import SwiftUI

/// Collapsible visual lab switcher sheet grouping all 9 Play-to-Learn interactive engineering
/// labs into three scannable categories with themed squircle emblems, gameplay tags, and unit recommendations.
public struct PracticeLabPickerSheetView: View {
    private let selectedLab: PracticeLabKind
    private let recommendedLab: PracticeLabKind
    private let activePillar: PillarID
    private let completedLabIDs: Set<String>
    private let onSelect: @MainActor (PracticeLabKind) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private static let playToLearnGames: [PracticeLabKind] = [
        .contextBudgetGame,
        .reflectionForgeGame,
        .errorTriageGame
    ]

    private static let protocolAndSecurityLabs: [PracticeLabKind] = [
        .toxicSchemaAuditor,
        .packetCapsuleAssembler,
        .a2aTaskLifecycle
    ]

    private static let guardrailsAndOpsLabs: [PracticeLabKind] = [
        .harnessTraceScrubber,
        .agentParadigmLab,
        .incidentReplayDesk
    ]

    public init(
        selectedLab: PracticeLabKind,
        recommendedLab: PracticeLabKind,
        activePillar: PillarID,
        completedLabIDs: Set<String> = [],
        onSelect: @escaping @MainActor (PracticeLabKind) -> Void
    ) {
        self.selectedLab = selectedLab
        self.recommendedLab = recommendedLab
        self.activePillar = activePillar
        self.completedLabIDs = completedLabIDs
        self.onSelect = onSelect
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: activePillar.rawValue)

        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                sheetHeader
                labGroupSection(
                    title: "边玩边练 · 核心互动游戏 (3)",
                    labs: Self.playToLearnGames,
                    accent: palette.accent
                )
                labGroupSection(
                    title: "协议、安全与状态沙盒 (3)",
                    labs: Self.protocolAndSecurityLabs,
                    accent: palette.accent
                )
                labGroupSection(
                    title: "护栏、范式与故障复盘 (3)",
                    labs: Self.guardrailsAndOpsLabs,
                    accent: palette.accent
                )
            }
            .padding(SharedDesignTokens.Space.sm16)
            .padding(.bottom, SharedDesignTokens.Space.lg32)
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
                Text("切换互动实验（共 9 个）")
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Text("当前单元：\(activePillar.learningUnitLabel) · \(activePillar.shortTitle) · 已通关 \(completedLabIDs.count)/\(PracticeLabKind.allCases.count)")
                    .font(SharedTypography.footnote)
                    .monospacedDigit()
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
        let isCompleted = completedLabIDs.contains(lab.rawValue)
        let labPalette = SharedDesignTokens.spacePalette(for: lab.primaryPillar.rawValue)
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
                            if isCompleted {
                                completedBadge
                            }
                            gameTagBadge(lab: lab, labAccent: labPalette.accent)
                            if isRecommended {
                                recommendedBadge(accent: accent)
                            }
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            Text(lab.fullTitle)
                                .font(SharedTypography.cardTitle)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                            HStack(spacing: SharedDesignTokens.Space.xs8) {
                                if isCompleted {
                                    completedBadge
                                }
                                gameTagBadge(lab: lab, labAccent: labPalette.accent)
                                if isRecommended {
                                    recommendedBadge(accent: accent)
                                }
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
        .accessibilityLabel("\(lab.fullTitle)，玩法：\(lab.gameTag)\(isCompleted ? "，已通关" : "")，\(lab.subtitle)\(isRecommended ? "，本单元推荐" : "")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var completedBadge: some View {
        SemanticStatusBadgeView(
            label: "已通关",
            tone: .verified,
            systemImage: "checkmark.seal.fill"
        )
    }

    private func gameTagBadge(lab: PracticeLabKind, labAccent: Color) -> some View {
        SemanticStatusBadgeView(
            label: lab.gameTag,
            tone: .accent(labAccent)
        )
    }

    private func recommendedBadge(accent: Color) -> some View {
        SemanticStatusBadgeView(
            label: "推荐",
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
