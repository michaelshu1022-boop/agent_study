import SwiftUI

/// Single-focus Duolingo-style Unit Skip Placement & Mastery Exam modal sheet.
/// Loads unit curriculum asynchronously, gives immediate explanation feedback per question,
/// and records verified outcomes back into `AppStateStore`.
internal struct UnitMasteryExamSheetView: View {
    private let appState: AppStateStore
    private let pillar: PillarID
    private let mode: UnitExamMode
    private let onComplete: @MainActor (UnitExamOutcome) -> Void

    @State private var examSpec: UnitExamSpec?
    @State private var loadErrorMessage: String?
    @State private var loadAttemptID = 0
    @State private var currentIndex = 0
    @State private var selectedOptionIndex: Int?
    @State private var hasConfirmedCurrent = false
    @State private var recordedAnswers: [String: Int] = [:]
    @State private var outcome: UnitExamOutcome?
    @State private var isSubmitting = false
    @State private var hasPersistedOutcome = false
    @State private var isExitConfirmationPresented = false

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    internal init(
        appState: AppStateStore,
        pillar: PillarID,
        mode: UnitExamMode,
        onComplete: @escaping @MainActor (UnitExamOutcome) -> Void = { _ in }
    ) {
        self.appState = appState; self.pillar = pillar
        self.mode = mode; self.onComplete = onComplete
    }

