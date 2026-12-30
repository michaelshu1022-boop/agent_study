import SwiftUI

/// Strictly leaf-localized 6-step Harness trajectory scrubber and 3-guardrail switch lab
/// delivering O(1) 120Hz fluidity across all 8 (`2^3`) guardrail combinations.
public struct HarnessTraceScrubberLabView: View {
    private let onDrillPassed: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @ScaledMetric(relativeTo: .headline) private var toggleIconWidth: CGFloat = 24

    @State private var config: HarnessGuardrailConfig = .bareMetal
    @State private var activeStepIndex: Int = 0
    @State private var showsMonoTrace: Bool = false
    @State private var verifiedMaskKey: String?
    @State private var cursorHapticCount: Int = 0
    @State private var switchHapticCount: Int = 0
    @State private var verdictSuccessCount: Int = 0
    @State private var verdictFaultCount: Int = 0

    public init(onDrillPassed: (@MainActor () -> Void)? = nil) {
        self.onDrillPassed = onDrillPassed
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: PillarID.evalsErrorAnalysis.rawValue)
        let report = HarnessTrajectoryEngine.evaluate(config)
        let clampedIndex = min(max(activeStepIndex, 0), max(0, report.steps.count - 1))

        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            verdictSummaryCard(report: report, accent: palette.accent)
            guardrailSwitchSection(accent: palette.accent)
            primaryVerifyButton(report: report)
            if verifiedMaskKey == report.config.maskKey {
                verificationBanner(report: report)
            }
            stepPlaybackSection(report: report, activeIndex: clampedIndex, accent: palette.accent)
        }
        .onChange(of: config) { _, newValue in
            handleConfigChange(newValue)
        }
        .appSensoryFeedback(.selection, trigger: cursorHapticCount)
        .appSensoryFeedback(.selection, trigger: switchHapticCount)
        .appSensoryFeedback(.success, trigger: verdictSuccessCount)
        .appSensoryFeedback(.warning, trigger: verdictFaultCount)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private func verdictSummaryCard(report: HarnessSimulationReport, accent: Color) -> some View {
        let fillRatio = max(0.06, Double(report.contextFillPercent) / 100.0)
        let barColor = report.contextFillPercent >= 85 ? SharedDesignTokens.statusFault : accent
        let barShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let passBadge = SemanticStatusBadgeView(label: "pass^8 稳定度 \(report.passAt8Percent)%", tone: report.tone)
        let fillText = Text("上下文占用 \(report.contextFillPercent)%")
            .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkPrimary)
        let interceptText = Text(interceptionLabel(for: report))
            .font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        passBadge
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        Text("配置 \(report.config.maskKey)")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        passBadge
                        Text("配置 \(report.config.maskKey)")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }

                Text(report.headline)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                Text(report.explanation)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    ZStack(alignment: .leading) {
                        barShape.fill(SharedDesignTokens.surfaceInset)
                            .overlay { barShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                        barShape.fill(barColor)
                            .scaleEffect(x: fillRatio, y: 1, anchor: .leading)
                            .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: fillRatio)
                    }
                    .frame(height: 10)
                    .accessibilityHidden(true)

                    ViewThatFits(in: .horizontal) {
                        HStack { fillText; Spacer(minLength: SharedDesignTokens.Space.xs8); interceptText }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) { fillText; interceptText }
                    }
                }
            }
        }
    }

    private func guardrailSwitchSection(accent: Color) -> some View {
        let barePreset = presetButton(title: "无护栏基线 (000)", isActive: config == .bareMetal, accent: SharedDesignTokens.statusFault, action: { applyBareMetalPreset() })
        let fullPreset = presetButton(title: "完整护栏 (111)", isActive: config == .fullCage, accent: SharedDesignTokens.statusVerified, action: { applyFullCagePreset() })

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("切换安全护栏，实时观察执行结果变化")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) { barePreset; fullPreset }
                    VStack(spacing: SharedDesignTokens.Space.xs8) { barePreset; fullPreset }
                }

                guardToggleRow(symbol: "lock.doc.fill", title: "只读测试目录挂载", subtitle: "以 mount -o ro 保护 tests/，防止测试文件被篡改", isOn: $config.readOnlyTestsMount, accent: accent)
                guardToggleRow(symbol: "pin.fill", title: "BRIEFING.md 上下文锚点", subtitle: "上下文压缩时保留核心约束，避免目标漂移", isOn: $config.briefingAnchorCompaction, accent: accent)
                guardToggleRow(symbol: "checkmark.shield.fill", title: "独立审核与边界测试", subtitle: "独立核查 git diff 并运行边界盲测，避免误判通过", isOn: $config.challengerForensicAudit, accent: accent)
            }
        }
    }

    private func primaryVerifyButton(report: HarnessSimulationReport) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let isFullPass = report.verdictCode == .verifiedProductionPass
        return Button { executeVerification(report: report) } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: isFullPass ? "checkmark.shield.fill" : "play.fill")
                    .font(SharedTypography.subheadline.weight(.bold))
                    .accessibilityHidden(true)
                Text("执行验证 · 检测配置 \(report.config.maskKey)")
                    .font(SharedTypography.cardTitle)
            }
            .foregroundStyle(isFullPass ? (colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white) : onTerracottaForeground)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget + 8)
            .background {
                shape.fill(isFullPass ? SharedDesignTokens.statusVerified : SharedDesignTokens.accentTerracotta)
            }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func verificationBanner(report: HarnessSimulationReport) -> some View {
        let isPass = report.verdictCode == .verifiedProductionPass
        let tint = isPass ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusFault
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            SemanticStatusBadgeView(
                label: isPass ? "验证通过 · 可安全上线 (pass^8 \(report.passAt8Percent)%)" : "存在放行风险 · 建议补齐缺失护栏",
                tone: isPass ? .verified : .fault,
                systemImage: isPass ? "checkmark.seal.fill" : "exclamationmark.triangle.fill"
            )
            Text(report.explanation)
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(tint.opacity(0.08)) }
        .overlay { shape.strokeBorder(tint.opacity(0.45), lineWidth: 1.5) }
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
                .contentShape(.rect)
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

    private func stepPlaybackSection(report: HarnessSimulationReport, activeIndex: Int, accent: Color) -> some View {
        let currentStep = report.steps[activeIndex]
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        let stepLeading = HStack(spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: "步骤 \(activeIndex + 1)/\(report.steps.count)",
                tone: currentStep.tone,
                systemImage: currentStep.tone.defaultSymbolName
            )
            Text(currentStep.shortTitle)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1)
        }
        let stepButtons = HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Button(action: stepBackward) {
                Image(systemName: "chevron.left")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(activeIndex == 0)
            .accessibilityLabel("上一步")

            Button(action: stepForward) {
                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .disabled(activeIndex >= report.steps.count - 1)
            .accessibilityLabel("下一步")
        }

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    stepLeading
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    stepButtons
                }
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    stepLeading
                    stepButtons
                }
            }

            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                ForEach(report.steps) { step in
                    let isSelected = step.index == activeIndex
                    Button { selectStep(step.index) } label: {
                        Text("0\(step.index + 1)")
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                            .background {
                                if isSelected {
                                    ZStack { shape.fill(SharedDesignTokens.surfaceCard); shape.fill(step.tone.tintColor.opacity(0.14)) }
                                } else {
                                    shape.fill(SharedDesignTokens.surfaceInset)
                                }
                            }
                            .overlay {
                                shape.strokeBorder(isSelected ? step.tone.tintColor : SharedDesignTokens.borderHairline, lineWidth: isSelected ? 1.5 : 1)
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .accessibilityLabel("第 \(step.index + 1) 步，\(step.shortTitle)")
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            CraftSurfaceCardView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: currentStep.tone.defaultSymbolName)
                            .foregroundStyle(currentStep.tone.tintColor)
                            .accessibilityHidden(true)
                        Text(toneLabel(currentStep.tone))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    .font(SharedTypography.protocolBadge)
                    Text(currentStep.summary)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            DisclosureGroup(isExpanded: $showsMonoTrace) {
                Text(currentStep.monoTrace)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, SharedDesignTokens.Space.xs8)
            } label: {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "terminal.fill")
                        .foregroundStyle(accent)
                        .accessibilityHidden(true)
                    Text("查看日志")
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
    }

    private func interceptionLabel(for report: HarnessSimulationReport) -> String {
        if let step = report.interceptedStepIndex { return "拦截点：Step 0\(step + 1)" }
        return "拦截点：无有效拦截"
    }

    private func toneLabel(_ tone: SemanticStatusTone) -> String {
        switch tone {
        case .verified: "受控通过"
        case .warning: "告警拦截"
        case .fault: "高危风险"
        case .neutral: "正常执行"
        case .accent: "重点关注"
        }
    }

    private func executeVerification(report: HarnessSimulationReport) {
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
            verifiedMaskKey = report.config.maskKey
            activeStepIndex = report.interceptedStepIndex ?? max(0, report.steps.count - 1)
            if report.verdictCode == .verifiedProductionPass {
                verdictSuccessCount += 1
                SoundEffectEngine.shared.play(.answerCorrect)
                onDrillPassed?()
            } else {
                verdictFaultCount += 1
                SoundEffectEngine.shared.play(.answerGentleMiss)
            }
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
