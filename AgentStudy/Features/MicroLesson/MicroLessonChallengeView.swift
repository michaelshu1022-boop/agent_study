import SwiftUI

/// Clean IT-native challenge dispatcher routing `challenge.resolvedTemplate`
/// across all 6 hands-on exercise templates (zero Pair Match) with graceful
/// payload synthesis for legacy or fallback challenges.
public struct MicroLessonChallengeView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let challenge: LessonChallenge
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let orderedItems: [ChallengeItem]
    private let shuffledInlineTokens: [ChallengeItem]
    private let selectedItemIDs: [String]
    private let inlineBlankSelections: [String: String]
    private let simSliderValues: [String: Double]
    private let simEnabledToggles: Set<String>
    private let hasSubmitted: Bool
    private let isPassed: Bool
    private let isHistoricallyCompleted: Bool
    private let hasActiveInput: Bool
    private let onSelectItem: @MainActor (String) -> Void
    private let onAssignInlineBlank: @MainActor (String, String?) -> Void
    private let onUpdateSimSlider: @MainActor (String, Double) -> Void
    private let onToggleSimGuard: @MainActor (String) -> Void
    private let onResetSelection: @MainActor () -> Void

    public init(
        challenge: LessonChallenge, palette: SharedDesignTokens.WorldSpacePalette,
        orderedItems: [ChallengeItem], shuffledInlineTokens: [ChallengeItem],
        selectedItemIDs: [String], inlineBlankSelections: [String: String],
        simSliderValues: [String: Double], simEnabledToggles: Set<String>,
        hasSubmitted: Bool, isPassed: Bool, isHistoricallyCompleted: Bool = false, hasActiveInput: Bool = false,
        onSelectItem: @escaping @MainActor (String) -> Void,
        onAssignInlineBlank: @escaping @MainActor (String, String?) -> Void,
        onUpdateSimSlider: @escaping @MainActor (String, Double) -> Void,
        onToggleSimGuard: @escaping @MainActor (String) -> Void,
        onResetSelection: @escaping @MainActor () -> Void
    ) {
        self.challenge = challenge; self.palette = palette
        self.orderedItems = orderedItems; self.shuffledInlineTokens = shuffledInlineTokens
        self.selectedItemIDs = selectedItemIDs; self.inlineBlankSelections = inlineBlankSelections
        self.simSliderValues = simSliderValues; self.simEnabledToggles = simEnabledToggles
        self.hasSubmitted = hasSubmitted; self.isPassed = isPassed
        self.isHistoricallyCompleted = isHistoricallyCompleted; self.hasActiveInput = hasActiveInput
        self.onSelectItem = onSelectItem; self.onAssignInlineBlank = onAssignInlineBlank
        self.onUpdateSimSlider = onUpdateSimSlider; self.onToggleSimGuard = onToggleSimGuard
        self.onResetSelection = onResetSelection
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            challengeHeader
            templateActionHintRow
            dispatchedTemplateView
        }
    }

    private var challengeHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                templateBadge; Spacer(minLength: SharedDesignTokens.Space.xs8)
                if hasActiveInput || isPassed { resetButton }
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                templateBadge; if hasActiveInput || isPassed { resetButton }
            }
        }
    }

    private var templateBadge: some View {
        let template = challenge.resolvedTemplate
        let showsCompleted = isPassed || isHistoricallyCompleted
        return SemanticStatusBadgeView(
            label: showsCompleted ? "\(template.displayTitle) · 已通过" : template.displayTitle,
            tone: showsCompleted ? .verified : .accent(palette.accent),
            systemImage: showsCompleted ? "checkmark.circle.fill" : template.symbolName
        )
    }

    private var templateActionHintRow: some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: challenge.resolvedTemplate.symbolName)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(palette.accent).accessibilityHidden(true)
            Text(challenge.resolvedTemplate.actionHint)
                .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var resetButton: some View {
        let title = isPassed ? "再练一次" : "重置"
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onResetSelection() }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(palette.accent).accessibilityHidden(true)
                Text(title).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    @ViewBuilder
    private var dispatchedTemplateView: some View {
        let displayItems = orderedItems.isEmpty ? challenge.items : orderedItems
        switch challenge.resolvedTemplate {
        case .parsonsCodeBuilder:
            parsonsFallbackView(items: displayItems)
        case .inlineCodeBlank:
            if let inlinePayload = challenge.exercisePayload?.inlineBlank {
                InlineCodeBlankView(
                    challenge: challenge, payload: inlinePayload,
                    shuffledTokens: shuffledInlineTokens.isEmpty ? inlinePayload.tokenBank : shuffledInlineTokens,
                    selections: inlineBlankSelections, accentColor: palette.accent,
                    isLocked: isPassed, onAssignBlank: onAssignInlineBlank
                )
            } else { parsonsFallbackView(items: displayItems) }
        case .debugLineHunt:
            DebugLineHuntView(
                challenge: challenge, payload: resolvedDebugHuntPayload, selectedIDs: selectedItemIDs,
                accentColor: palette.accent, isLocked: isPassed, showFaultCallout: hasSubmitted || isPassed,
                onToggleLine: onSelectItem
            )
        case .traceStepPredict:
            TraceStepPredictView(
                challenge: challenge, payload: resolvedTracePredictPayload, options: displayItems,
                selectedIDs: selectedItemIDs, accentColor: palette.accent, solidFillColor: palette.solidButtonFace,
                isLocked: isPassed, onToggleOption: onSelectItem
            )
        case .paramGuardSimulator:
            if let paramPayload = challenge.exercisePayload?.paramSim {
                ParamGuardSimulatorView(
                    challenge: challenge, payload: paramPayload, sliderValues: simSliderValues,
                    enabledToggles: simEnabledToggles, accentColor: palette.accent, isLocked: isPassed,
                    hasSubmitted: hasSubmitted || isPassed, onUpdateSlider: onUpdateSimSlider, onToggleGuard: onToggleSimGuard
                )
            } else { parsonsFallbackView(items: displayItems) }
        case .pipelineOrdering:
            PipelineOrderingView(
                challenge: challenge, orderedItems: displayItems, selectedIDs: selectedItemIDs,
                accentColor: palette.accent, solidFillColor: palette.solidButtonFace,
                isLocked: isPassed, onToggleStage: onSelectItem
            )
        }
    }

    private func parsonsFallbackView(items: [ChallengeItem]) -> some View {
        ParsonsCodeBuilderView(
            challenge: challenge, orderedItems: items, selectedIDs: selectedItemIDs,
            accentColor: palette.accent, solidFillColor: palette.solidButtonFace,
            isLocked: isPassed, onToggleItem: onSelectItem
        )
    }

    private var resolvedDebugHuntPayload: DebugHuntPayload {
        if let explicit = challenge.exercisePayload?.debugHunt { return explicit }
        let lines = challenge.items.enumerated().map { index, item in
            DebugHuntLine(id: item.id, lineNumber: index + 1, code: item.label, faultCallout: item.detail)
        }
        return DebugHuntPayload(
            language: inferredLanguage(from: challenge.items), headerTitle: "代码排障终端",
            lines: lines, bugLineIDs: challenge.correctItemIDs,
            hintBadge: "点击找出 \(max(1, challenge.correctItemIDs.count)) 处问题行"
        )
    }

    private var resolvedTracePredictPayload: TracePredictPayload {
        if let explicit = challenge.exercisePayload?.tracePredict { return explicit }
        let frames: [TraceStepFrame] = [
            TraceStepFrame(id: "trace-synth-1", stepLabel: "Step 1", actor: "Runtime",
                           eventSummary: "接收当前请求并加载上下文与工具约束。", stateSnapshot: "status = \"running\", candidates = \(challenge.items.count)"),
            TraceStepFrame(id: "trace-synth-2", stepLabel: "Step 2", actor: "Evaluator",
                           eventSummary: challenge.instruction, stateSnapshot: "awaiting_prediction = true")
        ]
        return TracePredictPayload(headerTitle: "运行状态单步追踪", frames: frames, predictPrompt: challenge.instruction)
    }

    private func inferredLanguage(from items: [ChallengeItem]) -> String {
        let joined = items.map(\.label).joined(separator: "\n")
        if joined.contains("def ") || joined.contains("import ") || joined.contains("async ") { return "python" }
        if joined.contains("HTTP/") || joined.contains("POST ") || joined.contains("GET ") { return "http" }
        if joined.contains("{") || joined.contains("\":") { return "json" }
        return "yaml"
    }
}

