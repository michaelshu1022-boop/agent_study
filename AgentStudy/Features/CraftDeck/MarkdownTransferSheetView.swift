import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// Segmented sheet for exporting personal notes to Markdown (copy + ShareLink)
/// and importing Markdown notes with live deterministic block preview.
public struct MarkdownTransferSheetView: View {
    public enum TransferMode: String, CaseIterable, Identifiable, Sendable {
        case exportMarkdown
        case importMarkdown

        public var id: String { rawValue }
        public var title: String { self == .exportMarkdown ? "导出 Markdown" : "导入 Markdown" }
    }

    private let appState: AppStateStore
    private let singleNote: PersonalNote?
    private let linkedPillar: PillarID?
    private let linkedChapterID: String?
    private let linkedCardNumber: Int?
    private let collectionID: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var modeNamespace
    @State private var selectedMode: TransferMode
    @State private var importText = ""
    @State private var didCopyMarkdown = false
    @State private var isImporting = false
    @State private var importStatusMessage: String?
    @State private var importStatusIsError = false
    @State private var importSuccessCount = 0

    public init(
        appState: AppStateStore, singleNote: PersonalNote? = nil, initialMode: TransferMode = .exportMarkdown,
        linkedPillar: PillarID? = nil, linkedChapterID: String? = nil,
        linkedCardNumber: Int? = nil, collectionID: UUID? = nil
    ) {
        self.appState = appState
        self.singleNote = singleNote
        self.linkedPillar = linkedPillar
        self.linkedChapterID = linkedChapterID
        self.linkedCardNumber = linkedCardNumber
        self.collectionID = collectionID
        _selectedMode = State(initialValue: initialMode)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    modeSwitcher
                    if selectedMode == .exportMarkdown { exportSection } else { importSection }
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle("Markdown 导入与导出").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
        }
        .appSensoryFeedback(.success, trigger: importSuccessCount)
        .presentationDetents([.large]).presentationDragIndicator(.visible)
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    private var exportMarkdownText: String {
        if let singleNote { return appState.exportSingleNoteMarkdown(singleNote) }
        return appState.exportAllNotesMarkdown()
    }

    private var exportShareTitle: String {
        if let singleNote { return "\(singleNote.displayTitle).md" }
        return "AgentStudy 个人笔记.md"
    }

    private var parsedImportNotes: [PersonalNote] {
        let trimmed = importText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        return MarkdownNoteCodec.importMarkdown(trimmed)
    }

    private var modeSwitcher: some View {
        let trackShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)

