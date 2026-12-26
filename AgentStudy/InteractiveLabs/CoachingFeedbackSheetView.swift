import SwiftUI

/// Zero-heart-penalty veteran coaching half-sheet shared across interactive labs
/// and micro-lesson challenges while preserving the strict one-way module DAG.
public struct CoachingFeedbackSheetView: View {
    public let result: AttemptEvaluationResult
    public let pillar: PillarID
    public let protocolReferenceTitle: String?
    public let primaryActionTitle: String
    public let onRetry: @MainActor () -> Void
    public let onPrimaryAction: @MainActor () -> Void
    public let onInspectProtocol: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var stepBadgeMinWidth: CGFloat = 28

    @State private var successHapticToken: String = ""
    @State private var warningHapticToken: String = ""

    public init(
        result: AttemptEvaluationResult,
        pillar: PillarID,
        protocolReferenceTitle: String? = nil,
        primaryActionTitle: String = "铸造并收下本节手账卡",
        onRetry: @escaping @MainActor () -> Void,
        onPrimaryAction: @escaping @MainActor () -> Void,
        onInspectProtocol: (@MainActor () -> Void)? = nil
    ) {
        self.result = result
        self.pillar = pillar
        self.protocolReferenceTitle = protocolReferenceTitle
        self.primaryActionTitle = primaryActionTitle
        self.onRetry = onRetry
        self.onPrimaryAction = onPrimaryAction
        self.onInspectProtocol = onInspectProtocol
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                headerSection
                Text(result.headline)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(result.summary)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                if result.isPassed {
                    passSummarySection
                } else {
                    veteranBreakdownSection
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .scrollIndicators(.hidden)
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .adaptiveBottomActionBar { actionBar }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(SharedDesignTokens.Radius.card)
        .presentationBackground(SharedDesignTokens.canvasPrimary)
        .sensoryFeedback(.success, trigger: successHapticToken)
        .sensoryFeedback(.warning, trigger: warningHapticToken)
        .task(id: result.id) { triggerFeedbackHaptic() }
    }

    private var headerSection: some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) { statusBadge; contextBadge }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { statusBadge; contextBadge }
            }
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Button(action: handleDismiss) {
                Label("关闭复盘抽屉", systemImage: "xmark.circle.fill")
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

    private var statusBadge: some View {
        SemanticStatusBadgeView(
            label: result.isPassed ? "验证通关 · \(result.matchedCount)/\(result.expectedCount)" : "老兵拆招 · 零扣血复盘",
            tone: result.isPassed ? .verified : .warning,
            systemImage: result.isPassed ? "checkmark.seal.fill" : "wrench.and.screwdriver.fill"
        )
    }

    private var contextBadge: some View {
        SemanticStatusBadgeView(
            label: "\(pillar.worldCode) · \(result.archetype.displayTitle)",
            tone: .neutral,
            systemImage: result.archetype.symbolName
        )
    }

    private var passSummarySection: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                SemanticStatusBadgeView(label: "③ 一句话保命口诀", tone: .verified, systemImage: "shield.checkered")
                Text(result.coaching.mantra)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("零红心扣血机制：本次关键协议锚点全部命中，可直接收下知识成果。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var veteranBreakdownSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            coachingStepCard(stepCode: "01", title: "① 刚才哪步踩雷了", bodyText: result.coaching.whatHit, tone: .warning, symbol: "scope")
            coachingStepCard(stepCode: "02", title: "② 放进生产环境会怎么炸", bodyText: result.coaching.prodBlast, tone: .fault, symbol: "flame.fill")
            coachingStepCard(stepCode: "03", title: "③ 一句话保命口诀", bodyText: result.coaching.mantra, tone: .verified, symbol: "shield.checkered")
        }
    }

    private func coachingStepCard(
        stepCode: String,
        title: String,
        bodyText: String,
        tone: SemanticStatusTone,
        symbol: String
    ) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let tint = tone.tintColor

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text(stepCode)
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .frame(minWidth: stepBadgeMinWidth)
                        .padding(.horizontal, SharedDesignTokens.Space.xs8)
                        .padding(.vertical, SharedDesignTokens.Space.xxs4)
                        .background {
                            ZStack {
                                pillShape.fill(SharedDesignTokens.surfaceCard)
                                pillShape.fill(tint.opacity(0.08))
                            }
                        }
                        .overlay {
                            pillShape.strokeBorder(
                                tint.opacity(differentiateWithoutColor ? 0.95 : 0.55),
                                lineWidth: differentiateWithoutColor ? 1.5 : 1
                            )
                        }
                        .accessibilityHidden(true)
                    Image(systemName: symbol)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(tint)
                        .accessibilityHidden(true)
                    Text(title)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Text(bodyText)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var actionBar: some View {
        VStack(spacing: SharedDesignTokens.Space.xs8) {
            if onInspectProtocol != nil {
                inspectProtocolButton
            }
            primaryActionButton
        }
    }

    private var inspectProtocolButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: handleInspectProtocol) {
            Label(inspectProtocolTitle, systemImage: "doc.text.magnifyingglass")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var primaryActionButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: handlePrimaryOrRetry) {
            Label(primaryButtonTitle, systemImage: primaryButtonSymbol)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(primaryButtonForeground)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(primaryButtonFill) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var inspectProtocolTitle: String {
        if let protocolReferenceTitle {
            return "掀开原报文对照 · \(protocolReferenceTitle)"
        }
        return "掀开原报文对照"
    }

    private var primaryButtonTitle: String {
        result.isPassed ? primaryActionTitle : "换个姿势重试"
    }

    private var primaryButtonSymbol: String {
        result.isPassed ? "checkmark.seal.fill" : "arrow.counterclockwise"
    }

    private var primaryButtonFill: Color {
        result.isPassed ? SharedDesignTokens.statusVerified : SharedDesignTokens.accentTerracotta
    }

    private var primaryButtonForeground: Color {
        if colorScheme == .dark { return SharedDesignTokens.canvasPrimary }
        return result.isPassed ? Color.white : SharedDesignTokens.inkPrimary
    }

    private func triggerFeedbackHaptic() {
        if result.isPassed { successHapticToken = result.id } else { warningHapticToken = result.id }
    }

    private func handleDismiss() { dismiss() }
    private func handleRetry() { dismiss(); onRetry() }
    private func handlePrimaryAction() { dismiss(); onPrimaryAction() }
    private func handlePrimaryOrRetry() {
        if result.isPassed {
            handlePrimaryAction()
        } else {
            handleRetry()
        }
    }
    private func handleInspectProtocol() { dismiss(); onInspectProtocol?() }
}
