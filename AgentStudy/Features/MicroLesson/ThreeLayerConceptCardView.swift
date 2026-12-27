import SwiftUI

/// Progressive 3-layer concept explanation card for MicroLesson Step 1 (`核心原理`).
/// Defaults to Layer 1 (`一句话理解`) for minimal cognitive load, expanding on demand
/// to Layer 2 (`生活化类比`) and Layer 3 (`技术细节`). Leaf-localized `@State` keeps
/// 120Hz layer transitions isolated to this card.
public struct ThreeLayerConceptCardView: View {
    public enum ExplanationLayer: Int, CaseIterable, Hashable, Identifiable, Sendable {
        case oneSentence = 0
        case analogy = 1
        case technical = 2

        public var id: Int { rawValue }
        public var title: String {
            switch self {
            case .oneSentence: "一句话理解"
            case .analogy: "生活化类比"
            case .technical: "技术细节"
            }
        }
        public var symbolName: String {
            switch self {
            case .oneSentence: "lightbulb.fill"
            case .analogy: "text.bubble.fill"
            case .technical: "chevron.left.forwardslash.chevron.right"
            }
        }
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Namespace private var layerNamespace
    @State private var selectedLayer: ExplanationLayer = .oneSentence

    private let lesson: MicroLesson
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let onLayerExplored: (@MainActor (ExplanationLayer) -> Void)?

    public init(
        lesson: MicroLesson,
        palette: SharedDesignTokens.WorldSpacePalette,
        onLayerExplored: (@MainActor (ExplanationLayer) -> Void)? = nil
    ) {
        self.lesson = lesson
        self.palette = palette
        self.onLayerExplored = onLayerExplored
    }

    public var body: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                cardHeader
                layerSwitcher
                activeLayerContent
            }
        }
        .sensoryFeedback(.selection, trigger: selectedLayer)
    }

    private var cardHeader: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(lesson.conceptBlock.sectionTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("按需切换三层讲解，先记住核心结论再看类比与细节")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var layerSwitcher: some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                ForEach(ExplanationLayer.allCases) { layerSegmentButton(for: $0) }
            }
            VStack(spacing: SharedDesignTokens.Space.xxs4) {
                ForEach(ExplanationLayer.allCases) { layerSegmentButton(for: $0) }
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func layerSegmentButton(for layer: ExplanationLayer) -> some View {
        let isSelected = selectedLayer == layer
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return Button {
            selectLayer(layer)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: layer.symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? palette.accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(layer.title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
            .background { if isSelected { activeSegmentFill(shape: pillShape) } }
            .overlay {
                if isSelected {
                    pillShape.strokeBorder(palette.accent, lineWidth: differentiateWithoutColor ? 2 : 1.5)
                }
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("切换至\(layer.title)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func activeSegmentFill(shape: RoundedRectangle) -> some View {
        let surface = ZStack {
            shape.fill(SharedDesignTokens.surfaceCard)
            shape.fill(palette.accent.opacity(0.08))
        }
        if reduceMotion {
            surface
        } else {
            surface.matchedGeometryEffect(id: "three-layer-active-pill", in: layerNamespace)
        }
    }

    @ViewBuilder
    private var activeLayerContent: some View {
        switch selectedLayer {
        case .oneSentence:
            oneSentenceLayerView.transition(.opacity)
        case .analogy:
            analogyLayerView.transition(.opacity)
        case .technical:
            technicalLayerView.transition(.opacity)
        }
    }

    private var oneSentenceLayerView: some View {
        let highlightShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "核心结论", tone: .accent(palette.accent), systemImage: "lightbulb.fill")
                Text(lesson.vaultCard.oneLineMantra)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { ZStack { highlightShape.fill(SharedDesignTokens.surfaceInset); highlightShape.fill(palette.accent.opacity(0.06)) } }
            .overlay { highlightShape.strokeBorder(palette.accent.opacity(0.30), lineWidth: 1) }

            Text(lesson.hookBlock.headline)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var analogyLayerView: some View {
        let noteShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text(lesson.conceptBlock.humanViewSummary)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "text.bubble.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text("场景说明")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                Text(lesson.hookBlock.body)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { noteShape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { noteShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
    }

    private var technicalLayerView: some View {
        let codeShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            Text(lesson.conceptBlock.plainExplanation)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(5)
                .fixedSize(horizontal: false, vertical: true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("左右滑动查看完整协议与代码结构")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                ScrollView(.horizontal) {
                    Text(lesson.conceptBlock.modelViewMono)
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

            if !lesson.conceptBlock.keyPoints.isEmpty { keyPointsList }
        }
    }

    private var keyPointsList: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("关键要点")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
            ForEach(Array(lesson.conceptBlock.keyPoints.enumerated()), id: \.offset) { index, point in
                keyPointRow(index: index, text: point)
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
                .background { ZStack { badgeShape.fill(SharedDesignTokens.surfaceCard); badgeShape.fill(palette.accent.opacity(0.08)) } }
                .overlay { badgeShape.strokeBorder(palette.accent.opacity(0.55), lineWidth: 1) }
                .accessibilityHidden(true)
            Text(text)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func selectLayer(_ layer: ExplanationLayer) {
        guard selectedLayer != layer else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedLayer = layer }
        onLayerExplored?(layer)
    }
}
