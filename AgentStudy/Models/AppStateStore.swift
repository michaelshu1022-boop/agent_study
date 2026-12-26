import Foundation
import Observation

/// Abstraction decoupling `Models/AppStateStore` from `Services/CurriculumRepository`
/// so the one-way dependency DAG (`Services --> Models`) stays strictly acyclic.
public protocol CurriculumDataServing: Sendable {
    func loadManifest() async throws -> CurriculumManifest
    func loadFlashcards() async throws -> [FlashcardItem]
    func search(query: String) async -> [CommandSearchResult]
}

/// Hoisted root application state owned above `horizontalSizeClass` so resizing
/// iPad Pro 10.5" Split View or rotating iPhone 17 never drops active navigation or progress.
@MainActor
@Observable
public final class AppStateStore {
    public var selectedTab: PrimaryTab = .pathMap
    public var activePillar: PillarID = .mcp
    public var tabPaths: [PrimaryTab: [AppDestination]] = [:]
    public var isCommandPalettePresented = false

    public var streakDays: Int = 12
    public var freezeShields: Int = 2
    public var completedChapterIDs: Set<String> = []

    public private(set) var manifest: CurriculumManifest?
    public private(set) var flashcards: [FlashcardItem] = []
    public private(set) var isLoadingCurriculum = false
    public private(set) var curriculumLoadMessage: String?

    private let dataService: any CurriculumDataServing

    public init(dataService: any CurriculumDataServing) {
        self.dataService = dataService
    }

    public var activeWorldSummary: WorldSummary? {
        manifest?.worlds.first { $0.id == activePillar }
    }

    public func loadInitialDataIfNeeded() async {
        guard manifest == nil, !isLoadingCurriculum else { return }
        isLoadingCurriculum = true
        defer { isLoadingCurriculum = false }

        do {
            let loadedManifest = try await dataService.loadManifest()
            let loadedCards = try await dataService.loadFlashcards()
            manifest = loadedManifest
            flashcards = loadedCards
            curriculumLoadMessage = nil
        } catch {
            curriculumLoadMessage = "本地课程目录加载失败，请确认 Resources/Curriculum 已正确加入应用包。"
        }
    }

    public func selectTab(_ tab: PrimaryTab) {
        guard selectedTab != tab else { return }
        selectedTab = tab
    }

    public func selectPillar(_ pillar: PillarID) {
        guard activePillar != pillar else { return }
        activePillar = pillar
    }

    public func openCommandPalette() {
        guard !isCommandPalettePresented else { return }
        isCommandPalettePresented = true
    }

    public func search(query: String) async -> [CommandSearchResult] {
        await dataService.search(query: query)
    }

    public func path(for tab: PrimaryTab) -> [AppDestination] {
        tabPaths[tab] ?? []
    }

    public func setPath(_ path: [AppDestination], for tab: PrimaryTab) {
        tabPaths[tab] = path
    }

    public func push(_ destination: AppDestination, on tab: PrimaryTab) {
        var current = tabPaths[tab] ?? []
        current.append(destination)
        tabPaths[tab] = current
    }
}
