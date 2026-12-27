import SwiftUI

/// Gentle Duolingo-style end-of-lesson "错题回炉" sheet offering max 1 retry per missed
/// quick-check/challenge before the lesson summary, plus a non-blocking "先跳过，加入复习" exit.
public struct MistakeRemediationSheetView: View {
    public let remediationCase: MistakeRemediationCase
    public let itemIndex: Int
    public let totalItems: Int
    public let sourceLabel: String?
    public let onComplete: @MainActor (Bool) -> Void
    public let onSkip: (@MainActor () -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var badgeMinWidth: CGFloat = 28

    @State private var selectedOptionIndex: Int?
    @State private var sheetDetent: PresentationDetent = .large
    @State private var hapticToken: String = ""

    public init(
        remediationCase: MistakeRemediationCase,
        itemIndex: Int = 1,
        totalItems: Int = 1,
        sourceLabel: String? = nil,
        onComplete: @escaping @MainActor (Bool) -> Void,
        onSkip: (@MainActor () -> Void)? = nil
    ) {
        self.remediationCase = remediationCase
        self.itemIndex = itemIndex
        self.totalItems = totalItems
        self.sourceLabel = sourceLabel
        self.onComplete = onComplete
        self.onSkip = onSkip
    }

    public var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    Color.clear.frame(height: 0).id("review-top-anchor")
                    headerRow
                    reviewIntroCard
                    gentleRetryStage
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
            .sensoryFeedback(.selection, trigger: hapticToken)
            .sensoryFeedback(trigger: selectedOptionIndex) { _, newIndex in
                guard let newIndex else { return nil }
                return newIndex == remediationCase.verificationPrompt.correctIndex ? .success : .warning
            }
            .onChange(of: remediationCase.id) { _, newID in
                selectedOptionIndex = nil
                hapticToken = newID
                withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                    proxy.scrollTo("review-top-anchor", anchor: .top)
                }
            }
            .task(id: remediationCase.id) { hapticToken = remediationCase.id }
        }
    }

    private var headerRow: some View {
        HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    reviewQueueBadge
                    if let sourceBadgeView { sourceBadgeView }
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    reviewQueueBadge
                    if let sourceBadgeView { sourceBadgeView }
                }
            }
            Spacer(minLength: SharedDesignTokens.Space.xs8)
            Button(action: handleDismiss) {
                Label("关闭错题回炉", systemImage: "xmark.circle.fill")
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private var reviewQueueBadge: some View {
        let label = totalItems > 1 ? "错题回炉 · \(itemIndex)/\(totalItems)" : "错题回炉"
        return SemanticStatusBadgeView(
            label: label,
            tone: .warning,
            systemImage: "arrow.triangle.2.circlepath.circle.fill"
        )
    }

    private var sourceBadgeView: SemanticStatusBadgeView? {
        guard let sourceLabel, !sourceLabel.isEmpty else { return nil }
        return SemanticStatusBadgeView(
            label: "\(sourceLabel) · 第 \(remediationCase.chapterCode) 课",
            tone: .neutral,
            systemImage: remediationCase.pillar.symbolName
        )
    }

    private var reviewIntroCard: some View {
        let takeawayShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
                        PandaMascotView(pose: .encouraging, size: 58, animated: true)
                        introCopyBlock
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        PandaMascotView(pose: .encouraging, size: 58, animated: true)
                        introCopyBlock
                    }
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.statusVerified)
                            .accessibilityHidden(true)
                        Text("核心直觉提醒")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    Text(remediationCase.coreTakeaway)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineSpacing(4.5)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(SharedDesignTokens.Space.compact12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background {
                    ZStack {
                        takeawayShape.fill(SharedDesignTokens.surfaceCard)
                        takeawayShape.fill(SharedDesignTokens.statusVerified.opacity(0.07))
                    }
                }
                .overlay {
                    takeawayShape.strokeBorder(
                        SharedDesignTokens.statusVerified.opacity(differentiateWithoutColor ? 0.65 : 0.28),
                        lineWidth: 1
                    )
                }
            }
        }
    }

    private var introCopyBlock: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(remediationCase.knowledgePointTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("花 15 秒轻度巩固刚才答偏的知识点，答对答错都能顺利完成本课。")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var gentleRetryStage: some View {
        let prompt = remediationCase.verificationPrompt
        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text("再试一次 · 1 次轻度巩固")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        verificationStatusBadge
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        Text("再试一次 · 1 次轻度巩固")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                        verificationStatusBadge
                    }
                }

                Text(prompt.prompt)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4.5)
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
                    .lineSpacing(4.5)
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
        .disabled(isAnswered)
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("回炉选项 \(optionLetter(for: index))：\(text)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private var verificationExplanationBanner: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let tint = isVerificationPassed ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(isVerificationPassed ? "这次稳稳答对了！" : "没关系，已自动加入后续复习计划")
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
            Text(remediationCase.verificationPrompt.explanation)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineSpacing(4.5)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(tint.opacity(0.08)) } }
        .overlay { shape.strokeBorder(tint.opacity(0.45), lineWidth: 1.5) }
    }

    private var remediationBottomBar: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isAnswered = selectedOptionIndex != nil
        return VStack(spacing: SharedDesignTokens.Space.xs8) {
            Button(action: handleCompleteRemediation) {
                Label(completeButtonTitle, systemImage: completeButtonSymbol)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isAnswered ? activeButtonForeground : SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .padding(.vertical, SharedDesignTokens.Space.xs8)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
                    .background { shape.fill(isAnswered ? activeButtonFill : SharedDesignTokens.surfaceInset) }
                    .overlay { shape.strokeBorder(isAnswered ? activeButtonFill : SharedDesignTokens.borderHairline, lineWidth: 1) }
            }
            .disabled(!isAnswered)
            .buttonStyle(TactilePressButtonStyle())

            if !isAnswered {
                skipToReviewButton
            }
        }
    }

    private var skipToReviewButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: handleSkipToReview) {
            Text("先跳过，加入复习")
                .font(SharedTypography.subheadline.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var verificationStatusBadge: some View {
        let label = selectedOptionIndex == nil ? "随时可跳过" : (isVerificationPassed ? "巩固通过" : "已记入复习")
        let symbol = selectedOptionIndex == nil ? "sparkles" : (isVerificationPassed ? "checkmark.circle.fill" : "calendar.badge.plus")
        return SemanticStatusBadgeView(label: label, tone: verificationHeaderTone, systemImage: symbol)
    }

    private var verificationHeaderTone: SemanticStatusTone {
        selectedOptionIndex == nil ? .neutral : (isVerificationPassed ? .verified : .warning)
    }

    private var isVerificationPassed: Bool { selectedOptionIndex == remediationCase.verificationPrompt.correctIndex }

    private var completeButtonTitle: String {
        guard selectedOptionIndex != nil else { return "选出上方答案后继续" }
        return itemIndex < totalItems ? "继续下一题" : "继续"
    }

    private var completeButtonSymbol: String {
        guard selectedOptionIndex != nil else { return "hand.tap.fill" }
        return isVerificationPassed ? "checkmark.circle.fill" : "arrow.right.circle.fill"
    }

    private var activeButtonFill: Color {
        isVerificationPassed ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
    }

    private var activeButtonForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white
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
        guard selectedOptionIndex == nil else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedOptionIndex = index }
    }

    private func handleDismiss() { dismiss() }

    private func handleCompleteRemediation() {
        guard let selectedOptionIndex else { return }
        let passed = selectedOptionIndex == remediationCase.verificationPrompt.correctIndex
        if onSkip == nil { dismiss() }
        onComplete(passed)
    }

    private func handleSkipToReview() {
        if let onSkip {
            onSkip()
        } else {
            dismiss()
            onComplete(false)
        }
    }
}

