import SwiftUI

/// Compact 3-Act and 9-World switcher with matchedGeometryEffect selection indicators,
/// auto-centering scroll strip, and full AX5 vertical stacking collapse.
internal struct WorldActSwitcherBarView: View {
    private enum CurriculumAct: Int, CaseIterable, Identifiable {
        case act1 = 1
        case act2 = 2
        case act3 = 3

        var id: Int { rawValue }

        var shortBadge: String {
            switch self {
            case .act1: "第一幕"
            case .act2: "第二幕"
            case .act3: "第三幕"
            }
        }

        var subtitle: String {
            switch self {
            case .act1: "协议地基"
            case .act2: "系统与前沿"
            case .act3: "框架与求职"
            }
        }

        var accessibilityRange: String {
            switch self {
            case .act1: "世界 01 至 03"
            case .act2: "世界 04 至 06"
            case .act3: "世界 07 至 09"
            }
        }

        var pillars: [PillarID] {
            switch self {
            case .act1: [.mcp, .skills, .a2a]
            case .act2: [.agentHarness, .multiAgent, .frontierTopics]
            case .act3: [.reactLoopLangGraph, .piDeepSeekHarness, .careerInterviewArena]
            }
        }

        static func act(for pillar: PillarID) -> CurriculumAct {
            switch pillar {
            case .mcp, .skills, .a2a:
                return .act1
            case .agentHarness, .multiAgent, .frontierTopics:
                return .act2
            case .reactLoopLangGraph, .piDeepSeekHarness, .careerInterviewArena:
                return .act3
            }
        }
    }

    private let activePillar: PillarID
    private let completedCountByPillar: [PillarID: Int]
    private let totalCountByPillar: [PillarID: Int]
    private let onSelectPillar: @MainActor (PillarID) -> Void

    @Namespace private var switcherNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var pillIconSize: CGFloat = 28

    internal init(
        activePillar: PillarID,
        completedCountByPillar: [PillarID: Int],
        totalCountByPillar: [PillarID: Int],
        onSelectPillar: @escaping @MainActor (PillarID) -> Void
    ) {
        self.activePillar = activePillar
        self.completedCountByPillar = completedCountByPillar
        self.totalCountByPillar = totalCountByPillar
        self.onSelectPillar = onSelectPillar
    }

    internal var body: some View {
        let currentAct = CurriculumAct.act(for: activePillar)
        let activePalette = SharedDesignTokens.spacePalette(for: activePillar.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            actSelectorContainer(
                currentAct: currentAct,
                activeAccent: activePalette.accent
            )
            worldPillStrip(for: currentAct)
        }
        .sensoryFeedback(.selection, trigger: activePillar)
    }

