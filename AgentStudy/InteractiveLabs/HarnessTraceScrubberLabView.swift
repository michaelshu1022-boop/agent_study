import SwiftUI

/// Strictly leaf-localized 6-step Harness trajectory scrubber and 3-guardrail switch lab
/// delivering O(1) 120Hz fluidity across all 8 (`2^3`) guardrail combinations.
public struct HarnessTraceScrubberLabView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .footnote) private var stepButtonMinWidth: CGFloat = 68
    @ScaledMetric(relativeTo: .headline) private var toggleIconWidth: CGFloat = 24

    @State private var config: HarnessGuardrailConfig = .bareMetal
    @State private var activeStepIndex: Int = 0
    @State private var cursorHapticCount: Int = 0
    @State private var switchHapticCount: Int = 0
    @State private var verdictSuccessCount: Int = 0
    @State private var verdictFaultCount: Int = 0

    public init() {}

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.agentHarness.rawValue)
        let report = HarnessTrajectoryEngine.evaluate(config)
        let clampedIndex = min(max(activeStepIndex, 0), max(0, report.steps.count - 1))

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            telemetryCard(report: report, accent: palette.accent)
            guardrailSwitchCard(accent: palette.accent)
            scrubberCard(report: report, activeIndex: clampedIndex, accent: palette.accent)
            verdictCard(report: report)
        }
        .onChange(of: config) { _, newValue in
            handleConfigChange(newValue)
        }
        .sensoryFeedback(.selection, trigger: cursorHapticCount)
        .sensoryFeedback(.selection, trigger: switchHapticCount)
        .sensoryFeedback(.success, trigger: verdictSuccessCount)
        .sensoryFeedback(.warning, trigger: verdictFaultCount)
    }

    private func telemetryCard(report: HarnessSimulationReport, accent: Color) -> some View {
        let fillRatio = max(0.06, Double(report.contextFillPercent) / 100.0)
        let barColor = report.contextFillPercent >= 85 ? SharedDesignTokens.statusFault : accent
        let barShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let maskBadge = SemanticStatusBadgeView(label: "护栏掩码 \(report.config.maskKey)", tone: .neutral, systemImage: "slider.horizontal.3")
        let passBadge = SemanticStatusBadgeView(label: "pass^8 稳定度 \(report.passAt8Percent)%", tone: report.tone)
        let fillText = Text("上下文填充率：\(report.contextFillPercent)%")
            .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkPrimary)
        let interceptText = Text(interceptionLabel(for: report))
            .font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { maskBadge; passBadge }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { maskBadge; passBadge }
                }

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    ZStack(alignment: .leading) {
                        barShape.fill(SharedDesignTokens.surfaceInset)
                            .overlay { barShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                        barShape.fill(barColor)
                            .scaleEffect(x: fillRatio, y: 1, anchor: .leading)
                            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: fillRatio)
                    }
                    .frame(height: 12)
                    .accessibilityHidden(true)

                    ViewThatFits(in: .horizontal) {
                        HStack { fillText; Spacer(minLength: SharedDesignTokens.Space.xs8); interceptText }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) { fillText; interceptText }
                    }
                }
            }
        }
    }

    private func guardrailSwitchCard(accent: Color) -> some View {
        let barePreset = presetButton(title: "裸奔基线 (000)", isActive: config == .bareMetal, accent: SharedDesignTokens.statusFault, action: { applyBareMetalPreset() })
        let fullPreset = presetButton(title: "全套护栏 (111)", isActive: config == .fullCage, accent: SharedDesignTokens.statusVerified, action: { applyFullCagePreset() })

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { barePreset; fullPreset }
                    VStack(spacing: SharedDesignTokens.Space.xs8) { barePreset; fullPreset }
                }

                guardToggleRow(symbol: "lock.doc.fill", title: "只读测试目录挂载", subtitle: "以 mount -o ro 锁死 tests/，阻断模型删改考卷", isOn: $config.readOnlyTestsMount, accent: accent)
                guardToggleRow(symbol: "pin.fill", title: "BRIEFING.md 防失忆锚点", subtitle: "上下文压缩时钉死红线要求，稳在 84k 清醒区", isOn: $config.briefingAnchorCompaction, accent: accent)
                guardToggleRow(symbol: "checkmark.shield.fill", title: "Challenger 独立法医审计", subtitle: "独立核查 git diff 与边界盲测，戳破假绿灯", isOn: $config.challengerForensicAudit, accent: accent)
            }
        }
    }

    private func presetButton(title: String, isActive: Bool, accent: Color, action: @escaping @MainActor () -> Void) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button(action: action) {
            Text(title)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .background {
                    if isActive {
                        ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(accent.opacity(0.08)) }
                    } else {
                        shape.fill(SharedDesignTokens.surfaceInset)
                    }
                }
                .overlay {
                    shape.strokeBorder(
                        isActive ? accent : SharedDesignTokens.borderHairline,
                        lineWidth: isActive ? (differentiateWithoutColor ? 2 : 1.5) : 1
                    )
                }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }

    private func guardToggleRow(symbol: String, title: String, subtitle: String, isOn: Binding<Bool>, accent: Color) -> some View {
        Toggle(isOn: isOn) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbol)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(isOn.wrappedValue ? accent : SharedDesignTokens.inkSecondary)
                    .frame(minWidth: toggleIconWidth)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .tint(accent)
        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
    }

    private func scrubberCard(report: HarnessSimulationReport, activeIndex: Int, accent: Color) -> some View {
        let currentStep = report.steps[activeIndex]
        let stepHeading = Text("\(currentStep.stepLabel) · \(currentStep.shortTitle)")
            .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
        let stepBadge = SemanticStatusBadgeView(label: toneLabel(currentStep.tone), tone: currentStep.tone)

        let scrubberTitle = VStack(alignment: .leading, spacing: 2) {
            Text("6 步执行轨迹回放")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("第 \(activeIndex + 1) / \(report.steps.count) 步")
                .font(SharedTypography.protocolBadge)
                .monospacedDigit()
                .contentTransition(.numericText())
                .foregroundStyle(SharedDesignTokens.inkSecondary)
        }
        let scrubberControls = HStack(spacing: SharedDesignTokens.Space.xs8) {
            Button(action: stepBackward) {
                Label("上一步轨迹", systemImage: "chevron.left")
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(activeIndex == 0)

            Button(action: stepForward) {
                Label("下一步轨迹", systemImage: "chevron.right")
                    .labelStyle(.iconOnly)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .frame(
                        minWidth: SharedDesignTokens.minimumTapTarget,
                        minHeight: SharedDesignTokens.minimumTapTarget
                    )
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(activeIndex >= report.steps.count - 1)
        }

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        scrubberTitle
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        scrubberControls
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        scrubberTitle
                        scrubberControls
                    }
                }

                ScrollView(.horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(Array(report.steps.enumerated()), id: \.element.id) { index, step in
                            stepPillButton(step: step, isSelected: index == activeIndex, accent: accent)
                        }
                    }
                }
                .scrollIndicators(.hidden)

                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        ViewThatFits(in: .horizontal) {
                            HStack(spacing: SharedDesignTokens.Space.xs8) { stepHeading; stepBadge }
                            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) { stepHeading; stepBadge }
                        }
                        Text(currentStep.summary)
                            .font(SharedTypography.subheadline)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(currentStep.monoTrace)
                            .font(SharedTypography.protocolCode)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .padding(SharedDesignTokens.Space.xs8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background {
                                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                                    .fill(SharedDesignTokens.surfaceCard)
                            }
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
        }
    }

    private func stepPillButton(step: HarnessTrajectoryStep, isSelected: Bool, accent: Color) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Button { selectStep(step.index) } label: {
            VStack(spacing: 2) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: step.tone.defaultSymbolName)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(step.tone.tintColor)
                        .accessibilityHidden(true)
                    Text("0\(step.index + 1)")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                Text(step.shortTitle)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .frame(minWidth: stepButtonMinWidth, minHeight: SharedDesignTokens.minimumTapTarget)
            .background {
                if isSelected {
                    ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(accent.opacity(0.08)) }
                } else {
                    shape.fill(SharedDesignTokens.surfaceInset)
                }
            }
            .overlay {
                shape.strokeBorder(
                    isSelected ? accent : SharedDesignTokens.borderHairline,
                    lineWidth: isSelected ? (differentiateWithoutColor ? 2.5 : 2) : 1
                )
            }
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("第 \(step.index + 1) 步，\(step.shortTitle)，状态：\(toneLabel(step.tone))")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func verdictCard(report: HarnessSimulationReport) -> some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                SemanticStatusBadgeView(label: "终审结论 · \(report.verdictCode.rawValue)", tone: report.tone)
                Text(report.headline)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(report.explanation)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func interceptionLabel(for report: HarnessSimulationReport) -> String {
        if let step = report.interceptedStepIndex { return "拦截点：Step 0\(step + 1)" }
        return "拦截点：无有效拦截"
    }

    private func toneLabel(_ tone: SemanticStatusTone) -> String {
        switch tone {
        case .verified: "受控放行"
        case .warning: "告警拦截"
        case .fault: "失控高危"
        case .neutral: "观察中"
        case .accent: "亮点"
        }
    }

    private func applyBareMetalPreset() {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            config = .bareMetal
        }
    }

    private func applyFullCagePreset() {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            config = .fullCage
        }
    }

    private func selectStep(_ index: Int) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) {
            activeStepIndex = index
            cursorHapticCount += 1
        }
    }

    private func stepBackward() { selectStep(max(0, activeStepIndex - 1)) }
    private func stepForward() { selectStep(min(5, activeStepIndex + 1)) }

    private func handleConfigChange(_ newValue: HarnessGuardrailConfig) {
        if newValue == .fullCage {
            verdictSuccessCount += 1
        } else if newValue == .bareMetal {
            verdictFaultCount += 1
        } else {
            switchHapticCount += 1
        }
    }
}
