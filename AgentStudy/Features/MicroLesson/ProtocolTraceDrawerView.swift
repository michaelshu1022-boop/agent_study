import SwiftUI

/// Collapsible Craft protocol inspection drawer ("掀开引擎盖").
/// Renders `drawer.drawerTitle` verbatim (zero prefix duplication), provides horizontally
/// scrollable `SF Mono` wire traces with `ShareLink`, and displays numbered annotations.
public struct ProtocolTraceDrawerView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var iconBadgeSize: CGFloat = 36
    @Binding private var isExpanded: Bool

    private let drawer: ProtocolDrawerBlock
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let onExpanded: (@MainActor () -> Void)?

    public init(
        drawer: ProtocolDrawerBlock,
        palette: SharedDesignTokens.WorldSpacePalette,
        isExpanded: Binding<Bool>,
        onExpanded: (@MainActor () -> Void)? = nil
    ) {
        self.drawer = drawer
        self.palette = palette
        self._isExpanded = isExpanded
        self.onExpanded = onExpanded
    }

    public var body: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                drawerHeaderButton

                if isExpanded {
                    expandedDrawerBody
                        .transition(
                            reduceMotion
                                ? .opacity
                                : .opacity.combined(with: .move(edge: .top))
                        )
                }
            }
        }
        .sensoryFeedback(.selection, trigger: isExpanded)
    }

    private var drawerHeaderButton: some View {
        Button {
            let nextExpanded = !isExpanded
            withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                isExpanded = nextExpanded
            }
            if nextExpanded {
                onExpanded?()
            }
        } label: {
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                            drawerLeadingIcon
                            Spacer(minLength: SharedDesignTokens.Space.xs8)
                            drawerToggleIndicator
                        }
                        drawerTitleColumn
                    }
                } else {
                    HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                        drawerLeadingIcon
                        drawerTitleColumn
                        drawerToggleIndicator
                    }
                }
            }
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("\(drawer.drawerTitle)，\(drawer.protocolLabel)")
        .accessibilityValue(isExpanded ? "已展开" : "已收起")
        .accessibilityHint("轻点展开或收起原始协议报文与逐行注释")
    }

    private var drawerTitleColumn: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(drawer.drawerTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Text(drawer.protocolLabel)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var drawerLeadingIcon: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Image(systemName: "doc.text.magnifyingglass")
            .font(SharedTypography.cardTitle)
            .foregroundStyle(palette.accent)
            .padding(SharedDesignTokens.Space.xxs4)
            .frame(minWidth: iconBadgeSize, minHeight: iconBadgeSize)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    shape.fill(palette.accent.opacity(0.08))
                }
            }
            .overlay { shape.strokeBorder(palette.accent.opacity(0.35), lineWidth: 1) }
            .accessibilityHidden(true)
    }

    private var drawerToggleIndicator: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Text(isExpanded ? "收起" : "掀开")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(isExpanded ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)

            Image(systemName: "chevron.down")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(isExpanded ? palette.accent : SharedDesignTokens.inkSecondary)
                .rotationEffect(.degrees(isExpanded ? 180 : 0))
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            shape.fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        }
        .accessibilityHidden(true)
    }

    private var expandedDrawerBody: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            wireTraceWell

            if !drawer.annotations.isEmpty {
                annotationsSection
            }
        }
    }

    private var wireTraceWell: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    traceCaption
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    shareTraceButton
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    traceCaption
                    shareTraceButton
                }
            }

            ScrollView(.horizontal) {
                Text(drawer.monoPayload)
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
        .background {
            shape.fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        }
    }

    private var traceCaption: some View {
        Text("原始协议报文 · 左右滑动查看完整报文")
            .font(SharedTypography.footnote)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var shareTraceButton: some View {
        ShareLink(item: drawer.monoPayload) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "square.and.arrow.up")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text("分享报文")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .accessibilityLabel("分享原始协议报文")
    }

    private var annotationsSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("逐行抓包注解")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ForEach(drawer.annotations) { annotation in
                    annotationRow(annotation)
                }
            }
        }
    }

    private func annotationRow(_ annotation: ProtocolAnnotation) -> some View {
        let markerShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Text(annotation.marker)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minWidth: 30, minHeight: 24)
                .background {
                    ZStack {
                        markerShape.fill(SharedDesignTokens.surfaceCard)
                        markerShape.fill(palette.accent.opacity(0.08))
                    }
                }
                .overlay {
                    markerShape.strokeBorder(palette.accent.opacity(0.55), lineWidth: 1)
                }
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(annotation.label)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(annotation.detail)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
