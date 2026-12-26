import SwiftUI

/// Single-surface concept card switching smoothly between plain-language understanding
/// (`通俗理解`) and raw protocol payload view (`协议视角`), followed by key takeaways.
/// Leaf-localized `@State` ensures 120Hz switches re-evaluate only this card.
public struct DualPerspectiveCardView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var switchNamespace
    @State private var showsModelView = false

    private let conceptBlock: ConceptBlock
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let onPerspectiveExplored: (@MainActor () -> Void)?

    public init(
        conceptBlock: ConceptBlock,
        palette: SharedDesignTokens.WorldSpacePalette,
        onPerspectiveExplored: (@MainActor () -> Void)? = nil
    ) {
        self.conceptBlock = conceptBlock
        self.palette = palette
        self.onPerspectiveExplored = onPerspectiveExplored
    }

    public var body: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                conceptHeader
                perspectiveSwitcher
                perspectiveContent
                if !conceptBlock.keyPoints.isEmpty {
                    Rectangle()
                        .fill(SharedDesignTokens.borderHairline)
                        .frame(height: 1)
                    keyPointsSection
                }
            }
        }
        .sensoryFeedback(.selection, trigger: showsModelView)
    }

    private var conceptHeader: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(conceptBlock.sectionTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(conceptBlock.plainExplanation)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var perspectiveSwitcher: some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                humanTabButton
                modelTabButton
            }
            VStack(spacing: SharedDesignTokens.Space.xxs4) {
                humanTabButton
                modelTabButton
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background {
            trackShape.fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        }
    }

    private var humanTabButton: some View {
        switcherButton(
            title: "通俗理解",
            symbolName: "text.alignleft",
            isSelected: !showsModelView,
            targetShowsModel: false
        )
    }

    private var modelTabButton: some View {
        switcherButton(
            title: "协议视角",
            symbolName: "chevron.left.forwardslash.chevron.right",
            isSelected: showsModelView,
            targetShowsModel: true
        )
    }

    private func switcherButton(
        title: String,
        symbolName: String,
        isSelected: Bool,
        targetShowsModel: Bool
    ) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return Button {
            guard showsModelView != targetShowsModel else { return }
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                showsModelView = targetShowsModel
            }
            if targetShowsModel {
                onPerspectiveExplored?()
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? palette.accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)

                Text(title)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
            .background {
                if isSelected {
                    if reduceMotion {
                        ZStack {
                            pillShape.fill(SharedDesignTokens.surfaceCard)
                            pillShape.fill(palette.accent.opacity(0.08))
                        }
                    } else {
                        ZStack {
                            pillShape.fill(SharedDesignTokens.surfaceCard)
                            pillShape.fill(palette.accent.opacity(0.08))
                        }
                        .matchedGeometryEffect(id: "dual-perspective-pill", in: switchNamespace)
                    }
                }
            }
            .overlay {
                if isSelected {
                    pillShape.strokeBorder(palette.accent, lineWidth: differentiateWithoutColor ? 2 : 1.5)
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("切换至\(title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private var perspectiveContent: some View {
        if showsModelView {
            modelPerspectiveContent
                .transition(.opacity)
        } else {
            Text(conceptBlock.humanViewSummary)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
                .transition(.opacity)
        }
    }

    private var modelPerspectiveContent: some View {
        let codeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("左右滑动查看完整报文")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            ScrollView(.horizontal) {
                Text(conceptBlock.modelViewMono)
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
        .background { codeShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { codeShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var keyPointsSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("关键要点")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(conceptBlock.keyPoints.enumerated()), id: \.offset) { index, point in
                    keyPointRow(index: index, text: point)
                }
            }
        }
    }

    private func keyPointRow(index: Int, text: String) -> some View {
        let marker = index + 1 < 10 ? "0\(index + 1)" : "\(index + 1)"
        let badgeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Text(marker)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minWidth: 28, minHeight: 24)
                .background {
                    ZStack {
                        badgeShape.fill(SharedDesignTokens.surfaceCard)
                        badgeShape.fill(palette.accent.opacity(0.08))
                    }
                }
                .overlay {
                    badgeShape.strokeBorder(palette.accent.opacity(0.55), lineWidth: 1)
                }
                .accessibilityHidden(true)

            Text(text)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