    internal var body: some View {
        VStack(spacing: 0) {
            topHeaderBar
            ScrollView {
                stageContent
                    .frame(maxWidth: 640, alignment: .leading).frame(maxWidth: .infinity)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16)
                    .padding(.top, SharedDesignTokens.Space.sm16)
                    .padding(.bottom, SharedDesignTokens.Space.xl48)
            }
            .scrollIndicators(.hidden)
        }
        .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
        .adaptiveBottomActionBar(isPresented: shouldShowBottomCTA) {
            bottomActionButton.frame(maxWidth: 640).frame(maxWidth: .infinity)
        }
        .interactiveDismissDisabled(isSubmitting || hasUnsavedExamProgress)
        .presentationDragIndicator(.visible)
        .task(id: loadAttemptID) { await loadExamSpec() }
        .alert("退出当前测验？", isPresented: $isExitConfirmationPresented) {
            Button("继续答题", role: .cancel) {}
            Button("退出测验", role: .destructive) { dismiss() }
        } message: {
            Text("当前测验尚未完成，退出后本次已作答的题目不会被保存。")
        }
    }

    @ViewBuilder
    private var stageContent: some View {
        if let evaluated = outcome, let spec = examSpec {
            resultStageView(outcome: evaluated, spec: spec)
        } else if let spec = examSpec, currentIndex < spec.questions.count {
            questionStageView(question: spec.questions[currentIndex], spec: spec)
        } else if let errorMessage = loadErrorMessage {
            errorRetryView(message: errorMessage)
        } else {
            loadingStageView
        }
    }

    private var topHeaderBar: some View {
        let accent = PathUnitVisualPalette.palette(for: pillar).readableForeground(for: colorScheme)
        let ratio = progressRatio
        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            Button(action: closeSheet) {
                Image(systemName: "xmark")
                    .font(.system(.callout, design: .rounded).weight(.bold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .frame(width: SharedDesignTokens.minimumTapTarget, height: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle()).disabled(isSubmitting).accessibilityLabel("关闭测验")

            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Rectangle().fill(accent).scaleEffect(x: max(0.08, ratio), y: 1, anchor: .leading).clipShape(Capsule())
            }
            .frame(height: 10)
            .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: ratio)
            .accessibilityLabel("测验进度 \(Int((ratio * 100).rounded()))%")

            if let spec = examSpec, !spec.questions.isEmpty {
                Text(outcome == nil ? "第 \(currentIndex + 1) / \(spec.questions.count) 题" : "已完成")
                    .font(SharedTypography.protocolBadge).monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.top, SharedDesignTokens.Space.compact12)
        .padding(.bottom, SharedDesignTokens.Space.xs8)
    }

    private func questionStageView(question: UnitExamQuestion, spec: UnitExamSpec) -> some View {
        let accent = PathUnitVisualPalette.palette(for: pillar).readableForeground(for: colorScheme)
        let markers = ["A", "B", "C", "D"]
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("\(pillar.learningUnitLabel) · \(spec.title)")
                    .font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(accent)
                SemanticStatusBadgeView(
                    label: "\(question.chapterCode) · \(question.knowledgePointTitle)",
                    tone: .accent(accent),
                    systemImage: pillar.symbolName
                )
            }
            Text(question.prompt)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(question.options.enumerated()), id: \.offset) { index, text in
                    let marker = index < markers.count ? markers[index] : "\(index + 1)"
                    optionRow(index: index, marker: marker, text: text, correctIndex: question.correctIndex, accent: accent)
                }
            }
            if hasConfirmedCurrent {
                explanationCard(question: question)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .move(edge: .bottom)))
            }
        }
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: hasConfirmedCurrent)
    }

    private func optionRow(index: Int, marker: String, text: String, correctIndex: Int, accent: Color) -> some View {
        let isSelected = selectedOptionIndex == index
        let isCorrect = index == correctIndex
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let colors = optionColors(isSelected: isSelected, isCorrect: isCorrect, accent: accent)
        let lineWidth: CGFloat = (isSelected || (hasConfirmedCurrent && isCorrect)) ? 2 : 1.5
        return Button {
            guard !hasConfirmedCurrent else { return }
            selectedOptionIndex = index
            SoundEffectEngine.shared.play(.buttonTap)
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                optionBadge(marker: marker, isSelected: isSelected, isCorrect: isCorrect, accent: accent)
                Text(text)
                    .font(SharedTypography.body)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .background { shape.fill(colors.fill) }
            .overlay { shape.strokeBorder(colors.border, lineWidth: lineWidth) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(hasConfirmedCurrent)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func optionBadge(marker: String, isSelected: Bool, isCorrect: Bool, accent: Color) -> some View {
        let activeBadgeInk: Color = colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white
        return ZStack {
            if hasConfirmedCurrent && isCorrect {
                Circle().fill(SharedDesignTokens.statusVerified)
                Image(systemName: "checkmark").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(activeBadgeInk)
            } else if hasConfirmedCurrent && isSelected && !isCorrect {
                Circle().fill(SharedDesignTokens.statusFault)
                Image(systemName: "xmark").font(.system(.caption, design: .rounded).weight(.bold)).foregroundStyle(activeBadgeInk)
            } else {
                Circle().fill(isSelected ? accent : SharedDesignTokens.surfaceInset)
                Text(marker).font(SharedTypography.protocolBadge).foregroundStyle(isSelected ? activeBadgeInk : SharedDesignTokens.inkPrimary)
            }
        }
        .frame(width: 28, height: 28)
        .accessibilityHidden(true)
    }

    private func explanationCard(question: UnitExamQuestion) -> some View {
        let isRight = selectedOptionIndex == question.correctIndex
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(
                    label: isRight ? "回答正确" : "要点解析",
                    tone: isRight ? .verified : .warning,
                    systemImage: isRight ? "checkmark.circle.fill" : "lightbulb.fill"
                )
                Text(question.explanation)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func resultStageView(outcome: UnitExamOutcome, spec: UnitExamSpec) -> some View {
        let missed = missedTopics(for: outcome, in: spec)
        let badgeTitle = outcome.passed
            ? (mode == .skipPlacement ? "跳级测验通过" : "单元测验通过")
            : "暂未达到合格线（\(spec.passingPercentage)%）"
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
            CraftSurfaceCardView {
                VStack(spacing: SharedDesignTokens.Space.compact12) {
                    if outcome.passed {
                        LottieMotionView(asset: .masteryStamp, themeKey: pillar.rawValue, playbackTrigger: 1, size: 64, accessibilityLabel: "测验通过徽章")
                    } else {
                        Image(systemName: "book.pages.fill").font(.largeTitle).foregroundStyle(SharedDesignTokens.statusWarning).accessibilityHidden(true)
                    }
                    SemanticStatusBadgeView(
                        label: badgeTitle,
                        tone: outcome.passed ? .verified : .warning,
                        systemImage: outcome.passed ? "checkmark.seal.fill" : "arrow.clockwise.circle.fill"
                    )
                    Text("\(outcome.scorePercentage)%")
                        .font(.system(.largeTitle, design: .rounded).weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text(outcome.summary)
                        .font(SharedTypography.body)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity)
            }
            if !missed.isEmpty {
                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        Text("建议巩固的知识点").font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        ForEach(missed) { item in
                            Label("\(item.chapterCode) · \(item.knowledgePointTitle)", systemImage: "bookmark.fill")
                                .font(SharedTypography.footnote)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            if let nextPillar = nextUnitAfterSkipPass {
                Button { dismiss() } label: {
                    Text("留在本单元（随时可回看本单元课程）")
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .disabled(isSubmitting)
                .accessibilityLabel("留在本单元，暂不前往\(nextPillar.learningUnitLabel)")
            }
        }
    }

    private var loadingStageView: some View {
        VStack(spacing: SharedDesignTokens.Space.compact12) {
            ProgressView()
            Text("正在准备测验题目…").font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
        }
        .frame(maxWidth: .infinity).padding(.vertical, SharedDesignTokens.Space.xl48)
    }

    private func errorRetryView(message: String) -> some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
        return CraftSurfaceCardView {
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: "exclamationmark.triangle.fill").font(.title2).foregroundStyle(SharedDesignTokens.statusWarning).accessibilityHidden(true)
                Text("测验题目加载失败").font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                Text(message).font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary).multilineTextAlignment(.center)
                Button(action: retryLoad) {
                    Label("重新加载", systemImage: "arrow.clockwise")
                        .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(Color.white)
                        .padding(.horizontal, SharedDesignTokens.Space.md24).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { shape.fill(unitPalette.face) }
                }
                .buttonStyle(TactilePressButtonStyle())
            }
            .frame(maxWidth: .infinity)
        }
    }

    private var bottomActionButton: some View {
        let unitPalette = PathUnitVisualPalette.palette(for: pillar)
        let isEnabled = outcome != nil ? !isSubmitting : (hasConfirmedCurrent || selectedOptionIndex != nil)
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        return Button(action: handlePrimaryAction) {
            Text(bottomActionTitle)
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(isEnabled ? Color.white : SharedDesignTokens.inkSecondary)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background {
                    if isEnabled { ZStack { shape.fill(unitPalette.lip).offset(y: 4); shape.fill(unitPalette.face) } }
                    else { shape.fill(SharedDesignTokens.surfaceInset) }
                }
                .padding(.bottom, isEnabled ? 4 : 0).contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985)).disabled(!isEnabled || isSubmitting)
    }

    private var shouldShowBottomCTA: Bool { outcome != nil || (examSpec != nil && !(examSpec?.questions.isEmpty ?? true)) }

    private var hasUnsavedExamProgress: Bool {
        outcome == nil && (!recordedAnswers.isEmpty || selectedOptionIndex != nil)
    }

    private var nextUnitAfterSkipPass: PillarID? {
        guard mode == .skipPlacement, outcome?.passed == true else { return nil }
        return appState.nextUnlockedPillar(after: pillar)
    }

    private var bottomActionTitle: String {
        if outcome != nil {
            if isSubmitting { return "正在保存成绩…" }
            return nextUnitAfterSkipPass != nil ? "前往下一单元" : "完成"
        }
        guard let spec = examSpec else { return "确认答案" }
        if !hasConfirmedCurrent { return "确认答案" }
        return currentIndex + 1 < spec.questions.count ? "下一题" : "查看成绩"
    }

    private var progressRatio: Double {
        guard let spec = examSpec, !spec.questions.isEmpty else { return 0.1 }
        return outcome != nil ? 1.0 : Double(currentIndex + 1) / Double(spec.questions.count)
    }

    private func optionColors(isSelected: Bool, isCorrect: Bool, accent: Color) -> (border: Color, fill: Color) {
        if hasConfirmedCurrent {
            if isCorrect { return (SharedDesignTokens.statusVerified, SharedDesignTokens.statusVerified.opacity(0.08)) }
            if isSelected { return (SharedDesignTokens.statusFault, SharedDesignTokens.statusFault.opacity(0.08)) }
            return (SharedDesignTokens.borderHairline, SharedDesignTokens.surfaceCard)
        }
        return isSelected ? (accent, accent.opacity(0.08)) : (SharedDesignTokens.borderHairline, SharedDesignTokens.surfaceCard)
    }

    private func missedTopics(for evaluated: UnitExamOutcome, in spec: UnitExamSpec) -> [UnitExamQuestion] {
        var seen: Set<String> = []
        return spec.questions.filter { evaluated.missedChapterIDs.contains($0.chapterID) && seen.insert($0.chapterID).inserted }
    }

    private func loadExamSpec() async {
        loadErrorMessage = nil
        do {
            let document = try await appState.loadWorldDocument(for: pillar)
            let spec = UnitMasteryExamEngine.buildExam(for: pillar, mode: mode, worldDocument: document, flashcards: appState.flashcards)
            if spec.questions.isEmpty { loadErrorMessage = "当前单元暂无可用测验题，请稍后重试。" } else { examSpec = spec }
        } catch {
            loadErrorMessage = "无法读取「\(pillar.shortTitle)」的本地课程题库，请重试。"
        }
    }

    private func handlePrimaryAction() {
        if outcome != nil {
            guard !isSubmitting else { return }
            if let nextPillar = nextUnitAfterSkipPass {
                appState.selectPillar(nextPillar)
            }
            dismiss()
            return
        }
        guard let spec = examSpec, currentIndex < spec.questions.count else { return }
        let question = spec.questions[currentIndex]
        if !hasConfirmedCurrent {
            guard let chosen = selectedOptionIndex else { return }
            recordedAnswers[question.id] = chosen
            SoundEffectEngine.shared.play(chosen == question.correctIndex ? .answerCorrect : .answerGentleMiss)
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { hasConfirmedCurrent = true }
        } else if currentIndex + 1 < spec.questions.count {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                currentIndex += 1; selectedOptionIndex = nil; hasConfirmedCurrent = false
            }
        } else {
            let evaluated = UnitMasteryExamEngine.evaluate(spec: spec, answers: recordedAnswers)
            SoundEffectEngine.shared.play(evaluated.passed ? .lessonComplete : .answerGentleMiss)
            withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) { outcome = evaluated }
            if !hasPersistedOutcome {
                hasPersistedOutcome = true
                isSubmitting = true
                Task {
                    await appState.recordUnitExamOutcome(evaluated)
                    onComplete(evaluated)
                    isSubmitting = false
                }
            }
        }
    }

    private func retryLoad() { examSpec = nil; loadErrorMessage = nil; loadAttemptID += 1 }
    private func closeSheet() {
        if hasUnsavedExamProgress {
            isExitConfirmationPresented = true
        } else {
            dismiss()
        }
    }
}