/// Rising full-width Duolingo-style bottom celebration/feedback banner aligned with Screenshot 2.
public struct DuolingoCelebrationBannerView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let payload: LessonFeedbackBannerPayload
    private let onPrimaryAction: @MainActor () -> Void
    private let onSecondaryAction: (@MainActor () -> Void)?
    @State private var badgePopped = false
    @State private var revealedStepCount = 0

    public init(
        payload: LessonFeedbackBannerPayload,
        onPrimaryAction: @escaping @MainActor () -> Void,
        onSecondaryAction: (@MainActor () -> Void)? = nil
    ) {
        self.payload = payload; self.onPrimaryAction = onPrimaryAction; self.onSecondaryAction = onSecondaryAction
    }

    public var body: some View {
        let palette = payload.variant.palette(for: colorScheme)
        let bannerShape = UnevenRoundedRectangle(topLeadingRadius: 28, bottomLeadingRadius: 0, bottomTrailingRadius: 0, topTrailingRadius: 28, style: .continuous)
        let isA11y = dynamicTypeSize.isAccessibilitySize
        let pandaSize: CGFloat = isA11y ? 96 : 138
        let breakoutAboveTop: CGFloat = isA11y ? 40 : 58

        VStack(spacing: SharedDesignTokens.Space.compact12) {
            if showsTopVariantChip { variantMetaChip(palette: palette) }
            Text(payload.headline)
                .font(.system(.title2, design: .rounded).weight(.bold)).foregroundStyle(palette.headline)
                .multilineTextAlignment(.center).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
            if payload.variant == .protocolFlowCleared && !payload.stepChainLabels.isEmpty {
                stepChainStrip(palette: palette)
            } else if !payload.isPassed {
                wrongInsightPill(palette: palette)
            }
            actionButtonsRow(palette: palette).padding(.top, 4)
        }
        .padding(.horizontal, 20).padding(.top, pandaSize - breakoutAboveTop + 8).padding(.bottom, SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 680).frame(maxWidth: .infinity)
        .background(alignment: .top) {
            bannerShape.fill(LinearGradient(colors: [palette.bgTop, palette.bgBottom], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) { bannerShape.strokeBorder(palette.edgeAccent, lineWidth: 1) }
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.16), radius: 22, x: 0, y: -6)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            ZStack {
                CelebrationSparkleBurstView(primary: palette.sparklePrimary, secondary: palette.sparkleSecondary, triggerID: payload.id, isGentle: !payload.isPassed)
                Ellipse().fill(Color.black.opacity(0.18)).frame(width: pandaSize * 0.56, height: 12).blur(radius: 4).offset(y: pandaSize * 0.44)
                PandaMascotView(pose: payload.pandaPose, size: pandaSize, animated: true, showHalo: false)
            }
            .offset(y: -breakoutAboveTop).accessibilityHidden(true)
        }
        .padding(.top, breakoutAboveTop)
        .task(id: payload.id) { await runEntranceFlourishes() }
    }

    private var showsTopVariantChip: Bool {
        switch payload.variant {
        case .classicBurst, .gentleWrongAnswer: return payload.isPassed && payload.comboCount >= 2
        case .comboStreak, .debugCodeFix, .protocolFlowCleared, .comebackVictory: return true
        }
    }

    private func variantMetaChip(palette: CelebrationBannerPalette) -> some View {
        let isClassicCombo = payload.variant == .classicBurst && payload.comboCount >= 2
        let labelText = isClassicCombo ? "连对 ×\(payload.comboCount)" : payload.badgeLabel
        let symbolName = isClassicCombo ? "flame.fill" : payload.badgeSymbol
        return HStack(spacing: 5) {
            Image(systemName: symbolName).font(.system(.caption, design: .rounded).weight(.bold)).accessibilityHidden(true)
            Text(labelText)
                .font(payload.variant == .debugCodeFix ? SharedTypography.protocolBadge : Font.system(.caption, design: .rounded).weight(.bold))
                .monospacedDigit().lineLimit(1)
        }
        .foregroundStyle(palette.badgeFg).padding(.horizontal, 12).padding(.vertical, 5)
        .background { Capsule().fill(palette.badgeBg) }
        .overlay { Capsule().strokeBorder(Color.white.opacity(0.22), lineWidth: 1) }
        .scaleEffect(badgePopped || reduceMotion ? 1.0 : 0.80)
    }

    private func stepChainStrip(palette: CelebrationBannerPalette) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(payload.stepChainLabels.enumerated()), id: \.offset) { idx, label in
                let lit = reduceMotion || idx < revealedStepCount
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill").font(.system(.caption, design: .rounded).weight(.bold))
                        .foregroundStyle(lit ? palette.sparklePrimary : Color.white.opacity(0.38)).scaleEffect(lit ? 1.0 : 0.65)
                    Text(label).font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(.white).lineLimit(1)
                }
                if idx + 1 < payload.stepChainLabels.count {
                    Image(systemName: "chevron.right").font(.system(.caption2, design: .rounded).weight(.bold)).foregroundStyle(Color.white.opacity(0.55))
                }
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 6).background { Capsule().fill(palette.badgeBg) }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func wrongInsightPill(palette: CelebrationBannerPalette) -> some View {
        let tip = payload.takeaway.trimmingCharacters(in: .whitespacesAndNewlines)
        let conciseTip = tip.isEmpty ? (payload.whyWrong ?? "").trimmingCharacters(in: .whitespacesAndNewlines) : tip
        if !conciseTip.isEmpty {
            let boxShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
            HStack(alignment: .top, spacing: 8) {
                Image(systemName: "lightbulb.fill").font(.system(.footnote, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.sparklePrimary).padding(.top, 2).accessibilityHidden(true)
                Text(conciseTip).font(.system(.subheadline, design: .rounded).weight(.medium)).foregroundStyle(palette.body)
                    .multilineTextAlignment(.leading).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 14).padding(.vertical, 10)
            .background { boxShape.fill(palette.badgeBg) }.overlay { boxShape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1) }
        }
    }

    private func actionButtonsRow(palette: CelebrationBannerPalette) -> some View {
        let secShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            if let secondaryTitle = payload.secondaryActionTitle, onSecondaryAction != nil {
                Button(action: handleSecondaryTap) {
                    HStack(spacing: 4) {
                        if let sym = payload.secondaryActionSymbol { Image(systemName: sym).font(.system(.subheadline, design: .rounded).weight(.bold)) }
                        Text(secondaryTitle).font(.system(.subheadline, design: .rounded).weight(.bold)).lineLimit(1)
                    }
                    .foregroundStyle(.white).padding(.horizontal, 16).frame(minHeight: 50)
                    .background { secShape.fill(Color.white.opacity(0.18)).overlay { secShape.strokeBorder(Color.white.opacity(0.28), lineWidth: 1) } }
                }
                .buttonStyle(TactilePressButtonStyle()).padding(.bottom, 4)
            }
            Button(action: handlePrimaryTap) {
                Text(payload.primaryActionTitle).font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.buttonFg).frame(maxWidth: .infinity, minHeight: 50)
            }
            .buttonStyle(DuolingoBanner3DButtonStyle(faceColor: palette.buttonFace, lipColor: palette.buttonLip, reduceMotion: reduceMotion))
        }
    }

    private func handlePrimaryTap() { onPrimaryAction() }
    private func handleSecondaryTap() { onSecondaryAction?() }

    private func runEntranceFlourishes() async {
        if reduceMotion { badgePopped = true; revealedStepCount = payload.stepChainLabels.count; return }
        badgePopped = false; revealedStepCount = 0
        withAnimation(.spring(response: 0.36, dampingFraction: 0.62)) { badgePopped = true }
        guard payload.variant == .protocolFlowCleared, !payload.stepChainLabels.isEmpty else { return }
        for step in 1...payload.stepChainLabels.count {
            try? await Task.sleep(for: .milliseconds(110))
            guard !Task.isCancelled else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.7)) { revealedStepCount = step }
        }
    }
}

