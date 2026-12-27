import SwiftUI

/// Modal sheet for creating/deleting custom knowledge collections and assigning
/// collections to a specific personal note or knowledge card.
public struct NoteCollectionSheetView: View {
    private let appState: AppStateStore
    private let noteID: UUID?
    private let cardNumber: Int?
    private let selectedCollectionIDsBinding: Binding<Set<UUID>>?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @State private var newCollectionName = ""
    @State private var selectedSymbol = NoteCollection.suggestedSymbols.first ?? "folder.fill"
    @State private var pendingDeletionCollection: NoteCollection?

    public init(
        appState: AppStateStore, noteID: UUID? = nil, cardNumber: Int? = nil,
        selectedCollectionIDs: Binding<Set<UUID>>? = nil
    ) {
        self.appState = appState
        self.noteID = noteID
        self.cardNumber = cardNumber
        self.selectedCollectionIDsBinding = selectedCollectionIDs
    }

    public var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: SharedDesignTokens.Space.md24) {
                    createCollectionCard
                    collectionsListSection
                }
                .padding(SharedDesignTokens.Space.sm16)
            }
            .scrollIndicators(.hidden)
            .background(SharedDesignTokens.canvasPrimary.ignoresSafeArea())
            .navigationTitle(sheetTitle).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
            .alert("删除收藏夹？", isPresented: deleteConfirmationPresented, presenting: pendingDeletionCollection) { item in
                Button("取消", role: .cancel) { pendingDeletionCollection = nil }
                Button("删除", role: .destructive) {
                    Task { await appState.deleteNoteCollection(id: item.id) }
                    pendingDeletionCollection = nil
                }
            } message: { item in
                Text("删除「\(item.name)」不会删除里面的笔记或知识卡，只会移除该分组。")
            }
        }
        .presentationDetents([.medium, .large]).presentationDragIndicator(.visible)
    }

    private var isAssignmentMode: Bool { noteID != nil || cardNumber != nil || selectedCollectionIDsBinding != nil }
    private var sheetTitle: String {
        if cardNumber != nil { return "加入收藏夹" }
        return isAssignmentMode ? "选择收藏夹" : "管理收藏夹"
    }
    private var onTerracottaForeground: Color { colorScheme == .dark ? SharedDesignTokens.canvasPrimary : SharedDesignTokens.inkPrimary }
    private var deleteConfirmationPresented: Binding<Bool> {
        Binding(get: { pendingDeletionCollection != nil }, set: { if !$0 { pendingDeletionCollection = nil } })
    }

    private var createCollectionCard: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let trimmed = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)

        return CraftSurfaceCardView(isInset: false) {
            VStack(alignment: .leading, spacing: SharedDesignTokens.Space.compact12) {
                Text("新建收藏夹").font(SharedTypography.cardTitle).foregroundStyle(SharedDesignTokens.inkPrimary)

                HStack(spacing: SharedDesignTokens.Space.xs8) {
                    TextField("例如：MCP 实战、面试准备", text: $newCollectionName)
                        .font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                        .submitLabel(.done).onSubmit { handleCreateCollection() }
                        .padding(.horizontal, SharedDesignTokens.Space.compact12)
                        .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        .background { shape.fill(SharedDesignTokens.surfaceInset) }
                        .overlay { shape.strokeBorder(SharedDesignTokens.borderHairline, lineWidth: 1) }

                    Button { handleCreateCollection() } label: {
                        Text("创建")
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(trimmed.isEmpty ? SharedDesignTokens.inkSecondary : onTerracottaForeground)
                            .padding(.horizontal, SharedDesignTokens.Space.sm16)
                            .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                            .background { shape.fill(trimmed.isEmpty ? SharedDesignTokens.surfaceInset : SharedDesignTokens.accentTerracotta) }
                            .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle()).disabled(trimmed.isEmpty)
                }

                symbolPickerRow
            }
        }
    }

    private var symbolPickerRow: some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        return ScrollView(.horizontal) {
            HStack(spacing: SharedDesignTokens.Space.xs8) {
                ForEach(NoteCollection.suggestedSymbols, id: \.self) { symbol in
                    let isSelected = selectedSymbol == symbol
                    Button { selectedSymbol = symbol } label: {
                        Image(systemName: symbol)
                            .font(SharedTypography.subheadline.weight(.semibold))
                            .foregroundStyle(isSelected ? onTerracottaForeground : SharedDesignTokens.inkSecondary)
                            .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                            .background {
                                shape.fill(isSelected ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.surfaceInset)
                            }
                            .overlay {
                                shape.strokeBorder(
                                    isSelected
                                        ? (differentiateWithoutColor ? SharedDesignTokens.inkPrimary : SharedDesignTokens.accentTerracotta)
                                        : SharedDesignTokens.borderHairline,
                                    lineWidth: isSelected ? (differentiateWithoutColor ? 2 : 1) : 1
                                )
                            }
                            .contentShape(.rect)
                    }
                    .buttonStyle(TactilePressButtonStyle())
                    .accessibilityLabel(symbolAccessibilityTitle(symbol))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private func symbolAccessibilityTitle(_ symbol: String) -> String {
        switch symbol {
        case "folder.fill": "文件夹图标"
        case "bookmark.fill": "书签图标"
        case "wrench.and.screwdriver.fill": "工具图标"
        case "cpu.fill": "芯片图标"
        case "shield.fill": "安全图标"
        case "doc.text.fill": "文档图标"
        default: "收藏夹图标"
        }
    }

    private var collectionsListSection: some View {
        VStack(alignment: .leading, spacing: SharedDesignTokens.Space.xs8) {
            Text(isAssignmentMode ? "轻点勾选所属收藏夹" : "已有收藏夹")
                .font(SharedTypography.footnote.weight(.medium)).foregroundStyle(SharedDesignTokens.inkSecondary)

            if appState.noteCollections.isEmpty {
                CraftSurfaceCardView(isInset: true) {
                    Text("还没有自定义收藏夹，先在上方创建一个，方便把相关知识卡和笔记归类整理。")
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.inkSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                VStack(spacing: SharedDesignTokens.Space.xs8) {
                    ForEach(appState.noteCollections) { collection in collectionRow(collection) }
                }
            }
        }
    }

    private func collectionRow(_ collection: NoteCollection) -> some View {
        let shape = RoundedRectangle(cornerRadius: SharedDesignTokens.Radius.inset, style: .continuous)
        let accent = collection.pillarAccent.map {
            PathUnitVisualPalette.palette(for: $0).readableForeground(for: colorScheme)
        } ?? SharedDesignTokens.accentTerracotta
        let subtitle = "\(appState.notes(inCollection: collection.id).count) 篇笔记 · \(appState.cardNumbers(inCollection: collection.id).count) 张卡片"
        let isAssigned = isCollectionAssigned(collection.id)

        return HStack(spacing: SharedDesignTokens.Space.xs8) {
            if isAssignmentMode {
                Button { handleToggleAssignment(collectionID: collection.id) } label: {
                    collectionInfoContent(
                        collection: collection, accent: accent, subtitle: subtitle,
                        trailingSymbol: isAssigned ? "checkmark.circle.fill" : "circle",
                        trailingColor: isAssigned ? SharedDesignTokens.statusVerified : SharedDesignTokens.inkSecondary
                    )
                }
                .buttonStyle(TactilePressButtonStyle()).accessibilityAddTraits(isAssigned ? .isSelected : [])
            } else {
                collectionInfoContent(
                    collection: collection, accent: accent, subtitle: subtitle,
                    trailingSymbol: nil, trailingColor: SharedDesignTokens.inkSecondary
                )
                Button { pendingDeletionCollection = collection } label: {
                    Label("删除收藏夹 \(collection.name)", systemImage: "trash").labelStyle(.iconOnly)
                        .font(SharedTypography.subheadline).foregroundStyle(SharedDesignTokens.statusFault)
                        .frame(minWidth: SharedDesignTokens.minimumTapTarget, minHeight: SharedDesignTokens.minimumTapTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(TactilePressButtonStyle())
            }
        }
        .padding(.horizontal, SharedDesignTokens.Space.compact12).padding(.vertical, SharedDesignTokens.Space.xxs4)
        .background {
            shape.fill(SharedDesignTokens.surfaceCard)
                .overlay { if isAssignmentMode && isAssigned { shape.fill(SharedDesignTokens.statusVerified.opacity(0.08)) } }
        }
        .overlay {
            shape.strokeBorder(
                (isAssignmentMode && isAssigned) ? SharedDesignTokens.statusVerified : SharedDesignTokens.borderHairline,
                lineWidth: (isAssignmentMode && isAssigned) ? (differentiateWithoutColor ? 2 : 1.5) : 1
            )
        }
    }

    private func collectionInfoContent(
        collection: NoteCollection, accent: Color, subtitle: String,
        trailingSymbol: String?, trailingColor: Color
    ) -> some View {
        HStack(spacing: SharedDesignTokens.Space.compact12) {
            Image(systemName: collection.iconSymbol)
                .font(SharedTypography.cardTitle).foregroundStyle(accent)
                .frame(width: 28, alignment: .center).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(collection.name).font(SharedTypography.subheadline.weight(.semibold))
                    .foregroundStyle(SharedDesignTokens.inkPrimary).lineLimit(1)
                Text(subtitle).font(SharedTypography.footnote).monospacedDigit().foregroundStyle(SharedDesignTokens.inkSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let trailingSymbol {
                Image(systemName: trailingSymbol).font(SharedTypography.cardTitle)
                    .foregroundStyle(trailingColor).accessibilityHidden(true)
            }
        }
        .frame(minHeight: SharedDesignTokens.minimumTapTarget).contentShape(.rect)
    }

    private func isCollectionAssigned(_ collectionID: UUID) -> Bool {
        if let cardNumber { return appState.collectionIDs(forCardNumber: cardNumber).contains(collectionID) }
        if let selectedCollectionIDsBinding { return selectedCollectionIDsBinding.wrappedValue.contains(collectionID) }
        if let noteID, let note = appState.personalNotes.first(where: { $0.id == noteID }) {
            return note.collectionIDs.contains(collectionID)
        }
        return false
    }

    private func handleToggleAssignment(collectionID: UUID) {
        if let cardNumber {
            Task { await appState.toggleCollection(collectionID, forCardNumber: cardNumber) }
            return
        }
        if let selectedCollectionIDsBinding {
            if !selectedCollectionIDsBinding.wrappedValue.insert(collectionID).inserted {
                selectedCollectionIDsBinding.wrappedValue.remove(collectionID)
            }
            return
        }
        if let noteID, appState.personalNotes.contains(where: { $0.id == noteID }) {
            Task { await appState.toggleCollection(collectionID, forNote: noteID) }
        }
    }

    private func handleCreateCollection() {
        let trimmed = newCollectionName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let created = NoteCollection(name: trimmed, iconSymbol: selectedSymbol, pillarAccent: appState.activePillar)
        newCollectionName = ""
        Task {
            await appState.upsertNoteCollection(created)
            if isAssignmentMode { handleToggleAssignment(collectionID: created.id) }
        }
    }
}
