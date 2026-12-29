import SwiftUI

/// Detailed capstone specification view with live objective rubric verification,
/// interactive checklist toggles, pre-filled project note creation, and Fog-of-War safe unit navigation.
public struct BuildProjectDetailView: View {
    private let pillar: PillarID
    private let appState: AppStateStore
    private let onJumpToUnit: (@MainActor (PillarID) -> Void)?

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draftNoteForEditor: PersonalNote?

    public init(
        pillar: PillarID, appState: AppStateStore,
        onJumpToUnit: (@MainActor (PillarID) -> Void)? = nil
    ) {
        self.pillar = pillar
        self.appState = appState
        self.onJumpToUnit = onJumpToUnit
    }

    public var body: some View {
        let project = CapstoneProjectCatalog.project(for: pillar)
        let completedIDs = appState.completedCapstoneCheckIDs(for: project.id)
        let evaluation = CapstoneEvaluationEngine.evaluate(project: project, completedCheckIDs: completedIDs)
        let unitPalette = PathUnitVisualPalette.palette(for: project.pillar)
        let adaptiveAccent = unitPalette.readableForeground(for: colorScheme)

        ScrollView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                deliverableHeaderCard(project: project, evaluation: evaluation, accent: adaptiveAccent)
                rubricStatusCard(evaluation: evaluation, accent: adaptiveAccent)
                checklistSection(project: project, completedIDs: completedIDs, accent: adaptiveAccent)
                actionsSection(project: project, completedIDs: completedIDs, evaluation: evaluation, palette: unitPalette)
            }
            .frame(maxWidth: horizontalSizeClass == .regular ? 720 : .infinity, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, SharedDesignTokens.Space.sm16)
            .padding(.top, SharedDesignTokens.Space.sm16)
            .padding(.bottom, SharedDesignTokens.Space.xl48)
        }
        .scrollIndicators(.hidden)
        .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
        .navigationTitle(project.pillar.learningUnitLabel)
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $draftNoteForEditor) { note in
            PersonalNoteEditorView(note: note, appState: appState)
        }
    }

    private func deliverableHeaderCard(
        project: CapstoneProjectSpec, evaluation: CapstoneEvaluationResult, accent: Color
    ) -> some View {
        let hoursLabel = "约 \(project.estimatedHours) 小时"
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let insetShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        statusBadge(for: evaluation.status, accent: accent)
                        Spacer(minLength: SharedDesignTokens.Space.xs8)
                        Label(hoursLabel, systemImage: "clock.fill")
                            .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        statusBadge(for: evaluation.status, accent: accent)
                        Label(hoursLabel, systemImage: "clock.fill")
                            .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    }
                }

                Text(project.title)
                    .font(.system(.title3, design: .rounded).weight(.bold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .fixedSize(horizontal: false, vertical: true).accessibilityAddTraits(.isHeader)

                Text(project.deliverableSummary)
                    .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .lineSpacing(3).fixedSize(horizontal: false, vertical: true)

                ScrollView(.horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(project.architectureStack, id: \.self) { tech in
                            Text(tech).font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
                                .padding(.horizontal, SharedDesignTokens.Space.xs8).padding(.vertical, SharedDesignTokens.Space.xxs4)
                                .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                                .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                        }
                    }
                }
                .scrollIndicators(.hidden)

                HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
                    Image(systemName: "shippingbox.fill").font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(accent).padding(.top, 2).accessibilityHidden(true)
                    Text("交付产物：\(project.acceptanceArtifact)")
                        .font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(SharedDesignTokens.Space.compact12).frame(maxWidth: .infinity, alignment: .leading)
                .background { insetShape.fill(SharedDesignTokens.surfaceInset) }
            }
        }
    }

    private func rubricStatusCard(evaluation: CapstoneEvaluationResult, accent: Color) -> some View {
        let clamped = min(1.0, max(0.0, evaluation.completionRatio))
        let barTint = evaluation.status == .verified ? SharedDesignTokens.statusVerified : accent
        let insetShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)

        return CraftSurfaceCardView {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    Text("客观验收评估").font(.system(.headline, design: .rounded).weight(.bold))
                        .foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)
                    Spacer(minLength: SharedDesignTokens.Space.xs8)
                    Text("\(evaluation.completionPercent)%").font(.system(.headline, design: .rounded).weight(.bold))
                        .monospacedDigit().contentTransition(.numericText()).foregroundStyle(barTint)
                }

                Text(evaluation.feedbackHeadline).font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary).fixedSize(horizontal: false, vertical: true)

                ZStack(alignment: .leading) {
                    Capsule().fill(SharedDesignTokens.surfaceInset)
                    Rectangle().fill(barTint).scaleEffect(x: clamped, y: 1, anchor: .leading).clipShape(Capsule())
                }
                .frame(height: 8).animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: clamped)

                let requiredMetric = Text("必检 \(evaluation.requiredCompletedCount)/\(evaluation.requiredTotalCount)")
                    .font(SharedTypography.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkPrimary)
                let totalMetric = Text("总项 \(evaluation.completedCount)/\(evaluation.totalCount)")
                    .font(SharedTypography.footnote)
                    .monospacedDigit()
                    .foregroundStyle(SharedDesignTokens.inkSecondary)
                let thresholdMetric = Text("达标线 ≥ 80%")
                    .font(SharedTypography.footnote)
                    .foregroundStyle(SharedDesignTokens.inkSecondary)

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.compact12) {
                        requiredMetric.lineLimit(1)
                        totalMetric.lineLimit(1)
                        Spacer(minLength: SharedDesignTokens.Space.xxs4)
                        thresholdMetric.lineLimit(1)
                    }
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                        requiredMetric.fixedSize(horizontal: false, vertical: true)
                        totalMetric.fixedSize(horizontal: false, vertical: true)
                        thresholdMetric.fixedSize(horizontal: false, vertical: true)
                    }
                }

                Text(evaluation.nextActionHint)
                    .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(SharedDesignTokens.Space.compact12).frame(maxWidth: .infinity, alignment: .leading)
                    .background { insetShape.fill(SharedDesignTokens.surfaceInset) }
            }
        }
    }

    private func checklistSection(
        project: CapstoneProjectSpec, completedIDs: Set<String>, accent: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("验收清单").font(.system(.headline, design: .rounded).weight(.bold))
                .foregroundStyle(SharedDesignTokens.inkPrimary).accessibilityAddTraits(.isHeader)

            ForEach(project.checklist) { item in
                checklistRow(projectID: project.id, item: item, isChecked: completedIDs.contains(item.id), accent: accent)
            }
        }
    }

    private func checklistRow(
        projectID: String, item: CapstoneCheckItem, isChecked: Bool, accent: Color
    ) -> some View {
        let rowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let roleTag = item.isRequired ? "必检" : "加分"
        let roleTint = item.isRequired ? accent : SharedDesignTokens.inkSecondary
        let borderColor = isChecked ? SharedDesignTokens.statusVerified.opacity(0.45) : SharedDesignTokens.borderHairline

        return Button {
            appState.toggleCapstoneCheck(projectID: projectID, checkID: item.id)
        } label: {
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.system(.title3, design: .rounded).weight(.semibold))
                    .foregroundStyle(isChecked ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                    .frame(width: 28, height: 28).accessibilityHidden(true)

                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .firstTextBaseline, spacing: SharedDesignTokens.Space.xs8) {
                            itemTitle(item.title); Spacer(minLength: SharedDesignTokens.Space.xxs4); rolePill(text: roleTag, tint: roleTint)
                        }
                        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xxs4) {
                            itemTitle(item.title); rolePill(text: roleTag, tint: roleTint)
                        }
                    }
                    Text(item.verificationHint)
                        .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(SharedDesignTokens.Space.sm16)
            .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget, alignment: .leading)
            .background { rowShape.fill(SharedDesignTokens.surfaceCard) }
            .overlay { rowShape.strokeBorder(borderColor, lineWidth: isChecked ? 1.5 : 1) }
            .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).appSensoryFeedback(.selection, trigger: isChecked)
        .accessibilityLabel("\(item.title)，\(roleTag)项，\(item.verificationHint)")
        .accessibilityValue(isChecked ? "已通过" : "未完成")
        .accessibilityHint("轻点切换该验收项的完成状态")
        .accessibilityAddTraits(isChecked ? .isSelected : [])
    }

    private func actionsSection(
        project: CapstoneProjectSpec, completedIDs: Set<String>,
        evaluation: CapstoneEvaluationResult, palette: PathUnitVisualPalette
    ) -> some View {
        let isUnlocked = appState.isPillarUnlocked(project.pillar)
        let buttonShape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        let jumpTitle = isUnlocked ? "前往对应单元" : "预览对应单元（待解锁）"
        let jumpSymbol = isUnlocked ? "map.fill" : "lock.fill"

        return VStack(spacing: SharedDesignTokens.Space.compact12) {
            Button {
                draftNoteForEditor = makePrefilledNote(project: project, completedIDs: completedIDs, evaluation: evaluation)
            } label: {
                Label("记录项目笔记", systemImage: "square.and.pencil")
                    .font(.system(.headline, design: .rounded).weight(.bold)).foregroundStyle(Color.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background {
                        ZStack {
                            buttonShape.fill(palette.lip).offset(y: 3)
                            buttonShape.fill(palette.face)
                            if colorScheme == .dark {
                                buttonShape.strokeBorder(palette.darkForeground.opacity(0.75), lineWidth: 1.5)
                            }
                        }
                    }
                    .padding(.bottom, 3).contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle(pressedScale: 0.985))
            .accessibilityHint("打开笔记编辑器并自动预填本项目验收清单与交付信息")

            Button { navigateToUnit(project.pillar) } label: {
                Label(jumpTitle, systemImage: jumpSymbol)
                    .font(.system(.subheadline, design: .rounded).weight(.bold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background { buttonShape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { buttonShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1.5) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
            .accessibilityHint(isUnlocked ? "前往\(project.pillar.learningUnitLabel)课程路线" : "前往课程路线预览该单元或通过跳级测验解锁")
        }
    }

    private func itemTitle(_ text: String) -> some View {
        Text(text).font(.system(.subheadline, design: .rounded).weight(.semibold))
            .foregroundStyle(SharedDesignTokens.inkPrimary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
    }

    private func rolePill(text: String, tint: Color) -> some View {
        Text(text).font(SharedTypography.protocolBadge).foregroundStyle(tint)
            .padding(.horizontal, 7).padding(.vertical, 2).background { Capsule().fill(SharedDesignTokens.surfaceInset) }.fixedSize()
    }

    private func statusBadge(for status: CapstoneVerificationStatus, accent: Color) -> some View {
        let tone: SemanticStatusTone = switch status {
        case .verified: .verified
        case .readyForReview: .warning
        case .inProgress: .accent(accent)
        case .notStarted: .neutral
        }
        return SemanticStatusBadgeView(label: status.displayTitle, tone: tone, systemImage: status.symbolName)
    }

    private func makePrefilledNote(
        project: CapstoneProjectSpec, completedIDs: Set<String>, evaluation: CapstoneEvaluationResult
    ) -> PersonalNote {
        var note = appState.createBlankNote(linkedPillar: project.pillar, defaultTitle: "实战项目：\(project.title)")
        var blocks: [NoteBlock] = [
            NoteBlock(kind: .heading, text: "交付目标与技术栈"),
            NoteBlock(kind: .paragraph, text: "\(project.deliverableSummary)\n技术栈：\(project.architectureStack.joined(separator: " / "))"),
            NoteBlock(kind: .heading, text: "客观验收进度（\(evaluation.completedCount)/\(evaluation.totalCount)）")
        ]
        blocks.append(contentsOf: project.checklist.map {
            NoteBlock(kind: .todo, text: $0.title, isCompleted: completedIDs.contains($0.id))
        })
        blocks.append(NoteBlock(kind: .lessonQuote, text: "交付产物：\(project.acceptanceArtifact)"))
        note.blocks = blocks
        note.tags = ["实战项目", project.pillar.shortTitle]
        return note
    }

    private func navigateToUnit(_ targetPillar: PillarID) {
        if let onJumpToUnit { onJumpToUnit(targetPillar) } else {
            // Fog-of-War safe: routes to Path Map root for the pillar without pushing locked lessons.
            appState.selectPillar(targetPillar)
            appState.setPath([], for: .pathMap)
            appState.selectTab(.pathMap)
        }
    }
}