/// Deterministic builder creating distinct end-of-lesson "错题回炉" cases for missed quick-checks
/// and missed challenges without duplicating prompts when both were missed in the same lesson.
internal enum LessonMissedReviewBuilder: Sendable {
    static func makeQuickCheckCase(
        lesson: MicroLesson,
        bundledFlashcards: [FlashcardItem]
    ) -> MistakeRemediationCase {
        let matched = bundledFlashcards.first { $0.pillar == lesson.pillar && $0.chapterCode == lesson.code }
        let cardID = matched?.id ?? lesson.fsrsSeed.cardId
        let qc = lesson.quickCheck
        let verification = RemediationVerificationPrompt(
            id: "retry-qc-\(lesson.id)",
            prompt: qc.prompt,
            options: qc.options,
            correctIndex: qc.correctIndex,
            explanation: qc.explanation
        )
        return MistakeRemediationCase(
            id: "missed-qc-\(lesson.id)",
            pillar: lesson.pillar,
            chapterID: lesson.id,
            chapterCode: lesson.code,
            lessonTitle: lesson.title,
            knowledgePointTitle: lesson.vaultCard.title,
            errorReason: "刚才快速自测选偏了，我们再确认一遍核心直觉。",
            engineeringImpact: lesson.conceptBlock.humanViewSummary,
            coreTakeaway: lesson.vaultCard.oneLineMantra,
            verificationPrompt: verification,
            fsrsCardID: cardID,
            vaultCardNumber: lesson.vaultCard.number
        )
    }

