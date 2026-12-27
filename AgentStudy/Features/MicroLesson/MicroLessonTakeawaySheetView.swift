import SwiftUI

/// Crisp Duolingo-style Lesson Complete view (`本课完成！`) supporting both embedded Step 4
/// rendering inside `MicroLessonRunnerView` and standalone sheet presentation.
public struct MicroLessonTakeawaySheetView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dismiss) private var dismiss
    @State private var celebrationPulse = 0
    @State private var isReferenceExpanded = false

    private let lesson: MicroLesson
    private let nextChapter: ChapterIndexEntry?
    private let isFavorited: Bool
    private let isEmbedded: Bool
    private let onToggleFavorite: @MainActor () -> Void
    private let onContinueNext: (@MainActor (ChapterIndexEntry) -> Void)?
    private let onReturnToMap: @MainActor () -> Void

    public init(
        lesson: MicroLesson,
        nextChapter: ChapterIndexEntry?,
        isFavorited: Bool,
        isEmbedded: Bool = false,
        onToggleFavorite: @escaping @MainActor () -> Void,
        onContinueNext: (@MainActor (ChapterIndexEntry) -> Void)? = nil,
        onReturnToMap: @escaping @MainActor () -> Void
    ) {
        self.lesson = lesson
        self.nextChapter = nextChapter
        self.isFavorited = isFavorited
        self.isEmbedded = isEmbedded
        self.onToggleFavorite = onToggleFavorite
        self.onContinueNext = onContinueNext
        self.onReturnToMap = onReturnToMap
    }

    public var body: some View {
        let palette = SharedDesignTokens.spacePalette(for: lesson.pillar.rawValue)

        if isEmbedded {
            summaryContent(palette: palette)
                .task { triggerCelebrationIfAllowed() }
        } else {
            sheetContainer(palette: palette)
                .task { triggerCelebrationIfAllowed() }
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
            celebrationHeader
            knowledgeCardPreview(palette: palette)
            collapsibleReferenceSection(palette: palette)
        }
    }

    private var celebrationHeader: some View {
        VStack(spacing: SharedDesignTokens.Space.compact12) {
            ZStack(alignment: .topTrailing) {
                PandaMascotView(pose: .celebrating, size: 96, animated: true)

                LottieMotionView(
                    asset: .masteryStamp,
                    themeKey: lesson.pillar.rawValue,
                    playbackTrigger: celebrationPulse,
                    size: 32,
                    accessibilityLabel: "本课完成徽章"
                )
                .offset(x: 10, y: -6)
            }

            Text("本课完成！")
                .font(SharedTypography.displayTitle)
                .foregroundStyle(SharedDesignTokens.inkPrimary)
                .multilineTextAlignment(.center)

            Text("\(lesson.pillar.learningUnitLabel) · 第 \(lesson.code) 课 · 已保存知识卡 \(lesson.vaultCard.formattedNumber)")
                .font(SharedTypography.subheadline)
                .foregroundStyle(SharedDesignTokens.inkSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, SharedDesignTokens.Space.xs8)
    }

    private func knowledgeCardPreview(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let cardShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.card, style: .continuous)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(alignment: .center, spacing: SharedDesignTokens.Space.xs8) {
                    SemanticStatusBadgeView(
                        label: "知识卡 \(lesson.vaultCard.formattedNumber)",
                        tone: .verified,
                        systemImage: "checkmark.circle.fill"
                    )
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    favoriteToggleButton
                }

                Text(lesson.vaultCard.title)
                    .font(SharedTypography.sectionTitle)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Image(systemName: "sparkle")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(palette.accent)
                            .accessibilityHidden(true)
                        Text("核心要点")
                            .font(SharedTypography.protocolBadge)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                    }
                    Text(lesson.vaultCard.oneLineMantra)
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Rectangle()
                    .fill(SharedDesignTokens.borderHairline)
                    .frame(height: 1)

                Text(lesson.vaultCard.plainSummary)
                    .font(SharedTypography.subheadline)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(5)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .overlay { cardShape.strokeBorder(palette.accent.opacity(0.45), lineWidth: 1.5) }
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
        .sensoryFeedback(.selection, trigger: isFavorited)
    }

    private func collapsibleReferenceSection(palette: SharedDesignTokens.WorldSpacePalette) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Button {
                withAnimation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion)) {
                    isReferenceExpanded.toggle()
                }
            } label: {
                HStack(spacing: SharedDesignTokens.Space.compact12) {
                    Image(systemName: "checklist")
                        .font(SharedTypography.cardTitle)
                        .foregroundStyle(palette.accent)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        Text("上线核对清单与协议模板")
                            .font(SharedTypography.cardTitle)
                            .foregroundStyle(SharedDesignTokens.inkPrimary)
                        Text("共 \(lesson.vaultCard.productionChecklist.count) 项核对要点")
                            .font(SharedTypography.footnote)
                            .foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    HStack(spacing: SharedDesignTokens.Space.xxs4) {
                        Text(isReferenceExpanded ? "收起" : "展开")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(isReferenceExpanded ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        Image(systemName: "chevron.down")
                            .font(SharedTypography.footnote.weight(.semibold))
                            .foregroundStyle(isReferenceExpanded ? palette.accent : SharedDesignTokens.inkSecondary)
                            .rotationEffect(.degrees(isReferenceExpanded ? 180 : 0))
                    }
                    .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityValue(isReferenceExpanded ? "已展开" : "已收起")

            if isReferenceExpanded {
                expandedReferenceContent
                    .transition(.opacity)
            }
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceCard) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private var expandedReferenceContent: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
            checklistRows
            protocolTemplateWell
            if let tip = lesson.evolutionTip {
                evolutionTipBlock(tip: tip)
            }
        }
    }

    private var checklistRows: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            ForEach(Array(lesson.vaultCard.productionChecklist.enumerated()), id: \.offset) { _, checkItem in
                HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.statusVerified)
                        .accessibilityHidden(true)
                    Text(checkItem)
                        .font(SharedTypography.subheadline)
                        .foregroundStyle(SharedDesignTokens.inkPrimary)
                        .lineSpacing(4)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
    }

    private var protocolTemplateWell: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("标准协议模板 · 左右滑动查看")
                .font(SharedTypography.footnote)
                .foregroundStyle(SharedDesignTokens.inkSecondary)

            ScrollView(.horizontal) {
                Text(lesson.vaultCard.protocolTemplate)
                    .font(SharedTypography.protocolCode)
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4)
                    .fixedSize(horizontal: true, vertical: false)
                    .textSelection(.enabled)
                    .padding(.bottom, SharedDesignTokens.Space.xxs4)
            }
            .scrollIndicators(.visible)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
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

    private var bottomActionControls: some View {
        let buttonShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return Group {
            if let next = nextChapter, let onContinueNext {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        returnCourseButton(shape: buttonShape)
                        continueNextButton(next: next, shape: buttonShape, action: onContinueNext)
                    }
                    VStack(spacing: SharedDesignTokens.Space.xs8) {
                        continueNextButton(next: next, shape: buttonShape, action: onContinueNext)
                        returnCourseButton(shape: buttonShape)
                    }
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

    private func continueNextButton(
        next: ChapterIndexEntry,
        shape: RoundedRectangle,
        action: @escaping @MainActor (ChapterIndexEntry) -> Void
    ) -> some View {
        Button { action(next) } label: {
            Text("继续下一课 · \(next.code)")
                .font(SharedTypography.cardTitle)
                .foregroundStyle(primaryButtonForeground)
                .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
                .background { shape.fill(SharedDesignTokens.statusVerified) }
        }
        .buttonStyle(TactilePressButtonStyle())
    }

    private var primaryButtonForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white
    }

    private func triggerCelebrationIfAllowed() {
        if !reduceMotion { celebrationPulse += 1 }
    }
}
