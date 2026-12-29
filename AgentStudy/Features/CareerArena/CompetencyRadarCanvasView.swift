import SwiftUI

/// Seven-axis competency radar powered by pure SwiftUI `Canvas` + `Path`,
/// paired with `L0-L3` readiness verdict, a single Primary CTA targeting the weakest pillar,
/// and a progressive-disclosure self-audit checklist sheet.
public struct CompetencyRadarCanvasView: View {
    private let report: CareerReadinessReport
    private let completedSelfAuditIDs: Set<String>
    private let onToggleSelfAudit: @MainActor (String) -> Void
    private let onJumpToWeakestPillar: @MainActor (PillarID) -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @State private var isSelfAuditSheetPresented = false
    @State private var primaryTriggerCount = 0

    public init(
        report: CareerReadinessReport,
        completedSelfAuditIDs: Set<String>,
        onToggleSelfAudit: @escaping @MainActor (String) -> Void,
        onJumpToWeakestPillar: @escaping @MainActor (PillarID) -> Void
    ) {
        self.report = report
        self.completedSelfAuditIDs = completedSelfAuditIDs
        self.onToggleSelfAudit = onToggleSelfAudit
        self.onJumpToWeakestPillar = onJumpToWeakestPillar
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            readinessSummaryCard
            radarCanvasCard
            primaryWeakestCTA
        }
        .sheet(isPresented: $isSelfAuditSheetPresented) {
            selfAuditSheetContent
                .presentationDetents([.medium, .large])
                .presentationDragIndicator(.visible)
        }
        .appSensoryFeedback(.selection, trigger: primaryTriggerCount)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var levelTone: SemanticStatusTone {
        switch report.level {
        case .l0Explorer: .neutral
        case .l1JuniorBuilder: .warning
        case .l2ProductionEngineer, .l3SystemArchitect: .verified
        }
    }

