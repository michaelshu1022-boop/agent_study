import Foundation

/// Off-main-thread `actor` responsible for decoding bundled curriculum JSON files
/// and maintaining an in-memory search index for millisecond `⌘K` Command Palette queries.
public actor CurriculumRepository: CurriculumDataServing {
    public enum RepositoryError: Error, LocalizedError, Sendable {
        case resourceNotFound(String)

        public var errorDescription: String? {
            switch self {
            case .resourceNotFound(let fileName):
                "未找到本地课程资源文件：\(fileName)"
            }
        }
    }

    private let bundle: Bundle
    private var cachedManifest: CurriculumManifest?
    private var cachedFlashcards: [FlashcardItem]?
    private var indexedEntries: [(result: CommandSearchResult, haystack: String)] = []

    public init(bundle: Bundle = .main) {
        self.bundle = bundle
    }

    public func loadManifest() async throws -> CurriculumManifest {
        if let cachedManifest {
            return cachedManifest
        }
        let decoded: CurriculumManifest = try decodeResource("curriculum-manifest")
        cachedManifest = decoded
        rebuildSearchIndex()
        return decoded
    }

    public func loadFlashcards() async throws -> [FlashcardItem] {
        if let cachedFlashcards {
            return cachedFlashcards
        }
        let decoded: [FlashcardItem] = try decodeResource("flashcards")
        cachedFlashcards = decoded
        rebuildSearchIndex()
        return decoded
    }

    public func search(query: String) async -> [CommandSearchResult] {
        if cachedManifest == nil {
            _ = try? await loadManifest()
        }
        if cachedFlashcards == nil {
            _ = try? await loadFlashcards()
        }
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else {
            return Array(indexedEntries.prefix(12).map(\.result))
        }
        let tokens = trimmed.split(separator: " ").map(String.init)
        return indexedEntries
            .filter { entry in
                tokens.allSatisfy { entry.haystack.contains($0) }
            }
            .prefix(24)
            .map(\.result)
    }

    private func decodeResource<T: Decodable>(_ baseName: String) throws -> T {
        let url = bundle.url(forResource: baseName, withExtension: "json", subdirectory: "Curriculum")
            ?? bundle.url(forResource: baseName, withExtension: "json")
        guard let url else {
            throw RepositoryError.resourceNotFound("\(baseName).json")
        }
        let data = try Data(contentsOf: url)
        return try JSONDecoder().decode(T.self, from: data)
    }

    private func rebuildSearchIndex() {
        var entries: [(CommandSearchResult, String)] = []
        if let manifest = cachedManifest {
            for world in manifest.worlds {
                let worldResult = CommandSearchResult(
                    id: "world-\(world.id.rawValue)",
                    kind: .world,
                    pillar: world.id,
                    title: "\(world.id.worldCode) · \(world.title)",
                    subtitle: world.tagline,
                    badge: world.id.actLabel
                )
                let worldHaystack = "\(world.id.worldCode) \(world.title) \(world.tagline) \(world.id.rawValue)".lowercased()
                entries.append((worldResult, worldHaystack))

                for chapter in world.chapters {
                    let chapterResult = CommandSearchResult(
                        id: "chapter-\(chapter.id)",
                        kind: .chapter,
                        pillar: chapter.pillar,
                        title: "\(chapter.code) \(chapter.title)",
                        subtitle: "手账卡 #\(String(format: "%02d", chapter.vaultCardNumber)) · \(chapter.vaultCardTitle)",
                        badge: "\(chapter.estimatedMinutes) 分钟"
                    )
                    let hay = "\(chapter.code) \(chapter.title) \(chapter.vaultCardTitle) \(chapter.keywords.joined(separator: " ")) \(world.title)".lowercased()
                    entries.append((chapterResult, hay))
                }
            }
        }
        if let cards = cachedFlashcards {
            for card in cards {
                let cardResult = CommandSearchResult(
                    id: "card-\(card.id)",
                    kind: .flashcard,
                    pillar: card.pillar,
                    title: card.prompt,
                    subtitle: card.takeaway,
                    badge: "闪卡 · \(card.chapterCode)"
                )
                let hay = "\(card.chapterCode) \(card.prompt) \(card.takeaway) \(card.protocolHint) \(card.pillar.shortTitle)".lowercased()
                entries.append((cardResult, hay))
            }
        }
        indexedEntries = entries
    }
}
