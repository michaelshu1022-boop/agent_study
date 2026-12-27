import SwiftUI

/// Always-skippable 30-second placement diagnostic flow powered by `PlacementDiagnosticEngine`.
/// Renders one practical scenario per screen with a zero-anxiety skip option and calm path recommendation.
public struct PlacementDiagnosticSheetView: View {
    @Environment(AppStateStore.self) private var environmentAppState: AppStateStore?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let injectedAppState: AppStateStore?
    @State private var currentIndex: Int = 0
    @State private var answers: [String: Int] = [:]
    @State private var outcome: DiagnosticOutcome?
    @State private var isSubmitting: Bool = false

    public init(appState: AppStateStore? = nil) {
        self.injectedAppState = appState
    }

    private var resolvedAppState: AppStateStore? {
        injectedAppState ?? environmentAppState
    }

    private var questions: [DiagnosticQuestion] {
        PlacementDiagnosticEngine.questions
    }

    private var progressFraction: Double {
        guard !questions.isEmpty else { return 1 }
        return outcome != nil ? 1 : Double(currentIndex + 1) / Double(questions.count)
    }

    public var body: some View {
        if let appState = resolvedAppState {
            diagnosticScaffold(appState: appState)
        } else {
            Color.clear
        }
    }

    private func diagnosticScaffold(appState: AppStateStore) -> some View {
        VStack(spacing: 0) {
            topProgressBar(appState: appState)
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    if let evaluated = outcome {
                        resultStage(outcome: evaluated, appState: appState)
                    } else if currentIndex < questions.count {
                        questionStage(question: questions[currentIndex])
                    } else {
                        emptyFallbackStage(appState: appState)
                    }
                }
                .frame(maxWidth: 640, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.top, SharedDesignTokens.Space.md24)
                .padding(.bottom, SharedDesignTokens.Space.xl48)
            }
            .scrollIndicators(.hidden)
        }
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .interactiveDismissDisabled(false)
        .presentationDragIndicator(.visible)
    }

    private func topProgressBar(appState: AppStateStore) -> some View {
        let activePillar = outcome?.recommendedPillar ?? (currentIndex < questions.count ? questions[currentIndex].pillar : appState.activePillar)
        let accent = PathUnitVisualPalette.palette(for: activePillar).readableForeground(for: colorScheme)
        let clamped = min(1, max(0.08, progressFraction))

        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(SharedDesignTokens.surfaceInset)
                    Capsule()
                        .fill(accent)
                        .frame(width: max(12, proxy.size.width * clamped))
                        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: clamped)
                }
            }
            .frame(height: 10)
            .accessibilityLabel("诊断进度 \(Int(round(clamped * 100)))%")

            Button { skipEntireDiagnostic(appState: appState) } label: {
                Text("跳过")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(isSubmitting)
            .accessibilityLabel("跳过水平诊断")
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.top, SharedDesignTokens.Space.compact12)
        .padding(.bottom, SharedDesignTokens.Space.xs8)
    }

    private func questionStage(question: DiagnosticQuestion) -> some View {
        let accent = PathUnitVisualPalette.palette(for: question.pillar).readableForeground(for: colorScheme)
        let markers = ["A", "B", "C", "D"]

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: "\(question.pillar.learningUnitLabel) · \(question.pillar.shortTitle)",
                    tone: .accent(accent),
                    systemImage: question.pillar.symbolName
                )
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text("\(currentIndex + 1) / \(questions.count)")
                    .font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            Text(question.prompt)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, optionText in
                    let marker = index < markers.count ? markers[index] : "\(index + 1)"
                    diagnosticOptionButton(marker: marker, text: optionText) {
                        answers[question.id] = index
                        advanceOrFinish()
                    }
                }
            }

            Button {
                answers.removeValue(forKey: question.id)
                advanceOrFinish()
            } label: {
                Text("不熟悉，跳过本题")
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityHint("本题不计失分，直接进入下一题")
        }
    }

    private func diagnosticOptionButton(
        marker: String,
        text: String,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button(action: action) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Text(marker)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(width: 28, height: 28)
                    .background { Circle().fill(SharedDesignTokens.surfaceInset) }
                    .accessibilityHidden(true)
                Text(text)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func resultStage(outcome: DiagnosticOutcome, appState: AppStateStore) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: outcome.recommendedPillar)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)
        let buttonShape = RoundedRectangle(cornerRadius: 14, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    SemanticStatusBadgeView(
                        label: "诊断结果 · \(outcome.level.displayTitle)",
                        tone: .verified,
                        systemImage: "checkmark.seal.fill"
                    )
                    Text("建议起点：\(outcome.recommendedPillar.learningUnitLabel) · \(outcome.recommendedPillar.shortTitle)")
                        .font(.system(.title3, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(outcome.summary)
                        .font(SharedTypography.body)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if !outcome.suggestedSkippedPillars.isEmpty {
                        Label("已熟悉的前置单元仍可随时在「课程」中回顾", systemImage: "info.circle")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(adaptiveAccent)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }

            VStack(spacing: SharedDesignTokens.Space.compact12) {
                Button { applyRecommendedOutcome(outcome, appState: appState) } label: {
                    Text("按推荐路径开始")
                        .font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(Color.white)
                        .frame(maxWidth: .infinity, minHeight: 50)
                        .background {
                            ZStack {
                                buttonShape.fill(unitPalette.lip).offset(y: 4)
                                buttonShape.fill(unitPalette.face)
                            }
                        }
                        .padding(.bottom, 4)
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
                .disabled(isSubmitting)

                Button { startFromFirstUnit(appState: appState) } label: {
                    Text("从第 1 单元开始")
                        .font(.system(.subheadline, design: .rounded).weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background { buttonShape.fill(SharedDesignTokens.surfaceCard) }
                        .overlay { buttonShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .disabled(isSubmitting)
            }
        }
    }

    private func emptyFallbackStage(appState: AppStateStore) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("暂无诊断题目").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                Button("直接从第 1 单元开始") { startFromFirstUnit(appState: appState) }
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
            }
        }
    }

    private func advanceOrFinish() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            if currentIndex + 1 < questions.count {
                currentIndex += 1
            } else {
                outcome = PlacementDiagnosticEngine.evaluate(answers: answers)
            }
        }
    }

    private func skipEntireDiagnostic(appState: AppStateStore) {
        guard !isSubmitting else { return }
        isSubmitting = true
        Task { await appState.skipOnboardingDiagnostic(); dismiss() }
    }

    private func applyRecommendedOutcome(_ evaluated: DiagnosticOutcome, appState: AppStateStore) {
        guard !isSubmitting else { return }
        isSubmitting = true
        Task { await appState.applyDiagnosticOutcome(evaluated); dismiss() }
    }

    private func startFromFirstUnit(appState: AppStateStore) {
        guard !isSubmitting else { return }
        isSubmitting = true
        let firstUnit = PillarID.learningOrder.first ?? .reactLoopLangGraph
        Task { await appState.skipOnboardingDiagnostic(); appState.selectPillar(firstUnit); dismiss() }
    }
}
