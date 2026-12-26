import SwiftUI

/// Single-visual-focus 30-second production incident replay desk implementing the
/// 5th challenge archetype with structured `.task(id:)` countdown and an accessible
/// untimed focus toggle (`关闭倒计时压力`).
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
    @State private var showsRootCauseHint: Bool = false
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
            ticketStrip(activeTicket: ticket, accent: palette.accent)

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    timerControlRow(accent: palette.accent)
                    ticketDetailSection(ticket: ticket)
                    optionsListSection(ticket: ticket, accent: palette.accent)

                    if showsRootCauseHint {
                        rootCauseHintBanner(note: ticket.rootCauseNote, accent: palette.accent)
                    }

                    primarySubmitButton
                }
            }
        }
        .sensoryFeedback(.selection, trigger: selectedTicketID)
        .sensoryFeedback(.selection, trigger: selectedOptionID)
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
                primaryActionTitle: "切入下一张故障工单",
                onRetry: { handleRetry() },
                onPrimaryAction: { advanceTicket() },
                onInspectProtocol: { revealRootCauseHint() }
            )
        }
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

    private func ticketStrip(activeTicket: IncidentTicket, accent: Color) -> some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(tickets) { ticket in
                    let isSelected = ticket.id == activeTicket.id
                    let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    Button { selectTicket(ticket.id) } label: {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Text(ticket.ticketNumber)
                                .font(SharedTypography.protocolBadge)
                                .monospacedDigit()
                                .foregroundStyle(isSelected ? accent : SharedDesignTokens.inkSecondary)
                            Text(ticket.title)
                                .font(SharedTypography.subheadline.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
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
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .accessibilityLabel("切换故障工单 \(ticket.ticketNumber)：\(ticket.title)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func timerControlRow(accent: Color) -> some View {
        let timerLabel: String = isUntimedMode
            ? "免计时专注"
            : (remainingSeconds > 0 ? "演练倒计时 \(remainingSeconds)s" : "已超时 · 可继续安心作答")
        let timerTone: SemanticStatusTone = isUntimedMode
            ? .verified
            : (remainingSeconds <= 8 ? .warning : .accent(accent))

        let timerBadge = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: isUntimedMode ? "leaf.fill" : "stopwatch.fill")
                .font(SharedTypography.footnote)
                .foregroundStyle(timerTone.tintColor)
                .accessibilityHidden(true)
            Text(timerLabel)
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .foregroundStyle(SharedDesignTokens.inkPrimary)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                .fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                .strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
        }
        .accessibilityElement(children: .combine)

        let toggleShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let untimedToggleButton = Button(action: toggleUntimedMode) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isUntimedMode ? "checkmark.circle.fill" : "pause.circle")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(isUntimedMode ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                    .accessibilityHidden(true)
                Text(isUntimedMode ? "已关闭倒计时压力" : "关闭倒计时压力")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { toggleShape.fill(SharedDesignTokens.surfaceInset) }
            .overlay {
                toggleShape.strokeBorder(
                    isUntimedMode ? SharedDesignTokens.statusVerified : SharedDesignTokens.borderHairline,
                    lineWidth: isUntimedMode ? (differentiateWithoutColor ? 2 : 1.5) : 1
                )
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(isUntimedMode ? "免计时开关已开启，轻点恢复 30 秒倒计时" : "关闭倒计时压力，切换为免计时专注模式")

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                timerBadge
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                untimedToggleButton
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                timerBadge
                untimedToggleButton
            }
        }
    }

    private func ticketDetailSection(ticket: IncidentTicket) -> some View {
        let numberBadge = SemanticStatusBadgeView(
            label: "工单 \(ticket.ticketNumber)",
            tone: .neutral,
            systemImage: "wrench.and.screwdriver.fill"
        )
        let severityBadge = SemanticStatusBadgeView(
            label: ticket.severityLabel,
            tone: ticket.severityLabel.contains("P0") ? .fault : .warning,
            systemImage: "exclamationmark.triangle.fill"
        )

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) { numberBadge; severityBadge }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { numberBadge; severityBadge }
            }
            Text(ticket.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(ticket.symptomSummary)
                .font(SharedTypography.body)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            CraftSurfaceCardView(isInset: true) {
                Text(ticket.monoLogSnippet)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func optionsListSection(ticket: IncidentTicket, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("选出最稳妥的根因止血方案")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            ForEach(ticket.options) { option in
                optionRow(option: option, accent: accent)
            }
        }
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

    private func rootCauseHintBanner(note: String, accent: Color) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "根因对照笔记", tone: .accent(accent), systemImage: "doc.text.magnifyingglass")
                Text(note)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var primarySubmitButton: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: submitDiagnosis) {
            Label("提交排障方案", systemImage: "checkmark.shield.fill")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(onTerracottaForeground)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.accentTerracotta) }
        }
        .buttonStyle(TactilePressButtonStyle())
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
            showsRootCauseHint = false
            remainingSeconds = 30
        }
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
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            showsRootCauseHint = true
        }
    }

    private func advanceTicket() {
        evaluationResult = nil
        guard tickets.count > 1,
              let index = tickets.firstIndex(where: { $0.id == selectedTicketID }) else {
            selectedOptionID = nil
            remainingSeconds = 30
            return
        }
        selectTicket(tickets[(index + 1) % tickets.count].id)
    }
}
