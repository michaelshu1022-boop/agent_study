import Foundation

/// Structured block types supported inside a personal study note.
public enum NoteBlockKind: String, Codable, CaseIterable, Hashable, Identifiable, Sendable {
    case heading, paragraph, codeSnippet, todo, lessonQuote
    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .heading: "标题"
        case .paragraph: "正文"
        case .codeSnippet: "代码 / JSON"
        case .todo: "待办"
        case .lessonQuote: "课程摘录"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .heading: "textformat.size"
        case .paragraph: "text.alignleft"
        case .codeSnippet: "chevron.left.forwardslash.chevron.right"
        case .todo: "checkmark.square"
        case .lessonQuote: "quote.opening"
        }
    }

    public var placeholder: String {
        switch self {
        case .heading: "输入小节标题"
        case .paragraph: "记录你的理解、笔记或排查思路"
        case .codeSnippet: "粘贴 JSON、命令或代码片段"
        case .todo: "写下待验证的问题或实践任务"
        case .lessonQuote: "摘录课程要点或生产实践结论"
        }
    }
}

/// Individual content block composing a structured `PersonalNote`.
public struct NoteBlock: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID; public var kind: NoteBlockKind; public var text: String
    public var isCompleted: Bool; public var languageTag: String?

    public init(id: UUID = UUID(), kind: NoteBlockKind, text: String = "", isCompleted: Bool = false, languageTag: String? = nil) {
        self.id = id; self.kind = kind; self.text = text; self.isCompleted = isCompleted; self.languageTag = languageTag
    }

    private enum CodingKeys: String, CodingKey { case id, kind, text, isCompleted, languageTag }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            kind: try c.decodeIfPresent(NoteBlockKind.self, forKey: .kind) ?? .paragraph,
            text: try c.decodeIfPresent(String.self, forKey: .text) ?? "",
            isCompleted: try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false,
            languageTag: try c.decodeIfPresent(String.self, forKey: .languageTag)
        )
    }
}

/// User-authored structured knowledge note optionally linked to a unit, chapter, or card.
public struct PersonalNote: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID; public var title: String; public var blocks: [NoteBlock]
    public var linkedPillar: PillarID?; public var linkedChapterID: String?; public var linkedCardNumber: Int?
    public var collectionIDs: Set<UUID>; public var tags: [String]; public var createdAt: Date; public var updatedAt: Date

    public init(
        id: UUID = UUID(), title: String = "", blocks: [NoteBlock] = [NoteBlock(kind: .paragraph)],
        linkedPillar: PillarID? = nil, linkedChapterID: String? = nil, linkedCardNumber: Int? = nil,
        collectionIDs: Set<UUID> = [], tags: [String] = [], createdAt: Date = .now, updatedAt: Date = .now
    ) {
        self.id = id; self.title = title; self.blocks = blocks; self.linkedPillar = linkedPillar
        self.linkedChapterID = linkedChapterID; self.linkedCardNumber = linkedCardNumber
        self.collectionIDs = collectionIDs; self.tags = tags; self.createdAt = createdAt; self.updatedAt = updatedAt
    }

    public var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "未命名笔记" : trimmed
    }

    public var plainTextSummary: String {
        let joined = blocks.compactMap { b -> String? in
            let s = b.text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }.joined(separator: " ")
            return s.isEmpty ? nil : s
        }.joined(separator: " ")
        return joined.count > 140 ? String(joined.prefix(139)) + "…" : joined
    }

    public var searchableText: String {
        var parts: [String] = [title, displayTitle] + tags
        if let p = linkedPillar { parts.append(contentsOf: [p.shortTitle, p.rawValue]) }
        if let cid = linkedChapterID { parts.append(cid) }
        if let n = linkedCardNumber { parts.append(contentsOf: ["\(n)", n < 10 ? "#0\(n)" : "#\(n)"]) }
        for b in blocks { parts.append(b.text); if let lang = b.languageTag { parts.append(lang) } }
        return parts.joined(separator: " ").lowercased()
    }

    public var openTodoCount: Int { blocks.reduce(0) { $0 + (($1.kind == .todo && !$1.isCompleted) ? 1 : 0) } }
    public var completedTodoCount: Int { blocks.reduce(0) { $0 + (($1.kind == .todo && $1.isCompleted) ? 1 : 0) } }

    private enum CodingKeys: String, CodingKey {
        case id, title, blocks, linkedPillar, linkedChapterID, linkedCardNumber, collectionIDs, tags, createdAt, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let updated = try c.decodeIfPresent(Date.self, forKey: .updatedAt)
        let created = try c.decodeIfPresent(Date.self, forKey: .createdAt)
        let fallback = updated ?? created ?? .now
        self.init(
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            title: try c.decodeIfPresent(String.self, forKey: .title) ?? "",
            blocks: try c.decodeIfPresent([NoteBlock].self, forKey: .blocks) ?? [],
            linkedPillar: try c.decodeIfPresent(PillarID.self, forKey: .linkedPillar),
            linkedChapterID: try c.decodeIfPresent(String.self, forKey: .linkedChapterID),
            linkedCardNumber: try c.decodeIfPresent(Int.self, forKey: .linkedCardNumber),
            collectionIDs: try c.decodeIfPresent(Set<UUID>.self, forKey: .collectionIDs) ?? [],
            tags: try c.decodeIfPresent([String].self, forKey: .tags) ?? [],
            createdAt: created ?? fallback, updatedAt: updated ?? fallback
        )
    }
}

