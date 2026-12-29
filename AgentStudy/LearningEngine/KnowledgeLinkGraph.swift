import Foundation

/// Bidirectional link recommendations connecting chapters, curriculum cards, and personal notes.
public struct KnowledgeLinkBundle: Equatable, Sendable {
    public let relatedChapters: [ChapterIndexEntry]
    public let relatedCards: [VaultCardCatalogEntry]
    public let relatedNotes: [PersonalNote]

    public static let empty = KnowledgeLinkBundle(relatedChapters: [], relatedCards: [], relatedNotes: [])

    public var isEmpty: Bool { relatedChapters.isEmpty && relatedCards.isEmpty && relatedNotes.isEmpty }
    public var totalCount: Int { relatedChapters.count + relatedCards.count + relatedNotes.count }

    public init(
        relatedChapters: [ChapterIndexEntry] = [],
        relatedCards: [VaultCardCatalogEntry] = [],
        relatedNotes: [PersonalNote] = []
    ) {
        self.relatedChapters = relatedChapters
        self.relatedCards = relatedCards
        self.relatedNotes = relatedNotes
    }
}

/// Pure deterministic bidirectional knowledge link scorer across chapters, cards, and user notes.
public struct KnowledgeLinkGraph: Sendable {
    public init() {}

    public func links(
        forCard card: VaultCardCatalogEntry,
        allChapters: [ChapterIndexEntry],
        allCards: [VaultCardCatalogEntry],
        notes: [PersonalNote],
        limitPerKind: Int = 5,
        allowedCardNumbers: Set<Int>? = nil
    ) -> KnowledgeLinkBundle {
        let limit = max(0, limitPerKind)
        guard limit > 0 else { return .empty }
        let eligibleCards = allowedCardNumbers.map { allowed in allCards.filter { allowed.contains($0.cardNumber) } } ?? allCards
        let sourceTags = normalizedTokens(card.card.tags + [card.card.title, card.chapterTitle])

        let chapters = rankedChapters(allChapters, limit: limit, excludingID: nil) { chapter in
            var score = 0
            if chapter.id == card.chapterID || chapter.vaultCardNumber == card.cardNumber { score += 100 }
            if chapter.pillar == card.pillar {
                score += 30 + (abs(chapter.vaultCardNumber - card.cardNumber) == 1 ? 12 : 0)
            }
            return score + tokenOverlapScore(sourceTags, normalizedTokens(chapter.keywords + [chapter.title, chapter.vaultCardTitle]))
        }

        let cards = rankedCards(eligibleCards, limit: limit, excludingNumber: card.cardNumber) { candidate in
            var score = 0
            if candidate.pillar == card.pillar {
                score += 30 + (abs(candidate.cardNumber - card.cardNumber) == 1 ? 15 : 0)
            }
            return score + tokenOverlapScore(sourceTags, normalizedTokens(candidate.card.tags + [candidate.card.title]))
        }

        let relatedNotes = rankedNotes(notes, limit: limit, excludingID: nil) { note in
            var score = 0
            if note.linkedCardNumber == card.cardNumber { score += 100 }
            if note.linkedChapterID == card.chapterID { score += 90 }
            if note.linkedPillar == card.pillar { score += 28 }
            return score + noteKeywordScore(note: note, referenceTokens: sourceTags)
        }
        return KnowledgeLinkBundle(relatedChapters: chapters, relatedCards: cards, relatedNotes: relatedNotes)
    }

    public func links(
        forNote note: PersonalNote,
        allChapters: [ChapterIndexEntry],
        allCards: [VaultCardCatalogEntry],
        notes: [PersonalNote],
        limitPerKind: Int = 5,
        allowedCardNumbers: Set<Int>? = nil
    ) -> KnowledgeLinkBundle {
        let limit = max(0, limitPerKind)
        guard limit > 0 else { return .empty }
        let eligibleCards = allowedCardNumbers.map { allowed in allCards.filter { allowed.contains($0.cardNumber) } } ?? allCards
        let noteTokens = normalizedTokens(note.tags + [note.title])
        let noteSearchable = note.searchableText

        let chapters = rankedChapters(allChapters, limit: limit, excludingID: nil) { chapter in
            var score = 0
            if note.linkedChapterID == chapter.id { score += 100 }
            if note.linkedCardNumber == chapter.vaultCardNumber { score += 95 }
            if note.linkedPillar == chapter.pillar { score += 28 }
            let chapterTokens = normalizedTokens(chapter.keywords + [chapter.title, chapter.vaultCardTitle])
            return score + tokenOverlapScore(noteTokens, chapterTokens) + mentionBonus(in: noteSearchable, keywords: normalizedTokens(chapter.keywords))
        }

        let cards = rankedCards(eligibleCards, limit: limit, excludingNumber: nil) { card in
            var score = 0
            if note.linkedCardNumber == card.cardNumber { score += 100 }
            if note.linkedChapterID == card.chapterID { score += 90 }
            if note.linkedPillar == card.pillar { score += 28 }
            let cardTokens = normalizedTokens(card.card.tags + [card.card.title, card.chapterTitle])
            return score + tokenOverlapScore(noteTokens, cardTokens) + mentionBonus(in: noteSearchable, keywords: normalizedTokens(card.card.tags))
        }

        let peerNotes = rankedNotes(notes, limit: limit, excludingID: note.id) { candidate in
            var score = 0
            if let num = note.linkedCardNumber, candidate.linkedCardNumber == num { score += 95 }
            if let cid = note.linkedChapterID, candidate.linkedChapterID == cid { score += 90 }
            let sharedCollections = note.collectionIDs.intersection(candidate.collectionIDs).count
            if sharedCollections > 0 { score += min(50, sharedCollections * 25) }
            if let p = note.linkedPillar, candidate.linkedPillar == p { score += 24 }
            return score + tokenOverlapScore(noteTokens, normalizedTokens(candidate.tags + [candidate.title]))
        }
        return KnowledgeLinkBundle(relatedChapters: chapters, relatedCards: cards, relatedNotes: peerNotes)
    }