    private func actSelectorContainer(
        currentAct: CurriculumAct,
        activeAccent: Color
    ) -> some View {
        let containerShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(CurriculumAct.allCases) { act in
                        actSegmentButton(
                            act: act,
                            isSelected: act == currentAct,
                            activeAccent: activeAccent
                        )
                    }
                }
            } else {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    ForEach(CurriculumAct.allCases) { act in
                        actSegmentButton(
                            act: act,
                            isSelected: act == currentAct,
                            activeAccent: activeAccent
                        )
                    }
                }
            }
        }
        .padding(SharedDesignTokens.Space.xxs4)
        .background {
            containerShape.fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            containerShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        }
    }

    private func actSegmentButton(
        act: CurriculumAct,
        isSelected: Bool,
        activeAccent: Color
    ) -> some View {
        Button {
            handleSelectAct(act, currentAct: CurriculumAct.act(for: activePillar))
        } label: {
            VStack(
                alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center,
                spacing: 2
            ) {
                Text(act.shortBadge)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                Text(act.subtitle)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(
                        isSelected
                            ? SharedDesignTokens.inkPrimary
                            : SharedDesignTokens.inkSecondary
                    )
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .minimumScaleFactor(0.85)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .frame(
                maxWidth: .infinity,
                minHeight: SharedDesignTokens.minimumTapTarget,
                alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .center
            )
            .background {
                activeActBackground(isSelected: isSelected, accent: activeAccent)
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .contentShape(.rect)
        .accessibilityLabel("\(act.shortBadge)，\(act.subtitle)，包含\(act.accessibilityRange)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func activeActBackground(isSelected: Bool, accent: Color) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.pill,
            style: .continuous
        )
        if isSelected {
            if reduceMotion {
                shape
                    .fill(SharedDesignTokens.surfaceCard)
                    .overlay {
                        shape.strokeBorder(accent.opacity(0.45), lineWidth: 1)
                    }
            } else {
                shape
                    .fill(SharedDesignTokens.surfaceCard)
                    .overlay {
                        shape.strokeBorder(accent.opacity(0.45), lineWidth: 1)
                    }
                    .matchedGeometryEffect(id: "activeActPill", in: switcherNamespace)
            }
        }
    }

    @ViewBuilder
    private func worldPillStrip(for act: CurriculumAct) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(act.pillars) { pillar in
                    worldPillButton(for: pillar, stretchesFullWidth: true)
                }
            }
        } else {
            ScrollViewReader { proxy in
                ScrollView(.horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(act.pillars) { pillar in
                            worldPillButton(for: pillar, stretchesFullWidth: false)
                                .id(pillar)
                        }
                    }
                    .padding(.vertical, 2)
                }
                .scrollIndicators(.hidden)
                .onChange(of: activePillar, initial: true) { _, newPillar in
                    withAnimation(
                        SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)
                    ) {
                        proxy.scrollTo(newPillar, anchor: .center)
                    }
                }
            }
        }
    }

    private func worldPillButton(
        for pillar: PillarID,
        stretchesFullWidth: Bool
    ) -> some View {
        let palette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let isSelected = pillar == activePillar
        let done = completedCountByPillar[pillar] ?? 0
        let total = totalCountByPillar[pillar] ?? 7
        let shape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )

        return Button {
            handleSelectWorld(pillar)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                RaycastSquircleIconView(
                    symbolName: pillar.symbolName,
                    palette: palette,
                    size: min(max(pillIconSize, 28), 40)
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(pillar.shortTitle)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    Text("\(pillar.worldCode) · \(done)/\(total)")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(
                            isSelected
                                ? SharedDesignTokens.inkPrimary
                                : SharedDesignTokens.inkSecondary
                        )
                }

                if stretchesFullWidth {
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(
                maxWidth: stretchesFullWidth ? .infinity : nil,
                minHeight: SharedDesignTokens.minimumTapTarget,
                alignment: .leading
            )
            .background {
                worldPillBackground(isSelected: isSelected, accent: palette.accent, shape: shape)
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .contentShape(.rect)
        .accessibilityLabel(
            "切换至 \(pillar.worldCode) \(pillar.shortTitle)，已完成 \(done) 节，共 \(total) 节"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    @ViewBuilder
    private func worldPillBackground(
        isSelected: Bool,
        accent: Color,
        shape: RoundedRectangle
    ) -> some View {
        if isSelected {
            let selectedSurface = ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(accent.opacity(differentiateWithoutColor ? 0.10 : 0.08))
            }
            .overlay {
                shape.strokeBorder(accent, lineWidth: differentiateWithoutColor ? 2 : 1.5)
            }

            if reduceMotion {
                selectedSurface
            } else {
                selectedSurface
                    .matchedGeometryEffect(id: "activeWorldChip", in: switcherNamespace)
            }
        } else {
            shape
                .fill(SharedDesignTokens.surfaceCard)
                .overlay {
                    shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                }
        }
    }

    private func handleSelectAct(_ targetAct: CurriculumAct, currentAct: CurriculumAct) {
        guard targetAct != currentAct else { return }
        let targetPillar = targetAct.pillars.first { pillar in
            let done = completedCountByPillar[pillar] ?? 0
            let total = totalCountByPillar[pillar] ?? 7
            return done < total
        } ?? targetAct.pillars[0]

        handleSelectWorld(targetPillar)
    }

    private func handleSelectWorld(_ pillar: PillarID) {
        guard pillar != activePillar else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            onSelectPillar(pillar)
        }
    }
}
