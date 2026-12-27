import SwiftUI

/// Clean Duolingo-style feedback half-sheet shared across interactive labs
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
        primaryActionTitle: String = "保存本课知识卡",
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
                feedbackLeadBanner
                if result.isPassed {
                    passSummarySection
                } else {
                    explanationBreakdownSection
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
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) { statusBadge; contextBadge }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { statusBadge; contextBadge }
            }
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Button(action: handleDismiss) {
                Label("关闭解析", systemImage: "xmark.circle.fill")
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

    private var feedbackLeadBanner: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let accent: Color = result.isPassed ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
        let pandaPose: PandaMascotPose = result.isPassed ? .celebrating : .debugging

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.sm16) {
                PandaMascotView(pose: pandaPose, size: 78, animated: true)
                feedbackLeadCopy(accent: accent)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                PandaMascotView(pose: pandaPose, size: 78, animated: true)
                feedbackLeadCopy(accent: accent)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(accent.opacity(0.08))
            }
        }
        .overlay { shape.strokeBorder(accent.opacity(0.45), lineWidth: 1.5) }
    }

    private func feedbackLeadCopy(accent: Color) -> some View {
        let leadTitle: String = result.isPassed ? "回答正确！" : "再试一次"
        let leadSymbol: String = result.isPassed ? "checkmark.circle.fill" : "wrench.and.screwdriver.fill"

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: leadSymbol)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(leadTitle)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if !result.headline.isEmpty {
                Text(result.headline)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Text(result.summary)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var statusBadge: some View {
        let badgeLabel: String = result.isPassed
            ? "回答正确 · \(result.matchedCount)/\(result.expectedCount)"
            : "答案解析"
        let badgeTone: SemanticStatusTone = result.isPassed ? .verified : .warning
        let badgeSymbol: String = result.isPassed ? "checkmark.circle.fill" : "lightbulb.fill"
        return SemanticStatusBadgeView(label: badgeLabel, tone: badgeTone, systemImage: badgeSymbol)
    }

    private var contextBadge: some View {
        SemanticStatusBadgeView(
            label: "\(pillar.learningUnitLabel) · \(result.archetype.displayTitle)",
            tone: .neutral,
            systemImage: result.archetype.symbolName
        )
    }

    private var passSummarySection: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                SemanticStatusBadgeView(label: "核心要点", tone: .verified, systemImage: "checkmark.seal.fill")
                Text(result.coaching.mantra)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("本题关键要点已全部答对。")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var explanationBreakdownSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            coachingStepCard(stepCode: "01", title: "① 原因分析", bodyText: result.coaching.whatHit, tone: .warning, symbol: "scope")
            coachingStepCard(stepCode: "02", title: "② 实际影响", bodyText: result.coaching.prodBlast, tone: .fault, symbol: "exclamationmark.triangle.fill")
            coachingStepCard(stepCode: "03", title: "③ 核心要点", bodyText: result.coaching.mantra, tone: .verified, symbol: "checkmark.seal.fill")
            Text("答错不扣分，可以随时重新尝试。")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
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
                    .lineSpacing(4)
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
            return "查看协议示例 · \(protocolReferenceTitle)"
        }
        return "查看协议示例"
    }

    private var primaryButtonTitle: String {
        result.isPassed ? primaryActionTitle : "再试一次"
    }

    private var primaryButtonSymbol: String {
        result.isPassed ? "checkmark.circle.fill" : "arrow.counterclockwise"
    }

    private var primaryButtonFill: Color {
        result.isPassed ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
    }

    private var primaryButtonForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white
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