/// Custom user folder grouping both personal notes and saved curriculum cards.
public struct NoteCollection: Identifiable, Codable, Hashable, Sendable {
    public static let suggestedSymbols: [String] = [
        "folder.fill", "bookmark.fill", "wrench.and.screwdriver.fill", "cpu.fill", "shield.fill", "doc.text.fill"
    ]
    public var id: UUID; public var name: String; public var iconSymbol: String
    public var pillarAccent: PillarID?; public var createdAt: Date

    public init(id: UUID = UUID(), name: String, iconSymbol: String = "folder.fill", pillarAccent: PillarID? = nil, createdAt: Date = .now) {
        self.id = id; self.name = name; self.iconSymbol = iconSymbol; self.pillarAccent = pillarAccent; self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey { case id, name, iconSymbol, pillarAccent, createdAt }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            name: try c.decodeIfPresent(String.self, forKey: .name) ?? "未命名收藏夹",
            iconSymbol: try c.decodeIfPresent(String.self, forKey: .iconSymbol) ?? "folder.fill",
            pillarAccent: try c.decodeIfPresent(PillarID.self, forKey: .pillarAccent),
            createdAt: try c.decodeIfPresent(Date.self, forKey: .createdAt) ?? .now
        )
    }
}

/// Atomic persistence payload stored independently from `StudyProgressSnapshot`.
public struct PersonalNotesSnapshot: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 4
    public var schemaVersion: Int; public var notes: [PersonalNote]; public var collections: [NoteCollection]
    public var savedCardCollections: [Int: Set<UUID>]; public var cardChecklistProgress: [Int: Set<Int>]; public var updatedAt: Date
    public static var empty: PersonalNotesSnapshot { PersonalNotesSnapshot() }

    public init(
        schemaVersion: Int = Self.currentSchemaVersion, notes: [PersonalNote] = [],
        collections: [NoteCollection] = [], savedCardCollections: [Int: Set<UUID>] = [:],
        cardChecklistProgress: [Int: Set<Int>] = [:], updatedAt: Date = .now
    ) {
        self.schemaVersion = max(1, schemaVersion); self.notes = notes
        self.collections = collections; self.savedCardCollections = savedCardCollections
        self.cardChecklistProgress = cardChecklistProgress; self.updatedAt = updatedAt
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, notes, collections, savedCardCollections, cardChecklistProgress, updatedAt
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let decodedSchema = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        let cardCollections: [Int: Set<UUID>]
        if let raw = try? c.decodeIfPresent([String: Set<UUID>].self, forKey: .savedCardCollections) {
            cardCollections = raw.reduce(into: [:]) { acc, pair in
                if let num = Int(pair.key), !pair.value.isEmpty { acc[num] = pair.value }
            }
        } else if let direct = try? c.decodeIfPresent([Int: Set<UUID>].self, forKey: .savedCardCollections) {
            cardCollections = direct.filter { !$0.value.isEmpty }
        } else { cardCollections = [:] }
        let checklistProgress: [Int: Set<Int>]
        if let rawChecks = try? c.decodeIfPresent([String: Set<Int>].self, forKey: .cardChecklistProgress) {
            checklistProgress = rawChecks.reduce(into: [:]) { acc, pair in
                let valid = pair.value.filter { $0 >= 0 }
                if let num = Int(pair.key), num > 0, !valid.isEmpty { acc[num] = valid }
            }
        } else if let directChecks = try? c.decodeIfPresent([Int: Set<Int>].self, forKey: .cardChecklistProgress) {
            checklistProgress = directChecks.reduce(into: [:]) { acc, pair in
                let valid = pair.value.filter { $0 >= 0 }
                if pair.key > 0, !valid.isEmpty { acc[pair.key] = valid }
            }
        } else { checklistProgress = [:] }
        let decoded = PersonalNotesSnapshot(
            schemaVersion: decodedSchema,
            notes: try c.decodeIfPresent([PersonalNote].self, forKey: .notes) ?? [],
            collections: try c.decodeIfPresent([NoteCollection].self, forKey: .collections) ?? [],
            savedCardCollections: cardCollections,
            cardChecklistProgress: checklistProgress,
            updatedAt: try c.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .now
        )
        if decodedSchema < 2 {
            self = CurriculumMigrationEngine.migratePersonalNotesSnapshot(decoded)
        } else if decodedSchema == 2 {
            self = CurriculumMigrationEngine.migrateV2PersonalNotesToV3(decoded)
        } else if decodedSchema == 3 {
            self = CurriculumMigrationEngine.migrateV4PersonalNotesToV5(decoded)
        } else {
            self = decoded
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(schemaVersion, forKey: .schemaVersion); try c.encode(notes, forKey: .notes)
        try c.encode(collections, forKey: .collections); try c.encode(updatedAt, forKey: .updatedAt)
        let rawMap = Dictionary(uniqueKeysWithValues: savedCardCollections.filter { !$0.value.isEmpty }.map { (String($0.key), $0.value) })
        try c.encode(rawMap, forKey: .savedCardCollections)
        let rawChecklists = Dictionary(uniqueKeysWithValues: cardChecklistProgress.filter { $0.key > 0 && !$0.value.isEmpty }.map { (String($0.key), $0.value) })
        try c.encode(rawChecklists, forKey: .cardChecklistProgress)
    }
}

