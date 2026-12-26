import SwiftUI

/// Collectible `#01–#63` Vault Card unlock celebration sheet with embossed bookplate styling,
/// horizontally scrollable protocol template, production checklist, optional Cross-Version
/// Evolution Tip card (stacked vertical inset wells), favorite persistence, and next-lesson CTA.
public struct MicroLessonTakeawaySheetView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var celebrationPulse = 0

    private let lesson: MicroLesson
    private let nextChapter: ChapterIndexEntry?
    private let isFavorited: Bool
    private let onToggleFavorite: @MainActor () -> Void
    private let onContinueNext: (@MainActor (ChapterIndexEntry) -> Void)?
    private let onReturnToMap: @MainActor () -> Void

    public init(
        lesson: MicroLesson,
        nextChapter: ChapterIndexEntry?,
        isFavorited: Bool,
        onToggleFavorite: @escaping @MainActor () -> Void,
        onContinueNext: (@MainActor (ChapterIndexEntry) -> Void)? = nil,
        onReturnToMap: @escaping @MainActor () -> Void
    ) {
        self.lesson = lesson
        self.nextChapter = nextChapter
        self.isFavorited = isFavorited
        self.onToggleFavorite = onToggleFavorite
        self.onContinueNext = onContinueNext
        self.onReturnToMap = onReturnToMap
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: lesson.pillar.rawValue)

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    collectibleVaultCard(palette: palette)
                    productionChecklistCard(palette: palette)
                    if let tip = lesson.evolutionTip {
                        evolutionTipCard(tip: tip)
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: 720, alignment: .leading)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .adaptiveBottomActionBar {
                bottomActionControls(palette: palette)
            }
            .navigationTitle("\(lesson.vaultCard.formattedNumber) 手账卡已入库")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭手账卡", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .task {
            if !reduceMotion { celebrationPulse += 1 }
        }
    }

    private func collectibleVaultCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                cardTopBar(palette: palette)

                Text(lesson.vaultCard.title)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("一句话保命口诀")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                        Text(lesson.vaultCard.oneLineMantra)
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .lineSpacing(4)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text(lesson.vaultCard.plainSummary)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)

                protocolTemplateWell

                if !lesson.vaultCard.tags.isEmpty { cardTagStrip }
            }
        }
        .overlay { cardShape.strokeBorder(palette.accent.opacity(0.45), lineWidth: 1) }
    }

    private func cardTopBar(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                cardIdentityHeader(palette: palette)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                cardTrailingActions
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                cardIdentityHeader(palette: palette)
                cardTrailingActions
            }
        }
    }

    private func cardIdentityHeader(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(symbolName: lesson.pillar.symbolName, palette: palette, size: 46)
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text("\(lesson.vaultCard.formattedNumber) · \(lesson.pillar.worldCode)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                SemanticStatusBadgeView(label: "典藏手账卡已解锁", tone: .verified, systemImage: "checkmark.seal.fill")
            }
        }
    }

    private var cardTrailingActions: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "checkmark.seal.fill")
                .font(SharedTypography.sectionTitle)
                .foregroundStyle(SharedDesignTokens.statusVerified)
                .symbolEffect(.bounce, options: .nonRepeating, value: celebrationPulse)
                .accessibilityHidden(true)

            Button(action: onToggleFavorite) {
                Label(
                    isFavorited ? "取消收藏手账卡" : "收藏手账卡",
                    systemImage: isFavorited ? "bookmark.fill" : "bookmark"
                )
                .labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(isFavorited ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .sensoryFeedback(.selection, trigger: isFavorited)
        }
    }

    private var protocolTemplateWell: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("标准协议模板").font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("左右滑动查看完整报文").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("标准协议模板").font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("左右滑动查看完整报文").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }

            ScrollView(.horizontal) {
                Text(lesson.vaultCard.protocolTemplate)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: true, vertical: false)
                    .textSelection(.enabled)
                    .padding(.bottom, SharedDesignTokens.Space.xxs4)
            }
            .scrollIndicators(.visible)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var cardTagStrip: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(lesson.vaultCard.tags.enumerated()), id: \.offset) { _, tag in
                    Text(tag)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .padding(.horizontal, SharedDesignTokens.Space.xs8)
                        .padding(.vertical, SharedDesignTokens.Space.xxs4)
                        .background { shape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func productionChecklistCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let badge = SemanticStatusBadgeView(
            label: "\(lesson.vaultCard.productionChecklist.count) 项必检",
            tone: .accent(palette.accent),
            systemImage: "checklist"
        )
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text("上线前核对清单").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        badge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        Text("上线前核对清单").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        badge
                    }
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(Array(lesson.vaultCard.productionChecklist.enumerated()), id: \.offset) { _, checkItem in
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                            Image(systemName: "checkmark.circle.fill")
                                .font(SharedTypography.subheadline)
                                .foregroundStyle(SharedDesignTokens.statusVerified)
                                .accessibilityHidden(true)
                            Text(checkItem)
                                .font(SharedTypography.subheadline)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .lineSpacing(4)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
            }
        }
    }

    private func evolutionTipCard(tip: EvolutionTip) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                SemanticStatusBadgeView(label: tip.badgeMono, tone: .warning, systemImage: "arrow.triangle.2.circlepath")

                Text(tip.title)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    evolutionWell(label: "旧版行为", tone: .warning, symbolName: "clock.arrow.circlepath", bodyText: tip.legacyBehavior)
                    evolutionWell(label: "现代标准", tone: .verified, symbolName: "checkmark.seal.fill", bodyText: tip.modernStandard)
                    evolutionWell(label: "工程迁移动作", tone: .accent(SharedDesignTokens.accentTerracotta), symbolName: "arrow.right.circle.fill", bodyText: tip.migrationAction)
                }
            }
        }
        .overlay { cardShape.strokeBorder(SharedDesignTokens.statusWarning.opacity(0.45), lineWidth: 1) }
    }

    private func evolutionWell(label: String, tone: SemanticStatusTone, symbolName: String, bodyText: String) -> some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: label, tone: tone, systemImage: symbolName)
                Text(bodyText)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func bottomActionControls(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Group {
            if let next = nextChapter, let onContinueNext {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        returnMapButton(shape: buttonShape)
                        continueNextButton(next: next, palette: palette, shape: buttonShape, action: onContinueNext)
                    }
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        continueNextButton(next: next, palette: palette, shape: buttonShape, action: onContinueNext)
                        returnMapButton(shape: buttonShape)
                    }
                }
            } else {
                Button {
                    dismiss()
                    onReturnToMap()
                } label: {
                    Text("本节已收官 · 返回星图")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(onTerracottaForeground)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                        .background { buttonShape.fill(SharedDesignTokens.accentTerracotta) }
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
    }

    private func returnMapButton(shape: RoundedRectangle) -> some View {
        Button {
            dismiss()
            onReturnToMap()
        } label: {
            Text("返回星图")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func continueNextButton(
        next: ChapterIndexEntry,
        palette: SharedDesignTokens.WorldSpacePalette,
        shape: RoundedRectangle,
        action: @escaping @MainActor (ChapterIndexEntry) -> Void
    ) -> some View {
        Button { action(next) } label: {
            Text("继续下一节 · \(next.code)")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(onTerracottaForeground)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }
}
