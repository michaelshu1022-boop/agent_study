import Foundation
import OSLog

/// Personal Knowledge Workspace state operations hoisted as a sibling extension so
/// `AppStateStore.swift` stays compact while exposing structured notes, custom collections,
/// Markdown import/export, bidirectional knowledge links, and lock-safe chapter routing.
@MainActor
extension AppStateStore {
    private static let personalNotesLogger = Logger(
        subsystem: "com.michaelshu.agentstudy",
        category: "PersonalNotesPersistence"
    )

    public func notes(forCardNumber cardNumber: Int) -> [PersonalNote] {
        sortedNotes(personalNotes.filter { $0.linkedCardNumber == cardNumber })
    }

    public func notes(forChapterID chapterID: String) -> [PersonalNote] {
        sortedNotes(personalNotes.filter { $0.linkedChapterID == chapterID })
    }

    public func notes(inCollection collectionID: UUID) -> [PersonalNote] {
        sortedNotes(personalNotes.filter { $0.collectionIDs.contains(collectionID) })
    }

    public func cardNumbers(inCollection collectionID: UUID) -> Set<Int> {
        Set(savedCardCollections.compactMap { $0.value.contains(collectionID) ? $0.key : nil })
    }

    public func collectionIDs(forCardNumber cardNumber: Int) -> Set<UUID> {
        savedCardCollections[cardNumber] ?? []
    }

    /// Single-source accessibility predicate matching `CraftVaultStore.isEligibleForNotes`:
    /// cards are accessible in Notes ONLY if learned/unlocked/mastered/attempted, favorited, or linked by a personal note.
    public var accessibleNoteCardNumbers: Set<Int> {
        var accessible = unlockedCardNumbers.union(masteredCardNumbers).union(favoriteCardNumbers)
        for note in personalNotes {
            if let num = note.linkedCardNumber, num > 0 {
                accessible.insert(num)
            }
        }
        for entry in vaultCards {
            let objID = LearningObjectiveCatalogBuilder.objectiveID(forChapterID: entry.chapterID)
            let skill = skillMasteryStates[objID]
            if completedChapterIDs.contains(entry.chapterID)
                || (skill?.attemptCount ?? 0) > 0
                || skill?.band == .mastered {
                accessible.insert(entry.cardNumber)
            }
        }
        return accessible
    }

    public func isCardAccessibleInNotes(_ cardNumber: Int) -> Bool {
        guard cardNumber > 0 else { return false }
        return accessibleNoteCardNumbers.contains(cardNumber)
    }

    public func checkedChecklistIndices(forCardNumber cardNumber: Int) -> Set<Int> {
        cardChecklistProgress[cardNumber] ?? []
    }

    public func toggleChecklistItem(cardNumber: Int, index: Int, now: Date = .now) async {
        guard cardNumber > 0, index >= 0 else { return }
        var indices = cardChecklistProgress[cardNumber] ?? []
        if !indices.insert(index).inserted {
            indices.remove(index)
        }
        if indices.isEmpty {
            cardChecklistProgress.removeValue(forKey: cardNumber)
        } else {
            cardChecklistProgress[cardNumber] = indices
        }
        await persistPersonalNotes(now: now)
    }

    public func searchPersonalNotes(
        query: String, collectionID: UUID? = nil, pillar: PillarID? = nil
    ) -> [PersonalNote] {
        let terms = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            .components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }

        let filtered = personalNotes.filter { note in
            if let collectionID, !note.collectionIDs.contains(collectionID) { return false }
            if let pillar, note.linkedPillar != pillar { return false }
            guard !terms.isEmpty else { return true }
            let haystack = note.searchableText
            return terms.allSatisfy { haystack.contains($0) }
        }
        guard !terms.isEmpty else { return sortedNotes(filtered) }

