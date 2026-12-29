import SwiftUI

/// Single-focus production incident drill implementing the 5th challenge archetype
/// with structured `.task(id:)` countdown and an accessible untimed focus toggle.
public struct IncidentReplayLabView: View {
    private let tickets: [IncidentTicket]
    private let initialUntimedMode: Bool
    private let onUntimedModeChanged: (@MainActor (Bool) -> Void)?
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    @State private var selectedTicketID: String
    @State private var selectedOptionID: String?
    @State private var isUntimedMode: Bool
    @State private var remainingSeconds: Int = 30
    @State private var showsLogSnippet: Bool = false
    @State private var showsRootCauseHint: Bool = false
    @State private var hasSubmittedCurrent: Bool = false
    @State private var evaluationResult: PracticeEvaluationResult?

    public init(
        tickets: [IncidentTicket] = IncidentReplayEngine.tickets,
        initialUntimedMode: Bool = false,
        onUntimedModeChanged: (@MainActor (Bool) -> Void)? = nil,
        onDrillPassed: (@MainActor () -> Void)? = nil
    ) {
        self.tickets = tickets
        self.initialUntimedMode = initialUntimedMode
        self.onUntimedModeChanged = onUntimedModeChanged
        self.onDrillPassed = onDrillPassed
        self._selectedTicketID = State(initialValue: tickets.first?.id ?? "")
        self._isUntimedMode = State(initialValue: initialUntimedMode)
    }

