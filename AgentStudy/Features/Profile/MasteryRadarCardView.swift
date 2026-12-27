import SwiftUI

/// Pure SwiftUI `Canvas` 7-axis capability mastery radar driven strictly by real
/// `PillarMasterySummary` data ordered along `PillarID.learningOrder`.
/// Automatically switches to a crisp 7-row horizontal mastery breakdown at `.xxLarge`+ Dynamic Type sizes.
public struct MasteryRadarCardView: View {
    private struct AxisPoint: Identifiable, Hashable {
        let pillar: PillarID
        let shortLabel: String
        let score: Double
        let percentage: Int
        let isUnlocked: Bool
        var id: PillarID { pillar }
    }

    private let summaries: [PillarMasterySummary]
    private let attemptCount: Int
    private let unlockedPillars: Set<PillarID>
    private let activePillar: PillarID

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor

    public init(
        summaries: [PillarMasterySummary],
        attemptCount: Int,
        unlockedPillars: Set<PillarID>,
        activePillar: PillarID
    ) {
        self.summaries = summaries
        self.attemptCount = max(0, attemptCount)
        self.unlockedPillars = unlockedPillars
        self.activePillar = activePillar
    }

    public var body: some View {
        let points = orderedAxisPoints
        let accent = PathUnitVisualPalette.palette(for: activePillar)
            .readableForeground(for: colorScheme)

        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                headerRow(averagePercent: averageMasteryPercentage(points), accent: accent)

                if dynamicTypeSize >= .xxLarge {
                    accessibleBreakdownList(points: points, accent: accent)
                } else {
                    radarCanvas(points: points, accent: accent)
                        .frame(maxWidth: .infinity)
                        .frame(height: 256)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("七维能力掌握雷达图，平均掌握度 \(averageMasteryPercentage(points))%")
                        .accessibilityValue(voiceOverBreakdown(for: points))

                    if differentiateWithoutColor {
                        accessibleBreakdownList(points: points, accent: accent)
                    }
                }

                summaryFooter(points: points)
            }
        }
    }

    private var orderedAxisPoints: [AxisPoint] {
        let summaryByPillar = Dictionary(uniqueKeysWithValues: summaries.map { ($0.pillar, $0) })
        return PillarID.learningOrder.map { pillar in
            let raw = summaryByPillar[pillar]?.averageMasteryScore ?? 0.0
            let clamped = raw.isFinite ? min(1.0, max(0.0, raw)) : 0.0
            return AxisPoint(
                pillar: pillar,
                shortLabel: Self.axisLabel(for: pillar),
                score: clamped,
                percentage: Int((clamped * 100).rounded()),
                isUnlocked: unlockedPillars.contains(pillar)
            )
        }
    }

    private static func axisLabel(for pillar: PillarID) -> String {
        switch pillar {
        case .llmFoundations: "LLM 基础"
        case .agenticWorkflows: "工作流"
        case .reflectionPattern: "反思模式"
        case .toolUseMcp: "工具 MCP"
        case .evalsErrorAnalysis: "评测分析"
        case .planningMultiAgent: "规划协同"
        case .productionEngineering: "生产工程"
        }
    }

    private func averageMasteryPercentage(_ points: [AxisPoint]) -> Int {
        guard !points.isEmpty else { return 0 }
        let total = points.reduce(0.0) { $0 + $1.score }
        return Int(((total / Double(points.count)) * 100).rounded())
    }

    private func weakestUnlockedPoint(from points: [AxisPoint]) -> AxisPoint? {
        points
            .filter { $0.isUnlocked && $0.percentage < 85 }
            .min { lhs, rhs in
                lhs.score != rhs.score ? lhs.score < rhs.score : lhs.pillar.learningOrderIndex < rhs.pillar.learningOrderIndex
            }
    }

    private func headerRow(averagePercent: Int, accent: Color) -> some View {
        let titleView = Text("七维能力图谱")
            .font(.system(.headline, design: .rounded).weight(.bold))
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)

        let avgPill = Text("平均 \(averagePercent)%")
            .font(SharedTypography.protocolBadge)
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(accent)
            .padding(.horizontal, SharedDesignTokens.Space.xs8)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
            .background { Capsule().fill(accent.opacity(colorScheme == .dark ? 0.12 : 0.08)) }

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                titleView; Spacer(minLength: SharedDesignTokens.Space.xs8); avgPill
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                titleView; avgPill
            }
        }
    }

    private func radarCanvas(points: [AxisPoint], accent: Color) -> some View {
        let fillTint = accent.opacity(colorScheme == .dark ? 0.24 : 0.16)
        let ringTint = SharedDesignTokens.borderHairline
        let labelPrimary = SharedDesignTokens.inkPrimary
        let labelSecondary = SharedDesignTokens.inkSecondary
        let weakestPillar = weakestUnlockedPoint(from: points)?.pillar
        let animationSignature = points.map(\.percentage)

        return Canvas { context, size in
            let count = points.count
            guard count >= 3, size.width > 60, size.height > 60 else { return }

            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let side = min(size.width, size.height)
            let radius = max(40, min(side * 0.30, (size.width - 140) * 0.5))
            let stepAngle = (Double.pi * 2.0) / Double(count)

            func vertex(at index: Int, radialDistance: CGFloat) -> CGPoint {
                let angle = -Double.pi * 0.5 + stepAngle * Double(index)
                return CGPoint(
                    x: center.x + CGFloat(cos(angle)) * radialDistance,
                    y: center.y + CGFloat(sin(angle)) * radialDistance
                )
            }

            for ring in [0.33, 0.67, 1.0] {
                var ringPath = Path()
                for idx in 0..<count {
                    let pt = vertex(at: idx, radialDistance: radius * CGFloat(ring))
                    if idx == 0 { ringPath.move(to: pt) } else { ringPath.addLine(to: pt) }
                }
                ringPath.closeSubpath()
                context.stroke(ringPath, with: .color(ringTint.opacity(ring == 1.0 ? 0.95 : 0.7)), lineWidth: 1)
            }

            for idx in 0..<count {
                var spoke = Path()
                spoke.move(to: center)
                spoke.addLine(to: vertex(at: idx, radialDistance: radius))
                context.stroke(spoke, with: .color(ringTint.opacity(0.65)), lineWidth: 1)
            }

            var polygon = Path()
            for idx in 0..<count {
                let pt = vertex(at: idx, radialDistance: radius * CGFloat(max(0.06, points[idx].score)))
                if idx == 0 { polygon.move(to: pt) } else { polygon.addLine(to: pt) }
            }
            polygon.closeSubpath()
            context.fill(polygon, with: .color(fillTint))
            context.stroke(polygon, with: .color(accent), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            for idx in 0..<count {
                let item = points[idx]
                let dotCenter = vertex(at: idx, radialDistance: radius * CGFloat(max(0.06, item.score)))
                context.fill(Path(ellipseIn: CGRect(x: dotCenter.x - 3.5, y: dotCenter.y - 3.5, width: 7, height: 7)), with: .color(accent))

                let angle = -Double.pi * 0.5 + stepAngle * Double(idx)
                let isHighlighted = item.pillar == weakestPillar || item.percentage > 0
                let labelView = Text(item.shortLabel)
                    .font(.system(.caption, design: .rounded).weight(isHighlighted ? .semibold : .medium))
                    .foregroundStyle(isHighlighted ? labelPrimary : labelSecondary)
                context.draw(context.resolve(labelView), at: vertex(at: idx, radialDistance: radius + 11), anchor: Self.labelAnchor(forAngle: angle))
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: animationSignature)
    }

    private static func labelAnchor(forAngle angle: Double) -> UnitPoint {
        let cosVal = cos(angle)
        let sinVal = sin(angle)
        if sinVal < -0.88 { return .bottom }
        if sinVal > 0.78 {
            if cosVal > 0.2 { return .topLeading }
            if cosVal < -0.2 { return .topTrailing }
            return .top
        }
        if cosVal > 0.2 { return .leading }
        if cosVal < -0.2 { return .trailing }
        return .center
    }

    private func accessibleBreakdownList(points: [AxisPoint], accent: Color) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ForEach(points) { item in
                let barColor = item.isUnlocked ? accent : SharedDesignTokens.inkSecondary
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(item.shortLabel)
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        Text("\(item.percentage)%")
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    ZStack(alignment: .leading) {
                        Capsule().fill(SharedDesignTokens.surfaceInset)
                        Rectangle()
                            .fill(barColor)
                            .scaleEffect(x: max(item.score > 0 ? 0.04 : 0, item.score), y: 1, anchor: .leading)
                            .clipShape(Capsule())
                    }
                    .frame(height: 6)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(item.pillar.shortTitle)，掌握度 \(item.percentage)%")
            }
        }
    }

    private func summaryFooter(points: [AxisPoint]) -> some View {
        let average = averageMasteryPercentage(points)
        let hintText = weakestUnlockedPoint(from: points).map { "薄弱提示：\($0.shortLabel)（\($0.percentage)%）" } ?? "已解锁单元掌握稳固"

        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                footerMetric("平均 \(average)%", symbol: "chart.bar.fill")
                footerMetric("累计 \(attemptCount) 次作答", symbol: "checkmark.bubble.fill")
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(hintText)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                footerMetric("平均 \(average)% · 累计 \(attemptCount) 次作答", symbol: "chart.bar.fill")
                Text(hintText)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, SharedDesignTokens.Space.xxs4)
    }

    private func footerMetric(_ text: String, symbol: String) -> some View {
        Label(text, systemImage: symbol)
            .font(SharedTypography.footnote)
            .monospacedDigit()
            .foregroundStyle(SharedDesignTokens.inkSecondary)
    }

    private func voiceOverBreakdown(for points: [AxisPoint]) -> String {
        let details = points.map { "\($0.shortLabel) \($0.percentage)%" }.joined(separator: "，")
        return "累计 \(attemptCount) 次作答。各维度：\(details)"
    }
}
