import SwiftUI

/// Craft-inspired structured personal note editor supporting all 5 block types,
/// tag & collection assignment, bidirectional knowledge links, and Markdown export.
public struct PersonalNoteEditorView: View {
    private enum PendingDiscardAction {
        case dismissEditor
        case switchNote(PersonalNote)
        case openCard(VaultCardCatalogEntry)
        case openChapter(ChapterIndexEntry)
    }

    private let appState: AppStateStore
    private let onOpenCard: (@MainActor (VaultCardCatalogEntry) -> Void)?
    private let onOpenNote: (@MainActor (PersonalNote) -> Void)?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var draft: PersonalNote
    @State private var baselineDraft: PersonalNote
    @State private var newTagText = ""
    @State private var isCollectionSheetPresented = false
    @State private var isExportSheetPresented = false
    @State private var isDeleteAlertPresented = false
    @State private var pendingDiscardAction: PendingDiscardAction?

    public init(
        note: PersonalNote, appState: AppStateStore,
        onOpenCard: (@MainActor (VaultCardCatalogEntry) -> Void)? = nil,
        onOpenNote: (@MainActor (PersonalNote) -> Void)? = nil
    ) {
        self.appState = appState
        self.onOpenCard = onOpenCard
        self.onOpenNote = onOpenNote
        var normalized = note
        if normalized.blocks.isEmpty { normalized.blocks = [NoteBlock(kind: .paragraph)] }
        _draft = State(initialValue: normalized)
        _baselineDraft = State(initialValue: normalized)
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.sm16) {
                    headerCard
                    blocksSection
                    addBlockBar
                    linksSection
                }
                .padding(SharedDesignTokens.Space.sm16)
                .frame(maxWidth: 760, alignment: .leading).frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle(isExistingPersistedNote ? "编辑笔记" : "新建笔记")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { editorToolbar }
            .sheet(isPresented: $isCollectionSheetPresented) {
                NoteCollectionSheetView(appState: appState, noteID: draft.id, selectedCollectionIDs: $draft.collectionIDs)
            }
            .sheet(isPresented: $isExportSheetPresented) {
                MarkdownTransferSheetView(appState: appState, singleNote: draft, initialMode: .exportMarkdown)
            }
            .alert("删除这篇笔记？", isPresented: $isDeleteAlertPresented) {
                Button("取消", role: .cancel) {}
                Button("删除", role: .destructive) { handleDeleteNote() }
            } message: {
                Text("删除后无法恢复，关联的知识卡与课程不受影响。")
            }
            .alert("放弃未保存的修改？", isPresented: isDiscardAlertPresented) {
                Button("继续编辑", role: .cancel) { pendingDiscardAction = nil }
                Button("放弃修改", role: .destructive) { executePendingDiscardAction() }
            } message: {
                Text("当前笔记有尚未保存的更改，离开后这些修改将不会保留。")
            }
        }
        .interactiveDismissDisabled(hasUnsavedChanges)
    }

    private var isExistingPersistedNote: Bool { appState.personalNotes.contains { $0.id == draft.id } }

    private var hasUnsavedChanges: Bool {
        draft.title != baselineDraft.title
            || draft.blocks != baselineDraft.blocks
            || draft.tags != baselineDraft.tags
            || draft.collectionIDs != baselineDraft.collectionIDs
            || !newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var isDiscardAlertPresented: Binding<Bool> {
        Binding(
            get: { pendingDiscardAction != nil },
            set: { if !$0 { pendingDiscardAction = nil } }
        )
    }

    private var activeAccent: Color {
        draft.linkedPillar.map { SharedDesignTokens.spacePalette(for: $0.rawValue).accent }
            ?? SharedDesignTokens.accentTerracotta
    }

    private var onTerracottaForeground: Color {
        colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary
    }

    @ToolbarContentBuilder
    private var editorToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("取消") { requestOrPerform(.dismissEditor) }.foregroundStyle(SharedDesignTokens.inkSecondary)
        }
        ToolbarItemGroup(placement: .topBarTrailing) {
            Button { isExportSheetPresented = true } label: {
                Label("导出 Markdown", systemImage: "square.and.arrow.up").labelStyle(.iconOnly)
            }
            .accessibilityLabel("导出当前笔记为 Markdown")

            if isExistingPersistedNote {
                Button(role: .destructive) { isDeleteAlertPresented = true } label: {
                    Label("删除笔记", systemImage: "trash").labelStyle(.iconOnly)
                        .foregroundStyle(SharedDesignTokens.statusFault)
                }
                .accessibilityLabel("删除笔记")
            }

            Button { handleSaveNote() } label: {
                Text("保存")
                    .font(SharedTypography.subheadline.weight(.semibold)).foregroundStyle(onTerracottaForeground)
                    .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, 6)
                    .background { Capsule().fill(SharedDesignTokens.accentTerracotta) }
            }
            .accessibilityLabel("保存笔记")
        }
    }

    private var headerCard: some View {
        CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                contextMetaRow
                TextField("输入笔记标题", text: $draft.title)
                    .font(SharedTypography.sectionTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .accessibilityLabel("笔记标题")
                tagsEditorRow
            }
        }
    }

    private var contextMetaRow: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        let count = draft.collectionIDs.count

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            if let badgeText = linkedContextText {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: draft.linkedPillar?.symbolName ?? "bookmark.fill")
                        .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(activeAccent).accessibilityHidden(true)
                    Text(badgeText).font(SharedTypography.footnote.weight(.medium))
                        .foregroundStyle(SharedDesignTokens.inkSecondary).lineLimit(1)
                }
            }
            Spacer(minLength: SharedDesignTokens.Space.xxs4)
            Button { isCollectionSheetPresented = true } label: {
                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                    Image(systemName: count > 0 ? "folder.fill" : "folder.badge.plus")
                        .font(SharedTypography.footnote.weight(.semibold))
                        .foregroundStyle(count > 0 ? activeAccent : SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                    Text(count > 0 ? "收藏夹 · \(count)" : "加入收藏夹")
                        .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .padding(.horizontal, SharedDesignTokens.Space.compact12)
                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                .background { shape.fill(SharedDesignTokens.surfaceInset) }
                .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle())
        }
    }

    private var linkedContextText: String? {
        var parts: [String] = []
        if let pillar = draft.linkedPillar { parts.append("\(pillar.learningUnitLabel) · \(pillar.shortTitle)") }
        if let number = draft.linkedCardNumber { parts.append(number < 10 ? "#0\(number)" : "#\(number)") }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    private var tagsEditorRow: some View {
        let pillShape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.pill, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            if !draft.tags.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: SharedDesignTokens.Space.xs8) {
                        ForEach(draft.tags, id: \.self) { tag in
                            let displayTag = tag.hasPrefix("#") ? tag : "#\(tag)"
                            Button { removeTag(tag) } label: {
                                HStack(spacing: SharedDesignTokens.Space.xxs4) {
                                    Text(displayTag).font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
                                    Image(systemName: "xmark").font(.caption2.weight(.bold))
                                        .foregroundStyle(SharedDesignTokens.inkSecondary).accessibilityHidden(true)
                                }
                                .padding(.horizontal, SharedDesignTokens.Space.xs8)
                                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                                .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                                .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
                                .contentShape(.rect)
                            }
                            .buttonStyle(TactilePressButtonStyle()).accessibilityLabel("移除标签 \(displayTag)")
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }

            HStack(spacing: SharedDesignTokens.Space.xs8) {
                TextField("添加标签，例如 安全", text: $newTagText)
                    .font(SharedTypography.footnote).foregroundStyle(SharedDesignTokens.inkPrimary)
                    .submitLabel(.done).onSubmit { addPendingTag() }
                    .padding(.horizontal, SharedDesignTokens.Space.compact12)
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                    .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }

                Button { addPendingTag() } label: {
                    Text("添加").font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { pillShape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { pillShape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
                .disabled(newTagText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
    }

    private var blocksSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
            ForEach(Array(draft.blocks.enumerated()), id: \.element.id) { index, block in
                CraftSurfaceCardView(isInset: false) {
                    VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
                        blockHeaderBar(index: index, kind: block.kind)
                        blockEditorBody(index: index, block: block)
                    }
                }
            }
        }
    }

    private func blockHeaderBar(index: Int, kind: NoteBlockKind) -> some View {
        HStack(spacing: SharedDesignTokens.Space.xxs4) {
            Image(systemName: kind.sfSymbol)
                .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(activeAccent).accessibilityHidden(true)
            Text(kind.title).font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkSecondary)
            Spacer(minLength: SharedDesignTokens.Space.xxs4)
            blockActionButton("上移内容块", symbol: "chevron.up", disabled: index == 0) { moveBlock(from: index, offset: -1) }
            blockActionButton("下移内容块", symbol: "chevron.down", disabled: index >= draft.blocks.count - 1) { moveBlock(from: index, offset: 1) }
            blockActionButton("删除内容块", symbol: "trash", isDestructive: true, disabled: draft.blocks.count <= 1) { deleteBlock(at: index) }
        }
    }

    private func blockActionButton(
        _ label: String, symbol: String, isDestructive: Bool = false, disabled: Bool,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        let iconColor: Color = disabled
            ? SharedDesignTokens.borderHairline
            : (isDestructive ? SharedDesignTokens.statusFault : SharedDesignTokens.inkSecondary)
        return Button(action: action) {
            Label(label, systemImage: symbol).labelStyle(.iconOnly)
                .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(iconColor)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
        }
        .buttonStyle(TactilePressButtonStyle()).disabled(disabled)
    }

    @ViewBuilder
    private func blockEditorBody(index: Int, block: NoteBlock) -> some View {
        let textBinding = blockTextBinding(at: index)
        switch block.kind {
        case .heading:
            TextField(block.kind.placeholder, text: textBinding, axis: .vertical)
                .font(SharedTypography.cardTitle.weight(.bold)).foregroundStyle(SharedDesignTokens.inkPrimary)
        case .paragraph:
            TextField(block.kind.placeholder, text: textBinding, axis: .vertical)
                .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary).lineSpacing(4)
        case .codeSnippet:
            codeSnippetEditor(index: index, placeholder: block.kind.placeholder, textBinding: textBinding)
        case .todo:
            todoBlockEditor(index: index, block: block, textBinding: textBinding)
        case .lessonQuote:
            HStack(alignment: .top, spacing: SharedDesignTokens.Space.compact12) {
                RoundedRectangle(cornerRadius: 2, style: .continuous).fill(activeAccent).frame(width: 4).accessibilityHidden(true)
                TextField(block.kind.placeholder, text: textBinding, axis: .vertical)
                    .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkPrimary).lineSpacing(4)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, SharedDesignTokens.Space.xxs4)
        }
    }

    private func codeSnippetEditor(index: Int, placeholder: String, textBinding: Binding<String>) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            TextField("语言标识（如 json / swift / python）", text: blockLanguageBinding(at: index))
                .font(SharedTypography.protocolBadge).foregroundStyle(SharedDesignTokens.inkSecondary)
                .autocorrectionDisabled().textInputAutocapitalization(.never)
            TextField(placeholder, text: textBinding, axis: .vertical)
                .font(SharedTypography.protocolCode).foregroundStyle(SharedDesignTokens.inkPrimary)
                .autocorrectionDisabled().textInputAutocapitalization(.never).lineSpacing(4)
        }
        .padding(SharedDesignTokens.Space.compact12)
        .background { shape.fill(SharedDesignTokens.surfaceInset) }
        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }
    }

    private func todoBlockEditor(index: Int, block: NoteBlock, textBinding: Binding<String>) -> some View {
        HStack(alignment: .top, spacing: SharedDesignTokens.Space.xs8) {
            Button { toggleTodoCompletion(at: index) } label: {
                Label(
                    block.isCompleted ? "标记待办为未完成" : "标记待办为已完成",
                    systemImage: block.isCompleted ? "checkmark.circle.fill" : "circle"
                )
                .labelStyle(.iconOnly).font(SharedTypography.cardTitle)
                .foregroundStyle(block.isCompleted ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary)
                .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                .contentShape(.rect)
            }
            .buttonStyle(TactilePressButtonStyle()).appSensoryFeedback(.selection, trigger: block.isCompleted)

            TextField(block.kind.placeholder, text: textBinding, axis: .vertical)
                .font(SharedTypography.body)
                .foregroundStyle(block.isCompleted ? SharedDesignTokens.inkSecondary : SharedDesignTokens.inkPrimary)
                .strikethrough(block.isCompleted).padding(.top, 10)
        }
    }

    private var addBlockBar: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text("添加内容块").font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkSecondary)
            ScrollView(.horizontal) {
                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(NoteBlockKind.allCases) { kind in
                        Button { appendBlock(kind) } label: {
                            HStack(spacing: SharedDesignTokens.Space.xxs4) {
                                Image(systemName: kind.sfSymbol)
                                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(activeAccent).accessibilityHidden(true)
                                Text(shortAddTitle(for: kind))
                                    .font(SharedTypography.footnote.weight(.semibold)).foregroundStyle(SharedDesignTokens.inkPrimary)
                            }
                            .padding(.horizontal, SharedDesignTokens.Space.compact12)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(SharedDesignTokens.surfaceCard) }
                            .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }.contentShape(.rect)
                        }
                        .buttonStyle(TactilePressButtonStyle())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private func shortAddTitle(for kind: NoteBlockKind) -> String {
        switch kind {
        case .heading: "标题"
        case .paragraph: "正文"
        case .codeSnippet: "代码"
        case .todo: "待办"
        case .lessonQuote: "摘录"
        }
    }

    private var linksSection: some View {
        KnowledgeLinksStripView(
            bundle: appState.knowledgeLinks(forNote: draft), appState: appState,
            onSelectCard: { entry in requestOrPerform(.openCard(entry)) },
            onSelectNote: { relatedNote in requestOrPerform(.switchNote(relatedNote)) },
            onSelectChapter: { chapter in requestOrPerform(.openChapter(chapter)) }
        )
    }

    private func requestOrPerform(_ action: PendingDiscardAction) {
        if hasUnsavedChanges {
            pendingDiscardAction = action
        } else {
            performDiscardAction(action)
        }
    }

    private func executePendingDiscardAction() {
        guard let action = pendingDiscardAction else { return }
        pendingDiscardAction = nil
        performDiscardAction(action)
    }

    private func performDiscardAction(_ action: PendingDiscardAction) {
        switch action {
        case .dismissEditor:
            dismiss()
        case .switchNote(let relatedNote):
            if let onOpenNote {
                dismiss()
                onOpenNote(relatedNote)
            } else {
                loadDraft(relatedNote)
            }
        case .openCard(let entry):
            dismiss()
            if let onOpenCard {
                onOpenCard(entry)
            } else {
                appState.push(.vaultCardDetail(entry.cardNumber), on: appState.selectedTab)
            }
        case .openChapter(let chapter):
            dismiss()
            appState.openChapterRespectingLock(chapter)
        }
    }

    private func loadDraft(_ incoming: PersonalNote) {
        var normalized = incoming
        if normalized.blocks.isEmpty { normalized.blocks = [NoteBlock(kind: .paragraph)] }
        draft = normalized
        baselineDraft = normalized
        newTagText = ""
    }

    private func blockTextBinding(at index: Int) -> Binding<String> {
        Binding(
            get: { draft.blocks.indices.contains(index) ? draft.blocks[index].text : "" },
            set: { if draft.blocks.indices.contains(index) { draft.blocks[index].text = $0 } }
        )
    }

    private func blockLanguageBinding(at index: Int) -> Binding<String> {
        Binding(
            get: { draft.blocks.indices.contains(index) ? (draft.blocks[index].languageTag ?? "") : "" },
            set: { value in
                guard draft.blocks.indices.contains(index) else { return }
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                draft.blocks[index].languageTag = trimmed.isEmpty ? nil : trimmed
            }
        )
    }

    private func appendBlock(_ kind: NoteBlockKind) {
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { draft.blocks.append(NoteBlock(kind: kind)) }
    }

    private func moveBlock(from index: Int, offset: Int) {
        let target = index + offset
        guard draft.blocks.indices.contains(index), draft.blocks.indices.contains(target) else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { draft.blocks.swapAt(index, target) }
    }

    private func deleteBlock(at index: Int) {
        guard draft.blocks.count > 1, draft.blocks.indices.contains(index) else { return }
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion)) { draft.blocks.remove(at: index) }
    }

    private func toggleTodoCompletion(at index: Int) {
        guard draft.blocks.indices.contains(index) else { return }
        draft.blocks[index].isCompleted.toggle()
    }

    private func addPendingTag() {
        let clean = newTagText.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        guard !clean.isEmpty else { return }
        if !draft.tags.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) { draft.tags.append(clean) }
        newTagText = ""
    }

    private func removeTag(_ tag: String) { draft.tags.removeAll { $0 == tag } }

    private func handleSaveNote() {
        let noteToSave = draft
        Task { await appState.upsertPersonalNote(noteToSave); dismiss() }
    }

    private func handleDeleteNote() {
        let noteID = draft.id
        Task { await appState.deletePersonalNote(id: noteID); dismiss() }
    }
}
