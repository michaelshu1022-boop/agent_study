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
                selectedIDs: selectedItemIDs, accentColor: palette.accent, isLocked: isPassed,
                onToggleOption: onSelectItem
            )
        case .paramGuardSimulator:
            if let paramPayload = challenge.exercisePayload?.paramSim {
                ParamGuardSimulatorView(
                    challenge: challenge, payload: paramPayload, sliderValues: simSliderValues,
                    enabledToggles: simEnabledToggles, accentColor: palette.accent, isLocked: isPassed,
                    onUpdateSlider: onUpdateSimSlider, onToggleGuard: onToggleSimGuard
                )
            } else { parsonsFallbackView(items: displayItems) }
        case .pipelineOrdering:
            PipelineOrderingView(
                challenge: challenge, orderedItems: displayItems, selectedIDs: selectedItemIDs,
                accentColor: palette.accent, isLocked: isPassed, onToggleStage: onSelectItem
            )
        }
    }

    private func parsonsFallbackView(items: [ChallengeItem]) -> some View {
        ParsonsCodeBuilderView(
            challenge: challenge, orderedItems: items, selectedIDs: selectedItemIDs,
            accentColor: palette.accent, isLocked: isPassed, onToggleItem: onSelectItem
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

/// Rising full-width Duolingo-style bottom celebration/feedback banner with breakout 3D panda.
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
        let bannerShape = UnevenRoundedRectangle(
            topLeadingRadius: 24, bottomLeadingRadius: 0,
            bottomTrailingRadius: 0, topTrailingRadius: 24, style: .continuous
        )
        let isA11y = dynamicTypeSize.isAccessibilitySize
        let pandaSize: CGFloat = isA11y ? 56 : 88
        let pandaRiseOffset: CGFloat = isA11y ? -22 : -42
        let headerReserveTrailing: CGFloat = isA11y ? 64 : 96

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: 6) {
                badgeRow(palette: palette)
                Text(payload.headline)
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.trailing, headerReserveTrailing)

            if payload.variant == .protocolFlowCleared && !payload.stepChainLabels.isEmpty {
                stepChainStrip(palette: palette)
            }
            bodyContent(palette: palette)
            actionButtonsRow(palette: palette)
        }
        .padding(.horizontal, SharedDesignTokens.Space.sm16)
        .padding(.top, SharedDesignTokens.Space.sm16)
        .padding(.bottom, SharedDesignTokens.Space.compact12)
        .frame(maxWidth: 720, alignment: .leading)
        .frame(maxWidth: .infinity)
        .overlay(alignment: .topTrailing) {
            ZStack {
                if payload.isPassed {
                    CelebrationSparkleBurstView(primary: palette.sparklePrimary, secondary: palette.sparkleSecondary, triggerID: payload.id)
                }
                PandaMascotView(pose: payload.pandaPose, size: pandaSize, animated: true, showHalo: !payload.isPassed)
            }
            .padding(.trailing, SharedDesignTokens.Space.sm16)
            .offset(y: pandaRiseOffset)
            .accessibilityHidden(true)
        }
        .background(alignment: .top) {
            bannerShape
                .fill(LinearGradient(colors: [palette.bgTop, palette.bgBottom], startPoint: .top, endPoint: .bottom))
                .overlay(alignment: .top) {
                    bannerShape.strokeBorder(palette.edgeAccent.opacity(colorScheme == .dark ? 0.65 : 0.45), lineWidth: 1.5)
                }
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.45 : 0.14), radius: 18, x: 0, y: -4)
                .ignoresSafeArea(edges: .bottom)
        }
        .task(id: payload.id) { await runEntranceFlourishes() }
    }

    private func badgeRow(palette: CelebrationBannerPalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: 6) {
            HStack(spacing: 5) {
                if payload.variant == .debugCodeFix {
                    Circle().fill(palette.edgeAccent).frame(width: 7, height: 7)
                } else {
                    Image(systemName: payload.badgeSymbol).font(.system(.caption, design: .rounded).weight(.bold))
                }
                Text(payload.badgeLabel)
                    .font(payload.variant == .debugCodeFix ? SharedTypography.protocolBadge : Font.system(.caption, design: .rounded).weight(.bold))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.badgeFg)
            .padding(.horizontal, 9).padding(.vertical, 4)
            .background { shape.fill(palette.badgeBg) }
            .scaleEffect(badgePopped || reduceMotion ? 1.0 : 0.82)

            if payload.isPassed && payload.comboCount >= 2 && payload.variant != .comboStreak {
                HStack(spacing: 3) {
                    Image(systemName: "flame.fill").font(.system(.caption2, design: .rounded).weight(.bold))
                    Text("连对 ×\(payload.comboCount)").font(.system(.caption2, design: .rounded).weight(.bold)).monospacedDigit()
                }
                .foregroundStyle(colorScheme == .dark ? Color(red: 1.0, green: 0.85, blue: 0.45) : Color(red: 0.55, green: 0.30, blue: 0.0))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background { shape.fill(Color(red: 0.96, green: 0.72, blue: 0.0).opacity(colorScheme == .dark ? 0.22 : 0.20)) }
            }
        }
    }

    private func stepChainStrip(palette: CelebrationBannerPalette) -> some View {
        HStack(spacing: 6) {
            ForEach(Array(payload.stepChainLabels.enumerated()), id: \.offset) { idx, label in
                let lit = reduceMotion || idx < revealedStepCount
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .foregroundStyle(lit ? palette.edgeAccent : palette.body.opacity(0.3))
                        .scaleEffect(lit ? 1.0 : 0.6)
                    Text(label).font(.system(.caption, design: .rounded).weight(.semibold)).foregroundStyle(palette.body).lineLimit(1)
                }
                if idx + 1 < payload.stepChainLabels.count {
                    Image(systemName: "chevron.right").font(.system(.caption2, design: .rounded).weight(.bold)).foregroundStyle(palette.edgeAccent.opacity(0.55))
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func bodyContent(palette: CelebrationBannerPalette) -> some View {
        if payload.variant == .gentleWrongAnswer, let whyWrong = payload.whyWrong, !whyWrong.isEmpty {
            let boxShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
            VStack(alignment: .leading, spacing: 6) {
                contrastRow(dotColor: palette.edgeAccent, label: "偏差点", text: whyWrong, textColor: palette.body)
                contrastRow(dotColor: SharedDesignTokens.statusVerified, label: "核心直觉", text: payload.takeaway, textColor: palette.body)
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background { boxShape.fill(SharedDesignTokens.surfaceCard.opacity(colorScheme == .dark ? 0.65 : 0.78)) }
            if let note = payload.footerNote, !note.isEmpty {
                Text(note).font(SharedTypography.footnote).foregroundStyle(palette.body.opacity(0.85)).fixedSize(horizontal: false, vertical: true)
            }
        } else if !payload.takeaway.isEmpty {
            Text(payload.takeaway).font(SharedTypography.subheadline.weight(.medium)).foregroundStyle(palette.body)
                .lineSpacing(3).lineLimit(3).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func contrastRow(dotColor: Color, label: String, text: String, textColor: Color) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Circle().fill(dotColor).frame(width: 7, height: 7).padding(.top, 6).accessibilityHidden(true)
            (Text("\(label)：").font(SharedTypography.footnote.weight(.bold)) + Text(text).font(SharedTypography.footnote))
                .foregroundStyle(textColor).lineSpacing(3).lineLimit(2).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func actionButtonsRow(palette: CelebrationBannerPalette) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xs8) {
            if let secondaryTitle = payload.secondaryActionTitle, onSecondaryAction != nil {
                Button(action: handleSecondaryTap) {
                    HStack(spacing: 4) {
                        if let sym = payload.secondaryActionSymbol {
                            Image(systemName: sym).font(.system(.subheadline, design: .rounded).weight(.bold))
                        }
                        Text(secondaryTitle).font(.system(.subheadline, design: .rounded).weight(.bold)).lineLimit(1)
                    }
                    .foregroundStyle(palette.headline).padding(.horizontal, 14).frame(minHeight: 48)
                    .background { RoundedRectangle(cornerRadius: 14, style: .continuous).fill(palette.badgeBg) }
                }
                .buttonStyle(TactilePressButtonStyle())
            }
            Button(action: handlePrimaryTap) {
                Text(payload.primaryActionTitle).font(.system(.headline, design: .rounded).weight(.bold))
                    .foregroundStyle(palette.buttonFg).frame(maxWidth: .infinity, minHeight: 48)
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

/// Deterministic factory selecting among the 5 Duolingo celebration variants based on archetype, combo, and step.
internal enum LessonCelebrationBannerFactory: Sendable {
    static func makeQuickCheckBanner(
        lesson: MicroLesson, selectedIndex: Int, isCorrect: Bool, streakCount: Int, attemptCount: Int
    ) -> LessonFeedbackBannerPayload {
        let seed = stableSeed(lesson.id) + attemptCount
        let summaryLine = compactSentence(lesson.quickCheck.explanation)
        let letters = ["A", "B", "C", "D", "E", "F"]
        let correctLetter = letters.indices.contains(lesson.quickCheck.correctIndex) ? letters[lesson.quickCheck.correctIndex] : "正确项"

        if !isCorrect {
            let titles = ["差一点！先看清这个坑", "没关系，这个直觉很值得记", "先别急，把关键区分装进口袋"]
            return LessonFeedbackBannerPayload(
                id: "qc-miss-\(lesson.id)-\(selectedIndex)-\(attemptCount)", variant: .gentleWrongAnswer, isPassed: false,
                badgeLabel: "先记下这个直觉", badgeSymbol: "lightbulb.fill", headline: titles[seed % titles.count],
                takeaway: summaryLine, whyWrong: "本题正确选项为 \(correctLetter)，刚选的思路容易落入直觉误区。",
                footerNote: "已悄悄记入本课末尾「错题回炉」，点「继续」就能顺畅往前走。",
                primaryActionTitle: "继续", secondaryActionTitle: "重选", secondaryActionSymbol: "arrow.counterclockwise", pandaPose: .encouraging
            )
        }
        let isRecovery = attemptCount > 1
        if isRecovery || streakCount >= 2 {
            let titles = isRecovery ? ["漂亮翻盘！瞬间锁定正解", "手感回来了！直觉稳准狠"] : ["手热发烫！节奏稳稳拿捏", "连胜起飞！核心概念已入脑"]
            return LessonFeedbackBannerPayload(
                id: "qc-combo-\(lesson.id)-\(attemptCount)", variant: .comboStreak, isPassed: true,
                badgeLabel: isRecovery ? "逆风翻盘" : "连对 ×\(streakCount)", badgeSymbol: isRecovery ? "bolt.fill" : "flame.fill",
                comboCount: streakCount, isRecovery: isRecovery, headline: titles[seed % titles.count],
                takeaway: summaryLine, primaryActionTitle: "继续", pandaPose: .celebrating
            )
        }
        let classicTitles = ["漂亮！一眼揪出关键点", "太稳了！核心直觉秒懂", "精准命中！继续保持节奏"]
        return LessonFeedbackBannerPayload(
            id: "qc-pass-\(lesson.id)-\(attemptCount)", variant: .classicBurst, isPassed: true,
            badgeLabel: "回答正确", badgeSymbol: "checkmark.circle.fill", comboCount: streakCount,
            headline: classicTitles[seed % classicTitles.count], takeaway: summaryLine, primaryActionTitle: "继续", pandaPose: .celebrating
        )
    }

    static func makeChallengeBanner(
        lesson: MicroLesson, result: AttemptEvaluationResult, streakCount: Int, attemptCount: Int,
        hasPendingMissedReview: Bool, formattedCardNumber: String
    ) -> LessonFeedbackBannerPayload {
        let seed = stableSeed(lesson.id) + attemptCount
        let template = lesson.challenge.resolvedTemplate
        let primaryTitle = result.isPassed ? (hasPendingMissedReview ? "继续 · 错题回炉" : "继续 · 知识卡 \(formattedCardNumber)") : "继续"
        if !result.isPassed {
            return LessonFeedbackBannerPayload(
                id: "ch-miss-\(result.id)-\(attemptCount)", variant: .gentleWrongAnswer, isPassed: false,
                badgeLabel: "直觉排雷 · \(result.matchedCount)/\(max(1, result.expectedCount))", badgeSymbol: "lightbulb.fill",
                headline: "差一点就跑通！先记住这两个点", takeaway: compactSentence(result.coaching.mantra),
                whyWrong: compactSentence(result.coaching.whatHit), footerNote: "已记入本课末尾「错题回炉」，点「继续」即可顺畅往前走。",
                primaryActionTitle: primaryTitle, secondaryActionTitle: "协议", secondaryActionSymbol: "doc.text.magnifyingglass", pandaPose: .encouraging
            )
        }
        let takeaway = compactSentence(result.coaching.mantra.isEmpty ? result.summary : result.coaching.mantra)
        let isRecovery = attemptCount > 1
        if isRecovery || streakCount >= 3 || (streakCount >= 2 && seed % 3 == 0) {
            let titles = isRecovery ? ["绝地翻盘！排障手感拉满", "一击改对！关键链路跑通"] : ["连对 ×\(streakCount)！工程直觉拉满", "势不可挡！连胜拿下本节实战"]
            return LessonFeedbackBannerPayload(
                id: "ch-combo-\(result.id)-\(attemptCount)", variant: .comboStreak, isPassed: true,
                badgeLabel: isRecovery ? "逆风翻盘" : "连对 ×\(streakCount)", badgeSymbol: isRecovery ? "bolt.fill" : "flame.fill",
                comboCount: streakCount, isRecovery: isRecovery, headline: titles[seed % titles.count], takeaway: takeaway,
                primaryActionTitle: primaryTitle, secondaryActionTitle: "协议", secondaryActionSymbol: "doc.text.magnifyingglass", pandaPose: .celebrating
            )
        }
        switch template {
        case .debugLineHunt, .inlineCodeBlank, .parsonsCodeBuilder:
            let badge: String = template == .debugLineHunt ? "Bug 已击毙" : (template == .inlineCodeBlank ? "代码跑通 · 0 Error" : "积木就位 · PASS")
            let titles = ["排雷干净利落！代码直接跑通", "漂亮！关键代码一眼拿捏", "Bug 清零！工程实战过关"]
            return LessonFeedbackBannerPayload(
                id: "ch-debug-\(result.id)-\(attemptCount)", variant: .debugCodeFix, isPassed: true,
                badgeLabel: badge, badgeSymbol: "terminal.fill", comboCount: streakCount,
                headline: titles[seed % titles.count], takeaway: takeaway, primaryActionTitle: primaryTitle,
                secondaryActionTitle: "协议", secondaryActionSymbol: "doc.text.magnifyingglass", pandaPose: seed % 2 == 0 ? .debugging : .celebrating
            )
        case .pipelineOrdering, .paramGuardSimulator, .traceStepPredict:
            let chain: [String] = template == .pipelineOrdering ? ["阶段对齐", "顺序校验", "流水线通"]
                : (template == .paramGuardSimulator ? ["阈值校准", "护栏开启", "安全放行"] : ["状态追踪", "分支命中", "输出锁定"])
            let titles = ["漂亮！整条链路丝滑通关", "稳！协议状态机全绿打通", "流程全绿！每一步都严丝合缝"]
            return LessonFeedbackBannerPayload(
                id: "ch-flow-\(result.id)-\(attemptCount)", variant: .protocolFlowCleared, isPassed: true,
                badgeLabel: "流程全绿通关", badgeSymbol: "checkmark.seal.fill", comboCount: streakCount,
                headline: titles[seed % titles.count], takeaway: takeaway, primaryActionTitle: primaryTitle,
                secondaryActionTitle: "协议", secondaryActionSymbol: "doc.text.magnifyingglass",
                pandaPose: seed % 2 == 0 ? .welcome : .celebrating, stepChainLabels: chain
            )
        }
    }

    private static func compactSentence(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > 72 else { return trimmed }
        if let idx = trimmed.firstIndex(of: "。") {
            let first = String(trimmed[...idx])
            if first.count >= 14 && first.count <= 84 { return first }
        }
        return String(trimmed.prefix(70)) + "…"
    }

    private static func stableSeed(_ raw: String) -> Int { raw.utf8.reduce(0) { ($0 &+ Int($1)) & 0x7FFF } }
}
