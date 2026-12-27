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
        challenge: LessonChallenge,
        palette: SharedDesignTokens.WorldSpacePalette,
        orderedItems: [ChallengeItem],
        shuffledInlineTokens: [ChallengeItem],
        selectedItemIDs: [String],
        inlineBlankSelections: [String: String],
        simSliderValues: [String: Double],
        simEnabledToggles: Set<String>,
        hasSubmitted: Bool,
        isPassed: Bool,
        isHistoricallyCompleted: Bool = false,
        hasActiveInput: Bool = false,
        onSelectItem: @escaping @MainActor (String) -> Void,
        onAssignInlineBlank: @escaping @MainActor (String, String?) -> Void,
        onUpdateSimSlider: @escaping @MainActor (String, Double) -> Void,
        onToggleSimGuard: @escaping @MainActor (String) -> Void,
        onResetSelection: @escaping @MainActor () -> Void
    ) {
        self.challenge = challenge
        self.palette = palette
        self.orderedItems = orderedItems
        self.shuffledInlineTokens = shuffledInlineTokens
        self.selectedItemIDs = selectedItemIDs
        self.inlineBlankSelections = inlineBlankSelections
        self.simSliderValues = simSliderValues
        self.simEnabledToggles = simEnabledToggles
        self.hasSubmitted = hasSubmitted
        self.isPassed = isPassed
        self.isHistoricallyCompleted = isHistoricallyCompleted
        self.hasActiveInput = hasActiveInput
        self.onSelectItem = onSelectItem
        self.onAssignInlineBlank = onAssignInlineBlank
        self.onUpdateSimSlider = onUpdateSimSlider
        self.onToggleSimGuard = onToggleSimGuard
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
                templateBadge
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                if hasActiveInput || isPassed { resetButton }
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                templateBadge
                if hasActiveInput || isPassed { resetButton }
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
                .foregroundStyle(palette.accent)
                .accessibilityHidden(true)
            Text(challenge.resolvedTemplate.actionHint)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var resetButton: some View {
        let title = isPassed ? "再练一次" : "重置"
        return Button {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
                onResetSelection()
            }
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                Image(systemName: "arrow.counterclockwise")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(title)
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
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
                    challenge: challenge,
                    payload: inlinePayload,
                    shuffledTokens: shuffledInlineTokens.isEmpty ? inlinePayload.tokenBank : shuffledInlineTokens,
                    selections: inlineBlankSelections,
                    accentColor: palette.accent,
                    isLocked: isPassed,
                    onAssignBlank: onAssignInlineBlank
                )
            } else {
                parsonsFallbackView(items: displayItems)
            }

        case .debugLineHunt:
            DebugLineHuntView(
                challenge: challenge,
                payload: resolvedDebugHuntPayload,
                selectedIDs: selectedItemIDs,
                accentColor: palette.accent,
                isLocked: isPassed,
                showFaultCallout: hasSubmitted || isPassed,
                onToggleLine: onSelectItem
            )

        case .traceStepPredict:
            TraceStepPredictView(
                challenge: challenge,
                payload: resolvedTracePredictPayload,
                options: displayItems,
                selectedIDs: selectedItemIDs,
                accentColor: palette.accent,
                isLocked: isPassed,
                onToggleOption: onSelectItem
            )

        case .paramGuardSimulator:
            if let paramPayload = challenge.exercisePayload?.paramSim {
                ParamGuardSimulatorView(
                    challenge: challenge,
                    payload: paramPayload,
                    sliderValues: simSliderValues,
                    enabledToggles: simEnabledToggles,
                    accentColor: palette.accent,
                    isLocked: isPassed,
                    onUpdateSlider: onUpdateSimSlider,
                    onToggleGuard: onToggleSimGuard
                )
            } else {
                parsonsFallbackView(items: displayItems)
            }

        case .pipelineOrdering:
            PipelineOrderingView(
                challenge: challenge,
                orderedItems: displayItems,
                selectedIDs: selectedItemIDs,
                accentColor: palette.accent,
                isLocked: isPassed,
                onToggleStage: onSelectItem
            )
        }
    }

    private func parsonsFallbackView(items: [ChallengeItem]) -> some View {
        ParsonsCodeBuilderView(
            challenge: challenge,
            orderedItems: items,
            selectedIDs: selectedItemIDs,
            accentColor: palette.accent,
            isLocked: isPassed,
            onToggleItem: onSelectItem
        )
    }

    private var resolvedDebugHuntPayload: DebugHuntPayload {
        if let explicit = challenge.exercisePayload?.debugHunt {
            return explicit
        }
        let lines = challenge.items.enumerated().map { index, item in
            DebugHuntLine(
                id: item.id,
                lineNumber: index + 1,
                code: item.label,
                faultCallout: item.detail
            )
        }
        let bugCount = max(1, challenge.correctItemIDs.count)
        return DebugHuntPayload(
            language: inferredLanguage(from: challenge.items),
            headerTitle: "代码排障终端",
            lines: lines,
            bugLineIDs: challenge.correctItemIDs,
            hintBadge: "点击找出 \(bugCount) 处问题行"
        )
    }

    private var resolvedTracePredictPayload: TracePredictPayload {
        if let explicit = challenge.exercisePayload?.tracePredict {
            return explicit
        }
        let frames: [TraceStepFrame] = [
            TraceStepFrame(
                id: "trace-synth-1",
                stepLabel: "Step 1",
                actor: "Runtime",
                eventSummary: "接收当前请求并加载上下文与工具约束。",
                stateSnapshot: "status = \"running\", candidates = \(challenge.items.count)"
            ),
            TraceStepFrame(
                id: "trace-synth-2",
                stepLabel: "Step 2",
                actor: "Evaluator",
                eventSummary: challenge.instruction,
                stateSnapshot: "awaiting_prediction = true"
            )
        ]
        return TracePredictPayload(
            headerTitle: "运行状态单步追踪",
            frames: frames,
            predictPrompt: challenge.instruction
        )
    }

    private func inferredLanguage(from items: [ChallengeItem]) -> String {
        let joined = items.map(\.label).joined(separator: "\n")
        if joined.contains("def ") || joined.contains("import ") || joined.contains("async ") { return "python" }
        if joined.contains("HTTP/") || joined.contains("POST ") || joined.contains("GET ") { return "http" }
        if joined.contains("{") || joined.contains("\":") { return "json" }
        return "yaml"
    }
}
