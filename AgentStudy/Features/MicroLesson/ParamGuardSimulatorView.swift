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
    private let onUpdateSlider: @MainActor (String, Double) -> Void
    private let onToggleGuard: @MainActor (String) -> Void

    public init(
        challenge: LessonChallenge,
        payload: ParamSimPayload,
        sliderValues: [String: Double],
        enabledToggles: Set<String>,
        accentColor: Color,
        isLocked: Bool,
        onUpdateSlider: @escaping @MainActor (String, Double) -> Void,
        onToggleGuard: @escaping @MainActor (String) -> Void
    ) {
        self.challenge = challenge
        self.payload = payload
        self.sliderValues = sliderValues
        self.enabledToggles = enabledToggles
        self.accentColor = accentColor
        self.isLocked = isLocked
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
        .sensoryFeedback(.success, trigger: allRulesPass) { _, newValue in newValue }
        .sensoryFeedback(.selection, trigger: enabledToggles)
    }

    private var totalRuleCount: Int { payload.sliders.count + payload.toggles.count }

    private var passedRuleCount: Int {
        let passedSliders = payload.sliders.filter { $0.isSatisfied(by: currentValue(for: $0)) }.count
        let passedToggles = payload.toggles.filter { $0.isSatisfied(by: enabledToggles.contains($0.id)) }.count
        return passedSliders + passedToggles
    }

    private var remainingRuleCount: Int { max(0, totalRuleCount - passedRuleCount) }
    private var allRulesPass: Bool { totalRuleCount > 0 && remainingRuleCount == 0 }
    private var readinessFraction: Double { totalRuleCount > 0 ? Double(passedRuleCount) / Double(totalRuleCount) : 0 }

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
        let statusColor = allRulesPass ? SharedDesignTokens.statusVerified : SharedDesignTokens.statusWarning
        let headline = allRulesPass ? "已达到安全通过阈值" : "待调优：还差 \(remainingRuleCount) 项指标"
        let readoutCopy = allRulesPass ? payload.passReadout : payload.failReadout
        let symbolName = allRulesPass ? "checkmark.shield.fill" : "gauge.with.dots.needle.33percent"
        let strokeWidth: CGFloat = differentiateWithoutColor ? 2 : 1.5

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
                Text("\(passedRuleCount)/\(totalRuleCount)")
                    .font(SharedTypography.protocolBadge.monospacedDigit())
                    .foregroundStyle(statusColor)
                    .contentTransition(.numericText())
            }

            if !readoutCopy.isEmpty {
                Text(readoutCopy)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
            }

            progressMeterBar(tint: statusColor)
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
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: passedRuleCount)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(headline)，已完成 \(passedRuleCount) 项，共 \(totalRuleCount) 项。\(readoutCopy)")
    }

    private func progressMeterBar(tint: Color) -> some View {
        GeometryReader { proxy in
            let fillWidth = max(0, proxy.size.width * readinessFraction)
            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Capsule()
                    .fill(tint)
                    .frame(width: fillWidth)
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: readinessFraction)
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
        let zoneLabel = safeZoneLabel(for: rule, current: current)
        let zoneTone: SemanticStatusTone = inTarget ? .verified : .warning
        let zoneSymbol = inTarget ? "checkmark.circle.fill" : "exclamationmark.circle.fill"

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    Text(rule.label)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    SemanticStatusBadgeView(label: zoneLabel, tone: zoneTone, systemImage: zoneSymbol)
                }

                HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                    Text(formattedCurrent)
                        .font(SharedTypography.protocolCode.weight(.semibold).monospacedDigit())
                        .foregroundStyle(inTarget ? SharedDesignTokens.statusVerified : accentColor)
                        .contentTransition(.numericText())
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("安全区间 \(formatValue(rule.targetMin, step: safeStep, unit: ""))–\(formatValue(rule.targetMax, step: safeStep, unit: rule.unit))")
                        .font(SharedTypography.footnote.monospacedDigit())
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }

                Slider(
                    value: sliderBinding(for: rule, lower: rule.minValue, upper: safeUpper),
                    in: rule.minValue...safeUpper,
                    step: safeStep
                )
                .tint(inTarget ? SharedDesignTokens.statusVerified : accentColor)
                .disabled(isLocked)
                .accessibilityLabel(rule.label)
                .accessibilityValue("\(formattedCurrent)，\(zoneLabel)")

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
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let strokeColor = isOn ? accentColor.opacity(0.6) : SharedDesignTokens.borderHairline

        return HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text(rule.label)
                    .font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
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
        .overlay { shape.strokeBorder(strokeColor, lineWidth: isOn ? 1.5 : 1) }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(rule.label)，\(rule.detail)")
        .accessibilityValue(isOn ? "已开启" : "已关闭")
    }

    private func currentValue(for rule: SimSliderRule) -> Double {
        sliderValues[rule.id] ?? rule.initialValue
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