    private var readinessSummaryCard: some View {
        let badge = SemanticStatusBadgeView(
            label: "\(report.level.code) · \(report.level.chineseTitle)", tone: levelTone, systemImage: "seal.fill"
        )
        let scoreLabel = Text("综合评分 \(report.overallPercentage)%")
            .font(SharedTypography.protocolBadge)
            .foregroundStyle(SharedDesignTokens.inkPrimary)
        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                        badge
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        scoreLabel
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        badge
                        scoreLabel
                    }
                }
                Text(report.level.roleSummary)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(report.level.nextMilestoneHint)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func shortRadarLabel(for pillar: PillarID) -> String {
        switch pillar {
        case .llmFoundations: "LLM 入门"
        case .agenticWorkflows: "工作流"
        case .reflectionPattern: "反思模式"
        case .toolUseMcp: "工具 MCP"
        case .evalsErrorAnalysis: "评测分析"
        case .planningMultiAgent: "规划协作"
        case .productionEngineering: "生产工程"
        }
    }

    private var radarCanvasCard: some View {
        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                let radarTitle = Text("能力维度评估")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                let selfAuditButton = Button {
                    isSelfAuditSheetPresented = true
                } label: {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: "checklist")
                            .font(SharedTypography.footnote)
                            .accessibilityHidden(true)
                        Text("自评 \(completedSelfAuditIDs.count)/\(CareerReadinessEngine.selfAuditItems.count)")
                            .font(SharedTypography.protocolBadge)
                    }
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
                }
                .buttonStyle(TactilePressButtonStyle())
                .accessibilityLabel("打开工程能力自评清单，当前已完成 \(completedSelfAuditIDs.count) 项")

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        radarTitle
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        selfAuditButton
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        radarTitle
                        selfAuditButton
                    }
                }

                if dynamicTypeSize >= .xxLarge {
                    accessibleBreakdownList
                } else {
                    radarCanvas
                        .frame(maxWidth: .infinity)
                        .frame(height: 288)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("能力维度评估图，当前等级 \(report.level.code) \(report.level.chineseTitle)")
                        .accessibilityValue(radarAccessibilitySummary)
                }

                highlightStrip

                if differentiateWithoutColor && dynamicTypeSize < .xxLarge {
                    numericReadoutGrid
                }
            }
        }
    }

    private var radarCanvas: some View {
        let axes = report.axes
        let weakest = report.weakestPillar
        let fillTint = SharedDesignTokens.accentTerracotta.opacity(0.22)
        let strokeTint = SharedDesignTokens.accentTerracotta
        let ringTint = SharedDesignTokens.borderHairline
        let labelPrimary = SharedDesignTokens.inkPrimary
        let labelSecondary = SharedDesignTokens.inkSecondary

        return Canvas { context, size in
            let count = axes.count
            guard count >= 3, size.width > 40, size.height > 40 else { return }

            let center = CGPoint(x: size.width * 0.5, y: size.height * 0.5)
            let radius = size.width < 320
                ? max(24, min(size.width * 0.24, size.height * 0.30))
                : max(24, min(size.width, size.height) * 0.31)
            let stepAngle = (Double.pi * 2.0) / Double(count)

            func point(at index: Int, fraction: Double) -> CGPoint {
                let angle = -Double.pi * 0.5 + stepAngle * Double(index)
                let dist = radius * CGFloat(fraction)
                return CGPoint(
                    x: center.x + CGFloat(cos(angle)) * dist,
                    y: center.y + CGFloat(sin(angle)) * dist
                )
            }

            for ring in [0.25, 0.50, 0.75, 1.0] {
                var ringPath = Path()
                for idx in 0..<count {
                    let pt = point(at: idx, fraction: ring)
                    if idx == 0 { ringPath.move(to: pt) } else { ringPath.addLine(to: pt) }
                }
                ringPath.closeSubpath()
                context.stroke(ringPath, with: .color(ringTint), lineWidth: 1)
            }

            for idx in 0..<count {
                var spoke = Path()
                spoke.move(to: center)
                spoke.addLine(to: point(at: idx, fraction: 1.0))
                context.stroke(spoke, with: .color(ringTint.opacity(0.75)), lineWidth: 1)
            }

            var dataPath = Path()
            for idx in 0..<count {
                let value = max(0.08, axes[idx].normalizedScore)
                let pt = point(at: idx, fraction: value)
                if idx == 0 { dataPath.move(to: pt) } else { dataPath.addLine(to: pt) }
            }
            dataPath.closeSubpath()
            context.fill(dataPath, with: .color(fillTint))
            context.stroke(
                dataPath,
                with: .color(strokeTint),
                style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)
            )

            for idx in 0..<count {
                let axis = axes[idx]
                let pt = point(at: idx, fraction: max(0.08, axis.normalizedScore))
                context.fill(Path(ellipseIn: CGRect(x: pt.x - 3.5, y: pt.y - 3.5, width: 7, height: 7)), with: .color(strokeTint))
                let tagText = Text("\(shortRadarLabel(for: axis.pillar)) \(axis.percentage)%")
                    .font(SharedTypography.footnote.weight(.medium))
                    .foregroundStyle(axis.pillar == weakest ? labelPrimary : labelSecondary)
                let resolved = context.resolve(tagText)
                let textSize = resolved.measure(in: size)
                let rawPoint = point(at: idx, fraction: 1.28)
                let minX = textSize.width * 0.5 + 4
                let maxX = max(minX, size.width - textSize.width * 0.5 - 4)
                let minY = textSize.height * 0.5 + 4
                let maxY = max(minY, size.height - textSize.height * 0.5 - 4)
                let drawPoint = CGPoint(
                    x: min(max(rawPoint.x, minX), maxX),
                    y: min(max(rawPoint.y, minY), maxY)
                )
                context.draw(resolved, at: drawPoint, anchor: .center)
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: report)
    }

    private var accessibleBreakdownList: some View {
        let weakest = report.weakestPillar
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ForEach(report.axes) { axis in
                let barColor = axis.pillar == weakest ? SharedDesignTokens.statusWarning : SharedDesignTokens.accentTerracotta
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        Text(shortRadarLabel(for: axis.pillar))
                            .font(.system(.subheadline, design: .rounded).weight(.semibold))
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        Text("\(axis.percentage)% · \(axis.completedLessons)/\(axis.totalLessons)")
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    ZStack(alignment: .leading) {
                        Capsule().fill(SharedDesignTokens.surfaceInset)
                        Rectangle()
                            .fill(barColor)
                            .scaleEffect(x: max(axis.normalizedScore > 0 ? 0.04 : 0, axis.normalizedScore), y: 1, anchor: .leading)
                            .clipShape(Capsule())
                    }
                    .frame(height: 6)
                }
                .accessibilityElement(children: .combine)
                .accessibilityLabel("\(axis.pillar.shortTitle)，掌握度 \(axis.percentage)%，已完成 \(axis.completedLessons) 节，共 \(axis.totalLessons) 节")
            }
        }
    }

    private var highlightStrip: some View {
        let strongestBadge = SemanticStatusBadgeView(
            label: "优势项：\(report.strongestPillar.shortTitle)",
            tone: .verified,
            systemImage: "arrow.up.right.circle.fill"
        )
        let weakestBadge = SemanticStatusBadgeView(
            label: "待提升：\(report.weakestPillar.shortTitle)",
            tone: .warning,
            systemImage: "flag.fill"
        )
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                strongestBadge
                Spacer(minLength: SharedDesignTokens.Space.xxs4)
                weakestBadge
            }
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                strongestBadge
                weakestBadge
            }
        }
    }

    private var numericReadoutGrid: some View {
        let columns = [GridItem(.adaptive(minimum: 132), spacing: SharedDesignTokens.Space.xs8)]
        return LazyVGrid(columns: columns, alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ForEach(report.axes) { axis in
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Text(shortRadarLabel(for: axis.pillar))
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                        .lineLimit(1)
                    Text("\(axis.percentage)%")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                    Spacer(minLength: 0)
                    Text("\(axis.completedLessons)/\(axis.totalLessons)")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                .padding(.vertical, SharedDesignTokens.Space.xxs4)
                .background(
                    RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
                        .fill(SharedDesignTokens.surfaceInset)
                )
            }
        }
    }

    private var primaryWeakestCTA: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        return Button {
            primaryTriggerCount += 1
            onJumpToWeakestPillar(report.weakestPillar)
        } label: {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: "arrow.forward.circle.fill")
                    .font(SharedTypography.cardTitle)
                    .accessibilityHidden(true)
                Text("优先补齐：\(report.weakestPillar.shortTitle)")
                    .font(SharedTypography.cardTitle)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .foregroundStyle(onTerracottaForeground)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(shape.fill(SharedDesignTokens.accentTerracotta))
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var selfAuditSheetContent: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                    Text("勾选已具备可复现代码或线上实践经验的工程项，将实时计入 L0–L3 能力等级。")
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)

                    ForEach(CareerReadinessEngine.selfAuditItems) { item in
                        let isChecked = completedSelfAuditIDs.contains(item.id)
                        Button {
                            onToggleSelfAudit(item.id)
                        } label: {
                            CraftSurfaceCardView(isInset: isChecked) {
                                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                                        .font(SharedTypography.cardTitle)
                                        .foregroundStyle(
                                            isChecked ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary
                                        )
                                        .accessibilityHidden(true)
                                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                                        Text(item.title)
                                            .font(SharedTypography.cardTitle)
                                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                                        Text(item.detail)
                                            .font(SharedTypography.footnote)
                                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                                    }
                                }
                            }
                        }
                        .buttonStyle(TactilePressButtonStyle())
                        .accessibilityLabel("\(item.title)，\(isChecked ? "已完成" : "未勾选")")
                    }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("工程能力自评清单")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { isSelfAuditSheetPresented = false }
                }
            }
        }
    }

    private var radarAccessibilitySummary: String {
        let axisDescriptions = report.axes.map { "\($0.pillar.shortTitle) \($0.percentage)%" }.joined(separator: "，")
        return "综合评分 \(report.overallPercentage)%，待提升 \(report.weakestPillar.shortTitle)，优势项 \(report.strongestPillar.shortTitle)。各单元：\(axisDescriptions)"
    }
}
