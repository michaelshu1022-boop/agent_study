import SwiftUI

/// `What Can I Build` hub displaying all 7 unit capstone projects ordered by
/// `PillarID.learningOrder` with live objective rubric status and progress.
public struct BuildProjectsHubView: View {
    private let appState: AppStateStore
    private let onSelectProject: (@MainActor (PillarID) -> Void)?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(
        appState: AppStateStore,
        onSelectProject: (@MainActor (PillarID) -> Void)? = nil
    ) {
        self.appState = appState
        self.onSelectProject = onSelectProject
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                summaryCard
                projectsSection
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.top, SharedDesignTokens.Space.sm16)
            .padding(.bottom, SharedDesignTokens.Space.xl48)
        }
        .scrollIndicators(.hidden)
        .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
        .navigationTitle("实战项目")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var summaryCard: some View {
        let projects = CapstoneProjectCatalog.allProjects
        let totalProjects = max(1, projects.count)
        let verifiedCount = appState.verifiedCapstoneCount
        let completedChecks = appState.totalCompletedCapstoneChecks
        let totalChecks = max(1, appState.totalCapstoneChecks)
        let overallRatio = min(1.0, max(0.0, Double(completedChecks) / Double(totalChecks)))
        let activeAccent = PathUnitVisualPalette.palette(for: appState.activePillar)
            .readableForeground(for: colorScheme)
        let summaryTone: SemanticStatusTone = verifiedCount == totalProjects
            ? .verified
            : (completedChecks > 0 ? .accent(activeAccent) : .neutral)
        let badgeLabel = verifiedCount == totalProjects
            ? "全部达标"
            : "核验进度 \(Int((overallRatio * 100.0).rounded()))%"
        let badgeSymbol = verifiedCount == totalProjects ? "checkmark.seal.fill" : "hammer.fill"

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                        summaryTitle(verifiedCount: verifiedCount, totalProjects: totalProjects)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        SemanticStatusBadgeView(label: badgeLabel, tone: summaryTone, systemImage: badgeSymbol)
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        summaryTitle(verifiedCount: verifiedCount, totalProjects: totalProjects)
                        SemanticStatusBadgeView(label: badgeLabel, tone: summaryTone, systemImage: badgeSymbol)
                    }
                }

                Text("已完成 \(completedChecks)/\(totalChecks) 项客观验收标准。每个单元均配套可交付的 2026 Agent 工程规格与核验清单。")
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                progressBar(
                    ratio: overallRatio,
                    tint: verifiedCount == totalProjects ? SharedDesignTokens.statusVerified : activeAccent
                )
            }
        }
    }

    private func summaryTitle(verifiedCount: Int, totalProjects: Int) -> some View {
        Text("已达标 \(verifiedCount)/\(totalProjects) 个实战项目")
            .font(.system(.headline, design: .rounded).weight(.bold))
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(SharedDesignTokens.inkPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    private var projectsSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("\(CapstoneProjectCatalog.allProjects.count) 单元可交付项目")
                .font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .accessibilityAddTraits(.isHeader)

            ForEach(CapstoneProjectCatalog.allProjects) { project in
                projectRow(for: project)
            }
        }
    }

    private func projectRow(for project: CapstoneProjectSpec) -> some View {
        let completedIDs = appState.completedCapstoneCheckIDs(for: project.id)
        let result = CapstoneEvaluationEngine.evaluate(project: project, completedCheckIDs: completedIDs)
        let unitAccent = PathUnitVisualPalette.palette(for: project.pillar)
            .readableForeground(for: colorScheme)
        let barTint = result.status == .verified ? SharedDesignTokens.statusVerified : unitAccent
        let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let unitMeta = "\(project.pillar.learningUnitLabel) · 约 \(project.estimatedHours) 小时"
        let progressText = "已通过 \(result.completedCount)/\(result.totalCount) 项"

        return Button {
            openProject(project.pillar)
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: project.pillar.symbolName)
                    .font(.system(.headline, design: .rounded).weight(.semibold))
                    .foregroundStyle(unitAccent)
                    .frame(width: 36, height: 36)
                    .background {
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(unitAccent.opacity(colorScheme == .dark ? 0.14 : 0.09))
                    }
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            rowUnitLabel(unitMeta)
                            Spacer(minLength: SharedDesignTokens.Space.xxs4)
                            statusBadge(for: result.status, accent: unitAccent)
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            rowUnitLabel(unitMeta)
                            statusBadge(for: result.status, accent: unitAccent)
                        }
                    }

                    Text(project.title)
                        .font(.system(.subheadline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)

                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: SharedDesignTokens.Space.xs8) {
                            progressBar(ratio: result.completionRatio, tint: barTint)
                                .frame(minWidth: 56, idealWidth: 72, maxWidth: .infinity)
                            Text(progressText)
                                .font(SharedTypography.footnote)
                                .monospacedDigit()
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                                .lineLimit(1)
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            progressBar(ratio: result.completionRatio, tint: barTint)
                            Text(progressText)
                                .font(SharedTypography.footnote)
                                .monospacedDigit()
                                .foregroundStyle(SharedDesignTokens.inkSecondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                }

                Image(systemName: "chevron.right")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .padding(.top, 10)
                    .accessibilityHidden(true)
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { rowShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { rowShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("\(project.pillar.learningUnitLabel)，\(project.title)，状态\(result.status.displayTitle)，\(progressText)")
        .accessibilityHint("轻点查看项目规格与客观验收清单")
    }

    private func rowUnitLabel(_ text: String) -> some View {
        Text(text)
            .font(SharedTypography.footnote)
            .foregroundStyle(SharedDesignTokens.inkSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func statusBadge(for status: CapstoneVerificationStatus, accent: Color) -> some View {
        let tone: SemanticStatusTone
        switch status {
        case .verified: tone = .verified
        case .readyForReview: tone = .warning
        case .inProgress: tone = .accent(accent)
        case .notStarted: tone = .neutral
        }
        return SemanticStatusBadgeView(
            label: status.displayTitle,
            tone: tone,
            systemImage: status.symbolName
        )
    }

    private func progressBar(ratio: Double, tint: Color) -> some View {
        let clamped = min(1.0, max(0.0, ratio))
        return ZStack(alignment: .leading) {
            Capsule().fill(SharedDesignTokens.surfaceInset)
            Rectangle()
                .fill(tint)
                .scaleEffect(x: clamped, y: 1, anchor: .leading)
                .clipShape(Capsule())
        }
        .frame(height: 6)
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: clamped)
    }

    private func openProject(_ pillar: PillarID) {
        if let onSelectProject {
            onSelectProject(pillar)
        } else {
            appState.push(.buildProjectDetail(pillar), on: appState.selectedTab)
        }
    }
}
