import SwiftUI

/// Duolingo-style first-launch Panda placement onboarding (`测试你的 Agent 水平`)
/// and reusable placement calibration sheet triggered from Profile settings.
public struct PandaPlacementOnboardingView: View {
    private enum Stage: Hashable { case welcome, quiz(Int), result }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let appState: AppStateStore
    private let isFirstLaunchFlow: Bool
    private let onFinish: (@MainActor () -> Void)?

    @State private var stage: Stage = .welcome
    @State private var selectedTrack: OnboardingExperienceTrack = .beginner
    @State private var answers: [String: String] = [:]
    @State private var evaluatedOutcome: DiagnosticOutcome?
    @State private var isSubmitting = false

    public init(appState: AppStateStore, isFirstLaunchFlow: Bool = true, onFinish: (@MainActor () -> Void)? = nil) {
        self.appState = appState
        self.isFirstLaunchFlow = isFirstLaunchFlow
        self.onFinish = onFinish
    }

    private var questions: [DiagnosticQuestion] { PlacementDiagnosticEngine.quickQuestions }

    private var terracottaLip: Color {
        colorScheme == .dark ? Color(red: 0.68, green: 0.27, blue: 0.17) : Color(red: 0.66, green: 0.25, blue: 0.14)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white
    }

    public var body: some View {
        VStack(spacing: 0) {
            topNavigationChrome
            ScrollView {
                stageContent
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, SharedDesignTokens.Space.md24)
                    .padding(.top, SharedDesignTokens.Space.compact12)
                    .padding(.bottom, SharedDesignTokens.Space.lg32)
            }
            .scrollIndicators(.hidden)
        }
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .safeAreaInset(edge: .bottom, spacing: 0) { bottomActionFooter }
        .interactiveDismissDisabled(isFirstLaunchFlow)
        .presentationDragIndicator(isFirstLaunchFlow ? .hidden : .visible)
    }

    @ViewBuilder
    private var stageContent: some View {
        switch stage {
        case .welcome: welcomeStageView
        case .quiz(let index):
            if index < questions.count { quizStageView(question: questions[index], index: index) }
        case .result:
            if let outcome = evaluatedOutcome { resultStageView(outcome: outcome) }
        }
    }

    // MARK: - Top Navigation Chrome

    @ViewBuilder
    private var topNavigationChrome: some View {
        switch stage {
        case .welcome:
            HStack { Spacer(minLength: 8); skipButton }
                .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.xs8)
        case .quiz(let index):
            quizProgressHeader(index: index)
        case .result:
            HStack { Spacer(minLength: 8); if !isFirstLaunchFlow { skipButton } }
                .frame(minHeight: SharedDesignTokens.Space.sm16)
                .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.xs8)
        }
    }

    private func quizProgressHeader(index: Int) -> some View {
        let total = max(1, questions.count)
        let fraction = min(1.0, max(0.12, Double(index + 1) / Double(total)))
        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            Button { stepBack(from: index) } label: {
                Image(systemName: "chevron.left")
                    .font(.system(.subheadline, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("返回上一步")
            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Capsule().fill(SharedDesignTokens.accentTerracotta)
                    .scaleEffect(x: fraction, y: 1, anchor: .leading)
                    .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: fraction)
            }
            .frame(height: 10).clipShape(Capsule()).accessibilityLabel("定级进度 \(index + 1) / \(total)")
            Text("\(index + 1)/\(total)")
                .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
            skipButton
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16).padding(.top, SharedDesignTokens.Space.xs8)
    }

    private var skipButton: some View {
        Button { skipOnboarding() } label: {
            Text(isFirstLaunchFlow ? "跳过" : "关闭")
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isSubmitting)
        .accessibilityLabel(isFirstLaunchFlow ? "跳过水平定级，直接进入课程" : "关闭水平定级")
    }

    // MARK: - Step 0: Welcome & Track Selection

    private var welcomeStageView: some View {
        VStack(spacing: SharedDesignTokens.Space.md24) {
            VStack(spacing: SharedDesignTokens.Space.xs8) {
                Text("测试你的 Agent 水平")
                    .font(.system(.title, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                Text("只需 3 道题，为你定制专属学习路径")
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            PandaMascotView(pose: .welcome, size: 132, animated: true)
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(OnboardingExperienceTrack.allCases) { trackOptionCard(track: $0) }
            }
            .appSensoryFeedback(.selection, trigger: selectedTrack)
        }
    }

    private func trackOptionCard(track: OnboardingExperienceTrack) -> some View {
        let isSelected = selectedTrack == track
        return selectableCardButton(isSelected: isSelected, minHeight: 72, elevated: true) {
            SoundEffectEngine.shared.play(.buttonTap)
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedTrack = track }
        } content: {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(isSelected ? SharedDesignTokens.accentTerracotta.opacity(0.14) : SharedDesignTokens.surfaceInset)
                    .frame(width: 44, height: 44)
                    .overlay {
                        Image(systemName: track.symbolName)
                            .font(.system(.body, design: .rounded).weight(.semibold))
                            .foregroundStyle(isSelected ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkPrimary)
                    }
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.title)
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(track.subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(.title3, design: .rounded))
                    .foregroundStyle(isSelected ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.borderHairline)
                    .accessibilityHidden(true)
            }
        }
    }

    // MARK: - Step 1: 3-Step Quick Placement

    private func quizStageView(question: DiagnosticQuestion, index: Int) -> some View {
        let selectedText = answers[question.id]
        let markers = ["A", "B", "C", "D"]
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                PandaMascotView(pose: .debugging, size: 64, animated: true)
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    SemanticStatusBadgeView(
                        label: "\(question.pillar.learningUnitLabel) · \(question.pillar.shortTitle)",
                        tone: .accent(SharedDesignTokens.accentTerracotta), systemImage: question.pillar.symbolName
                    )
                    Text("第 \(index + 1) 题 · 选出最稳妥的工程做法")
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                Spacer(minLength: 0)
            }
            Text(question.prompt)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(PlacementDiagnosticEngine.shuffledOptions(for: question).enumerated()), id: \.offset) { offset, optionText in
                    let marker = offset < markers.count ? markers[offset] : "\(offset + 1)"
                    let isSelected = selectedText == optionText
                    selectableCardButton(isSelected: isSelected, minHeight: 58, elevated: false) {
                        SoundEffectEngine.shared.play(.buttonTap)
                        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { answers[question.id] = optionText }
                    } content: {
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                            Text(marker)
                                .font(SharedTypography.protocolBadge)
                                .foregroundStyle(isSelected ? onTerracottaForeground : SharedDesignTokens.inkPrimary)
                                .frame(width: 28, height: 28)
                                .background { Circle().fill(isSelected ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceInset) }
                                .accessibilityHidden(true)
                            Text(optionText)
                                .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                            Spacer(minLength: SharedDesignTokens.Space.xs8)
                        }
                    }
                }
            }
            .appSensoryFeedback(.selection, trigger: selectedText)
            secondaryTextButton(title: "不熟悉，跳过本题") {
                answers.removeValue(forKey: question.id); advanceFromQuiz(index: index)
            }
        }
    }

    // MARK: - Step 2: Result & Direct Landing

    private func resultStageView(outcome: DiagnosticOutcome) -> some View {
        VStack(spacing: SharedDesignTokens.Space.md24) {
            PandaMascotView(pose: .celebrating, size: 136, animated: true)

            VStack(spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "推荐等级 · \(outcome.level.displayTitle)", tone: .verified, systemImage: "checkmark.seal.fill")
                Text("你的专属学习路径已就绪")
                    .font(.system(.title2, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    Text("推荐起点：\(outcome.recommendedPillar.learningUnitLabel) · \(outcome.recommendedPillar.shortTitle)")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)
                    Text(outcome.summary)
                        .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !outcome.suggestedSkippedPillars.isEmpty {
                        Label("已熟悉的前置单元仍可随时在「课程」中回看", systemImage: "info.circle")
                            .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.accentTerracotta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    // MARK: - Shared Card & Sticky 3D Tactile Bottom CTA

    private func selectableCardButton<Content: View>(
        isSelected: Bool, minHeight: CGFloat, elevated: Bool,
        action: @escaping @MainActor () -> Void, @ViewBuilder content: () -> Content
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button(action: action) {
            content()
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .leading)
                .background {
                    ZStack {
                        shape.fill(SharedDesignTokens.surfaceCard)
                        if isSelected && !elevated { shape.fill(SharedDesignTokens.accentTerracotta.opacity(0.08)) }
                    }
                }
                .overlay { shape.strokeBorder(isSelected ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.borderHairline, lineWidth: isSelected ? 2 : 1.2) }
                .shadow(color: elevated ? Color.black.opacity(colorScheme == .dark ? 0.26 : 0.06) : .clear, radius: 8, x: 0, y: 3)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func secondaryTextButton(title: String, action: @escaping @MainActor () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(.subheadline, design: .rounded).weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isSubmitting)
    }

    private var bottomActionFooter: some View {
        VStack(spacing: SharedDesignTokens.Space.xs8) {
            switch stage {
            case .welcome:
                tactilePrimaryButton(title: "开始定级 · 1 分钟", isEnabled: !isSubmitting) {
                    withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { stage = .quiz(0) }
                }
            case .quiz(let index):
                let hasAnswer = index < questions.count && answers[questions[index].id] != nil
                tactilePrimaryButton(title: index + 1 >= questions.count ? "查看推荐路径" : "下一题", isEnabled: hasAnswer && !isSubmitting) {
                    advanceFromQuiz(index: index)
                }
            case .result:
                if let outcome = evaluatedOutcome {
                    tactilePrimaryButton(title: "进入课程路线", isEnabled: !isSubmitting) {
                        submitAndFinish { await appState.applyDiagnosticOutcome(outcome) }
                    }
                    secondaryTextButton(title: "从第 1 单元开始") {
                        let firstUnit = PillarID.learningOrder.first ?? PillarID.allCases[0]
                        submitAndFinish {
                            appState.selectPillar(firstUnit)
                            if isFirstLaunchFlow {
                                await appState.skipOnboardingDiagnostic()
                            } else {
                                await appState.applyDiagnosticOutcome(
                                    PlacementDiagnosticEngine.outcomeForBackground(.beginner)
                                )
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: 560).frame(maxWidth: .infinity)
        .padding(.horizontal, SharedDesignTokens.Space.md24)
        .padding(.top, SharedDesignTokens.Space.compact12).padding(.bottom, SharedDesignTokens.Space.sm16)
        .background(SharedDesignTokens.canvasPrimary.opacity(0.96), ignoresSafeAreaEdges: .bottom)
    }

    private func tactilePrimaryButton(title: String, isEnabled: Bool, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return Button(action: action) {
            Text(title)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(isEnabled ? onTerracottaForeground : SharedDesignTokens.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 52)
                .background {
                    ZStack {
                        shape.fill(isEnabled ? terracottaLip : SharedDesignTokens.borderHairline).offset(y: 4)
                        shape.fill(isEnabled ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceInset)
                    }
                }
                .padding(.bottom, 4).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
        .disabled(!isEnabled)
    }

    // MARK: - Actions

    private func stepBack(from index: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { stage = index > 0 ? .quiz(index - 1) : .welcome }
    }

    private func advanceFromQuiz(index: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            if index + 1 < questions.count {
                stage = .quiz(index + 1)
            } else {
                evaluatedOutcome = PlacementDiagnosticEngine.evaluateQuickPlacement(track: selectedTrack, answers: answers)
                SoundEffectEngine.shared.play(.lessonComplete)
                stage = .result
            }
        }
    }

    private func skipOnboarding() {
        if !isFirstLaunchFlow {
            dismiss()
            return
        }
        submitAndFinish { await appState.skipOnboardingDiagnostic() }
    }

    private func submitAndFinish(_ work: @escaping @MainActor () async -> Void) {
        guard !isSubmitting else { return }
        isSubmitting = true
        Task {
            await work()
            onFinish?()
            if !isFirstLaunchFlow { dismiss() }
        }
    }
}
