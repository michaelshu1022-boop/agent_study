import SwiftUI

/// Live WYSIWYG previews for all four First-Principles Home Screen & Lock Screen widget families
/// (Small / Medium / Large / Lock Screen), honoring surface finishes, Display P3 world palettes,
/// and strict 2-second glance signal budgets with zero dashboard bloat.
public struct StudioWidgetPreviewCards: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme

    private let stageMode: StudioPreviewStageMode
    private let snapshot: WidgetStudySnapshot
    private let flashcard: FlashcardItem
    private let isFlipped: Bool
    private let onToggleFlip: @MainActor () -> Void

    public init(
        stageMode: StudioPreviewStageMode,
        snapshot: WidgetStudySnapshot,
        flashcard: FlashcardItem,
        isFlipped: Bool,
        onToggleFlip: @escaping @MainActor () -> Void
    ) {
        self.stageMode = stageMode
        self.snapshot = snapshot
        self.flashcard = flashcard
        self.isFlipped = isFlipped
        self.onToggleFlip = onToggleFlip
    }

    private var palette: SharedDesignTokens.WorldSpacePalette {
        SharedDesignTokens.spacePalette(for: snapshot.effectiveThemeKey)
    }

    private var focusMode: WidgetStudySnapshot.FocusActionMode {
        snapshot.studioPreference.focusMode
    }

    private var surfaceFinish: WidgetStudySnapshot.SurfaceFinish {
        snapshot.studioPreference.surfaceFinish
    }

    private var onTerracottaInk: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    public var body: some View {
        Group {
            switch stageMode {
            case .widgetSmall:
                smallWidgetCard
            case .widgetMedium:
                mediumWidgetCard
            case .widgetLarge:
                largeWidgetCard
            case .lockScreen, .dynamicIsland, .padFloatingCapsule:
                lockScreenAccessoryPreview
            }
        }
        .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: stageMode)
        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: isFlipped)
    }

    private var smallWidgetCard: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: focusMode.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(focusMode.displayTitle)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Text(primarySignalHeadline)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 0)

            Button(action: onToggleFlip) {
                Text(actionChipTitle)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(onTerracottaInk)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.accentTerracotta)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityLabel("预览小号组件主操作：\(actionChipTitle)")
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(width: 176, height: 176, alignment: .leading)
        .background { widgetSurfaceFill(cornerRadius: SharedDesignTokens.Radius.card) }
        .overlay { widgetSurfaceStroke(cornerRadius: SharedDesignTokens.Radius.card) }
    }

    private var mediumWidgetCard: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: focusMode.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text(focusMode.displayTitle)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Spacer(minLength: SharedDesignTokens.Space.xs8)
                Text(snapshot.nextChapterCode)
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            Text(primarySignalHeadline)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Button(action: onToggleFlip) {
                    Label(actionChipTitle, systemImage: focusMode.symbolName)
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(onTerracottaInk)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .background(
                            RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                                .fill(SharedDesignTokens.accentTerracotta)
                        )
                }
                .buttonStyle(TactilePressButtonStyle())

                Text(secondarySignalCaption)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.surfaceInset)
                    )
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 344, minHeight: 164, alignment: .leading)
        .background { widgetSurfaceFill(cornerRadius: SharedDesignTokens.Radius.card) }
        .overlay { widgetSurfaceStroke(cornerRadius: SharedDesignTokens.Radius.card) }
    }

    private var largeWidgetCard: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                RaycastSquircleIconView(
                    symbolName: snapshot.activePillar.symbolName,
                    palette: palette,
                    size: 36
                )
                VStack(alignment: .leading, spacing: 2) {
                    Text("继续学习 · 第 \(snapshot.nextChapterCode) 课")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                    Text(snapshot.nextChapterTitle)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(2)
                }
            }

            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text(isFlipped ? "要点解析" : "每日闪卡")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                Text(isFlipped ? flashcard.takeaway : flashcard.prompt)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(SharedDesignTokens.Space.compact12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                    .fill(SharedDesignTokens.surfaceInset)
            )

            Button(action: onToggleFlip) {
                Label(actionChipTitle, systemImage: focusMode.symbolName)
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(onTerracottaInk)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background(
                        RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
                            .fill(SharedDesignTokens.accentTerracotta)
                    )
            }
            .buttonStyle(TactilePressButtonStyle())
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 344, alignment: .leading)
        .background { widgetSurfaceFill(cornerRadius: SharedDesignTokens.Radius.card) }
        .overlay { widgetSurfaceStroke(cornerRadius: SharedDesignTokens.Radius.card) }
    }

    private var lockScreenAccessoryPreview: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                Image(systemName: focusMode.symbolName)
                    .font(SharedTypography.footnote)
                    .foregroundStyle(palette.accent)
                    .accessibilityHidden(true)
                Text("锁屏组件 · \(focusMode.displayTitle)")
                    .font(SharedTypography.protocolBadge)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
            }

            HStack(spacing: SharedDesignTokens.Space.sm16) {
                VStack(spacing: 4) {
                    Image(systemName: snapshot.activePillar.symbolName)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text("\(snapshot.completedChapters)/\(snapshot.totalChapters)")
                        .font(SharedTypography.protocolBadge)
                        .monospacedDigit()
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .frame(width: 72, height: 72)
                .background(Circle().fill(SharedDesignTokens.surfaceInset))
                .overlay(Circle().strokeBorder(palette.accent.opacity(0.45), lineWidth: 1.5))

                VStack(alignment: .leading, spacing: 4) {
                    Text(primarySignalHeadline)
                        .font(SharedTypography.subheadline.weight(.semibold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineLimit(2)
                    Text(secondarySignalCaption)
                        .font(SharedTypography.footnote)
                        .foregroundStyle(SharedDesignTokens.inkSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(SharedDesignTokens.Space.sm16)
        .frame(maxWidth: 344, alignment: .leading)
        .background { widgetSurfaceFill(cornerRadius: SharedDesignTokens.Radius.card) }
        .overlay { widgetSurfaceStroke(cornerRadius: SharedDesignTokens.Radius.card) }
    }

    private var primarySignalHeadline: String {
        switch focusMode {
        case .flashcardFlip:
            isFlipped ? flashcard.takeaway : flashcard.prompt
        case .nextLesson:
            "第 \(snapshot.nextChapterCode) 课 · \(snapshot.nextChapterTitle)"
        case .quickReview30s:
            snapshot.dueReviewCount > 0
                ? "今日待复习 \(snapshot.dueReviewCount) 张闪卡"
                : "今日复习已完成，可随时巩固重点"
        }
    }

    private var actionChipTitle: String {
        if focusMode == .flashcardFlip {
            return isFlipped ? "查看题目" : focusMode.conciseActionLabel
        }
        return focusMode.conciseActionLabel
    }

    private var secondarySignalCaption: String {
        switch focusMode {
        case .flashcardFlip:
            "章节 · \(flashcard.chapterCode)"
        case .nextLesson:
            "已完成 \(snapshot.completedChapters)/\(snapshot.totalChapters) 课"
        case .quickReview30s:
            "前往复习"
        }
    }

    @ViewBuilder
    private func widgetSurfaceFill(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        switch surfaceFinish {
        case .atelierPaper:
            shape.fill(SharedDesignTokens.surfaceCard)
        case .worldTinted:
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard)
                shape.fill(palette.bezelGradient.opacity(0.22))
            }
        case .liquidGlass:
            ZStack {
                shape.fill(SharedDesignTokens.surfaceCard.opacity(0.92))
                shape.fill(palette.accent.opacity(0.10))
            }
        }
    }

    private func widgetSurfaceStroke(cornerRadius: CGFloat) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let strokeColor: Color = switch surfaceFinish {
        case .atelierPaper: SharedDesignTokens.borderHairline
        case .worldTinted: palette.accent.opacity(0.38)
        case .liquidGlass: palette.accent.opacity(0.50)
        }
        return shape.strokeBorder(strokeColor, lineWidth: 1)
    }
}
