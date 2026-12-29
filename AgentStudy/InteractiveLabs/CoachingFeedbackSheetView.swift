import SwiftUI

/// Clean Duolingo-style feedback half-sheet shared across interactive labs
/// while preserving backward-compatible initializer signatures and strict Swift 6 safety.
public struct CoachingFeedbackSheetView: View {
    public let result: AttemptEvaluationResult
    public let pillar: PillarID
    public let protocolReferenceTitle: String?
    public let primaryActionTitle: String
    public let missContinueTitle: String
    public let missFooterNote: String?
    public let showsRetryOnMiss: Bool
    public let comboCount: Int
    public let onRetry: @MainActor () -> Void
    public let onPrimaryAction: @MainActor () -> Void
    public let onInspectProtocol: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var stepBadgeMinWidth: CGFloat = 28

    @State private var successHapticToken: String = ""
    @State private var warningHapticToken: String = ""
    @State private var lottiePlaybackTrigger: Int = 0

    public init(
        result: AttemptEvaluationResult,
        pillar: PillarID,
        protocolReferenceTitle: String? = nil,
        primaryActionTitle: String = "保存本课知识卡",
        missContinueTitle: String = "继续",
        missFooterNote: String? = nil,
        showsRetryOnMiss: Bool = false,
        onRetry: @escaping @MainActor () -> Void,
        onPrimaryAction: @escaping @MainActor () -> Void,
        onInspectProtocol: (@MainActor () -> Void)? = nil,
        comboCount: Int = 0
    ) {
        self.result = result
        self.pillar = pillar
        self.protocolReferenceTitle = protocolReferenceTitle
        self.primaryActionTitle = primaryActionTitle
        self.missContinueTitle = missContinueTitle
        self.missFooterNote = missFooterNote
        self.showsRetryOnMiss = showsRetryOnMiss
        self.comboCount = max(0, comboCount)
        self.onRetry = onRetry
        self.onPrimaryAction = onPrimaryAction
        self.onInspectProtocol = onInspectProtocol
    }

