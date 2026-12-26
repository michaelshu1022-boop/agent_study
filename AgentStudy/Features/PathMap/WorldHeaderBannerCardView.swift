import SwiftUI

/// Active world summary banner displaying world identity, mastery crest,
/// animated completion progress, and quick-launch CTA.
internal struct WorldHeaderBannerCardView: View {
    private let world: WorldSummary
    private let completedCount: Int
    private let totalMinutes: Int
    private let focusChapter: ChapterIndexEntry?
    private let isWorldCompleted: Bool
    private let onLaunchFocusChapter: @MainActor (ChapterIndexEntry) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .title2) private var iconSize: CGFloat = 48

    internal init(
        world: WorldSummary,
        completedCount: Int,
        totalMinutes: Int,
        focusChapter: ChapterIndexEntry?,
        isWorldCompleted: Bool,
        onLaunchFocusChapter: @escaping @MainActor (ChapterIndexEntry) -> Void
    ) {
        self.world = world
        self.completedCount = max(0, completedCount)
        self.totalMinutes = max(0, totalMinutes)
        self.focusChapter = focusChapter
        self.isWorldCompleted = isWorldCompleted
        self.onLaunchFocusChapter = onLaunchFocusChapter
    }

    internal var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: world.id.rawValue)

        CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                identityHeader(palette: palette)

                Text(world.tagline)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)

                masteryCrestStrip(palette: palette)
                progressSection(palette: palette)

                if let chapter = focusChapter {
                    launchActionSection(for: chapter, palette: palette)
                }
            }
        }
    }

    private func identityHeader(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                worldTitleCluster(palette: palette)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                worldProgressBadge(palette: palette)
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                worldTitleCluster(palette: palette)
                worldProgressBadge(palette: palette)
            }
        }
    }

    private func worldTitleCluster(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let clampedIconSize = min(max(iconSize, 40), 64)

        return HStack(alignment: .center, spacing: SharedDesignTokens.Space.compact12) {
            RaycastSquircleIconView(
                symbolName: world.id.symbolName,
                palette: palette,
                size: clampedIconSize
            )

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                Text("共 \(world.chapters.count) 节微课 · 约 \(totalMinutes) 分钟")
                    .font(SharedTypography.protocolBadge)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                Text("\(world.id.worldCode) · \(world.title)")
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
            }
        }
    }

    private func worldProgressBadge(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> SemanticStatusBadgeView {
        if isWorldCompleted {
            return SemanticStatusBadgeView(
                label: "本世界已满贯",
                tone: .verified,
                systemImage: "checkmark.seal.fill"
            )
        }
        if completedCount > 0 {
            return SemanticStatusBadgeView(
                label: "已完成 \(completedCount)/\(world.chapters.count)",
                tone: .accent(palette.accent),
                systemImage: "flag.checkered"
            )
        }
        return SemanticStatusBadgeView(
            label: "0/\(world.chapters.count) 待起航",
            tone: .neutral,
            systemImage: "safari.fill"
        )
    }

    private func masteryCrestStrip(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let shape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )
        let badgeTint = isWorldCompleted ? SharedDesignTokens.statusVerified : palette.accent
        let badgeTitle = Self.masteryBadgeTitle(for: world.id)

        return HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
            Image(systemName: isWorldCompleted ? "rosette" : "medal.fill")
                .font(SharedTypography.footnote)
                .foregroundStyle(badgeTint)
                .accessibilityHidden(true)

            Text(isWorldCompleted ? "已获通关勋章：\(badgeTitle)" : "通关勋章目标：\(badgeTitle)")
                .font(SharedTypography.footnote.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.vertical, SharedDesignTokens.Space.xs8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            shape.fill(SharedDesignTokens.surfaceInset)
        }
        .overlay {
            shape.strokeBorder(
                isWorldCompleted
                    ? SharedDesignTokens.statusVerified.opacity(0.35)
                    : SharedDesignTokens.borderHairline,
                lineWidth: 1
            )
        }
    }

    private func progressSection(
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let trackShape = Capsule()
        let fillTint = isWorldCompleted ? SharedDesignTokens.statusVerified : palette.accent

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("已完成 \(completedCount) / \(world.chapters.count) 节")
                        .font(SharedTypography.footnote.weight(.medium))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(SharedDesignTokens.inkSecondary)

                    Spacer(minLength: SharedDesignTokens.Space.xs8)

                    Text("\(progressPercent)%")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("已完成 \(completedCount) / \(world.chapters.count) 节")
                        .font(SharedTypography.footnote.weight(.medium))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(SharedDesignTokens.inkSecondary)

                    Text("完成度 \(progressPercent)%")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }

            ZStack(alignment: .leading) {
                trackShape
                    .fill(SharedDesignTokens.surfaceInset)
                    .overlay {
                        trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1)
                    }

                Rectangle()
                    .fill(fillTint)
                    .scaleEffect(x: progressRatio, y: 1, anchor: .leading)
                    .clipShape(trackShape)
            }
            .frame(height: 10)
        }
        .animation(
            SharedDesignTokens.snappySpring(reduceMotion: reduceMotion),
            value: completedCount
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(world.title)学习进度")
        .accessibilityValue(
            "已完成 \(completedCount) 节，共 \(world.chapters.count) 节，完成度百分之 \(progressPercent)"
        )
    }

    private func launchActionSection(
        for chapter: ChapterIndexEntry,
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let buttonShape = RoundedRectangle(
            cornerRadius: SharedDesignTokens.Radius.inset,
            style: .continuous
        )
        let activeForeground: Color = colorScheme == .dark
            ? SharedDesignTokens.canvasPrimary
            : SharedDesignTokens.inkPrimary
        let iconForeground = isWorldCompleted ? palette.accent : activeForeground
        let labelForeground = isWorldCompleted ? SharedDesignTokens.inkPrimary : activeForeground

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("当前聚焦：第 \(chapter.code) 节 · \(chapter.title)")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)

            Button {
                onLaunchFocusChapter(chapter)
            } label: {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: ctaSymbolName)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(iconForeground)
                        .accessibilityHidden(true)

                    Text(ctaTitle(for: chapter))
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .monospacedDigit()
                        .foregroundStyle(labelForeground)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, SharedDesignTokens.Space.sm16)
                .padding(.vertical, SharedDesignTokens.Space.compact12)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .background {
                    if isWorldCompleted {
                        ZStack {
                            buttonShape.fill(SharedDesignTokens.surfaceCard)
                            buttonShape.fill(palette.accent.opacity(0.08))
                        }
                    } else {
                        buttonShape.fill(SharedDesignTokens.accentTerracotta)
                    }
                }
                .overlay {
                    if isWorldCompleted {
                        buttonShape.strokeBorder(palette.accent, lineWidth: 1.5)
                    }
                }
            }
            .buttonStyle(TactilePressButtonStyle())
            .contentShape(.rect)
            .accessibilityLabel("\(ctaTitle(for: chapter))，\(chapter.title)")
            .accessibilityHint("轻点立即打开第 \(chapter.code) 节微课")
        }
    }

    private var progressRatio: CGFloat {
        guard !world.chapters.isEmpty else { return 0 }
        let clamped = min(completedCount, world.chapters.count)
        return CGFloat(clamped) / CGFloat(world.chapters.count)
    }

    private var progressPercent: Int {
        Int((progressRatio * 100).rounded())
    }

    private var ctaSymbolName: String {
        if isWorldCompleted {
            return "arrow.counterclockwise.circle.fill"
        }
        return completedCount == 0 ? "play.fill" : "arrow.right.circle.fill"
    }

    private func ctaTitle(for chapter: ChapterIndexEntry) -> String {
        if isWorldCompleted {
            return "全通关 · 重温第 \(chapter.code) 节"
        }
        if completedCount == 0 {
            return "开启第 \(chapter.code) 节 · \(chapter.estimatedMinutes) 分钟开搞"
        }
        return "继续第 \(chapter.code) 节 · \(chapter.estimatedMinutes) 分钟开搞"
    }

    private static func masteryBadgeTitle(for pillar: PillarID) -> String {
        switch pillar {
        case .mcp:
            return "插排防炸与反投毒鉴毒师"
        case .skills:
            return "渐进式省脑大师"
        case .a2a:
            return "黑盒主权外交官"
        case .agentHarness:
            return "猛兽驯化与评测架构师"
        case .multiAgent:
            return "五权分立总调度官"
        case .frontierTopics:
            return "反作弊法医与双脑防御先锋"
        case .reactLoopLangGraph:
            return "有界循环与图引擎驾驭师"
        case .piDeepSeekHarness:
            return "极简魔改与十倍缓存炼金师"
        case .careerInterviewArena:
            return "L2 初中级 Agent 工程师通关认证"
        }
    }
}
