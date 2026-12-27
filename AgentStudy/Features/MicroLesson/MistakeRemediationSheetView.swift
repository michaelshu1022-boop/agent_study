import SwiftUI

/// Full 4-stage closed-loop mistake remediation sheet presented on challenge miss:
/// ① 定位知识点 → ② 错误原因与真实工程后果 → ③ 换题验证 → ④ 自动进入复习计划并返回重做.
public struct MistakeRemediationSheetView: View {
    public let remediationCase: MistakeRemediationCase
    public let onComplete: @MainActor (Bool) -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var badgeMinWidth: CGFloat = 28

    @State private var selectedOptionIndex: Int?
    @State private var sheetDetent: PresentationDetent = .large
    @State private var warningHapticToken: String = ""

    public init(
        remediationCase: MistakeRemediationCase,
        onComplete: @escaping @MainActor (Bool) -> Void
    ) {
        self.remediationCase = remediationCase
        self.onComplete = onComplete
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                headerRow
                locateKnowledgePointStage
                errorAndImpactStage
                transferVerificationStage
            }
            .padding(SharedDesignTokens.Space.sm16)
        }
        .scrollIndicators(.hidden)
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .adaptiveBottomActionBar { remediationBottomBar }
        .presentationDetents([.medium, .large], selection: $sheetDetent)
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(SharedDesignTokens.Radius.card)
        .presentationBackground(SharedDesignTokens.canvasPrimary)
        .sensoryFeedback(.warning, trigger: warningHapticToken)
        .sensoryFeedback(trigger: selectedOptionIndex) { _, newIndex in
            guard let newIndex else { return nil }
            return newIndex == remediationCase.verificationPrompt.correctIndex ? .success : .warning
        }
        .task(id: remediationCase.id) { warningHapticToken = remediationCase.id }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(label: "错题补救", tone: .warning, systemImage: "arrow.triangle.2.circlepath.circle.fill")
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Button(action: handleDismiss) {
                Label("关闭错题补救", systemImage: "xmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private var locateKnowledgePointStage: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                        PandaMascotView(pose: .debugging, size: 64, animated: true)
                        locateStageHeaderGroup
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        PandaMascotView(pose: .debugging, size: 64, animated: true)
                        locateStageHeaderGroup
                    }
                }
                Text(remediationCase.knowledgePointTitle).font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                Text("答错不扣分，完成下方补救步骤即可巩固薄弱点并立刻重做本题。").font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var locateStageHeaderGroup: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            stageHeader(code: "01", title: "① 定位知识点", tone: .warning, symbol: "scope")
            SemanticStatusBadgeView(label: "\(remediationCase.pillar.learningUnitLabel) · 第 \(remediationCase.chapterCode) 课", tone: .neutral, systemImage: remediationCase.pillar.symbolName)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var errorAndImpactStage: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                stageHeader(code: "02", title: "② 错误原因与真实工程后果", tone: .fault, symbol: "exclamationmark.triangle.fill")
                causeItem(label: "错误原因", text: remediationCase.errorReason, tint: SharedDesignTokens.statusWarning)
                causeItem(label: "工程后果", text: remediationCase.engineeringImpact, tint: SharedDesignTokens.statusFault)
                causeItem(label: "核心要点", text: remediationCase.coreTakeaway, tint: SharedDesignTokens.statusVerified)
            }
        }
    }

    private func causeItem(label: String, text: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Circle().fill(tint).frame(width: 7, height: 7).accessibilityHidden(true)
                Text(label).font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            Text(text).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).lineSpacing(4).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var transferVerificationStage: some View {
        let prompt = remediationCase.verificationPrompt
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        stageHeader(code: "03", title: "③ 换题验证", tone: verificationHeaderTone, symbol: "checkmark.shield.fill")
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        verificationStatusBadge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        stageHeader(code: "03", title: "③ 换题验证", tone: verificationHeaderTone, symbol: "checkmark.shield.fill")
                        verificationStatusBadge
                    }
                }
                Text(prompt.prompt)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(Array(prompt.options.enumerated()), id: \.offset) { index, optionText in
                        verificationOptionButton(index: index, text: optionText)
                    }
                }
                if selectedOptionIndex != nil {
                    verificationExplanationBanner.transition(.opacity)
                }
            }
        }
    }

    private func verificationOptionButton(index: Int, text: String) -> some View {
        let isSelected = selectedOptionIndex == index
        let isAnswered = selectedOptionIndex != nil
        let isCorrectOption = index == remediationCase.verificationPrompt.correctIndex
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let borderColor = optionBorderColor(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)
        let fillColor = optionFillColor(isSelected: isSelected, isAnswered: isAnswered, isCorrectOption: isCorrectOption)

        return Button {
            selectVerificationOption(index)
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Text(optionLetter(for: index))
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: badgeMinWidth, minHeight: 24)
                    .background { RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous).fill(SharedDesignTokens.surfaceInset) }
                    .accessibilityHidden(true)
                Text(text)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if isAnswered && (isCorrectOption || isSelected) {
                    Image(systemName: isCorrectOption ? "checkmark.circle.fill" : "xmark.circle.fill")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(isCorrectOption ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault)
                        .accessibilityHidden(true)
                }
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .contentShape(.rect)
            .background { shape.fill(fillColor) }
            .overlay { shape.strokeBorder(borderColor, lineWidth: (isSelected || (isAnswered && isCorrectOption)) ? 2 : 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("验证选项 \(optionLetter(for: index))：\(text)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var verificationExplanationBanner: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let tint = isVerificationPassed ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(isVerificationPassed ? "换题验证通过" : "已展示正确解析")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
            Text(remediationCase.verificationPrompt.explanation)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(tint.opacity(0.08)) } }
        .overlay { shape.strokeBorder(tint.opacity(0.45), lineWidth: 1.5) }
    }

    private var remediationBottomBar: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isUnlocked = selectedOptionIndex != nil
        return VStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(isUnlocked ? "④ 已准备将本知识点自动加入复习计划" : "④ 完成上方换题验证后，自动加入复习计划")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: handleCompleteRemediation) {
                Label(completeButtonTitle, systemImage: completeButtonSymbol)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isUnlocked ? activeButtonForeground : SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .padding(.vertical, SharedDesignTokens.Space.xs8)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
                    .background { shape.fill(isUnlocked ? activeButtonFill : SharedDesignTokens.surfaceInset) }
                    .overlay { shape.strokeBorder(isUnlocked ? activeButtonFill : SharedDesignTokens.borderHairline, lineWidth: 1) }
            }
            .disabled(!isUnlocked)
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private func stageHeader(code: String, title: String, tone: SemanticStatusTone, symbol: String) -> some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let tint = tone.tintColor
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Text(code)
                .font(SharedTypography.protocolBadge).monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(minWidth: badgeMinWidth)
                .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, SharedDesignTokens.Space.xxs4)
                .background { ZStack { pillShape.fill(SharedDesignTokens.surfaceCard); pillShape.fill(tint.opacity(0.08)) } }
                .overlay { pillShape.strokeBorder(tint.opacity(differentiateWithoutColor ? 0.95 : 0.55), lineWidth: differentiateWithoutColor ? 1.5 : 1) }
                .accessibilityHidden(true)
            Image(systemName: symbol).font(SharedTypography.footnote).foregroundStyle(tint).accessibilityHidden(true)
            Text(title).font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private var verificationStatusBadge: some View {
        let label = selectedOptionIndex == nil ? "答错不扣分" : (isVerificationPassed ? "验证通过" : "已核对解析")
        let symbol = selectedOptionIndex == nil ? "questionmark.circle.fill" : (isVerificationPassed ? "checkmark.circle.fill" : "lightbulb.fill")
        return SemanticStatusBadgeView(label: label, tone: verificationHeaderTone, systemImage: symbol)
    }

    private var verificationHeaderTone: SemanticStatusTone {
        selectedOptionIndex == nil ? .neutral : (isVerificationPassed ? .verified : .warning)
    }
    private var isVerificationPassed: Bool { selectedOptionIndex == remediationCase.verificationPrompt.correctIndex }
    private var completeButtonTitle: String {
        selectedOptionIndex == nil ? "先完成第 ③ 步换题验证" : (isVerificationPassed ? "已完成补救，返回重做" : "加入复习计划并重做本题")
    }
    private var completeButtonSymbol: String {
        selectedOptionIndex == nil ? "lock.fill" : (isVerificationPassed ? "checkmark.circle.fill" : "calendar.badge.plus")
    }
    private var activeButtonFill: Color {
        isVerificationPassed ? SharedDesignTokens.statusVerified : PathUnitVisualPalette.palette(for: remediationCase.pillar).face
    }
    private var activeButtonForeground: Color {
        isVerificationPassed ? (colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white) : Color.white
    }

    private func optionLetter(for index: Int) -> String {
        let letters = ["A", "B", "C", "D"]
        return letters.indices.contains(index) ? letters[index] : "\(index + 1)"
    }

    private func optionBorderColor(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> Color {
        if isAnswered && isCorrectOption { return SharedDesignTokens.statusVerified }
        if isAnswered && isSelected && !isCorrectOption { return SharedDesignTokens.statusFault }
        return isSelected ? PathUnitVisualPalette.palette(for: remediationCase.pillar).face : SharedDesignTokens.borderHairline
    }

    private func optionFillColor(isSelected: Bool, isAnswered: Bool, isCorrectOption: Bool) -> Color {
        if isAnswered && isCorrectOption { return SharedDesignTokens.statusVerified.opacity(0.10) }
        if isAnswered && isSelected && !isCorrectOption { return SharedDesignTokens.statusFault.opacity(0.10) }
        return SharedDesignTokens.surfaceCard
    }

    private func selectVerificationOption(_ index: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedOptionIndex = index }
    }

    private func handleDismiss() { dismiss() }

    private func handleCompleteRemediation() {
        guard let selectedOptionIndex else { return }
        let passed = selectedOptionIndex == remediationCase.verificationPrompt.correctIndex
        dismiss()
        onComplete(passed)
    }
}