/// Deterministic factory selecting among all 6 Screenshot-2-aligned celebration variants
/// based on archetype, combo streak, comeback recovery, and lesson step.
internal enum LessonCelebrationBannerFactory: Sendable {
    static func makeQuickCheckBanner(
        lesson: MicroLesson, selectedIndex: Int, isCorrect: Bool, streakCount: Int, attemptCount: Int
    ) -> LessonFeedbackBannerPayload {
        let seed = stableSeed(lesson.id) + attemptCount
        let summaryLine = compactSentence(lesson.quickCheck.explanation)
        let letters = ["A", "B", "C", "D", "E", "F"]
        let displayedCorrectPos = LessonExerciseRandomizer.displayedQuickCheckCorrectIndex(for: lesson)
        let correctLetter = letters.indices.contains(displayedCorrectPos) ? letters[displayedCorrectPos] : "正确项"

        if !isCorrect {
            let titles = ["差一点！记牢核心直觉", "先装进口袋，继续往前走", "很好，这个坑提前避过了"]
            return LessonFeedbackBannerPayload(
                id: "qc-miss-\(lesson.id)-\(selectedIndex)-\(attemptCount)", variant: .gentleWrongAnswer, isPassed: false,
                badgeLabel: "记牢直觉", badgeSymbol: "lightbulb.fill", headline: titles[seed % titles.count],
                takeaway: "正确答案是 \(correctLetter)：\(summaryLine)",
                primaryActionTitle: "继续", secondaryActionTitle: "重选", secondaryActionSymbol: "arrow.counterclockwise", pandaPose: .encouraging
            )
        }
        if attemptCount > 1 {
            let titles = ["漂亮翻盘！这个点彻底拿稳", "秒速修正！手感直接拉满"]
            return LessonFeedbackBannerPayload(
                id: "qc-comeback-\(lesson.id)-\(attemptCount)", variant: .comebackVictory, isPassed: true,
                badgeLabel: "漂亮翻盘", badgeSymbol: "bolt.fill", comboCount: streakCount, isRecovery: true,
                headline: titles[seed % titles.count], takeaway: summaryLine, primaryActionTitle: "继续", pandaPose: .celebrating
            )
        }
        if streakCount >= 2 {
            let titles = ["连对 ×\(streakCount)！节奏稳准狠", "手感发烫！核心直觉已入脑"]
            return LessonFeedbackBannerPayload(
                id: "qc-combo-\(lesson.id)-\(attemptCount)", variant: .comboStreak, isPassed: true,
                badgeLabel: "连对 ×\(streakCount)", badgeSymbol: "flame.fill", comboCount: streakCount,
                headline: titles[seed % titles.count], takeaway: summaryLine, primaryActionTitle: "继续", pandaPose: .celebrating
            )
        }
        let rotatingPass: [CelebrationBannerVariant] = [.classicBurst, .debugCodeFix, .protocolFlowCleared]
        let chosen = rotatingPass[seed % rotatingPass.count]
        switch chosen {
        case .debugCodeFix:
            return LessonFeedbackBannerPayload(
                id: "qc-geek-\(lesson.id)-\(attemptCount)", variant: .debugCodeFix, isPassed: true,
                badgeLabel: "直觉命中 · PASS", badgeSymbol: "sparkles", comboCount: streakCount,
                headline: "漂亮！关键原理一眼看穿", takeaway: summaryLine, primaryActionTitle: "继续", pandaPose: .debugging
            )
        case .protocolFlowCleared:
            return LessonFeedbackBannerPayload(
                id: "qc-flow-\(lesson.id)-\(attemptCount)", variant: .protocolFlowCleared, isPassed: true,
                badgeLabel: "概念打通", badgeSymbol: "checkmark.seal.fill", comboCount: streakCount,
                headline: "太稳了！核心逻辑全线贯通", takeaway: summaryLine, primaryActionTitle: "继续",
                pandaPose: .welcome, stepChainLabels: ["原理", "直觉", "命中"]
            )
        default:
            let classicTitles = ["漂亮！一眼揪出关键点", "太稳了！核心直觉秒懂", "精准命中！继续保持节奏"]
            return LessonFeedbackBannerPayload(
                id: "qc-pass-\(lesson.id)-\(attemptCount)", variant: .classicBurst, isPassed: true,
                badgeLabel: "回答正确", badgeSymbol: "checkmark.circle.fill", comboCount: streakCount,
                headline: classicTitles[seed % classicTitles.count], takeaway: summaryLine, primaryActionTitle: "继续", pandaPose: .celebrating
            )
        }
    }

