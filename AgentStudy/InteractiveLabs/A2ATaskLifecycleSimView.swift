import SwiftUI

/// Interactive A2A 8-state lifecycle simulator demonstrating Agent Card discovery paths,
/// all 4 terminal states, `terminal-is-final` protection, and `contextId` continuation.
public struct A2ATaskLifecycleSimView: View {
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var machine = A2ATaskMachine()
    @State private var showsAgentCardReference: Bool = false
    @State private var showsWireHistory: Bool = false
    @State private var rejectionBannerText: String?
    @State private var bounceOffsetX: CGFloat = 0
    @State private var flashOpacity: Double = 1.0
    @State private var bounceTask: Task<Void, Never>?
    @State private var selectionHapticCount: Int = 0
    @State private var successHapticCount: Int = 0
    @State private var warningHapticCount: Int = 0
    @State private var hasVerifiedTerminalGuard: Bool = false
    @State private var hasStartedFollowUpTask: Bool = false
    @State private var hasReportedPass: Bool = false

    public init(onDrillPassed: (@MainActor () -> Void)? = nil) {
        self.onDrillPassed = onDrillPassed
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.planningMultiAgent.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            activeTaskBanner(accent: palette.accent)
            transitionControlSection(accent: palette.accent)
            eightStateAtlasSection(accent: palette.accent)
            wireHistoryDisclosure(accent: palette.accent)
            agentCardDisclosure(accent: palette.accent)
        }
        .appSensoryFeedback(.selection, trigger: selectionHapticCount)
        .appSensoryFeedback(.success, trigger: successHapticCount)
        .appSensoryFeedback(.warning, trigger: warningHapticCount)
        .onDisappear { cancelBounceAnimation() }
    }

    private func activeTaskBanner(accent: Color) -> some View {
        let missionDone = hasVerifiedTerminalGuard && hasStartedFollowUpTask
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { taskIdentityBadges(accent: accent) }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { taskIdentityBadges(accent: accent) }
                }

                Text("当前任务状态：\(machine.state.displayTitle)（\(machine.state.rawValue)）")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { missionProgressBadges(missionDone: missionDone) }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) { missionProgressBadges(missionDone: missionDone) }
                }

                if let rejectionBannerText {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        SemanticStatusBadgeView(label: "终态保护（terminal-is-final）", tone: .fault, systemImage: "hand.raised.fill")
                        Text(rejectionBannerText)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(SharedDesignTokens.Space.compact12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.statusFault.opacity(0.08))
                    )
                }
            }
        }
        .offset(x: reduceMotion ? 0 : bounceOffsetX)
        .opacity(reduceMotion ? flashOpacity : 1.0)
    }

    @ViewBuilder
    private func missionProgressBadges(missionDone: Bool) -> some View {
        if missionDone {
            SemanticStatusBadgeView(label: "演练通关 · 已掌握终态与续建", tone: .verified, systemImage: "checkmark.seal.fill")
        } else {
            SemanticStatusBadgeView(
                label: hasVerifiedTerminalGuard ? "1. 已验证终态保护" : "1. 触发一次终态保护",
                tone: hasVerifiedTerminalGuard ? .verified : .neutral,
                systemImage: hasVerifiedTerminalGuard ? "checkmark.circle.fill" : "circle"
            )
            SemanticStatusBadgeView(
                label: hasStartedFollowUpTask ? "2. 已同上下文续建" : "2. 同 contextId 续建",
                tone: hasStartedFollowUpTask ? .verified : .neutral,
                systemImage: hasStartedFollowUpTask ? "checkmark.circle.fill" : "circle"
            )
        }
    }

    @ViewBuilder
    private func taskIdentityBadges(accent: Color) -> some View {
        SemanticStatusBadgeView(label: machine.state.rawValue, tone: machine.state.tone, systemImage: machine.state.symbolName)
        SemanticStatusBadgeView(label: "taskId: \(machine.taskId)", tone: .accent(accent), systemImage: "number.square.fill")
            .contentTransition(.numericText())
        SemanticStatusBadgeView(label: "contextId: \(machine.contextId)", tone: .neutral, systemImage: "link")
    }

    private func eightStateAtlasSection(accent: Color) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 136), spacing: SharedDesignTokens.Space.xs8)]

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            ForEach(A2ATaskStateGroup.allCases) { group in
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    Text(group.title)
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)

                    LazyVGrid(columns: columns, alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(group.states) { state in
                            stateChip(state, accent: accent)
                        }
                    }
                }
            }
        }
    }

    private func stateChip(_ state: A2ATaskState, accent: Color) -> some View {
        let isCurrent = machine.state == state
        let tint = state.tone == .neutral ? accent : state.tone.tintColor
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: state.symbolName)
                .font(SharedTypography.footnote)
                .foregroundStyle(isCurrent ? tint : SharedDesignTokens.inkSecondary)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(state.rawValue)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(state.displayTitle)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                if isCurrent { shape.fill(tint.opacity(differentiateWithoutColor ? 0.10 : 0.08)) }
            }
        }
        .overlay {
            shape.strokeBorder(
                isCurrent ? tint : SharedDesignTokens.borderHairline,
                lineWidth: isCurrent ? (differentiateWithoutColor ? 2.5 : 2) : 1
            )
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(state.displayTitle)，状态码 \(state.rawValue)\(isCurrent ? "，当前所处状态" : "")")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private func transitionControlSection(accent: Color) -> some View {
        let legalEvents = machine.availableEvents()
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Text(machine.state.isTerminal ? "任务已进入终态，可验证终态保护" : "触发状态事件推进任务")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Button(action: resetMachine) {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: "arrow.counterclockwise")
                            .accessibilityHidden(true)
                        Text("重置")
                    }
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .padding(.horizontal, SharedDesignTokens.Space.xs8)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }

            if machine.state.isTerminal {
                Button(action: triggerTerminalBounce) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.statusFault)
                            .accessibilityHidden(true)
                        Text("尝试向已结束的 \(machine.taskId) 追加消息")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .padding(.vertical, SharedDesignTokens.Space.xs8)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 4)
                    .background {
                        ZStack {
                            shape.fill(SharedDesignTokens.surfaceCard)
                            shape.fill(SharedDesignTokens.statusFault.opacity(0.08))
                        }
                    }
                    .overlay { shape.strokeBorder(SharedDesignTokens.statusFault, lineWidth: differentiateWithoutColor ? 2 : 1.5) }
                    .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())

                Button(action: startContinuationTask) {
                    Label("同 contextId 新建后续任务", systemImage: "arrow.triangle.branch")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 8)
                        .background { shape.fill(SharedDesignTokens.statusVerified) }
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            } else {
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(legalEvents) { event in
                        Button {
                            applyEvent(event)
                        } label: {
                            HStack(spacing: SharedDesignTokens.Space.xs8) {
                                Image(systemName: event.symbolName)
                                    .font(SharedTypography.subheadline)
                                    .foregroundStyle(accent)
                                    .accessibilityHidden(true)
                                Text(event.displayTitle)
                                    .font(SharedTypography.subheadline.weight(.semibold))
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                                Spacer(minLength: SharedDesignTokens.Space.xs8)
                            }
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .padding(.vertical, SharedDesignTokens.Space.xs8)
                            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(SharedDesignTokens.surfaceCard) }
                            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                            .contentShape(.rect)
                        }
                        .buttonStyle(TactilePressButtonStyle())
                    }
                }
            }
        }
    }

    private func wireHistoryDisclosure(accent: Color) -> some View {
        let recent = Array(machine.history.suffix(6).reversed())
        return DisclosureGroup(isExpanded: $showsWireHistory) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                if recent.isEmpty {
                    Text("暂无流转记录，点选上方事件推进 task-01 状态。")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                } else {
                    ForEach(recent) { item in
                        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xxs4) {
                            Image(systemName: item.accepted ? "checkmark.circle.fill" : "xmark.octagon.fill")
                                .font(SharedTypography.footnote)
                                .foregroundStyle(item.accepted ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault)
                                .accessibilityHidden(true)
                            Text("[\(item.taskId) · \(item.contextId)] \(item.headline)")
                                .font(SharedTypography.protocolCode)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
            .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "doc.text.magnifyingglass")
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text("查看日志（\(machine.history.count)）")
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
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

    private func agentCardDisclosure(accent: Color) -> some View {
        let card = machine.agentCard
        return DisclosureGroup(isExpanded: $showsAgentCardReference) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("现行标准（\(card.protocolVersion)）：GET \(card.canonicalDiscoveryPath)（\(card.signatureScheme)）")
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text("旧版路径（v0.1–v0.2）：\(card.legacyV02DiscoveryPath)（已废弃，直接请求会返回 404）")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.top, SharedDesignTokens.Space.xs8)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text("查看提示：Agent Card 发现路径")
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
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

    private func applyEvent(_ event: A2ATaskEvent) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            let outcome = machine.apply(event)
            rejectionBannerText = outcome.accepted ? nil : outcome.detail
            if outcome.accepted {
                selectionHapticCount += 1
                SoundEffectEngine.shared.play(.buttonTap)
            } else {
                warningHapticCount += 1
                SoundEffectEngine.shared.play(.answerGentleMiss)
            }
        }
    }

    private func triggerTerminalBounce() {
        let outcome = machine.apply(.sendFollowUpMessage)
        rejectionBannerText = outcome.detail
        hasVerifiedTerminalGuard = true
        let completedMission = checkMissionCompletion()
        if !completedMission { SoundEffectEngine.shared.play(.answerGentleMiss) }
        warningHapticCount += 1

        cancelBounceAnimation()
        let isReduced = reduceMotion
        bounceTask = Task { @MainActor in
            if isReduced {
                withAnimation(.easeInOut(duration: 0.14)) { flashOpacity = 0.52 }
                try? await Task.sleep(for: .milliseconds(140))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.16)) { flashOpacity = 1.0 }
            } else {
                withAnimation(.spring(response: 0.11, dampingFraction: 0.32)) { bounceOffsetX = -10 }
                try? await Task.sleep(for: .milliseconds(90))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.13, dampingFraction: 0.36)) { bounceOffsetX = 8 }
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                withAnimation(.spring(response: 0.22, dampingFraction: 0.72)) { bounceOffsetX = 0 }
            }
        }
    }

    private func cancelBounceAnimation() {
        bounceTask?.cancel()
        bounceTask = nil
        bounceOffsetX = 0
        flashOpacity = 1.0
    }

    private func startContinuationTask() {
        cancelBounceAnimation()
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            _ = machine.startFollowUpTask()
            rejectionBannerText = nil
            hasStartedFollowUpTask = true
            let completedMission = checkMissionCompletion()
            if !completedMission { SoundEffectEngine.shared.play(.answerCorrect) }
            successHapticCount += 1
        }
    }

    @discardableResult
    private func checkMissionCompletion() -> Bool {
        guard hasVerifiedTerminalGuard, hasStartedFollowUpTask, !hasReportedPass else { return false }
        hasReportedPass = true
        SoundEffectEngine.shared.play(.lessonComplete)
        onDrillPassed?()
        return true
    }

    private func resetMachine() {
        cancelBounceAnimation()
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            machine.reset()
            rejectionBannerText = nil
            selectionHapticCount += 1
            SoundEffectEngine.shared.play(.buttonTap)
        }
    }
}