/// Bidirectional human-readable Markdown serializer and parser for `PersonalNote`.
public enum MarkdownNoteCodec: Sendable {
    public static func exportNote(
        _ note: PersonalNote, linkedChapterCode: String? = nil, linkedCardTitle: String? = nil
    ) -> String {
        var sections: [String] = ["# \(note.displayTitle)"]
        var meta: [String] = []
        if let p = note.linkedPillar { meta.append("单元: \(p.shortTitle)") }
        let chapterLabel = (linkedChapterCode ?? note.linkedChapterID)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !chapterLabel.isEmpty { meta.append("课时: \(chapterLabel)") }
        if let num = note.linkedCardNumber {
            let formatted = num < 10 ? "#0\(num)" : "#\(num)"
            let cardTitle = linkedCardTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            meta.append(cardTitle.isEmpty ? "卡片: \(formatted)" : "卡片: \(formatted) \(cardTitle)")
        }
        let cleanTags = note.tags.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
        if !cleanTags.isEmpty { meta.append("标签: \(cleanTags.joined(separator: ", "))") }
        if !meta.isEmpty { sections.append(meta.joined(separator: " | ")) }
        sections.append(contentsOf: note.blocks.compactMap(renderBlock))
        return sections.joined(separator: "\n\n")
    }

    public static func exportAll(_ snapshot: PersonalNotesSnapshot) -> String {
        snapshot.notes.map { exportNote($0) }.joined(separator: "\n\n---\n\n")
    }