    public var body: some View {
        let ticket = activeTicket
        let palette = SharedDesignTokens.spacePalette(for: ticket.pillar.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            exerciseStepperHeader(ticket: ticket, accent: palette.accent)
            logDisclosure(snippet: ticket.monoLogSnippet, accent: palette.accent)
            optionsListSection(ticket: ticket, accent: palette.accent)
            primarySubmitButton
            rootCauseHintDisclosure(ticket: ticket, accent: palette.accent)
        }
        .appSensoryFeedback(.selection, trigger: selectedTicketID)
        .appSensoryFeedback(.selection, trigger: selectedOptionID)
        .onChange(of: initialUntimedMode) { _, newValue in
            if isUntimedMode != newValue { isUntimedMode = newValue }
        }
        .task(id: countdownTaskKey) {
            await runCountdownLoop()
        }
        .sheet(item: $evaluationResult) { result in
            CoachingFeedbackSheetView(
                result: result,
                pillar: ticket.pillar,
                protocolReferenceTitle: "\(ticket.ticketNumber) · \(ticket.title)",
                primaryActionTitle: "下一题",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceTicket() },
                onInspectProtocol: { revealRootCauseHint() }
            )
        }
    }

    private var activeTicketIndex: Int {
        tickets.firstIndex(where: { $0.id == selectedTicketID }) ?? 0
    }

    private var activeTicket: IncidentTicket {
        tickets.first(where: { $0.id == selectedTicketID })
            ?? tickets.first
            ?? IncidentReplayEngine.tickets[0]
    }

    private var countdownTaskKey: String {
        "\(selectedTicketID)-\(isUntimedMode ? "untimed" : "timed")-\(evaluationResult == nil ? "open" : "paused")"
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func exerciseStepperHeader(ticket: IncidentTicket, accent: Color) -> some View {
        let count = max(1, tickets.count)
        let currentNumber = min(activeTicketIndex + 1, count)
        let severityBadge = SemanticStatusBadgeView(
            label: ticket.severityLabel,
            tone: ticket.severityLabel.contains("P0") ? .fault : .warning,
            systemImage: "exclamationmark.triangle.fill"
        )

        let leadingCluster = HStack(spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(label: "题目 \(currentNumber)/\(count)", tone: .accent(accent), systemImage: "wrench.and.screwdriver.fill")
            timerTogglePill(accent: accent)
        }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    leadingCluster
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    stepperControls(count: count)
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    leadingCluster
                    stepperControls(count: count)
                }
            }

            severityBadge

            Text(ticket.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Text(ticket.symptomSummary)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func timerTogglePill(accent: Color) -> some View {
        let timerLabel: String = isUntimedMode
            ? "免计时"
            : (remainingSeconds > 0 ? "\(remainingSeconds)s" : "已超时")
        let timerTone: SemanticStatusTone = isUntimedMode
            ? .verified
            : (remainingSeconds <= 8 ? .warning : .accent(accent))
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return Button(action: toggleUntimedMode) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: isUntimedMode ? "leaf.fill" : "stopwatch.fill")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(timerTone.tintColor)
                    .accessibilityHidden(true)
                Text(timerLabel)
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(SharedDesignTokens.surfaceInset) }
            .overlay {
                shape.strokeBorder(
                    isUntimedMode ? SharedDesignTokens.statusVerified : SharedDesignTokens.borderHairline,
                    lineWidth: isUntimedMode ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isUntimedMode ? "免计时模式已开启，轻点恢复 30 秒倒计时" : "倒计时进行中，轻点切换免计时模式")
    }

    private func stepperControls(count: Int) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Button(action: previousTicket) {
                Image(systemName: "chevron.left")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(count <= 1)
            .accessibilityLabel("上一题")

            Button(action: nextTicket) {
                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(count <= 1)
            .accessibilityLabel("下一题")
        }
    }

    private func logDisclosure(snippet: String, accent: Color) -> some View {
        DisclosureGroup(isExpanded: $showsLogSnippet) {
            Text(snippet)
                .font(SharedTypography.protocolCode)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "terminal.fill").foregroundStyle(accent).accessibilityHidden(true)
                Text("查看日志").foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .font(SharedTypography.subheadline.weight(.semibold))
        }
        .tint(accent)
        .padding(SharedDesignTokens.Space.compact12)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
    }

    private func optionsListSection(ticket: IncidentTicket, accent: Color) -> some View {
        let options = displayedOptions(for: ticket)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("选择最稳妥的修复方案")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            ForEach(options) { option in
                optionRow(option: option, accent: accent)
            }
        }
    }

    private func displayedOptions(for ticket: IncidentTicket) -> [IncidentOption] {
        let seed = LessonExerciseRandomizer.sessionSeed(lessonID: ticket.id, attemptCount: 1)
        return LessonExerciseRandomizer.seededShuffle(ticket.options, seed: seed)
    }

    private func optionRow(option: IncidentOption, accent: Color) -> some View {
        let isSelected = selectedOptionID == option.id
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return Button { selectOption(option.id) } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text(option.label)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(option.detail)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background {
                ZStack {
                    shape.fill(SharedDesignTokens.surfaceCard)
                    if isSelected { shape.fill(accent.opacity(0.08)) }
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? accent : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle(pressedScale: 0.99))
        .accessibilityLabel("\(option.label)，\(option.detail)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func rootCauseHintDisclosure(ticket: IncidentTicket, accent: Color) -> some View {
        DisclosureGroup(isExpanded: $showsRootCauseHint) {
            Text(hasSubmittedCurrent ? ticket.rootCauseNote : guidingHint(for: ticket))
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "lightbulb.fill").foregroundStyle(accent).accessibilityHidden(true)
                Text(hasSubmittedCurrent ? "查看根因解析" : "查看排查提示").foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .font(SharedTypography.subheadline.weight(.semibold))
        }
        .tint(accent)
        .padding(SharedDesignTokens.Space.compact12)
        .background(
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        )
    }

    private func guidingHint(for ticket: IncidentTicket) -> String {
        switch ticket.id {
        case "inc-01-skills-bloat":
            return "先点开「查看日志」定位首字延迟飙升的源头，思考上下文预算应如何分层按需加载；提交后可查看完整根因解析。"
        case "inc-02-voice-barge-in":
            return "对照日志中的语音缓冲、服务端中断帧与历史记录状态，思考实时打断需要同步处理哪几个环节；提交后可查看完整根因解析。"
        case "inc-03-camel-injection":
            return "重点看日志里不可信外部输入如何直达高危工具调用，思考防注入应靠文案提醒还是权限架构隔离；提交后可查看完整根因解析。"
        case "inc-04-deepseek-dsml":
            return "检查 HTTP 400 报错字段与残缺标记出现的阶段，对比推理模型同回合回传规范与工具声明协议；提交后可查看完整根因解析。"
        case "inc-05-langgraph-interrupt":
            return "结合日志里的重放次数与递归计数，思考人工中断恢复时的执行边界以及循环失控的硬约束；提交后可查看完整根因解析。"
        case "inc-06-kvcache-datetime":
            return "观察日志里命中率骤降与系统头内容的变化规律，回想前缀缓存命中依赖什么条件；提交后可查看完整根因解析。"
        case "inc-07-swarm-pingpong":
            return "结合日志中的交接轨迹、跳数与摘要字段，思考去中心化多专员协作必须补齐哪两道保护；提交后可查看完整根因解析。"
        case "inc-08-autopilot-overwrite":
            return "对比日志里宣称的模式与实际文件写入行为，分辨交互式协作与后台自动执行各自应守住的边界；提交后可查看完整根因解析。"
        default:
            return "先展开「查看日志」对照报错指标与异常状态，再逐项评估哪个修复方案能从根因止血；提交后可查看完整根因解析。"
        }
    }

    private var primarySubmitButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isReady = selectedOptionID != nil
        return Button(action: submitDiagnosis) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isReady ? "checkmark.seal.fill" : "hand.tap.fill")
                    .font(SharedTypography.subheadline.weight(.bold))
                    .accessibilityHidden(true)
                Text(isReady ? "提交复盘" : "请先选择一项修复方案")
                    .font(SharedTypography.cardTitle)
            }
            .foregroundStyle(isReady ? onTerracottaForeground : SharedDesignTokens.inkSecondary)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 8)
            .background {
                shape.fill(isReady ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceInset)
            }
            .overlay {
                if !isReady {
                    shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(!isReady)
    }

    @MainActor
    private func runCountdownLoop() async {
        guard !isUntimedMode, evaluationResult == nil else { return }
        while !Task.isCancelled && remainingSeconds > 0 {
            do {
                try await Task.sleep(for: .seconds(1))
            } catch {
                return
            }
            guard !Task.isCancelled, !isUntimedMode, evaluationResult == nil else { return }
            remainingSeconds = max(0, remainingSeconds - 1)
        }
    }

    private func selectTicket(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedTicketID = id
            selectedOptionID = nil
            showsLogSnippet = false
            showsRootCauseHint = false
            hasSubmittedCurrent = false
            remainingSeconds = 30
        }
    }

    private func previousTicket() {
        guard tickets.count > 1 else { return }
        let prev = (activeTicketIndex - 1 + tickets.count) % tickets.count
        selectTicket(tickets[prev].id)
    }

    private func nextTicket() {
        guard tickets.count > 1 else { return }
        let next = (activeTicketIndex + 1) % tickets.count
        selectTicket(tickets[next].id)
    }

    private func selectOption(_ id: String) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            selectedOptionID = id
        }
    }

    private func toggleUntimedMode() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            isUntimedMode.toggle()
            if !isUntimedMode && remainingSeconds == 0 {
                remainingSeconds = 30
            }
        }
        onUntimedModeChanged?(isUntimedMode)
    }

    private func submitDiagnosis() {
        hasSubmittedCurrent = true
        let result = IncidentReplayEngine.evaluate(
            ticket: activeTicket,
            selectedOptionID: selectedOptionID ?? ""
        )
        evaluationResult = result
        if result.isPassed {
            onDrillPassed?()
        }
    }

    private func handleRetry() {
        evaluationResult = nil
        if !isUntimedMode && remainingSeconds == 0 {
            remainingSeconds = 30
        }
    }

    private func revealRootCauseHint() {
        evaluationResult = nil
        hasSubmittedCurrent = true
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            showsRootCauseHint = true
        }
    }

    private func advanceTicket() {
        evaluationResult = nil
        guard tickets.count > 1 else {
            selectedOptionID = nil
            showsRootCauseHint = false
            hasSubmittedCurrent = false
            remainingSeconds = 30
            return
        }
        nextTicket()
    }
}
