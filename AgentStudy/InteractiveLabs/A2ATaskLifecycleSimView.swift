import SwiftUI

/// Interactive A2A 8-state lifecycle simulator demonstrating Agent Card discovery paths,
/// all 4 terminal states, `terminal-is-final` bounce rejection, and `contextId` continuation.
public struct A2ATaskLifecycleSimView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var machine = A2ATaskMachine()
    @State private var showsAgentCardReference: Bool = false
    @State private var rejectionBannerText: String?
    @State private var bounceOffsetX: CGFloat = 0
    @State private var flashOpacity: Double = 1.0
    @State private var bounceTask: Task<Void, Never>?
    @State private var selectionHapticCount: Int = 0
    @State private var successHapticCount: Int = 0
    @State private var warningHapticCount: Int = 0

    public init() {}

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.a2a.rawValue)

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            agentCardDisclosureCard(accent: palette.accent)
            activeTaskBanner(accent: palette.accent)
            eightStateAtlasCard(accent: palette.accent)
            transitionControlCard(accent: palette.accent)
            wireHistoryCard
        }
        .sensoryFeedback(.selection, trigger: selectionHapticCount)
        .sensoryFeedback(.success, trigger: successHapticCount)
        .sensoryFeedback(.warning, trigger: warningHapticCount)
        .onDisappear { cancelBounceAnimation() }
    }

    private func agentCardDisclosureCard(accent: Color) -> some View {
        let card = machine.agentCard
        let pathBadge = SemanticStatusBadgeView(
            label: card.canonicalDiscoveryPath,
            tone: .verified,
            systemImage: "person.text.rectangle.fill"
        )
        let toggleHint = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Text("v0.2 避坑对照")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Image(systemName: "chevron.down")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(accent)
                .rotationEffect(.degrees(showsAgentCardReference ? 180 : 0))
                .accessibilityHidden(true)
        }

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Button(action: toggleAgentCardReference) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            pathBadge
                            Spacer(minLength: SharedDesignTokens.Space.xs8)
                            toggleHint
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                            pathBadge
                            toggleHint
                        }
                    }
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
                    .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("切换 A2A Agent Card 发现路径新旧对照")

                if showsAgentCardReference {
                    CraftSurfaceCardView(isInset: true) {
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                            Text("现行标准（\(card.protocolVersion)）：GET \(card.canonicalDiscoveryPath)（\(card.signatureScheme)）")
                                .font(SharedTypography.protocolCode)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xxs4) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(SharedTypography.footnote)
                                    .foregroundStyle(SharedDesignTokens.statusWarning)
                                    .accessibilityHidden(true)
                                Text("旧版废弃（v0.1–v0.2）：\(card.legacyV02DiscoveryPath)（直接请求会踩 404 坑）")
                                    .font(SharedTypography.footnote)
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                    }
                }
            }
        }
    }

    private func activeTaskBanner(accent: Color) -> some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { taskIdentityBadges(accent: accent) }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { taskIdentityBadges(accent: accent) }
                }

                Text("当前工单状态：\(machine.state.displayTitle)（\(machine.state.rawValue)）")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                if let rejectionBannerText {
                    CraftSurfaceCardView(isInset: true) {
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                            SemanticStatusBadgeView(label: "terminal-is-final 封棺拦截", tone: .fault, systemImage: "hand.raised.fill")
                            Text(rejectionBannerText)
                                .font(SharedTypography.footnote)
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }
            }
        }
        .offset(x: reduceMotion ? 0 : bounceOffsetX)
        .opacity(reduceMotion ? flashOpacity : 1.0)
    }

    @ViewBuilder
    private func taskIdentityBadges(accent: Color) -> some View {
        SemanticStatusBadgeView(label: machine.state.rawValue, tone: machine.state.tone, systemImage: machine.state.symbolName)
        SemanticStatusBadgeView(label: "taskId: \(machine.taskId)", tone: .accent(accent), systemImage: "number.square.fill")
            .contentTransition(.numericText())
        SemanticStatusBadgeView(label: "contextId: \(machine.contextId)", tone: .neutral, systemImage: "link")
    }

    private func eightStateAtlasCard(accent: Color) -> some View {
        let columns = dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible())]
            : [GridItem(.adaptive(minimum: 136), spacing: SharedDesignTokens.Space.xs8)]

        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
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

    private func transitionControlCard(accent: Color) -> some View {
        let legalEvents = machine.availableEvents()
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text(machine.state.isTerminal ? "已进入终态：亲自试试终态铁律" : "合法流转操作（覆盖全部 4 种终态）")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)

                if machine.state.isTerminal {
                    Button(action: triggerTerminalBounce) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(SharedTypography.subheadline.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.statusFault)
                                .accessibilityHidden(true)
                            Text("强行向原 \(machine.taskId) 追发消息")
                                .font(SharedTypography.subheadline.weight(.semibold))
                                .foregroundStyle(SharedDesignTokens.inkPrimary)
                                .multilineTextAlignment(.center)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background {
                            ZStack {
                                shape.fill(SharedDesignTokens.surfaceCard)
                                shape.fill(SharedDesignTokens.statusFault.opacity(0.08))
                            }
                        }
                        .overlay { shape.strokeBorder(SharedDesignTokens.statusFault, lineWidth: differentiateWithoutColor ? 2 : 1.5) }
                    }
                    .buttonStyle(TactilePressButtonStyle())

                    Button(action: startContinuationTask) {
                        Label("同 contextId 新建续杯 Task", systemImage: "arrow.triangle.branch")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white)
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .padding(.vertical, SharedDesignTokens.Space.xs8)
                            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(SharedDesignTokens.statusVerified) }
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
                                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                                .contentShape(.rect)
                            }
                            .buttonStyle(TactilePressButtonStyle())
                        }
                    }
                }

                Button(action: resetMachine) {
                    Label("重置八态沙盒", systemImage: "arrow.counterclockwise")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .padding(.vertical, SharedDesignTokens.Space.xs8)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { shape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
    }

    private var wireHistoryCard: some View {
        let recent = Array(machine.history.suffix(4).reversed())
        return CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text("最近流转抓包轨迹（contextId / taskId 溯源）")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                if recent.isEmpty {
                    Text("尚未触发流转，点选上方事件推进 task-01 生命周期。")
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
        }
    }

    private func toggleAgentCardReference() {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            showsAgentCardReference.toggle()
        }
    }

    private func applyEvent(_ event: A2ATaskEvent) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            let outcome = machine.apply(event)
            rejectionBannerText = outcome.accepted ? nil : outcome.detail
            if outcome.accepted {
                selectionHapticCount += 1
            } else {
                warningHapticCount += 1
            }
        }
    }

    private func triggerTerminalBounce() {
        let outcome = machine.apply(.sendFollowUpMessage)
        rejectionBannerText = outcome.detail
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
            successHapticCount += 1
        }
    }

    private func resetMachine() {
        cancelBounceAnimation()
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            machine.reset()
            rejectionBannerText = nil
            selectionHapticCount += 1
        }
    }
}