    public func links(
        forChapter chapter: ChapterIndexEntry,
        allChapters: [ChapterIndexEntry],
        allCards: [VaultCardCatalogEntry],
        notes: [PersonalNote],
        limitPerKind: Int = 5,
        allowedCardNumbers: Set<Int>? = nil
    ) -> KnowledgeLinkBundle {
        let limit = max(0, limitPerKind)
        guard limit > 0 else { return .empty }
        let eligibleCards = allowedCardNumbers.map { allowed in allCards.filter { allowed.contains($0.cardNumber) } } ?? allCards
        let chapterTokens = normalizedTokens(chapter.keywords + [chapter.title, chapter.vaultCardTitle])

        let peerChapters = rankedChapters(allChapters, limit: limit, excludingID: chapter.id) { candidate in
            var score = 0
            if candidate.pillar == chapter.pillar {
                score += 30 + (abs(candidate.vaultCardNumber - chapter.vaultCardNumber) == 1 ? 20 : 0)
            }
            return score + tokenOverlapScore(chapterTokens, normalizedTokens(candidate.keywords + [candidate.title]))
        }

        let cards = rankedCards(eligibleCards, limit: limit, excludingNumber: nil) { card in
            var score = 0
            if card.chapterID == chapter.id || card.cardNumber == chapter.vaultCardNumber { score += 100 }
            if card.pillar == chapter.pillar { score += 30 }
            return score + tokenOverlapScore(chapterTokens, normalizedTokens(card.card.tags + [card.card.title]))
        }

        let relatedNotes = rankedNotes(notes, limit: limit, excludingID: nil) { note in
            var score = 0
            if note.linkedChapterID == chapter.id { score += 100 }
            if note.linkedCardNumber == chapter.vaultCardNumber { score += 95 }
            if note.linkedPillar == chapter.pillar { score += 28 }
            return score + noteKeywordScore(note: note, referenceTokens: chapterTokens)
        }
        return KnowledgeLinkBundle(relatedChapters: peerChapters, relatedCards: cards, relatedNotes: relatedNotes)
    }

    private func rankedChapters(
        _ chapters: [ChapterIndexEntry], limit: Int, excludingID: String?, score: (ChapterIndexEntry) -> Int
    ) -> [ChapterIndexEntry] {
        chapters.compactMap { ch -> (ChapterIndexEntry, Int)? in
            if let excludingID, ch.id == excludingID { return nil }
            let s = score(ch)
            return s > 0 ? (ch, s) : nil
        }.sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            if lhs.0.vaultCardNumber != rhs.0.vaultCardNumber { return lhs.0.vaultCardNumber < rhs.0.vaultCardNumber }
            return lhs.0.id < rhs.0.id
        }.prefix(limit).map(\.0)
    }

    private func rankedCards(
        _ cards: [VaultCardCatalogEntry], limit: Int, excludingNumber: Int?, score: (VaultCardCatalogEntry) -> Int
    ) -> [VaultCardCatalogEntry] {
        cards.compactMap { card -> (VaultCardCatalogEntry, Int)? in
            if let excludingNumber, card.cardNumber == excludingNumber { return nil }
            let s = score(card)
            return s > 0 ? (card, s) : nil
        }.sorted { lhs, rhs in
            lhs.1 != rhs.1 ? lhs.1 > rhs.1 : lhs.0.cardNumber < rhs.0.cardNumber
        }.prefix(limit).map(\.0)
    }

    private func rankedNotes(
        _ notes: [PersonalNote], limit: Int, excludingID: UUID?, score: (PersonalNote) -> Int
    ) -> [PersonalNote] {
        notes.compactMap { note -> (PersonalNote, Int)? in
            if let excludingID, note.id == excludingID { return nil }
            let s = score(note)
            return s > 0 ? (note, s) : nil
        }.sorted { lhs, rhs in
            if lhs.1 != rhs.1 { return lhs.1 > rhs.1 }
            if lhs.0.updatedAt != rhs.0.updatedAt { return lhs.0.updatedAt > rhs.0.updatedAt }
            return lhs.0.id.uuidString < rhs.0.id.uuidString
        }.prefix(limit).map(\.0)
    }

    private func noteKeywordScore(note: PersonalNote, referenceTokens: Set<String>) -> Int {
        tokenOverlapScore(normalizedTokens(note.tags + [note.title]), referenceTokens)
            + mentionBonus(in: note.searchableText, keywords: referenceTokens)
    }

    private func tokenOverlapScore(_ lhs: Set<String>, _ rhs: Set<String>) -> Int {
        min(60, lhs.intersection(rhs).count * 18)
    }

    private func mentionBonus(in searchableText: String, keywords: Set<String>) -> Int {
        guard !searchableText.isEmpty, !keywords.isEmpty else { return 0 }
        let matches = keywords.reduce(0) { $0 + (($1.count >= 2 && searchableText.contains($1)) ? 1 : 0) }
        return min(32, matches * 8)
    }

    private func normalizedTokens(_ inputs: [String]) -> Set<String> {
        let separators = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "/,:;·|()（）[]【】#-_"))
        var result: Set<String> = []
        for raw in inputs {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if trimmed.count >= 2 { result.insert(trimmed) }
            for piece in trimmed.components(separatedBy: separators) where piece.count >= 2 { result.insert(piece) }
        }
        return result
    }
}
