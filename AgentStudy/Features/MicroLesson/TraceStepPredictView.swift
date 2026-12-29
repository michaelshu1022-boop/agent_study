import SwiftUI

/// Template 4 (Brilliant-style): Interactive step-through runtime trace inspector
/// paired with tactile runtime outcome prediction cards.
public struct TraceStepPredictView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @State private var activeStepIndex: Int = 0

    private let challenge: LessonChallenge
    private let payload: TracePredictPayload
    private let options: [ChallengeItem]
    private let selectedIDs: [String]
    private let accentColor: Color
    private let solidFillColor: Color
    private let isLocked: Bool
    private let onToggleOption: @MainActor (String) -> Void

    private static let darkSurface = Color(red: 20.0 / 255.0, green: 25.0 / 255.0, blue: 35.0 / 255.0)
    private static let darkHeader = Color(red: 28.0 / 255.0, green: 35.0 / 255.0, blue: 49.0 / 255.0)
    private static let darkInkPrimary = Color(red: 241.0 / 255.0, green: 245.0 / 255.0, blue: 249.0 / 255.0)
    private static let darkInkSecondary = Color(red: 148.0 / 255.0, green: 163.0 / 255.0, blue: 184.0 / 255.0)

    public init(
        challenge: LessonChallenge,
        payload: TracePredictPayload,
        options: [ChallengeItem],
        selectedIDs: [String],
        accentColor: Color,
        solidFillColor: Color = SharedDesignTokens.solidButtonFace(for: ""),
        isLocked: Bool,
        onToggleOption: @escaping @MainActor (String) -> Void
    ) {
        self.challenge = challenge
        self.payload = payload
        self.options = options
        self.selectedIDs = selectedIDs
        self.accentColor = accentColor
        self.solidFillColor = solidFillColor
        self.isLocked = isLocked
        self.onToggleOption = onToggleOption
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            headerSection
            stepTimelineBar
            stateInspectorCard
            predictionSection
        }
        .onChange(of: payload.headerTitle) { _, _ in activeStepIndex = 0 }
        .appSensoryFeedback(.selection, trigger: activeStepIndex)
        .appSensoryFeedback(.selection, trigger: selectedIDs)
    }

    private var frames: [TraceStepFrame] { payload.frames }
    private var clampedStepIndex: Int { frames.isEmpty ? 0 : min(max(activeStepIndex, 0), frames.count - 1) }
    private var activeFrame: TraceStepFrame? { frames.isEmpty ? nil : frames[clampedStepIndex] }
    private var isOnFinalFrame: Bool { frames.isEmpty || clampedStepIndex >= frames.count - 1 }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: payload.headerTitle.isEmpty ? "单步追踪推演" : payload.headerTitle,
                tone: .accent(accentColor),
                systemImage: "point.topleft.down.to.point.bottomright.curvepath.fill"
            )
            Text(challenge.instruction)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var stepTimelineBar: some View {
        ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(Array(frames.enumerated()), id: \.element.id) { index, frame in
                    let label = frame.stepLabel.isEmpty ? "Step \(index + 1)" : frame.stepLabel
                    timelinePill(
                        title: label, symbol: index < clampedStepIndex ? "checkmark.circle.fill" : nil,
                        isHighlighted: index == clampedStepIndex, tint: accentColor,
                        fillColor: solidFillColor, activeForeground: Color.white, a11yLabel: "切换到 \(label)"
                    ) { selectStep(index) }
                    Image(systemName: "chevron.right")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary.opacity(0.7))
                        .accessibilityHidden(true)
                }
                timelinePill(
                    title: "预测", symbol: "sparkles", isHighlighted: isOnFinalFrame,
                    tint: SharedDesignTokens.statusVerified, fillColor: SharedDesignTokens.statusVerified,
                    activeForeground: SharedDesignTokens.onStatusForeground(for: colorScheme),
                    a11yLabel: "跳转到末帧并预测结果"
                ) {
                    if !frames.isEmpty { selectStep(frames.count - 1) }
                }
            }
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
        }
        .scrollIndicators(.hidden)
    }

    private func timelinePill(
        title: String, symbol: String?, isHighlighted: Bool, tint: Color,
        fillColor: Color, activeForeground: Color, a11yLabel: String,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button(action: action) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(isHighlighted ? activeForeground : tint)
                        .accessibilityHidden(true)
                }
                Text(title)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(isHighlighted ? activeForeground : SharedDesignTokens.inkPrimary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.compact12)
            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            .background { shape.fill(isHighlighted ? fillColor : SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(isHighlighted ? fillColor : SharedDesignTokens.borderHairline, lineWidth: isHighlighted ? 1.5 : 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel(a11yLabel)
        .accessibilityAddTraits(isHighlighted ? .isSelected : [])
    }

    private var stateInspectorCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Circle().fill(accentColor).frame(width: 8, height: 8).accessibilityHidden(true)
                Text(activeFrame?.actor ?? "Runtime")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(Self.darkInkPrimary)
                    .lineLimit(1)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if !frames.isEmpty {
                    Text("状态快照 \(clampedStepIndex + 1)/\(frames.count)")
                        .font(SharedTypography.footnote.monospacedDigit())
                        .foregroundStyle(Self.darkInkSecondary)
                }
            }
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.vertical, SharedDesignTokens.Space.compact12)
            .background(Self.darkHeader)

            Divider().overlay(Color.white.opacity(0.1))
            inspectorBody
            Divider().overlay(Color.white.opacity(0.1))
            stepControlBar
        }
        .background { shape.fill(Self.darkSurface) }
        .overlay { shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1) }
        .clipShape(shape)
    }

    @ViewBuilder
    private var inspectorBody: some View {
        if let frame = activeFrame {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text(frame.eventSummary)
                    .font(SharedTypography.subheadline.weight(.medium))
                    .foregroundStyle(Self.darkInkPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)

                ScrollView(.horizontal) {
                    Text(SyntaxHighlightFormatter.highlight(frame.stateSnapshot, language: "json"))
                        .font(SharedTypography.protocolCode)
                        .lineSpacing(4)
                        .fixedSize(horizontal: true, vertical: false)
                        .textSelection(.enabled)
                        .padding(.bottom, SharedDesignTokens.Space.xxs4)
                }
                .scrollIndicators(.visible)
                .padding(SharedDesignTokens.Space.compact12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background { RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous).fill(Color.black.opacity(0.28)) }
            }
            .padding(SharedDesignTokens.Space.sm16)
        } else {
            Text("暂无执行轨迹帧").font(SharedTypography.footnote).foregroundStyle(Self.darkInkSecondary).padding(SharedDesignTokens.Space.sm16)
        }
    }

    private var stepControlBar: some View {
        let canBack = clampedStepIndex > 0
        let canNext = clampedStepIndex + 1 < frames.count
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button { selectStep(clampedStepIndex - 1) } label: {
                Label("上一步", systemImage: "chevron.left")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(canBack ? Self.darkInkPrimary : Self.darkInkSecondary.opacity(0.45))
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(!canBack)

            Spacer(minLength: SharedDesignTokens.Space.xs8)

            Button { selectStep(clampedStepIndex + 1) } label: {
                HStack(spacing: SharedDesignTokens.Space.xxs4) { Text("下一步"); Image(systemName: "chevron.right") }
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(canNext ? Color.white : Self.darkInkSecondary.opacity(0.45))
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { pillShape.fill(canNext ? solidFillColor : Color.white.opacity(0.06)) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(!canNext)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
        .padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background(Self.darkHeader.opacity(0.7))
    }

    private var predictionSection: some View {
        let count = challenge.correctItemIDs.count
        let hint = count > 1 ? "可多选（选择 \(count) 项最符合的运行结果）" : "结合上方状态变化，选出最可能发生的运行结果"
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(payload.predictPrompt)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(hint)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, item in
                    predictionOptionCard(item: item, index: index)
                }
            }
        }
    }

    private func predictionOptionCard(item: ChallengeItem, index: Int) -> some View {
        let isSelected = selectedIDs.contains(item.id)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let letter = ["A", "B", "C", "D", "E", "F"][min(index, 5)]
        let lineWidth: CGFloat = isSelected ? (differentiateWithoutColor ? 2.5 : 2) : 1

        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { onToggleOption(item.id) }
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Text(letter)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(isSelected ? Color.white : SharedDesignTokens.inkPrimary)
                    .frame(width: 28, height: 28)
                    .background { Circle().fill(isSelected ? solidFillColor : SharedDesignTokens.surfaceInset) }
                    .overlay { Circle().strokeBorder(isSelected ? solidFillColor : SharedDesignTokens.borderHairline, lineWidth: 1) }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    Text(item.label)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail = item.detail, !detail.isEmpty {
                        Text(detail)
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isSelected ? accentColor : SharedDesignTokens.inkSecondary.opacity(0.6))
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { ZStack { shape.fill(SharedDesignTokens.surfaceCard); if isSelected { shape.fill(accentColor.opacity(0.08)) } } }
            .overlay { shape.strokeBorder(isSelected ? accentColor : SharedDesignTokens.borderHairline, lineWidth: lineWidth) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .disabled(isLocked)
        .accessibilityLabel("选项 \(letter)：\(item.label)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func selectStep(_ targetIndex: Int) {
        guard !frames.isEmpty else { return }
        let bounded = min(max(targetIndex, 0), frames.count - 1)
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { activeStepIndex = bounded }
    }
}
