import SwiftUI

/// Unrestricted free exploration lab letting learners freely pair 2026 open protocols
/// with Agent execution paradigms and save synthesized blueprints into personal notes.
public struct LearningPlaygroundView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let injectedAppState: AppStateStore?
    private let isEmbeddedInPracticeHub: Bool

    @State private var selectedProtocol: PlaygroundProtocolOption
    @State private var selectedParadigm: PlaygroundParadigmOption
    @State private var pendingDraftNote: PersonalNote?

    public init(
        appState: AppStateStore? = nil,
        isEmbeddedInPracticeHub: Bool = false,
        initialProtocol: PlaygroundProtocolOption = .mcp2026,
        initialParadigm: PlaygroundParadigmOption = .reactLoop
    ) {
        self.injectedAppState = appState
        self.isEmbeddedInPracticeHub = isEmbeddedInPracticeHub
        self._selectedProtocol = State(initialValue: initialProtocol)
        self._selectedParadigm = State(initialValue: initialParadigm)
    }

    private var resolvedAppState: AppStateStore? { injectedAppState ?? environmentAppState }

    private var currentBlueprint: PlaygroundArchitectureBlueprint {
        PlaygroundBlueprintEngine.synthesize(protocolOption: selectedProtocol, paradigm: selectedParadigm)
    }

    private var activePalette: PathUnitVisualPalette {
        PathUnitVisualPalette.palette(for: selectedProtocol.primaryPillar)
    }

    public var body: some View {
        let blueprint = currentBlueprint
        let maxContentWidth: CGFloat = horizontalSizeClass == .regular ? 760 : .infinity

        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                headerSection
                protocolSelectorSection
                paradigmSelectorSection
                blueprintResultCard(blueprint: blueprint)
                saveBlueprintButton(blueprint: blueprint)
            }
            .frame(maxWidth: maxContentWidth, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.top, isEmbeddedInPracticeHub ? SharedDesignTokens.Space.xs8 : SharedDesignTokens.Space.sm16)
            .padding(.bottom, SharedDesignTokens.Space.xl48)
        }
        .scrollIndicators(.hidden)
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .sensoryFeedback(.selection, trigger: selectedProtocol)
        .sensoryFeedback(.selection, trigger: selectedParadigm)
        .sheet(item: $pendingDraftNote) { draft in
            if let appState = resolvedAppState {
                PersonalNoteEditorView(note: draft, appState: appState)
            }
        }
    }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            if !isEmbeddedInPracticeHub {
                Text("自由实验室")
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            Text("自由组合 2026 开放协议与 Agent 协作范式，不受课程顺序限制，实时生成协议报文与安全基线。")
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var protocolSelectorSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            sectionHeading("1. 选择协议层", detail: selectedProtocol.shortSubtitle)
            selectorGrid {
                ForEach(PlaygroundProtocolOption.allCases) { option in
                    selectorChip(
                        title: option.title, symbolName: option.symbolName,
                        isSelected: selectedProtocol == option,
                        accessibilityHint: "切换到 \(option.title)，\(option.shortSubtitle)"
                    ) { selectProtocol(option) }
                }
            }
        }
    }

    private var paradigmSelectorSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            sectionHeading("2. 选择协作范式", detail: "对比人机控制权与上下文边界")
            selectorGrid {
                ForEach(PlaygroundParadigmOption.allCases) { option in
                    selectorChip(
                        title: option.title, symbolName: option.symbolName,
                        isSelected: selectedParadigm == option,
                        accessibilityHint: "切换到 \(option.title) 协作范式"
                    ) { selectParadigm(option) }
                }
            }
        }
    }

    @ViewBuilder
    private func selectorGrid<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { content() }
        } else {
            let minWidth: CGFloat = horizontalSizeClass == .regular ? 156 : 144
            let columns = [GridItem(.adaptive(minimum: minWidth), spacing: SharedDesignTokens.Space.xs8)]
            LazyVGrid(columns: columns, alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { content() }
        }
    }

    private func sectionHeading(_ title: String, detail: String) -> some View {
        let heading = Text(title)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                heading
                Text(detail).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
            }
            VStack(alignment: .leading, spacing: 2) {
                heading
                Text(detail).font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func selectorChip(
        title: String, symbolName: String, isSelected: Bool,
        accessibilityHint: String, action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let adaptiveAccent = activePalette.readableForeground(for: colorScheme)
        let iconName = (isSelected && differentiateWithoutColor) ? "checkmark.circle.fill" : symbolName

        let selectedStrokeColor = colorScheme == .dark ? activePalette.darkForeground.opacity(0.75) : activePalette.lip
        let selectedStrokeWidth: CGFloat = differentiateWithoutColor ? 2 : (colorScheme == .dark ? 1.5 : 1)

        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: iconName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? Color.white : adaptiveAccent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.footnote, design: .rounded).weight(isSelected ? .bold : .semibold))
                    .foregroundStyle(isSelected ? Color.white : SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { shape.fill(isSelected ? activePalette.face : SharedDesignTokens.surfaceCard) }
            .overlay {
                shape.strokeBorder(
                    isSelected ? selectedStrokeColor : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? selectedStrokeWidth : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(title)
        .accessibilityHint(accessibilityHint)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func blueprintResultCard(blueprint: PlaygroundArchitectureBlueprint) -> some View {
        let badgeTone = fitBadgeTone(for: blueprint.fitRating)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                blueprintHeaderRow(blueprint: blueprint, badgeTone: badgeTone)
                Text(blueprint.fitReason)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                detailBlock(title: "控制权边界", symbol: "person.badge.key.fill", body: blueprint.controlOwnership)
                wireTraceBlock(blueprint: blueprint)
                detailBlock(title: "延迟与成本画像", symbol: "gauge.with.needle.fill", body: blueprint.latencyAndCostProfile)
                detailBlock(title: "安全防线与运行时隔离", symbol: "shield.lefthalf.filled", body: blueprint.securityGuardrail)
                recommendedStackSection(stack: blueprint.recommendedStack)
            }
        }
    }

    private func blueprintHeaderRow(
        blueprint: PlaygroundArchitectureBlueprint, badgeTone: SemanticStatusTone
    ) -> some View {
        let titleView = Text(blueprint.combinationTitle)
            .font(SharedTypography.cardTitle.weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
        let badge = SemanticStatusBadgeView(
            label: blueprint.fitRating.label, tone: badgeTone, systemImage: blueprint.fitRating.symbolName
        )

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                titleView
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                badge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { titleView; badge }
        }
    }

    private func detailBlock(title: String, symbol: String, body: String) -> some View {
        let adaptiveAccent = activePalette.readableForeground(for: colorScheme)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbol)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(adaptiveAccent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            Text(body)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func wireTraceBlock(blueprint: PlaygroundArchitectureBlueprint) -> some View {
        let badgeLabel = blueprint.wireTraceLanguage.uppercased()
        let headerTitle = Text("协议报文 / 交接轨迹")
            .font(.system(.footnote, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkSecondary)
        let headerBadge = Text(badgeLabel)
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(activePalette.readableForeground(for: colorScheme))

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        headerTitle.lineLimit(1)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        headerBadge.lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        headerTitle.fixedSize(horizontal: false, vertical: true)
                        headerBadge.fixedSize(horizontal: false, vertical: true)
                    }
                }
                ScrollView(.horizontal) {
                    Text(blueprint.wireTraceSnippet)
                        .font(SharedTypography.protocolCode)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .textSelection(.enabled)
                        .fixedSize(horizontal: true, vertical: true)
                }
                .scrollIndicators(.hidden)
            }
        }
    }

    private func recommendedStackSection(stack: [String]) -> some View {
        let tagShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("2026 推荐技术栈")
                .font(.system(.footnote, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            ScrollView(.horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(stack, id: \.self) { item in
                        Text(item)
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .padding(.horizontal, SharedDesignTokens.Space.xs8)
                            .padding(.vertical, 6)
                            .background { tagShape.fill(SharedDesignTokens.surfaceInset) }
                            .overlay { tagShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func saveBlueprintButton(blueprint: PlaygroundArchitectureBlueprint) -> some View {
        let buttonShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button { openDraftNoteEditor(for: blueprint) } label: {
            Label("保存方案到我的笔记", systemImage: "square.and.pencil")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(Color.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background {
                    ZStack {
                        buttonShape.fill(activePalette.lip).offset(y: 4)
                        buttonShape.fill(activePalette.face)
                        if colorScheme == .dark {
                            buttonShape.strokeBorder(activePalette.darkForeground.opacity(0.75), lineWidth: 1.5)
                        }
                    }
                }
                .padding(.bottom, 4)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .disabled(resolvedAppState == nil)
        .accessibilityLabel("保存当前架构方案到我的笔记")
        .accessibilityHint("打开笔记编辑器，自动填入协议报文与工程验收清单")
    }

    private func fitBadgeTone(for rating: PlaygroundFitRating) -> SemanticStatusTone {
        switch rating {
        case .recommended: .verified
        case .situational: .accent(activePalette.readableForeground(for: colorScheme))
        case .caution: .warning
        }
    }

    private func selectProtocol(_ option: PlaygroundProtocolOption) {
        guard selectedProtocol != option else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedProtocol = option }
    }

    private func selectParadigm(_ option: PlaygroundParadigmOption) {
        guard selectedParadigm != option else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedParadigm = option }
    }

    private func openDraftNoteEditor(for blueprint: PlaygroundArchitectureBlueprint) {
        guard resolvedAppState != nil else { return }
        pendingDraftNote = blueprint.makeDraftNote()
    }
}
