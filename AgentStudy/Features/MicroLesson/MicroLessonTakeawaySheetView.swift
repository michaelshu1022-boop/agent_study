import SwiftUI

/// Refined Apple-Design-Award Lesson Complete view (`本课完成！`) supporting both embedded
/// Step 4 rendering inside `MicroLessonRunnerView` and standalone sheet presentation.
public struct MicroLessonTakeawaySheetView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @ScaledMetric(relativeTo: .title) private var medallionSize: CGFloat = 68
    @State private var medallionAppeared = false
    @State private var stampPlaybackTrigger = 0
    @State private var playedLessonID: String?

    private let lesson: MicroLesson
    private let nextChapter: ChapterIndexEntry?
    private let isFavorited: Bool
    private let isEmbedded: Bool
    private let nextUnitPillar: PillarID?
    private let onToggleFavorite: @MainActor () -> Void
    private let onContinueNext: (@MainActor (ChapterIndexEntry) -> Void)?
    private let onReturnToMap: @MainActor () -> Void
    private let onStartNextUnit: (@MainActor (PillarID) -> Void)?
    private let onOpenMasteryProfile: (@MainActor () -> Void)?

    public init(
        lesson: MicroLesson,
        nextChapter: ChapterIndexEntry?,
        isFavorited: Bool,
        isEmbedded: Bool = false,
        onToggleFavorite: @escaping @MainActor () -> Void,
        onContinueNext: (@MainActor (ChapterIndexEntry) -> Void)? = nil,
        onReturnToMap: @escaping @MainActor () -> Void,
        nextUnitPillar: PillarID? = nil,
        onStartNextUnit: (@MainActor (PillarID) -> Void)? = nil,
        onOpenMasteryProfile: (@MainActor () -> Void)? = nil
    ) {
        self.lesson = lesson
        self.nextChapter = nextChapter
        self.isFavorited = isFavorited
        self.isEmbedded = isEmbedded
        self.nextUnitPillar = nextUnitPillar
        self.onToggleFavorite = onToggleFavorite
        self.onContinueNext = onContinueNext
        self.onReturnToMap = onReturnToMap
        self.onStartNextUnit = onStartNextUnit
        self.onOpenMasteryProfile = onOpenMasteryProfile
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: lesson.pillar.rawValue)

        if isEmbedded {
            summaryContent(palette: palette)
                .task(id: lesson.id) { triggerMedallionEntrance() }
        } else {
            sheetContainer(palette: palette)
                .task(id: lesson.id) { triggerMedallionEntrance() }
        }
    }

    private func sheetContainer(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        NavigationStack {
            ScrollView {
                summaryContent(palette: palette)
                    .padding(SharedDesignTokens.Space.sm16)
                    .frame(maxWidth: 720, alignment: .leading)
                    .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background { SharedDesignTokens.canvasPrimary.ignoresSafeArea() }
            .adaptiveBottomActionBar { bottomActionControls }
            .navigationTitle("知识卡 \(lesson.vaultCard.formattedNumber)")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("关闭", systemImage: "xmark") { dismiss() }
                        .labelStyle(.iconOnly)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func summaryContent(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
            completionMedallionHeader(palette: palette)
            knowledgeCardPreview(palette: palette)
            if let tip = lesson.evolutionTip {
                evolutionTipBlock(tip: tip)
            }
        }
    }

    // MARK: - Minimal Apple-Design-Award Completion Medallion

    private func completionMedallionHeader(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let ringScale: CGFloat = (reduceMotion || medallionAppeared) ? 1.0 : 0.86
        let stampScale: CGFloat = (reduceMotion || medallionAppeared) ? 1.0 : 0.78
        let visibleOpacity: Double = (reduceMotion || medallionAppeared) ? 1.0 : 0.01
        let haloGradient = RadialGradient(
            colors: [
                SharedDesignTokens.statusVerified.opacity(colorScheme == .dark ? 0.24 : 0.16),
                palette.accent.opacity(colorScheme == .dark ? 0.08 : 0.04), .clear
            ],
            center: .center, startRadius: medallionSize * 0.28, endRadius: medallionSize * 0.82
        )

        return VStack(spacing: SharedDesignTokens.Space.compact12) {
            ZStack {
                Circle().fill(haloGradient)
                    .frame(width: medallionSize * 1.55, height: medallionSize * 1.55)
                    .scaleEffect(ringScale)
                Circle()
                    .strokeBorder(SharedDesignTokens.statusVerified.opacity(colorScheme == .dark ? 0.36 : 0.24), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
                    .frame(width: medallionSize * 1.36, height: medallionSize * 1.36)
                    .scaleEffect(ringScale)
                LottieMotionView(
                    asset: .masteryStamp,
                    themeKey: lesson.pillar.rawValue,
                    playbackTrigger: stampPlaybackTrigger,
                    size: medallionSize * 1.28,
                    accessibilityLabel: "本课完成徽章"
                )
                .shadow(color: palette.accent.opacity(0.22), radius: 10, x: 0, y: 4)
                .scaleEffect(stampScale)
            }
            .opacity(visibleOpacity)
            .accessibilityHidden(true)

            Text(completionHeadingTitle)
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.center)

            metadataPill(palette: palette)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, SharedDesignTokens.Space.xs8)
    }

    private var completionHeadingTitle: String {
        guard nextChapter == nil else { return "本课完成！" }
        return (nextUnitPillar != nil || PillarID.learningOrder.last != lesson.pillar) ? "本单元圆满收官！" : "全系列课程通关！"
    }

    private func metadataPill(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let unitLabel = nextChapter == nil ? "\(lesson.pillar.learningUnitLabel)收官" : lesson.pillar.learningUnitLabel
        return HStack(spacing: 6) {
            Circle().fill(SharedDesignTokens.statusVerified).frame(width: 6, height: 6).accessibilityHidden(true)
            Text("\(unitLabel) · \(lesson.code) · 已存入笔记")
                .font(SharedTypography.footnote.weight(.medium))
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background { Capsule().fill(SharedDesignTokens.surfaceCard) }
        .overlay { Capsule().strokeBorder(palette.accent.opacity(0.24), lineWidth: 1) }
    }

    // MARK: - Editorial Structured Knowledge Summary Card

    private func knowledgeCardPreview(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)
        let summaryPoints = EditorialTextEngine.splitSummaryBreakdown(lesson.vaultCard.plainSummary)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    SemanticStatusBadgeView(label: "知识卡 \(lesson.vaultCard.formattedNumber)", tone: .verified, systemImage: "checkmark.circle.fill")
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    favoriteToggleButton
                }
                Text(lesson.vaultCard.title)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                oneLineMemoryAnchor(palette: palette)
                if !summaryPoints.isEmpty {
                    structuredBreakdownSection(points: summaryPoints, palette: palette)
                }
            }
        }
        .overlay { cardShape.strokeBorder(palette.accent.opacity(0.38), lineWidth: 1.5) }
    }

    private func oneLineMemoryAnchor(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let stripShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(palette.accent)
                .frame(width: 3.5)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 5) {
                    Image(systemName: "sparkle")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)
                    Text("核心要点 · 一句记住")
                        .font(SharedTypography.protocolBadge)
                        .foregroundStyle(palette.accent)
                }

                Text(EditorialTextEngine.parseInlineSpans(lesson.vaultCard.oneLineMantra, accentColor: palette.accent))
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4.5)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            ZStack {
                stripShape.fill(SharedDesignTokens.surfaceInset)
                stripShape.fill(palette.accent.opacity(colorScheme == .dark ? 0.14 : 0.08))
            }
        }
        .overlay { stripShape.strokeBorder(palette.accent.opacity(0.24), lineWidth: 1) }
    }

    private func structuredBreakdownSection(
        points: [EditorialSummaryPoint],
        palette: SharedDesignTokens.WorldSpacePalette
    ) -> some View {
        let badgeShape = RoundedRectangle(cornerRadius: 6, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("知识拆解")
                .font(SharedTypography.footnote.weight(.semibold))
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            VStack(alignment: .leading, spacing: 12) {
                ForEach(points) { point in
                    HStack(alignment: .top, spacing: 10) {
                        Text(String(format: "%02d", point.id + 1))
                            .font(SharedTypography.protocolBadge)
                            .monospacedDigit()
                            .foregroundStyle(palette.accent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background { badgeShape.fill(palette.accent.opacity(colorScheme == .dark ? 0.18 : 0.10)) }
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 3) {
                            if let lead = point.lead {
                                Text(EditorialTextEngine.parseInlineSpans(lead, accentColor: palette.accent))
                                    .font(SharedTypography.subheadline.weight(.semibold))
                                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text(EditorialTextEngine.parseInlineSpans(point.body, accentColor: palette.accent))
                                .font(SharedTypography.subheadline)
                                .foregroundStyle(point.lead == nil ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                                .lineSpacing(5.5)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            }
        }
    }

    private var favoriteToggleButton: some View {
        Button(action: onToggleFavorite) {
            Label(
                isFavorited ? "取消收藏知识卡" : "收藏知识卡",
                systemImage: isFavorited ? "bookmark.fill" : "bookmark"
            )
            .labelStyle(.iconOnly)
            .font(SharedTypography.cardTitle)
            .foregroundStyle(isFavorited ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.inkSecondary)
            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle())
        .appSensoryFeedback(.selection, trigger: isFavorited)
    }

    private func evolutionTipBlock(tip: EvolutionTip) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            SemanticStatusBadgeView(label: "版本变化说明 · \(tip.badgeMono)", tone: .warning, systemImage: "arrow.triangle.2.circlepath")
            Text(tip.title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .fixedSize(horizontal: false, vertical: true)
            evolutionLine(label: "旧版行为", text: tip.legacyBehavior)
            evolutionLine(label: "当前标准", text: tip.modernStandard)
            evolutionLine(label: "建议做法", text: tip.migrationAction)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.statusWarning.opacity(0.45), lineWidth: 1) }
    }

    private func evolutionLine(label: String, text: String) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
            Text(label)
                .font(SharedTypography.protocolBadge)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
            Text(text)
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .lineSpacing(4)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Bottom Action Controls (Sheet Mode)

    private var bottomActionControls: some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Group {
            if let next = nextChapter, let onContinueNext {
                dualBottomActionLayout(shape: buttonShape, primaryTitle: "继续下一课 · \(next.code)") { onContinueNext(next) }
            } else if let nextUnit = nextUnitPillar, let onStartNextUnit {
                dualBottomActionLayout(shape: buttonShape, primaryTitle: "开启下一单元 · \(nextUnit.shortTitle)") {
                    dismiss()
                    onStartNextUnit(nextUnit)
                }
            } else if let onOpenMasteryProfile {
                dualBottomActionLayout(shape: buttonShape, primaryTitle: "查看我的能力画像") {
                    dismiss()
                    onOpenMasteryProfile()
                }
            } else {
                Button {
                    dismiss()
                    onReturnToMap()
                } label: {
                    Text("返回课程")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(primaryButtonForeground)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                        .background { buttonShape.fill(SharedDesignTokens.statusVerified) }
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
        .frame(maxWidth: 720)
        .frame(maxWidth: .infinity)
    }

    private func dualBottomActionLayout(
        shape: RoundedRectangle,
        primaryTitle: String,
        primaryAction: @escaping @MainActor () -> Void
    ) -> some View {
        let primaryButton = primarySheetActionButton(title: primaryTitle, shape: shape, action: primaryAction)
        return ViewThatFits(in: .horizontal) {
            HStack(spacing: SharedDesignTokens.Space.compact12) {
                returnCourseButton(shape: shape)
                primaryButton
            }
            VStack(spacing: SharedDesignTokens.Space.xs8) {
                primaryButton
                returnCourseButton(shape: shape)
            }
        }
    }

    private func returnCourseButton(shape: RoundedRectangle) -> some View {
        Button {
            dismiss()
            onReturnToMap()
        } label: {
            Text("返回课程")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.surfaceCard) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private func primarySheetActionButton(
        title: String,
        shape: RoundedRectangle,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(SharedTypography.cardTitle)
                .foregroundStyle(primaryButtonForeground)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .padding(.vertical, SharedDesignTokens.Space.xs8)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.statusVerified) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var primaryButtonForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white
    }

    private func triggerMedallionEntrance() {
        guard playedLessonID != lesson.id else { return }
        playedLessonID = lesson.id
        stampPlaybackTrigger += 1
        SoundEffectEngine.shared.play(.lessonComplete)
        if reduceMotion {
            medallionAppeared = true
        } else {
            withAnimation(SharedDesignTokens.standardSpring(reduceMotion: false)) {
                medallionAppeared = true
            }
        }
    }
}