    static func makeChallengeCase(
        lesson: MicroLesson,
        evaluation: AttemptEvaluationResult,
        bundledFlashcards: [FlashcardItem],
        avoidQuickCheckPrompt: Bool
    ) -> MistakeRemediationCase {
        let base = MistakeRemediationEngine.buildCase(
            lesson: lesson, evaluation: evaluation, bundledFlashcards: bundledFlashcards
        )
        guard avoidQuickCheckPrompt, base.verificationPrompt.prompt == lesson.quickCheck.prompt else {
            return base
        }
        let promptText = lesson.fsrsSeed.frontPrompt.isEmpty
            ? "关于「\(lesson.vaultCard.title)」，下面哪项工程做法最稳妥？" : lesson.fsrsSeed.frontPrompt
        let correctText = lesson.vaultCard.productionChecklist.first
            ?? (lesson.fsrsSeed.backAnswer.isEmpty ? lesson.challenge.coaching.mantra : lesson.fsrsSeed.backAnswer)
        let correctIDs = Set(lesson.challenge.correctItemIDs)
        var distractors = lesson.challenge.items
            .filter { !correctIDs.contains($0.id) }
            .map { $0.label.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty && $0 != correctText }
        let fallbacks = [
            "不做边界校验与状态隔离，完全寄希望于模型在多轮对话中自行纠错",
            "只在系统提示词末尾补充口头提醒，省略程序级的结构校验与护栏"
        ]
        for fallback in fallbacks where distractors.count < 2 && fallback != correctText {
            distractors.append(fallback)
        }
        let options = [distractors[0], correctText, distractors[1]]
        let verification = RemediationVerificationPrompt(
            id: "retry-ch-\(lesson.id)",
            prompt: promptText,
            options: options,
            correctIndex: 1,
            explanation: lesson.challenge.coaching.mantra
        )
        return MistakeRemediationCase(
            id: base.id, pillar: base.pillar, chapterID: base.chapterID, chapterCode: base.chapterCode,
            lessonTitle: base.lessonTitle, knowledgePointTitle: base.knowledgePointTitle,
            errorReason: base.errorReason, engineeringImpact: base.engineeringImpact,
            coreTakeaway: base.coreTakeaway, verificationPrompt: verification,
            fsrsCardID: base.fsrsCardID, vaultCardNumber: base.vaultCardNumber
        )
    }
}
