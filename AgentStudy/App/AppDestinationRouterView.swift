import SwiftUI

/// Deduplicated navigation destination router shared by `CompactTabShellView` and
/// `RegularSplitShellView`, plus centralized tab display metadata forwarding for `PrimaryTab`.
public struct AppDestinationRouterView: View {
    private let destination: AppDestination
    private let appState: AppStateStore
    private let showsCompactWorldStrip: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .headline) private var headerSquircleSize: CGFloat = 46
    @ScaledMetric(relativeTo: .headline) private var capabilityIconSize: CGFloat = 24
    @State private var previewPillar: PillarID

    public init(
        destination: AppDestination,
        appState: AppStateStore,
        showsCompactWorldStrip: Bool = true
    ) {
        self.destination = destination
        self.appState = appState
        self.showsCompactWorldStrip = showsCompactWorldStrip
        _previewPillar = State(initialValue: appState.activePillar)
    }

    public nonisolated static func displayTitle(for tab: PrimaryTab) -> String {
        tab.title
    }

    public nonisolated static func displayAccessibilityLabel(for tab: PrimaryTab) -> String {
        tab.accessibilityLabel
    }

    public nonisolated static func displaySymbolName(for tab: PrimaryTab) -> String {
        tab.symbolName
    }

    @ViewBuilder
    public var body: some View {
        switch destination {
        case .worldOverview(let pillar):
            PathMapScreenView(
                appState: appState,
                showsCompactWorldStrip: showsCompactWorldStrip,
                hidesNavigationBar: false
            )
            .navigationTitle("\(pillar.worldCode) · \(pillar.shortTitle)")
            .navigationBarTitleDisplayMode(.inline)
            .task(id: pillar) {
                appState.selectPillar(pillar)
            }
        case .microLesson(let chapter):
            MicroLessonRunnerView(chapter: chapter, appState: appState)
        case .vaultCardDetail(let cardNumber):
            VaultCardDetailView(cardNumber: cardNumber, appState: appState)
        case .customizationStudio:
            customizationStudioView
        case .careerArena:
            CareerArenaScreenView(
                appState: appState,
                onJumpToPillar: { pillar in
                    appState.selectPillar(pillar)
                    appState.setPath([], for: .pathMap)
                    appState.selectTab(.pathMap)
                },
                onOpenParadigmLab: {
                    appState.requestPracticeLab("agentParadigmLab", pillar: .multiAgent)
                }
            )
        }
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var customizationStudioView: some View {
        let palette = SharedDesignTokens.spacePalette(for: previewPillar.rawValue)

        return ArcSpaceFrameView(activePillar: previewPillar) {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    bezelOverviewCard(palette: palette)
                    worldSwatchSelectorCard
                    dualDeviceCapabilityCard(palette: palette)
                }
                .frame(maxWidth: horizontalSizeClass == .regular ? 740 : .infinity, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.sm16)
                .padding(.bottom, SharedDesignTokens.Space.lg32)
            }
            .scrollIndicators(.hidden)
        }
        .navigationTitle("空间画框与双端预览")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: appState.activePillar)
    }

    private func bezelOverviewCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let clampedSize = min(max(headerSquircleSize, 40), 56)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    RaycastSquircleIconView(symbolName: previewPillar.symbolName, palette: palette, size: clampedSize)

                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("\(previewPillar.worldCode) · \(previewPillar.shortTitle)")
                            .font(SharedTypography.sectionTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(previewPillar.conciseSummary)
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { studioBadges }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { studioBadges }
                }
            }
        }
    }

    @ViewBuilder
    private var studioBadges: some View {
        SemanticStatusBadgeView(label: "Display P3 明暗校准", tone: .verified, systemImage: "checkmark.seal.fill")
        SemanticStatusBadgeView(label: previewPillar.actLabel, tone: .neutral, systemImage: "sparkles")
    }

    private var worldSwatchSelectorCard: some View {
        let columns = [GridItem(.adaptive(minimum: 148), spacing: SharedDesignTokens.Space.xs8)]

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text("九大世界 Arc 流体画框即时预览")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .accessibilityAddTraits(.isHeader)

                    Text("点击任意世界色块，实时预览外框渐变与连续圆角质感")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                LazyVGrid(columns: columns, spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(PillarID.allCases) { pillar in
                        worldSwatchButton(for: pillar)
                    }
                }
                .sensoryFeedback(.selection, trigger: previewPillar)
            }
        }
    }

    private func worldSwatchButton(for pillar: PillarID) -> some View {
        let itemPalette = SharedDesignTokens.spacePalette(for: pillar.rawValue)
        let isSelected = previewPillar == pillar
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeWidth: CGFloat = isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                previewPillar = pillar
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Circle()
                    .fill(itemPalette.bezelGradient)
                    .frame(width: 18, height: 18)
                    .overlay { Circle().strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .accessibilityHidden(true)

                Text(pillar.shortTitle)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                Spacer(minLength: SharedDesignTokens.Space.xxs4)

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(itemPalette.accent)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                if isSelected {
                    ZStack {
                        shape.fill(SharedDesignTokens.surfaceCard)
                        shape.fill(itemPalette.accent.opacity(0.08))
                    }
                } else {
                    shape.fill(SharedDesignTokens.surfaceInset)
                }
            }
            .overlay { shape.strokeBorder(isSelected ? itemPalette.accent : SharedDesignTokens.borderHairline, lineWidth: strokeWidth) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("预览 \(pillar.worldCode) \(pillar.shortTitle) 画框主题")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func dualDeviceCapabilityCard(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let isAlreadyActive = previewPillar == appState.activePillar
        let ctaShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("双设备自适应渲染规格")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .accessibilityAddTraits(.isHeader)

                deviceCapabilityRow(
                    symbolName: "iphone",
                    title: "iPhone 17 · iOS 26.2",
                    detail: "120Hz ProMotion 物理弹簧 · 灵动岛实况胶囊 · 滚动自动收起底栏",
                    accent: palette.accent
                )
                deviceCapabilityRow(
                    symbolName: "ipad.landscape",
                    title: "iPad Pro 10.5\" · iPadOS 17.7",
                    detail: "三幕侧边栏分屏状态提升 · 0pt 底部安全区自适应 · ⌘K / ⌘1–⌘4 键盘导航",
                    accent: palette.accent
                )

                Button {
                    appState.selectPillar(previewPillar)
                } label: {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: isAlreadyActive ? "checkmark.seal.fill" : "paintpalette.fill")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(isAlreadyActive ? SharedDesignTokens.statusVerified : onTerracottaForeground)
                            .accessibilityHidden(true)

                        Text(isAlreadyActive ? "已应用当前世界画框" : "应用 \(previewPillar.shortTitle) 为当前学习世界")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(isAlreadyActive ? SharedDesignTokens.inkPrimary : onTerracottaForeground)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .background {
                        ctaShape.fill(
                            isAlreadyActive ? SharedDesignTokens.surfaceCard : SharedDesignTokens.accentTerracotta
                        )
                    }
                    .overlay {
                        if isAlreadyActive {
                            ctaShape.strokeBorder(
                                differentiateWithoutColor
                                    ? SharedDesignTokens.statusVerified
                                    : SharedDesignTokens.borderHairline,
                                lineWidth: differentiateWithoutColor ? 1.5 : 1
                            )
                        }
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .disabled(isAlreadyActive)
                .accessibilityLabel(isAlreadyActive ? "当前已应用 \(previewPillar.shortTitle) 画框" : "应用 \(previewPillar.shortTitle) 为当前学习世界")
            }
        }
    }

    private func deviceCapabilityRow(symbolName: String, title: String, detail: String, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Image(systemName: symbolName)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(accent)
                .frame(minWidth: capabilityIconSize, minHeight: capabilityIconSize)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(title)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(detail)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }
}
