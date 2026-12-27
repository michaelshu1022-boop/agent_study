import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Duolingo-minimal borderless contextual AI Explain bottom sheet.
/// Runs 100% offline from current lesson or vault card context and supports
/// optional HTTPS remote synthesis through `RemoteAIExplainEndpointConfig`.
public struct AIExplainDrawerView: View {
    private let context: AIExplainContext
    private let service: any AIExplainServing
    private let remoteConfig: RemoteAIExplainEndpointConfig

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var selectedMode: AIExplainPromptMode
    @State private var response: AIExplainResponse
    @State private var isRefreshingRemote = false
    @State private var hasCopiedCode = false
    @State private var copyFeedbackToken = 0

    public init(
        context: AIExplainContext,
        initialMode: AIExplainPromptMode = .summary,
        service: any AIExplainServing = OfflineAIExplainService(),
        remoteConfig: RemoteAIExplainEndpointConfig = .disabled
    ) {
        self.context = context
        self.service = service
        self.remoteConfig = remoteConfig
        _selectedMode = State(initialValue: initialMode)
        _response = State(initialValue: service.explain(context: context, mode: initialMode))
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                headerRow
                titleSection
                promptChipsSection
                explanationCard
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: 720, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.hidden)
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(SharedDesignTokens.Radius.card)
        .presentationBackground(SharedDesignTokens.canvasPrimary)
        .sensoryFeedback(.selection, trigger: selectedMode)
        .sensoryFeedback(.success, trigger: copyFeedbackToken)
        .task(id: selectedMode) { await refreshRemoteIfEnabled(for: selectedMode) }
    }

    private var unitAccent: Color {
        PathUnitVisualPalette.palette(for: context.pillar).readableForeground(for: colorScheme)
    }

    private var headerRow: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: context.pillar.symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(unitAccent)
                    .accessibilityHidden(true)
                Text("AI 解析 · \(context.contextBadge)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(unitAccent)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .padding(.vertical, SharedDesignTokens.Space.xs8)
            .background { pillShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .accessibilityElement(children: .combine)
            .accessibilityLabel("AI 解析，当前关联 \(context.contextBadge)")

            Spacer(minLength: SharedDesignTokens.Space.xs8)

            Button { dismiss() } label: {
                Label("关闭 AI 解析", systemImage: "xmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private var titleSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(context.title)
                .font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)
            Text("已自动关联当前内容 · \(context.pillar.shortTitle)")
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var promptChipsSection: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(AIExplainPromptMode.allCases) { modeChipButton(for: $0) }
            }
        } else {
            let columns = [
                GridItem(.flexible(), spacing: SharedDesignTokens.Space.xs8),
                GridItem(.flexible(), spacing: SharedDesignTokens.Space.xs8)
            ]
            LazyVGrid(columns: columns, spacing: SharedDesignTokens.Space.xs8) {
                ForEach(AIExplainPromptMode.allCases) { modeChipButton(for: $0) }
            }
        }
    }

    private func modeChipButton(for mode: AIExplainPromptMode) -> some View {
        let isSelected = selectedMode == mode
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderWidth: CGFloat = isSelected ? (differentiateWithoutColor ? 2.0 : 1.5) : 1.0

        return Button { selectMode(mode) } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: mode.symbolName)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isSelected ? unitAccent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(mode.title)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xs8)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
            .background { shape.fill(SharedDesignTokens.surfaceCard).overlay { if isSelected { shape.fill(unitAccent.opacity(0.09)) } } }
            .overlay { shape.strokeBorder(isSelected ? unitAccent : SharedDesignTokens.borderHairline, lineWidth: borderWidth) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(mode.title)
        .accessibilityHint(mode.accessibilityHint)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var explanationCard: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                    Text(response.headline)
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                    if isRefreshingRemote {
                        ProgressView().controlSize(.small).accessibilityLabel("正在同步远端解析")
                    }
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    ForEach(Array(response.steps.enumerated()), id: \.offset) { index, step in
                        stepRow(number: index + 1, text: step)
                    }
                }
                if let code = response.codeExample {
                    codeSnippetCard(code: code, language: response.codeLanguage ?? "代码片段")
                }
                if let pitfall = response.pitfallNote { pitfallCallout(pitfall) }
                SemanticStatusBadgeView(label: response.sourceLabel, tone: .neutral, systemImage: "cpu")
            }
        }
    }

    private func stepRow(number: Int, text: String) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
            Text("\(number)")
                .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(unitAccent)
                .frame(width: 24, height: 24)
                .background { Circle().fill(SharedDesignTokens.surfaceInset) }
                .overlay { Circle().strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                .accessibilityHidden(true)
            Text(text)
                .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func codeSnippetCard(code: String, language: String) -> some View {
        let languageLabel = Text(language)
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
        let copyButton = copyCodeButton(code: code)

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        languageLabel.lineLimit(1)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        copyButton
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        languageLabel.fixedSize(horizontal: false, vertical: true)
                        copyButton
                    }
                }
                ScrollView(.horizontal) {
                    Text(code)
                        .font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(4).fixedSize(horizontal: true, vertical: false)
                        .textSelection(.enabled).padding(.bottom, SharedDesignTokens.Space.xxs4)
                }
                .scrollIndicators(.visible)
            }
        }
    }

    private func copyCodeButton(code: String) -> some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button { copyCodeToPasteboard(code) } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: hasCopiedCode ? "checkmark" : "doc.on.doc")
                    .font(SharedTypography.footnote.weight(.semibold))
                Text(hasCopiedCode ? "已复制" : "复制代码")
                    .font(SharedTypography.footnote.weight(.semibold))
            }
            .foregroundStyle(hasCopiedCode ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkPrimary)
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .background { buttonShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { buttonShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(hasCopiedCode ? "已复制代码片段" : "复制代码片段")
    }

    private func pitfallCallout(_ note: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: "lightbulb.max.fill")
                .font(SharedTypography.subheadline).foregroundStyle(unitAccent).accessibilityHidden(true)
            Text(note)
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4).fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func selectMode(_ mode: AIExplainPromptMode) {
        guard selectedMode != mode else { return }
        hasCopiedCode = false
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedMode = mode
            response = service.explain(context: context, mode: mode)
        }
    }

    private func copyCodeToPasteboard(_ code: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = code
        #endif
        copyFeedbackToken += 1
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { hasCopiedCode = true }
    }

    private func refreshRemoteIfEnabled(for mode: AIExplainPromptMode) async {
        guard remoteConfig.validatedHTTPSURL != nil else { return }
        isRefreshingRemote = true
        defer { isRefreshingRemote = false }
        let remoteResponse = await service.explainAsync(context: context, mode: mode, remoteConfig: remoteConfig)
        guard !Task.isCancelled, selectedMode == mode else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { response = remoteResponse }
    }
}
