import SwiftUI

/// Adaptive top progress header for `MicroLessonRunnerView` (`U-P1-2`).
/// Guarantees `linearProgressBar` retains at least `56pt` width across 320pt iPad Split View
/// and large Dynamic Type sizes by collapsing "AI 解析" to icon-only first, then stacking
/// the progress bar onto a dedicated second row at `.accessibility1+` or ultra-tight widths.
internal struct MicroLessonTopHeaderView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let chapter: ChapterIndexEntry
    private let palette: SharedDesignTokens.WorldSpacePalette
    private let currentStepNumber: Int
    private let totalStepCount: Int
    private let stepProgressFraction: Double
    private let activeStepTitle: String
    private let isSummaryOrPassed: Bool
    private let canGoToPreviousStep: Bool
    private let hasLoadedLesson: Bool
    private let isCurrentCardFavorited: Bool
    private let onTapClose: @MainActor () -> Void
    private let onTapPreviousStep: @MainActor () -> Void
    private let onTapAIExplain: @MainActor () -> Void
    private let onToggleFavorite: @MainActor () -> Void

    internal init(
        chapter: ChapterIndexEntry,
        palette: SharedDesignTokens.WorldSpacePalette,
        currentStepNumber: Int,
        totalStepCount: Int,
        stepProgressFraction: Double,
        activeStepTitle: String,
        isSummaryOrPassed: Bool,
        canGoToPreviousStep: Bool,
        hasLoadedLesson: Bool,
        isCurrentCardFavorited: Bool,
        onTapClose: @escaping @MainActor () -> Void,
        onTapPreviousStep: @escaping @MainActor () -> Void,
        onTapAIExplain: @escaping @MainActor () -> Void,
        onToggleFavorite: @escaping @MainActor () -> Void
    ) {
        self.chapter = chapter
        self.palette = palette
        self.currentStepNumber = currentStepNumber
        self.totalStepCount = totalStepCount
        self.stepProgressFraction = stepProgressFraction
        self.activeStepTitle = activeStepTitle
        self.isSummaryOrPassed = isSummaryOrPassed
        self.canGoToPreviousStep = canGoToPreviousStep
        self.hasLoadedLesson = hasLoadedLesson
        self.isCurrentCardFavorited = isCurrentCardFavorited
        self.onTapClose = onTapClose
        self.onTapPreviousStep = onTapPreviousStep
        self.onTapAIExplain = onTapAIExplain
        self.onToggleFavorite = onToggleFavorite
    }

    internal var body: some View {
        VStack(spacing: 4) {
            if dynamicTypeSize.isAccessibilitySize {
                stackedHeaderRow
            } else {
                ViewThatFits(in: .horizontal) {
                    singleLineHeaderRow(aiIconOnly: false)
                    singleLineHeaderRow(aiIconOnly: true)
                    stackedHeaderRow
                }
            }
            stepSubheaderRow
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12)
        .padding(.top, SharedDesignTokens.Space.xxs4)
        .padding(.bottom, 6)
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
        .background(SharedDesignTokens.canvasPrimary)
        .overlay(alignment: .bottom) {
            Rectangle().fill(SharedDesignTokens.borderHairline.opacity(0.65)).frame(height: 0.5)
        }
    }

    private func singleLineHeaderRow(aiIconOnly: Bool) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            closeButton
            if canGoToPreviousStep { previousStepButton }
            linearProgressBar
                .frame(minWidth: 56, idealWidth: 56, maxWidth: .infinity)
            stepCounterLabel
            if hasLoadedLesson { aiExplainTriggerButton(isIconOnly: aiIconOnly) }
            bookmarkButton
        }
    }

    private var stackedHeaderRow: some View {
        VStack(spacing: 6) {
            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                closeButton
                if canGoToPreviousStep { previousStepButton }
                Spacer(minLength: SharedDesignTokens.Space.xxs4)
                stepCounterLabel
                if hasLoadedLesson { aiExplainTriggerButton(isIconOnly: true) }
                bookmarkButton
            }
            linearProgressBar
                .frame(minWidth: 56, maxWidth: .infinity)
                .padding(.horizontal, SharedDesignTokens.Space.xs8)
        }
    }

    private var closeButton: some View {
        Button { onTapClose() } label: {
            Label("退出本课", systemImage: "xmark").labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var previousStepButton: some View {
        Button { onTapPreviousStep() } label: {
            Label("上一步", systemImage: "chevron.left")
                .labelStyle(.iconOnly)
                .font(SharedTypography.cardTitle.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("返回上一步")
    }

    private var stepCounterLabel: some View {
        Text("\(currentStepNumber)/\(totalStepCount)")
            .font(SharedTypography.protocolBadge).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
            .lineLimit(1).fixedSize(horizontal: true, vertical: false)
    }

    private var linearProgressBar: some View {
        let fillTint = isSummaryOrPassed ? SharedDesignTokens.statusVerified : palette.accent
        let fraction = max(0.08, min(1.0, stepProgressFraction))
        return GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(SharedDesignTokens.surfaceInset)
                Capsule().fill(fillTint).frame(width: max(12, proxy.size.width * fraction))
                    .overlay(alignment: .top) {
                        Capsule().fill(Color.white.opacity(0.24)).frame(height: 3).padding(.horizontal, 6).padding(.top, 2)
                    }
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: currentStepNumber)
            }
        }
        .frame(height: 10)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("课程进度")
        .accessibilityValue("第 \(currentStepNumber) 步，共 \(totalStepCount) 步，\(activeStepTitle)")
    }

    private var bookmarkButton: some View {
        Button { onToggleFavorite() } label: {
            Label(
                isCurrentCardFavorited ? "取消收藏知识卡" : "收藏知识卡",
                systemImage: isCurrentCardFavorited ? "bookmark.fill" : "bookmark"
            )
            .labelStyle(.iconOnly)
            .font(SharedTypography.cardTitle)
            .foregroundStyle(
                isCurrentCardFavorited
                    ? SharedDesignTokens.readableTerracotta(for: colorScheme)
                    : SharedDesignTokens.inkSecondary
            )
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .appSensoryFeedback(.selection, trigger: isCurrentCardFavorited)
    }

    private func aiExplainTriggerButton(isIconOnly: Bool) -> some View {
        let unitAccent = PathUnitVisualPalette.palette(for: chapter.pillar).readableForeground(for: colorScheme)
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return Button { onTapAIExplain() } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkles")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .accessibilityHidden(true)
                if !isIconOnly {
                    Text("AI 解析")
                        .font(SharedTypography.footnote.weight(.semibold))
                }
            }
            .foregroundStyle(unitAccent)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .padding(.horizontal, isIconOnly ? 7 : 9)
            .padding(.vertical, 5)
            .background { shape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(TactilePressButtonStyle())
        .accessibilityLabel("打开 AI 解析")
        .accessibilityHint("查看本课的分步拆解、代码示例与常见误区")
    }

    private var stepSubheaderRow: some View {
        HStack(spacing: 6) {
            Circle().fill(palette.accent).frame(width: 5, height: 5).accessibilityHidden(true)
            Text("\(chapter.pillar.learningUnitLabel) · \(chapter.code) ·")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .lineLimit(1)
            Text(activeStepTitle)
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, SharedDesignTokens.Space.xs8)
    }
}
