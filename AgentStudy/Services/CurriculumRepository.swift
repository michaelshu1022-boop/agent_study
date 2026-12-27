import Foundation

/// Typed errors raised by `CurriculumRepository` when bundled curriculum resources are missing or malformed.
public enum CurriculumRepositoryError: Error, LocalizedError, Equatable, Sendable {
    case resourceNotFound(String)
    case decodingFailed(resource: String, detail: String)
    case lessonNotFound(pillar: PillarID, chapterID: String)

    public var errorDescription: String? {
        switch self {
        case .resourceNotFound(let fileName):
            "未找到本地课程资源文件：\(fileName)"
        case .decodingFailed(let resource, let detail):
            "课程资源文件 \(resource) 解析失败：\(detail)"
        case .lessonNotFound(let pillar, let chapterID):
            "在 \(pillar.shortTitle) 中未找到编号为 \(chapterID) 的课程内容"
        }
    }
}

/// Off-main-thread `actor` responsible for lazily decoding all bundled curriculum JSON files
/// and maintaining an in-memory multi-token search index for millisecond `⌘K` global search queries.
public actor CurriculumRepository: CurriculumDataServing {
    public typealias RepositoryError = CurriculumRepositoryError

    private let bundle: Bundle
    private var cachedManifest: CurriculumManifest?
    private var cachedFlashcards: [FlashcardItem]?
    private var cachedWorlds: [PillarID: WorldCurriculumDocument] = [:]
    private var cachedVaultCards: [VaultCardCatalogEntry]?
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

    public func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        if let cached = cachedWorlds[pillar] {
            return cached
        }
        let baseName = resolveWorldResourceBaseName(for: pillar)
        let decoded: WorldCurriculumDocument = try decodeResource(baseName)
        cachedWorlds[pillar] = decoded
        return decoded
    }

    public func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        let world = try await loadWorld(pillar)
        guard let lesson = world.lessons.first(where: { $0.id == chapterID }) else {
            throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
        }
        return lesson
    }

    public func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] {
        if let cachedVaultCards {
            return cachedVaultCards
        }
        var entries: [VaultCardCatalogEntry] = []
        for pillar in PillarID.allCases {
            let world = try await loadWorld(pillar)
            for lesson in world.lessons {
                entries.append(
                    VaultCardCatalogEntry(
                        pillar: world.pillar,
                        chapterID: lesson.id,
                        chapterCode: lesson.code,
                        chapterTitle: lesson.title,
                        estimatedMinutes: lesson.estimatedMinutes,
                        card: lesson.vaultCard,
                        evolutionTip: lesson.evolutionTip
                    )
                )
            }
        }
        let sorted = entries.sorted { $0.card.number < $1.card.number }
        cachedVaultCards = sorted
        rebuildSearchIndex()
        return sorted
    }

    public func search(query: String) async -> [CommandSearchResult] {
        if cachedManifest == nil {
            _ = try? await loadManifest()
        }
        if cachedFlashcards == nil {
            _ = try? await loadFlashcards()
        }
        if cachedVaultCards == nil {
            _ = try? await loadAllVaultCards()
        }

        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return Array(indexedEntries.prefix(12).map(\.result))
        }

        let tokens = trimmed.split(whereSeparator: \.isWhitespace).map(String.init)
        return indexedEntries
            .filter { entry in
                tokens.allSatisfy { entry.haystack.localizedStandardContains($0) }
            }
            .prefix(24)
            .map(\.result)
    }

    private func resolveWorldResourceBaseName(for pillar: PillarID) -> String {
        guard let dataFile = cachedManifest?.worlds.first(where: { $0.id == pillar })?.dataFile else {
            return pillar.rawValue
        }
        if dataFile.hasSuffix(".json") {
            return String(dataFile.dropLast(5))
        }
        return dataFile
    }

    private func decodeResource<T: Decodable>(_ baseName: String) throws -> T {
        let url = bundle.url(forResource: baseName, withExtension: "json", subdirectory: "Curriculum")
            ?? bundle.url(forResource: baseName, withExtension: "json")
        guard let url else {
            throw CurriculumRepositoryError.resourceNotFound("\(baseName).json")
        }
        do {
            let data = try Data(contentsOf: url)
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw CurriculumRepositoryError.decodingFailed(
                resource: "\(baseName).json",
                detail: error.localizedDescription
            )
        }
    }

    private func rebuildSearchIndex() {
        var entries: [(result: CommandSearchResult, haystack: String)] = []

        if let manifest = cachedManifest {
            for world in manifest.worlds {
                let worldResult = CommandSearchResult(
                    id: "world-\(world.id.rawValue)",
                    kind: .world,
                    pillar: world.id,
                    title: "\(world.id.learningUnitLabel) · \(world.title)",
                    subtitle: world.tagline,
                    badge: "第 \(world.id.learningStageIndex) 阶段 · \(world.id.learningStageTitle)"
                )
                let worldHaystack = "\(world.id.learningUnitLabel) \(world.id.worldCode) \(world.title) \(world.tagline) \(world.id.rawValue)"
                entries.append((result: worldResult, haystack: worldHaystack))

                for chapter in world.chapters {
                    let formattedCard = Self.formatCardNumber(chapter.vaultCardNumber)
                    let chapterResult = CommandSearchResult(
                        id: "chapter-\(chapter.id)",
                        kind: .chapter,
                        pillar: chapter.pillar,
                        title: "\(chapter.code) \(chapter.title)",
                        subtitle: "知识卡 \(formattedCard) · \(chapter.vaultCardTitle)",
                        badge: "\(chapter.estimatedMinutes) 分钟"
                    )
                    let chapterHaystack = "\(chapter.code) \(chapter.title) \(formattedCard) \(chapter.vaultCardTitle) \(chapter.keywords.joined(separator: " ")) \(world.title)"
                    entries.append((result: chapterResult, haystack: chapterHaystack))
                }
            }
        }

        if let vaultCards = cachedVaultCards {
            for entry in vaultCards {
                let formatted = entry.card.formattedNumber
                let result = CommandSearchResult(
                    id: "vault-\(entry.cardNumber)",
                    kind: .vaultCard(entry.cardNumber),
                    pillar: entry.pillar,
                    title: "\(formatted) \(entry.card.title)",
                    subtitle: entry.card.oneLineMantra,
                    badge: entry.hasEvolutionTip ? "笔记 · 含版本更新" : "笔记 · \(entry.chapterCode)"
                )
                let evoText = entry.evolutionTip.map { "\($0.badgeMono) \($0.title)" } ?? ""
                let haystack = "\(formatted) \(entry.card.title) \(entry.card.oneLineMantra) \(entry.card.plainSummary) \(entry.card.tags.joined(separator: " ")) \(entry.chapterCode) \(entry.pillar.shortTitle) \(evoText)"
                entries.append((result: result, haystack: haystack))
            }
        } else if let manifest = cachedManifest {
            for world in manifest.worlds {
                for chapter in world.chapters {
                    let formatted = Self.formatCardNumber(chapter.vaultCardNumber)
                    let result = CommandSearchResult(
                        id: "vault-\(chapter.vaultCardNumber)",
                        kind: .vaultCard(chapter.vaultCardNumber),
                        pillar: chapter.pillar,
                        title: "\(formatted) \(chapter.vaultCardTitle)",
                        subtitle: "\(chapter.code) \(chapter.title)",
                        badge: "笔记 · \(chapter.code)"
                    )
                    let haystack = "\(formatted) \(chapter.vaultCardTitle) \(chapter.code) \(chapter.title) \(chapter.keywords.joined(separator: " ")) \(world.title)"
                    entries.append((result: result, haystack: haystack))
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
                let cardHaystack = "\(card.chapterCode) \(card.prompt) \(card.takeaway) \(card.protocolHint) \(card.pillar.shortTitle)"
                entries.append((result: cardResult, haystack: cardHaystack))
            }
        }

        indexedEntries = entries
    }

    private static func formatCardNumber(_ number: Int) -> String {
        number < 10 ? "#0\(number)" : "#\(number)"
    }
}