        return filtered.sorted { lhs, rhs in
            let lhsRank = searchRelevanceRank(note: lhs, terms: terms)
            let rhsRank = searchRelevanceRank(note: rhs, terms: terms)
            if lhsRank != rhsRank { return lhsRank > rhsRank }
            if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    public func createBlankNote(
        linkedPillar: PillarID? = nil, linkedChapterID: String? = nil,
        linkedCardNumber: Int? = nil, defaultTitle: String = "", now: Date = .now
    ) -> PersonalNote {
        let resolvedChapter = linkedChapterID.flatMap { id in allIndexedChapters.first { $0.id == id } }
        let resolvedCard = linkedCardNumber.flatMap { num in vaultCards.first { $0.cardNumber == num } }
        return PersonalNote(
            title: defaultTitle,
            blocks: [NoteBlock(kind: .paragraph)],
            linkedPillar: linkedPillar ?? resolvedChapter?.pillar ?? resolvedCard?.pillar,
            linkedChapterID: linkedChapterID ?? resolvedCard?.chapterID,
            linkedCardNumber: linkedCardNumber ?? resolvedChapter?.vaultCardNumber,
            collectionIDs: [], tags: [], createdAt: now, updatedAt: now
        )
    }

    public func upsertPersonalNote(_ note: PersonalNote, now: Date = .now) async {
        var sanitized = note
        sanitized.tags = deduplicatedCleanTags(note.tags)
        sanitized.updatedAt = now
        if let index = personalNotes.firstIndex(where: { $0.id == note.id }) {
            sanitized.createdAt = personalNotes[index].createdAt
            personalNotes[index] = sanitized
        } else {
            personalNotes.insert(sanitized, at: 0)
        }
        personalNotes = sortedNotes(personalNotes)
        await persistPersonalNotes(now: now)
    }

    public func deletePersonalNote(id: UUID, now: Date = .now) async {
        let beforeCount = personalNotes.count
        personalNotes.removeAll { $0.id == id }
        guard personalNotes.count != beforeCount else { return }
        await persistPersonalNotes(now: now)
    }

    public func upsertNoteCollection(_ collection: NoteCollection, now: Date = .now) async {
        var sanitized = collection
        let trimmedName = collection.name.trimmingCharacters(in: .whitespacesAndNewlines)
        sanitized.name = trimmedName.isEmpty ? "未命名收藏夹" : trimmedName
        let trimmedSymbol = collection.iconSymbol.trimmingCharacters(in: .whitespacesAndNewlines)
        sanitized.iconSymbol = trimmedSymbol.isEmpty ? "folder.fill" : trimmedSymbol

        if let index = noteCollections.firstIndex(where: { $0.id == collection.id }) {
            sanitized.createdAt = noteCollections[index].createdAt
            noteCollections[index] = sanitized
        } else {
            noteCollections.append(sanitized)
        }
        await persistPersonalNotes(now: now)
    }

    public func deleteNoteCollection(id: UUID, now: Date = .now) async {
        let beforeCount = noteCollections.count
        noteCollections.removeAll { $0.id == id }

        var notesMutated = false
        for index in personalNotes.indices where personalNotes[index].collectionIDs.remove(id) != nil {
            personalNotes[index].updatedAt = now
            notesMutated = true
        }

        var cardsMutated = false
        for cardNumber in Array(savedCardCollections.keys) {
            guard var assigned = savedCardCollections[cardNumber], assigned.remove(id) != nil else { continue }
            cardsMutated = true
            if assigned.isEmpty { savedCardCollections.removeValue(forKey: cardNumber) }
            else { savedCardCollections[cardNumber] = assigned }
        }

        guard noteCollections.count != beforeCount || notesMutated || cardsMutated else { return }
        await persistPersonalNotes(now: now)
    }

    public func toggleCollection(_ collectionID: UUID, forNote noteID: UUID, now: Date = .now) async {
        guard let index = personalNotes.firstIndex(where: { $0.id == noteID }) else { return }
        if !personalNotes[index].collectionIDs.insert(collectionID).inserted {
            personalNotes[index].collectionIDs.remove(collectionID)
        }
        personalNotes[index].updatedAt = now
        personalNotes = sortedNotes(personalNotes)
        await persistPersonalNotes(now: now)
    }

    public func toggleCollection(_ collectionID: UUID, forCardNumber cardNumber: Int, now: Date = .now) async {
        guard cardNumber > 0 else { return }
        var assigned = savedCardCollections[cardNumber] ?? []
        if !assigned.insert(collectionID).inserted { assigned.remove(collectionID) }
        if assigned.isEmpty { savedCardCollections.removeValue(forKey: cardNumber) }
        else { savedCardCollections[cardNumber] = assigned }
        await persistPersonalNotes(now: now)
    }

    @discardableResult
    public func importMarkdownNotes(
        _ markdown: String, linkedPillar: PillarID? = nil, linkedChapterID: String? = nil,
        linkedCardNumber: Int? = nil, collectionID: UUID? = nil, now: Date = .now
    ) async -> Int {
        var imported = MarkdownNoteCodec.importMarkdown(
            markdown, linkedPillar: linkedPillar, linkedChapterID: linkedChapterID,
            linkedCardNumber: linkedCardNumber, now: now
        )
        guard !imported.isEmpty else { return 0 }
        let chapters = allIndexedChapters
        for index in imported.indices {
            if let rawRef = imported[index].linkedChapterID?.trimmingCharacters(in: .whitespacesAndNewlines), !rawRef.isEmpty {
                if let matchedChapter = chapters.first(where: { $0.id == rawRef || $0.code == rawRef }) {
                    imported[index].linkedChapterID = matchedChapter.id
                    if imported[index].linkedPillar == nil { imported[index].linkedPillar = matchedChapter.pillar }
                    if imported[index].linkedCardNumber == nil { imported[index].linkedCardNumber = matchedChapter.vaultCardNumber }
                }
            }
            if let cardNum = imported[index].linkedCardNumber,
               let matchedCard = vaultCards.first(where: { $0.cardNumber == cardNum }) {
                if imported[index].linkedPillar == nil { imported[index].linkedPillar = matchedCard.pillar }
                if imported[index].linkedChapterID == nil { imported[index].linkedChapterID = matchedCard.chapterID }
            }
            if let collectionID {
                imported[index].collectionIDs.insert(collectionID)
            }
        }
        personalNotes = sortedNotes(imported + personalNotes)
        await persistPersonalNotes(now: now)
        return imported.count
    }

    public func exportAllNotesMarkdown() -> String {
        guard !personalNotes.isEmpty else { return "" }
        return sortedNotes(personalNotes).map { exportSingleNoteMarkdown($0) }.joined(separator: "\n\n---\n\n")
    }

    public func exportSingleNoteMarkdown(_ note: PersonalNote) -> String {
        let chapterCode: String?
        if let chapterID = note.linkedChapterID {
            chapterCode = allIndexedChapters.first(where: { $0.id == chapterID })?.code
        } else if let cardNumber = note.linkedCardNumber {
            chapterCode = allIndexedChapters.first(where: { $0.vaultCardNumber == cardNumber })?.code
        } else {
            chapterCode = nil
        }
        let cardTitle = note.linkedCardNumber.flatMap { num in vaultCards.first(where: { $0.cardNumber == num })?.card.title }
        return MarkdownNoteCodec.exportNote(note, linkedChapterCode: chapterCode, linkedCardTitle: cardTitle)
    }

    public func knowledgeLinks(forCard card: VaultCardCatalogEntry) -> KnowledgeLinkBundle {
        let accessible = accessibleNoteCardNumbers
        let accessibleCards = vaultCards.filter { accessible.contains($0.cardNumber) }
        return KnowledgeLinkGraph().links(
            forCard: card, allChapters: allIndexedChapters, allCards: accessibleCards,
            notes: personalNotes, allowedCardNumbers: accessible
        )
    }

    public func knowledgeLinks(forNote note: PersonalNote) -> KnowledgeLinkBundle {
        let accessible = accessibleNoteCardNumbers
        let accessibleCards = vaultCards.filter { accessible.contains($0.cardNumber) }
        return KnowledgeLinkGraph().links(
            forNote: note, allChapters: allIndexedChapters, allCards: accessibleCards,
            notes: personalNotes, allowedCardNumbers: accessible
        )
    }

    public func knowledgeLinks(forChapter chapter: ChapterIndexEntry) -> KnowledgeLinkBundle {
        let accessible = accessibleNoteCardNumbers
        let accessibleCards = vaultCards.filter { accessible.contains($0.cardNumber) }
        return KnowledgeLinkGraph().links(
            forChapter: chapter, allChapters: allIndexedChapters, allCards: accessibleCards,
            notes: personalNotes, allowedCardNumbers: accessible
        )
    }

    public func openChapterRespectingLock(_ chapter: ChapterIndexEntry) {
        selectPillar(chapter.pillar)
        if isPillarUnlocked(chapter.pillar) {
            setPath([], for: .pathMap)
            push(.microLesson(chapter), on: .pathMap)
        } else {
            setPath([], for: .pathMap)
        }
        selectTab(.pathMap)
    }

    private var allIndexedChapters: [ChapterIndexEntry] {
        (manifest?.worlds ?? []).flatMap(\.chapters)
    }

    private func sortedNotes(_ notes: [PersonalNote]) -> [PersonalNote] {
        notes.sorted { lhs, rhs in
            if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return lhs.id.uuidString < rhs.id.uuidString
        }
    }

    private func deduplicatedCleanTags(_ rawTags: [String]) -> [String] {
        var result: [String] = []
        for raw in rawTags {
            let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "#"))
            if !clean.isEmpty, !result.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) {
                result.append(clean)
            }
        }
        return result
    }

    internal func persistPersonalNotes(now: Date = .now) async {
        let snapshot = PersonalNotesSnapshot(
            notes: personalNotes,
            collections: noteCollections,
            savedCardCollections: savedCardCollections,
            cardChecklistProgress: cardChecklistProgress,
            updatedAt: now
        )
        do {
            try personalNotesService.saveSnapshot(snapshot)
            hasPendingUnsavedNotes = false
            hasPendingUnsavedChanges = hasPendingUnsavedProgress
            lastPersistedAt = now
            if !hasPendingUnsavedProgress {
                persistenceSaveError = nil
            }
        } catch {
            Self.personalNotesLogger.error("保存本地个人笔记失败：\(error.localizedDescription, privacy: .public)")
            hasPendingUnsavedNotes = true
            hasPendingUnsavedChanges = true
            persistenceSaveError = "个人笔记保存失败，请检查设备存储空间后重试。"
        }
    }

    private func searchRelevanceRank(note: PersonalNote, terms: [String]) -> Int {
        let lowerTitle = note.displayTitle.lowercased()
        let lowerTags = note.tags.map { $0.lowercased() }
        return terms.reduce(0) { acc, term in
            acc + (lowerTitle.contains(term) ? 30 : 0) + (lowerTags.contains(where: { $0.contains(term) }) ? 18 : 0)
        }
    }
}