    static func makeChallengeBanner(
        lesson: MicroLesson, result: AttemptEvaluationResult, streakCount: Int, attemptCount: Int,
        hasPendingMissedReview: Bool, formattedCardNumber: String
    ) -> LessonFeedbackBannerPayload {
        let seed = stableSeed(lesson.id) + attemptCount
        let template = lesson.challenge.resolvedTemplate
        let primaryTitle = result.isPassed ? (hasPendingMissedReview ? "继续 · 错题回炉" : "继续") : "继续"
        let takeaway = compactSentence(result.coaching.mantra.isEmpty ? result.summary : result.coaching.mantra)

        if !result.isPassed {
            return LessonFeedbackBannerPayload(
                id: "ch-miss-\(result.id)-\(attemptCount)", variant: .gentleWrongAnswer, isPassed: false,
                badgeLabel: "记牢直觉", badgeSymbol: "lightbulb.fill", headline: "差一点就跑通！记牢这一句",
                takeaway: takeaway, primaryActionTitle: primaryTitle,
                secondaryActionTitle: "重选", secondaryActionSymbol: "arrow.counterclockwise", pandaPose: .encouraging
            )
        }
        if attemptCount > 1 {
            let titles = ["漂亮翻盘！关键链路一次跑通", "绝地反杀！排障手感拉满"]
            return LessonFeedbackBannerPayload(
                id: "ch-comeback-\(result.id)-\(attemptCount)", variant: .comebackVictory, isPassed: true,
                badgeLabel: "漂亮翻盘", badgeSymbol: "bolt.fill", comboCount: streakCount, isRecovery: true,
                headline: titles[seed % titles.count], takeaway: takeaway, primaryActionTitle: primaryTitle, pandaPose: .celebrating
            )
        }
        if streakCount >= 3 || (streakCount >= 2 && seed % 2 == 0) {
            let titles = ["连对 ×\(streakCount)！工程直觉拉满", "势不可挡！丝滑拿下本节实战"]
            return LessonFeedbackBannerPayload(
                id: "ch-combo-\(result.id)-\(attemptCount)", variant: .comboStreak, isPassed: true,
                badgeLabel: "连对 ×\(streakCount)", badgeSymbol: "flame.fill", comboCount: streakCount,
                headline: titles[seed % titles.count], takeaway: takeaway, primaryActionTitle: primaryTitle, pandaPose: .celebrating
            )
        }
        switch template {
        case .debugLineHunt, .inlineCodeBlank, .parsonsCodeBuilder:
            let badge: String = template == .debugLineHunt ? "BUG 已击毙" : (template == .inlineCodeBlank ? "代码跑通 · 0 ERROR" : "积木就位 · PASS")
            let titles = ["漂亮！一眼揪出关键 Bug", "代码直接跑通！干净利落", "Bug 清零！工程实战过关"]
            return LessonFeedbackBannerPayload(
                id: "ch-debug-\(result.id)-\(attemptCount)", variant: seed % 3 == 0 ? .classicBurst : .debugCodeFix, isPassed: true,
                badgeLabel: badge, badgeSymbol: "terminal.fill", comboCount: streakCount,
                headline: titles[seed % titles.count], takeaway: takeaway, primaryActionTitle: primaryTitle,
                pandaPose: seed % 2 == 0 ? .celebrating : .debugging
            )
        case .pipelineOrdering, .paramGuardSimulator, .traceStepPredict:
            let chain: [String] = template == .pipelineOrdering ? ["阶段对齐", "顺序校验", "流水线通"]
                : (template == .paramGuardSimulator ? ["阈值校准", "护栏开启", "安全放行"] : ["状态追踪", "分支命中", "输出锁定"])
            let titles = ["漂亮！整条链路丝滑通关", "稳！协议状态机全绿打通", "流程全绿！每一步严丝合缝"]
            return LessonFeedbackBannerPayload(
                id: "ch-flow-\(result.id)-\(attemptCount)", variant: seed % 3 == 0 ? .classicBurst : .protocolFlowCleared, isPassed: true,
                badgeLabel: "流程全绿通关", badgeSymbol: "checkmark.seal.fill", comboCount: streakCount,
                headline: titles[seed % titles.count], takeaway: takeaway, primaryActionTitle: primaryTitle,
                pandaPose: seed % 2 == 0 ? .celebrating : .welcome, stepChainLabels: chain
            )
        }
    }

    private static func compactSentence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 68 else { return trimmed }
        if let idx = trimmed.firstIndex(of: "。") {
            let first = String(trimmed[...idx])
            if first.count >= 12 && first.count <= 78 { return first }
        }
        return String(trimmed.prefix(64)) + "…"
    }

    private static func stableSeed(_ raw: String) -> Int { raw.utf8.reduce(0) { ($0 &+ Int($1)) & 0x7FFF } }
}
