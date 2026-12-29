import SwiftUI

/// Template 5 (Brilliant-style): Real-time parameter & security guardrail simulator
/// with live threshold readout, calibrated sliders, and tactile guardrail toggles.
public struct ParamGuardSimulatorView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    private let challenge: LessonChallenge
    private let payload: ParamSimPayload
    private let sliderValues: [String: Double]
    private let enabledToggles: Set<String>
    private let accentColor: Color
    private let isLocked: Bool
    private let hasSubmitted: Bool
    private let onUpdateSlider: @MainActor (String, Double) -> Void
    private let onToggleGuard: @MainActor (String) -> Void

    public init(
        challenge: LessonChallenge,
        payload: ParamSimPayload,
        sliderValues: [String: Double],
        enabledToggles: Set<String>,
        accentColor: Color,
        isLocked: Bool,
        hasSubmitted: Bool = false,
        onUpdateSlider: @escaping @MainActor (String, Double) -> Void,
        onToggleGuard: @escaping @MainActor (String) -> Void
    ) {
        self.challenge = challenge
        self.payload = payload
        self.sliderValues = sliderValues
        self.enabledToggles = enabledToggles
        self.accentColor = accentColor
        self.isLocked = isLocked
        self.hasSubmitted = hasSubmitted
        self.onUpdateSlider = onUpdateSlider
        self.onToggleGuard = onToggleGuard
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            headerSection
            liveStatusReadoutCard
            if !payload.sliders.isEmpty { slidersSection }
            if !payload.toggles.isEmpty { togglesSection }
        }
        .appSensoryFeedback(.selection, trigger: enabledToggles)
    }

    private var totalRuleCount: Int { payload.sliders.count + payload.toggles.count }

    private var passedRuleCount: Int {
        let passedSliders = payload.sliders.filter { $0.isSatisfied(by: currentValue(for: $0)) }.count
        let passedToggles = payload.toggles.filter { $0.isSatisfied(by: enabledToggles.contains($0.id)) }.count
        return passedSliders + passedToggles
    }

    private var adjustedCount: Int {
        let adjustedSliders = payload.sliders.filter {
            abs(currentValue(for: $0) - $0.initialValue) > max($0.step * 0.25, 1e-6)
        }.count
        let adjustedToggles = payload.toggles.filter {
            enabledToggles.contains($0.id) != $0.initialOn
        }.count
        return adjustedSliders + adjustedToggles
    }

    private var remainingRuleCount: Int { max(0, totalRuleCount - passedRuleCount) }
    private var allRulesPass: Bool { totalRuleCount > 0 && remainingRuleCount == 0 }
    private var readinessFraction: Double { totalRuleCount > 0 ? Double(passedRuleCount) / Double(totalRuleCount) : 0 }
    private var adjustedFraction: Double { totalRuleCount > 0 ? Double(adjustedCount) / Double(totalRuleCount) : 0 }

    private var headerSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(
                label: payload.headerTitle.isEmpty ? "参数与护栏仿真" : payload.headerTitle,
                tone: .accent(accentColor),
                systemImage: "slider.horizontal.3"
            )
            Text(challenge.instruction)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)

            if !payload.scenarioSummary.isEmpty {
                Text(payload.scenarioSummary)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var liveStatusReadoutCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let statusColor: Color = hasSubmitted
            ? (allRulesPass ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning)
            : accentColor
        let headline: String = hasSubmitted
            ? (allRulesPass ? "已达到安全通过阈值" : "待调优：还差 \(remainingRuleCount) 项指标")
            : "实时参数遥测"
        let counterLabel: String = hasSubmitted
            ? "\(passedRuleCount)/\(totalRuleCount)"
            : "已调优 \(adjustedCount)/\(totalRuleCount) 项"
        let readoutCopy: String = hasSubmitted
            ? (allRulesPass ? payload.passReadout : payload.failReadout)
            : "根据场景权衡调节参数与护栏开关，完成后点击底部按钮提交验证。"
        let symbolName: String = hasSubmitted
            ? (allRulesPass ? "checkmark.shield.fill" : "exclamationmark.triangle.fill")
            : "gauge.with.dots.needle.33percent"
        let meterFraction = hasSubmitted ? readinessFraction : adjustedFraction
        let strokeWidth: CGFloat = differentiateWithoutColor ? 2 : 1.5
        let a11ySummary = hasSubmitted
            ? "\(headline)，已完成 \(passedRuleCount) 项，共 \(totalRuleCount) 项。\(readoutCopy)"
            : "\(headline)，\(counterLabel)。\(readoutCopy)"

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: symbolName)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(statusColor)
                    .accessibilityHidden(true)
                Text(headline)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(counterLabel)
                    .font(SharedTypography.protocolBadge.monospacedDigit())
                    .foregroundStyle(hasSubmitted ? statusColor : SharedDesignTokens.inkSecondary)
                    .contentTransition(.numericText())
            }

            if !readoutCopy.isEmpty {
                Text(readoutCopy)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            progressMeterBar(fraction: meterFraction, tint: statusColor)
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(statusColor.opacity(0.08))
            }
        }
        .overlay { shape.strokeBorder(statusColor.opacity(0.55), lineWidth: strokeWidth) }
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: hasSubmitted ? passedRuleCount : adjustedCount)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(a11ySummary)
    }

    private func progressMeterBar(fraction: Double, tint: Color) -> some View {
        GeometryReader { proxy in
            let fillWidth = max(0, proxy.size.width * min(max(fraction, 0), 1))
            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Capsule()
                    .fill(tint)
                    .frame(width: fillWidth)
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: fraction)
            }
        }
        .frame(height: 10)
        .accessibilityHidden(true)
    }

    private var slidersSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("运行参数调优")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(payload.sliders) { rule in sliderRuleCard(rule) }
            }
        }
    }

    private func sliderRuleCard(_ rule: SimSliderRule) -> some View {
        let current = currentValue(for: rule)
        let inTarget = rule.isSatisfied(by: current)
        let safeStep = max(rule.step, 0.001)
        let safeUpper = max(rule.maxValue, rule.minValue + safeStep)
        let formattedCurrent = formatValue(current, step: safeStep, unit: rule.unit)
        let levelLabel = relativeLevelLabel(for: rule, current: current)
        let badgeLabel = hasSubmitted ? safeZoneLabel(for: rule, current: current) : levelLabel
        let badgeTone: SemanticStatusTone = hasSubmitted ? (inTarget ? .verified : .warning) : .neutral
        let badgeSymbol = hasSubmitted
            ? (inTarget ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
            : "dial.medium.fill"
        let valueTint: Color = hasSubmitted
            ? (inTarget ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning)
            : accentColor

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    Text(rule.label)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    SemanticStatusBadgeView(label: badgeLabel, tone: badgeTone, systemImage: badgeSymbol)
                }

                HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                    Text(formattedCurrent)
                        .font(SharedTypography.protocolCode.weight(.semibold).monospacedDigit())
                        .foregroundStyle(valueTint)
                        .contentTransition(.numericText())
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    if hasSubmitted {
                        Text("目标区间 \(formatValue(rule.targetMin, step: safeStep, unit: ""))–\(formatValue(rule.targetMax, step: safeStep, unit: rule.unit))")
                            .font(SharedTypography.footnote.monospacedDigit())
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }

                Slider(
                    value: sliderBinding(for: rule, lower: rule.minValue, upper: safeUpper),
                    in: rule.minValue...safeUpper,
                    step: safeStep
                )
                .tint(hasSubmitted ? valueTint : accentColor)
                .disabled(isLocked)
                .accessibilityLabel(rule.label)
                .accessibilityValue("\(formattedCurrent)，\(badgeLabel)")

                HStack {
                    Text(formatValue(rule.minValue, step: safeStep, unit: rule.unit))
                        .font(SharedTypography.footnote.monospacedDigit())
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                    Spacer()
                    Text(formatValue(safeUpper, step: safeStep, unit: rule.unit))
                        .font(SharedTypography.footnote.monospacedDigit())
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
            }
        }
    }

    private var togglesSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("安全护栏开关")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            VStack(spacing: SharedDesignTokens.Space.compact12) {
                ForEach(payload.toggles) { rule in toggleRuleRow(rule) }
            }
        }
    }

    private func toggleRuleRow(_ rule: SimToggleRule) -> some View {
        let isOn = enabledToggles.contains(rule.id)
        let isSatisfied = rule.isSatisfied(by: isOn)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeColor: Color = hasSubmitted
            ? (isSatisfied ? SharedDesignTokens.statusVerified.opacity(0.65) : SharedDesignTokens.statusWarning.opacity(0.65))
            : (isOn ? accentColor.opacity(0.6) : SharedDesignTokens.borderHairline)

        return HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Text(rule.label)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    if hasSubmitted {
                        Image(systemName: isSatisfied ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(isSatisfied ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning)
                            .accessibilityHidden(true)
                    }
                }
                if !rule.detail.isEmpty {
                    Text(rule.detail)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineSpacing(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Toggle(rule.label, isOn: toggleBinding(for: rule))
                .labelsHidden()
                .tint(accentColor)
                .disabled(isLocked)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
        .background {
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                if isOn { shape.fill(accentColor.opacity(0.06)) }
            }
        }
        .overlay { shape.strokeBorder(strokeColor, lineWidth: isOn || hasSubmitted ? 1.5 : 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(rule.label)，\(rule.detail)")
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }

    private func currentValue(for rule: SimSliderRule) -> Double {
        sliderValues[rule.id] ?? rule.initialValue
    }

    private func relativeLevelLabel(for rule: SimSliderRule, current: Double) -> String {
        let span = max(rule.maxValue - rule.minValue, 0.001)
        let ratio = min(max((current - rule.minValue) / span, 0), 1)
        if ratio < 0.34 { return "低档" }
        if ratio > 0.66 { return "高档" }
        return "中档"
    }

    private func safeZoneLabel(for rule: SimSliderRule, current: Double) -> String {
        if current < rule.targetMin - 1e-6 { return "偏低" }
        if current > rule.targetMax + 1e-6 { return "偏高" }
        return "安全区"
    }

    private func sliderBinding(for rule: SimSliderRule, lower: Double, upper: Double) -> Binding<Double> {
        let clamped = min(max(currentValue(for: rule), lower), upper)
        let ruleID = rule.id
        let onUpdate = onUpdateSlider
        return Binding(
            get: { clamped },
            set: { updated in
                MainActor.assumeIsolated {
                    onUpdate(ruleID, updated)
                }
            }
        )
    }

    private func toggleBinding(for rule: SimToggleRule) -> Binding<Bool> {
        let isOn = enabledToggles.contains(rule.id)
        let ruleID = rule.id
        let reduceMotionValue = reduceMotion
        let onToggle = onToggleGuard
        return Binding(
            get: { isOn },
            set: { newValue in
                guard newValue != isOn else { return }
                MainActor.assumeIsolated {
                    withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotionValue)) {
                        onToggle(ruleID)
                    }
                }
            }
        )
    }

    private func formatValue(_ value: Double, step: Double, unit: String) -> String {
        let format = step >= 1.0 ? "%.0f" : (step >= 0.1 ? "%.1f" : "%.2f")
        let numberText = String(format: format, value)
        return unit.isEmpty ? numberText : "\(numberText) \(unit)"
    }
}