    public static func importMarkdown(
        _ markdown: String, linkedPillar: PillarID? = nil, linkedChapterID: String? = nil,
        linkedCardNumber: Int? = nil, now: Date = .now
    ) -> [PersonalNote] {
        let normalized = markdown.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        guard !normalized.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return [] }
        return splitTopLevelSections(normalized).compactMap {
            parseSingleNote($0, linkedPillar: linkedPillar, linkedChapterID: linkedChapterID, linkedCardNumber: linkedCardNumber, now: now)
        }
    }

    private static func renderBlock(_ block: NoteBlock) -> String? {
        switch block.kind {
        case .heading:
            let t = block.text.trimmingCharacters(in: .whitespacesAndNewlines); return t.isEmpty ? nil : "## \(t)"
        case .paragraph:
            let t = block.text.trimmingCharacters(in: .whitespacesAndNewlines); return t.isEmpty ? nil : t
        case .codeSnippet:
            let body = block.text.trimmingCharacters(in: .newlines); guard !body.isEmpty else { return nil }
            let fence = body.contains("```") ? "````" : "```"
            return "\(fence)\(block.languageTag?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "")\n\(body)\n\(fence)"
        case .todo:
            let text = block.text.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }.joined(separator: " ")
            return text.isEmpty ? nil : "- [\(block.isCompleted ? "x" : " ")] \(text)"
        case .lessonQuote:
            let lines = block.text.trimmingCharacters(in: .whitespacesAndNewlines).components(separatedBy: .newlines)
            return lines.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) ? lines.map { "> \($0)" }.joined(separator: "\n") : nil
        }
    }

    private static func splitTopLevelSections(_ text: String) -> [[String]] {
        var sections: [[String]] = []; var current: [String] = []; var fence: (Character, Int)?
        for line in text.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if let active = fence {
                current.append(line)
                if isClosingFence(trimmed, char: active.0, minLength: active.1) { fence = nil }
            } else if let opened = parseOpeningFence(trimmed) {
                fence = (opened.0, opened.1); current.append(line)
            } else if trimmed.count >= 3 && trimmed.allSatisfy({ $0 == "-" }) {
                if current.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) { sections.append(current) }
                current = []
            } else { current.append(line) }
        }
        if current.contains(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty }) { sections.append(current) }
        return sections
    }

    private static func parseSingleNote(
        _ lines: [String], linkedPillar: PillarID?, linkedChapterID: String?, linkedCardNumber: Int?, now: Date
    ) -> PersonalNote? {
        var title: String?; var blocks: [NoteBlock] = []; var tags: [String] = []
        var metaPillar: PillarID?; var metaChapterRef: String?; var metaCardNumber: Int?
        var paraBuf: [String] = []; var quoteBuf: [String] = []
        var fence: (char: Character, len: Int, lang: String?, lines: [String])?

        func flush(_ buf: inout [String], kind: NoteBlockKind) {
            let text = buf.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty { blocks.append(NoteBlock(kind: kind, text: text)) }; buf.removeAll()
        }
        func flushAll() { flush(&paraBuf, kind: .paragraph); flush(&quoteBuf, kind: .lessonQuote) }
        func addTags(_ incoming: [String]) {
            for raw in incoming {
                let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !clean.isEmpty, !tags.contains(where: { $0.caseInsensitiveCompare(clean) == .orderedSame }) { tags.append(clean) }
            }
        }

        for rawLine in lines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if var active = fence {
                if isClosingFence(trimmed, char: active.char, minLength: active.len) {
                    blocks.append(NoteBlock(kind: .codeSnippet, text: active.lines.joined(separator: "\n"), languageTag: active.lang))
                    fence = nil
                } else { active.lines.append(rawLine); fence = active }
                continue
            }
            if trimmed.isEmpty { flushAll(); continue }
            if let opened = parseOpeningFence(trimmed) { flushAll(); fence = (opened.0, opened.1, opened.2, []); continue }
            if trimmed.hasPrefix("# ") {
                let text = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                if title == nil && blocks.isEmpty && paraBuf.isEmpty && quoteBuf.isEmpty { title = text }
                else { flushAll(); if !text.isEmpty { blocks.append(NoteBlock(kind: .heading, text: text)) } }
                continue
            }
            if let heading = parseSubheading(trimmed) { flushAll(); if !heading.isEmpty { blocks.append(NoteBlock(kind: .heading, text: heading)) }; continue }
            if let meta = parseMetadataLine(trimmed) {
                flushAll()
                if let p = meta.pillar { metaPillar = p }
                if let ch = meta.chapterRef { metaChapterRef = ch }
                if let card = meta.cardNumber { metaCardNumber = card }
                addTags(meta.tags)
                continue
            }
            if let todo = parseTodo(trimmed) { flushAll(); blocks.append(NoteBlock(kind: .todo, text: todo.0, isCompleted: todo.1)); continue }
            if trimmed.hasPrefix(">") {
                flush(&paraBuf, kind: .paragraph)
                var body = String(trimmed.dropFirst()); if body.hasPrefix(" ") { body.removeFirst() }
                quoteBuf.append(body); continue
            }
            flush(&quoteBuf, kind: .lessonQuote); addTags(extractInlineTags(from: trimmed)); paraBuf.append(rawLine)
        }
        if let unclosed = fence { blocks.append(NoteBlock(kind: .codeSnippet, text: unclosed.lines.joined(separator: "\n"), languageTag: unclosed.lang)) }
        flushAll()
        let resolvedTitle = (title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !resolvedTitle.isEmpty || !blocks.isEmpty else { return nil }
        return PersonalNote(
            title: resolvedTitle, blocks: blocks.isEmpty ? [NoteBlock(kind: .paragraph)] : blocks,
            linkedPillar: metaPillar ?? linkedPillar,
            linkedChapterID: metaChapterRef ?? linkedChapterID,
            linkedCardNumber: metaCardNumber ?? linkedCardNumber,
            collectionIDs: [], tags: tags, createdAt: now, updatedAt: now
        )
    }

    private static func parseOpeningFence(_ trimmed: String) -> (Character, Int, String?)? {
        guard let first = trimmed.first, first == "`" || first == "~" else { return nil }
        let len = trimmed.prefix(while: { $0 == first }).count; guard len >= 3 else { return nil }
        let rest = trimmed.dropFirst(len).trimmingCharacters(in: .whitespaces)
        return (first == "`" && rest.contains("`")) ? nil : (first, len, rest.isEmpty ? nil : rest)
    }

    private static func isClosingFence(_ trimmed: String, char: Character, minLength: Int) -> Bool {
        let count = trimmed.prefix(while: { $0 == char }).count
        return count >= minLength && trimmed.dropFirst(count).trimmingCharacters(in: .whitespaces).isEmpty
    }

    private static func parseSubheading(_ trimmed: String) -> String? {
        let h = trimmed.prefix(while: { $0 == "#" }).count
        return (h >= 2 && h <= 6 && trimmed.dropFirst(h).first == " ") ? trimmed.dropFirst(h).trimmingCharacters(in: .whitespaces) : nil
    }

    private static func parseTodo(_ trimmed: String) -> (String, Bool)? {
        for (p, done) in [("- [x] ", true), ("- [X] ", true), ("- [ ] ", false), ("* [x] ", true), ("* [X] ", true), ("* [ ] ", false)] where trimmed.hasPrefix(p) {
            let text = String(trimmed.dropFirst(p.count)).trimmingCharacters(in: .whitespaces)
            return text.isEmpty ? nil : (text, done)
        }
        return nil
    }

    private static func parseMetadataLine(_ trimmed: String) -> (pillar: PillarID?, chapterRef: String?, cardNumber: Int?, tags: [String])? {
        let segments = trimmed.components(separatedBy: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let recognized = ["单元:", "单元：", "课时:", "课时：", "卡片:", "卡片：", "标签:", "标签：", "Tags:", "tags:"]
        guard !segments.isEmpty, segments.allSatisfy({ s in recognized.contains { s.hasPrefix($0) } }) else { return nil }
        let sep = CharacterSet(charactersIn: ",，、;；")
        var pillar: PillarID?; var chapterRef: String?; var cardNumber: Int?; var tags: [String] = []
        for segment in segments {
            if let val = valueAfterPrefix(segment, prefixes: ["单元:", "单元："]) {
                pillar = PillarID.allCases.first {
                    $0.shortTitle == val || $0.rawValue == val || $0.worldCode == val || $0.learningUnitLabel == val
                } ?? PillarID.migrating(rawValue: val)
            } else if let val = valueAfterPrefix(segment, prefixes: ["课时:", "课时："]) {
                chapterRef = val
            } else if let val = valueAfterPrefix(segment, prefixes: ["卡片:", "卡片："]) {
                let stripped = val.hasPrefix("#") ? String(val.dropFirst()) : val
                let digits = stripped.prefix(while: \.isNumber)
                if let parsed = Int(digits), parsed > 0 { cardNumber = parsed }
            } else if let val = valueAfterPrefix(segment, prefixes: ["标签:", "标签：", "Tags:", "tags:"]) {
                tags.append(contentsOf: val.components(separatedBy: sep)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "#")) }
                    .filter { !$0.isEmpty })
            }
        }
        return (pillar, chapterRef, cardNumber, tags)
    }

    private static func valueAfterPrefix(_ segment: String, prefixes: [String]) -> String? {
        for prefix in prefixes where segment.hasPrefix(prefix) {
            let value = String(segment.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            return value.isEmpty ? nil : value
        }
        return nil
    }

    private static func extractInlineTags(from line: String) -> [String] {
        let punct = CharacterSet(charactersIn: ".,;:!?，。；：！？()（）[]【】")
        return line.components(separatedBy: .whitespaces).compactMap { token -> String? in
            guard token.hasPrefix("#") else { return nil }
            let clean = String(token.dropFirst()).trimmingCharacters(in: punct)
            return (!clean.isEmpty && !clean.contains("#") && !clean.allSatisfy(\.isNumber)) ? clean : nil
        }
    }
}