    public var body: some View {
        let palette = resolvedVariant.palette(for: colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                headerSection
                feedbackLeadBanner(palette: palette)
                if result.isPassed {
                    passSummarySection(palette: palette)
                } else {
                    explanationBreakdownSection
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .scrollIndicators(.hidden)
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .adaptiveBottomActionBar { actionBar(palette: palette) }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(SharedDesignTokens.Radius.card)
        .presentationBackground(SharedDesignTokens.canvasPrimary)
        .appSensoryFeedback(.success, trigger: successHapticToken)
        .appSensoryFeedback(.warning, trigger: warningHapticToken)
        .task(id: result.id) { triggerFeedbackHaptic() }
    }

    private var resolvedVariant: CelebrationBannerVariant {
        guard result.isPassed else { return .gentleWrongAnswer }
        if comboCount >= 2 { return .comboStreak }
        let seed = result.id.utf8.reduce(0) { ($0 &+ Int($1)) & 0x7FFF }
        if seed % 3 == 0 { return .classicBurst }
        switch result.archetype {
        case .toxicLineHunt, .clinicTriage:
            return .debugCodeFix
        case .packetAssembly, .protocolRoutingStepper, .guardSwitchReplay:
            return .protocolFlowCleared
        }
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

    private func feedbackLeadBanner(palette: CelebrationBannerPalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: 24, style: .continuous)
        let pandaPose: PandaMascotPose = {
            if !result.isPassed { return .encouraging }
            return resolvedVariant == .debugCodeFix ? .debugging : .celebrating
        }()
        let leadTitle: String = {
            if !result.isPassed { return "差一点！记牢核心直觉" }
            switch resolvedVariant {
            case .comboStreak: return "连对 ×\(comboCount)！手感火热"
            case .debugCodeFix: return "漂亮！一眼锁定关键问题"
            case .protocolFlowCleared: return "稳！整条链路全绿通关"
            case .comebackVictory: return "漂亮翻盘！这个点稳了"
            case .classicBurst, .gentleWrongAnswer: return "漂亮！一眼揪出关键点"
            }
        }()

        return VStack(spacing: SharedDesignTokens.Space.compact12) {
            ZStack {
                CelebrationSparkleBurstView(
                    primary: palette.sparklePrimary,
                    secondary: palette.sparkleSecondary,
                    triggerID: result.id,
                    isGentle: !result.isPassed
                )
                Ellipse()
                    .fill(Color.black.opacity(0.18))
                    .frame(width: 68, height: 10)
                    .blur(radius: 4)
                    .offset(y: 48)
                PandaMascotView(pose: pandaPose, size: 112, animated: true, showHalo: false)
            }
            .frame(height: 112)
            .accessibilityHidden(true)

            Text(leadTitle)
                .font(.system(.title2, design: .rounded).weight(.bold))
                .foregroundStyle(palette.headline)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if !result.summary.isEmpty {
                let summaryShape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                Text(result.summary)
                    .font(SharedTypography.subheadline.weight(.medium))
                    .foregroundStyle(palette.body)
                    .multilineTextAlignment(.center)
                    .lineSpacing(3.5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background { summaryShape.fill(palette.badgeBg) }
                    .overlay { summaryShape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1) }
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.vertical, SharedDesignTokens.Space.md24)
        .frame(maxWidth: .infinity)
        .background {
            shape.fill(
                LinearGradient(
                    colors: [palette.bgTop, palette.bgBottom],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
        }
        .overlay { shape.strokeBorder(palette.edgeAccent, lineWidth: 1) }
    }

    private var statusBadge: some View {
        let badgeLabel: String = {
            if !result.isPassed { return "直觉解析" }
            if comboCount >= 2 { return "连对 ×\(comboCount) · \(result.matchedCount)/\(max(1, result.expectedCount))" }
            return "回答正确 · \(result.matchedCount)/\(max(1, result.expectedCount))"
        }()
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

    private var passLottieAsset: LottieMotionAsset {
        switch result.archetype {
        case .toxicLineHunt, .clinicTriage:
            .clinicDiagnosis
        case .packetAssembly, .protocolRoutingStepper, .guardSwitchReplay:
            .packetFlow
        }
    }

    private func passSummarySection(palette: CelebrationBannerPalette) -> some View {
        CraftSurfaceCardView(isInset: true) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    SemanticStatusBadgeView(label: "核心要点", tone: .verified, systemImage: "checkmark.seal.fill")
                    Text(result.coaching.mantra)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("本题关键要点已全部答对，继续保持工程直觉。")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                LottieMotionView(
                    asset: passLottieAsset,
                    themeKey: pillar.rawValue,
                    playbackTrigger: lottiePlaybackTrigger,
                    size: 46,
                    accessibilityLabel: passLottieAsset.displayTitle
                )
                .accessibilityHidden(true)
            }
            .padding(.leading, SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(palette.bgTop)
                    .frame(width: 4)
                    .accessibilityHidden(true)
            }
        }
    }

    private var explanationBreakdownSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            coachingStepCard(stepCode: "01", title: "为什么偏了", bodyText: result.coaching.whatHit, tone: .warning, symbol: "scope")
            coachingStepCard(stepCode: "02", title: "正确直觉", bodyText: result.coaching.mantra, tone: .verified, symbol: "checkmark.seal.fill")
            coachingStepCard(stepCode: "03", title: "真实影响", bodyText: result.coaching.prodBlast, tone: .fault, symbol: "exclamationmark.triangle.fill")
            Text(missFooterNote ?? "答错很正常，看完解析直接点「继续」就能顺畅往前走。")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(4)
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
                    .lineSpacing(4.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func actionBar(palette: CelebrationBannerPalette) -> some View {
        VStack(spacing: SharedDesignTokens.Space.xs8) {
            primaryActionButton(palette: palette)
            if !result.isPassed && showsRetryOnMiss {
                secondaryRetryButton
            }
        }
    }

    private var secondaryRetryButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: handleRetry) {
            Label("再试一次", systemImage: "arrow.counterclockwise")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func primaryActionButton(palette: CelebrationBannerPalette) -> some View {
        Button(action: handlePrimaryAction) {
            Label(primaryButtonTitle, systemImage: primaryButtonSymbol)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(palette.buttonFg)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .frame(maxWidth: .infinity, minHeight: 48)
        }
        .buttonStyle(
            DuolingoBanner3DButtonStyle(
                faceColor: palette.buttonFace,
                lipColor: palette.buttonLip,
                reduceMotion: reduceMotion
            )
        )
    }

    private var primaryButtonTitle: String {
        result.isPassed ? primaryActionTitle : missContinueTitle
    }

    private var primaryButtonSymbol: String {
        result.isPassed ? "checkmark.circle.fill" : "arrow.right.circle.fill"
    }

    private func triggerFeedbackHaptic() {
        if result.isPassed {
            successHapticToken = result.id
            lottiePlaybackTrigger += 1
            if comboCount >= 2 {
                SoundEffectEngine.shared.play(.comboStreak, comboLevel: comboCount)
            } else {
                SoundEffectEngine.shared.play(.answerCorrect)
            }
        } else {
            warningHapticToken = result.id
            SoundEffectEngine.shared.play(.answerGentleMiss)
        }
    }

    private func handleDismiss() { dismiss() }
    private func handleRetry() { dismiss(); onRetry() }
    private func handlePrimaryAction() { dismiss(); onPrimaryAction() }
}
