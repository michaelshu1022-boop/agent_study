import Foundation

/// Top-level curriculum manifest decoded from `Resources/Curriculum/curriculum-manifest.json`.
public struct CurriculumManifest: Codable, Hashable, Sendable {
    public let schemaVersion: Int
    public let totalWorlds: Int
    public let totalChapters: Int
    public let worlds: [WorldSummary]

    public init(
        schemaVersion: Int,
        totalWorlds: Int,
        totalChapters: Int,
        worlds: [WorldSummary]
    ) {
        self.schemaVersion = schemaVersion
        self.totalWorlds = totalWorlds
        self.totalChapters = totalChapters
        self.worlds = worlds
    }
}

/// Summary metadata for a single curriculum world inside the manifest.
public struct WorldSummary: Codable, Hashable, Identifiable, Sendable {
    public let id: PillarID
    public let title: String
    public let tagline: String
    public let dataFile: String
    public let chapters: [ChapterIndexEntry]

    public init(
        id: PillarID,
        title: String,
        tagline: String,
        dataFile: String,
        chapters: [ChapterIndexEntry]
    ) {
        self.id = id
        self.title = title
        self.tagline = tagline
        self.dataFile = dataFile
        self.chapters = chapters
    }
}

/// Lightweight index entry for a finely split 3-5 minute micro-chapter.
public struct ChapterIndexEntry: Codable, Hashable, Identifiable, Sendable {
    public let id: String
    public let pillar: PillarID
    public let code: String
    public let title: String
    public let estimatedMinutes: Int
    public let vaultCardNumber: Int
    public let vaultCardTitle: String
    public let keywords: [String]

    public init(
        id: String,
        pillar: PillarID,
        code: String,
        title: String,
        estimatedMinutes: Int,
        vaultCardNumber: Int,
        vaultCardTitle: String,
        keywords: [String]
    ) {
        self.id = id
        self.pillar = pillar
        self.code = code
        self.title = title
        self.estimatedMinutes = estimatedMinutes
        self.vaultCardNumber = vaultCardNumber
        self.vaultCardTitle = vaultCardTitle
        self.keywords = keywords
    }
}

/// Decoded search match returned by the off-main-thread Command Palette index.
public struct CommandSearchResult: Hashable, Identifiable, Sendable {
    public enum Kind: Hashable, Sendable {
        case world
        case chapter
        case flashcard
        case vaultCard(Int)
    }

    public let id: String
    public let kind: Kind
    public let pillar: PillarID
    public let title: String
    public let subtitle: String
    public let badge: String

    public init(
        id: String,
        kind: Kind,
        pillar: PillarID,
        title: String,
        subtitle: String,
        badge: String
    ) {
        self.id = id
        self.kind = kind
        self.pillar = pillar
        self.title = title
        self.subtitle = subtitle
        self.badge = badge
    }
}

/// Abstraction decoupling `Models/AppStateStore` from `Services/CurriculumRepository`
/// so the one-way dependency DAG (`Services --> Models`) stays strictly acyclic.
public protocol CurriculumDataServing: Sendable {
    func loadManifest() async throws -> CurriculumManifest
    func loadFlashcards() async throws -> [FlashcardItem]
    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument
    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson
    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry]
    func search(query: String) async -> [CommandSearchResult]
}