        return HStack(spacing: SharedDesignTokens.Space.xxs4) {
            ForEach(TransferMode.allCases) { mode in
                let isSelected = selectedMode == mode
                Button {
                    withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { selectedMode = mode }
                } label: {
                    Text(mode.title)
                        .font(SharedTypography.footnote.weight(isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? SharedDesignTokens.inkPrimary : SharedDesignTokens.inkSecondary)
                        .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
                        .background {
                            if isSelected {
                                let fill = pillShape.fill(SharedDesignTokens.surfaceCard)
                                    .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                                if reduceMotion { fill } else { fill.matchedGeometryEffect(id: "md-mode-pill", in: modeNamespace) }
                            }
                        }
                }
                .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(SharedDesignTokens.Space.xxs4).frame(minHeight: SharedDesignTokens.minimumTapTarget)
        .background { trackShape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { trackShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    @ViewBuilder
    private var exportSection: some View {
        if singleNote == nil && appState.personalNotes.isEmpty {
            CraftSurfaceCardView(isInset: true) {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                    Text("当前还没有可导出的个人笔记")
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    Text("先写一篇个人笔记，或切换到「导入 Markdown」把已有笔记直接导入进来。")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } else {
            exportActionsRow
            exportPreviewCard
        }
    }

    private var exportActionsRow: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return HStack(spacing: SharedDesignTokens.Space.compact12) {
            Button { handleCopyMarkdown() } label: {
                Label(didCopyMarkdown ? "已复制" : "复制 Markdown", systemImage: didCopyMarkdown ? "checkmark.circle.fill" : "doc.on.doc")
                    .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.accentTerracotta) }.contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle()).appSensoryFeedback(.success, trigger: didCopyMarkdown)

            ShareLink(item: exportMarkdownText, subject: Text(exportShareTitle), preview: SharePreview(exportShareTitle)) {
                Label("分享", systemImage: "square.and.arrow.up")
                    .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .padding(.horizontal, SharedDesignTokens.Space.sm16).frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(SharedDesignTokens.surfaceCard) }
                    .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private var exportPreviewCard: some View {
        CraftSurfaceCardView(isInset: true) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                Text(singleNote == nil ? "共 \(appState.personalNotes.count) 篇笔记" : "当前笔记预览")
                    .font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkSecondary)
                Text(exportMarkdownText)
                    .font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .lineSpacing(4).textSelection(.enabled).frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var importSection: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let previewNotes = parsedImportNotes
        let blockCount = previewNotes.reduce(0) { $0 + $1.blocks.count }
        let canImport = !previewNotes.isEmpty && !isImporting

        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            Text("粘贴 Markdown 文本，自动拆分为标题、正文、代码、待办与摘录块。")
                .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                .fixedSize(horizontal: false, vertical: true)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $importText)
                    .font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .scrollContentBackground(.hidden).frame(minHeight: 210)
                    .padding(SharedDesignTokens.Space.xs8).accessibilityLabel("Markdown 导入输入框")

                if importText.isEmpty {
                    Text("# MCP 工具调用笔记\n\n- [ ] 核对工具 Schema\n> 核心原则：参数校验在服务端完成")
                        .font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .padding(SharedDesignTokens.Space.sm16).allowsHitTesting(false)
                }
            }
            .background { shape.fill(SharedDesignTokens.surfaceInset) }
            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }

            SemanticStatusBadgeView(
                label: previewNotes.isEmpty ? "等待粘贴 Markdown 内容" : "已识别 \(previewNotes.count) 篇笔记 · \(blockCount) 个内容块",
                tone: previewNotes.isEmpty ? .neutral : .verified,
                systemImage: previewNotes.isEmpty ? "doc.text" : "checkmark.circle.fill"
            )

            if let importStatusMessage {
                SemanticStatusBadgeView(
                    label: importStatusMessage,
                    tone: importStatusIsError ? .warning : .verified
                )
            }

            Button { handleImportMarkdown() } label: {
                Label("导入到我的笔记", systemImage: "square.and.arrow.down")
                    .font(SharedTypography.cardTitle)
                    .foregroundStyle(canImport ? onTerracottaForeground : SharedDesignTokens.inkSecondary)
                    .frame(maxWidth: .infinity, minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { shape.fill(canImport ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceInset) }
                    .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle()).disabled(!canImport)
        }
    }

    private func handleCopyMarkdown() {
        #if canImport(UIKit)
        UIPasteboard.general.string = exportMarkdownText
        #endif
        didCopyMarkdown = true
    }

    private func handleImportMarkdown() {
        let payload = importText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !payload.isEmpty, !isImporting else { return }
        isImporting = true
        Task {
            let count = await appState.importMarkdownNotes(
                payload, linkedPillar: linkedPillar, linkedChapterID: linkedChapterID,
                linkedCardNumber: linkedCardNumber, collectionID: collectionID
            )
            isImporting = false
            if count > 0 {
                importStatusIsError = false
                importStatusMessage = "已成功导入 \(count) 篇笔记"
                importText = ""
                importSuccessCount += 1
                try? await Task.sleep(for: .milliseconds(900))
                guard !Task.isCancelled else { return }
                dismiss()
            } else {
                importStatusIsError = true
                importStatusMessage = "未识别到可导入的笔记内容，请检查格式后重试。"
            }
        }
    }
}
