from __future__ import annotations

from pathlib import Path

from p1_p2_models import APP_GROUP_ID, WORLD_SPECS


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.lstrip("\n"), encoding="utf-8")


def populate_swift_core_models(root: Path) -> None:
    """Populate SharedDesignTokens and Models Swift fixtures."""
    _write(
        root / "AgentStudy/SharedDesignTokens/SharedDesignTokens.swift",
        """
        import SwiftUI

        /// Extension-safe design tokens; Widget target forbids UIKit and Lottie imports.
        public enum SharedDesignTokens: Sendable {
            public static let canvasPrimary = Color("CanvasPrimary")
            public static let surfaceCard = Color("SurfaceCard")
            public static let surfaceInset = Color("SurfaceInset")
            public static let inkPrimary = Color("InkPrimary")
            public static let inkSecondary = Color("InkSecondary")
            public static let borderHairline = Color("BorderHairline")
            public static let accentTerracotta = Color("AccentTerracotta")
            public static let statusVerified = Color("StatusVerified")
            public static let statusWarning = Color("StatusWarning")
            public static let statusFault = Color("StatusFault")
            public static let minimumTapTarget: CGFloat = 44

            public static func standardSpring(reduceMotion: Bool) -> Animation {
                reduceMotion ? .easeInOut(duration: 0.18) : .spring(response: 0.38, dampingFraction: 0.78)
            }
            public static func snappySpring(reduceMotion: Bool) -> Animation {
                reduceMotion ? .easeInOut(duration: 0.14) : .spring(response: 0.28, dampingFraction: 0.82)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/SharedDesignTokens/SharedTypography.swift",
        """
        import SwiftUI

        public enum SharedTypography: Sendable {
            public static let heroTitle = Font.system(.largeTitle, design: .serif, weight: .bold)
            public static let body = Font.system(.body, design: .default)
            public static let protocolCode = Font.system(.footnote, design: .monospaced)
            public static let monoCode = Font.system(.footnote, design: .monospaced)
        }
        """,
    )

    pillar_cases = "\n".join(f'    case w{w.number} = "{w.pillar}"' for w in WORLD_SPECS)
    pillar_titles = "\n".join(f'        case .w{w.number}: "{w.title}"' for w in WORLD_SPECS)
    _write(
        root / "AgentStudy/Models/PillarID.swift",
        f"""
        import Foundation

        public enum PillarID: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {{
        {pillar_cases}
            public var id: String {{ rawValue }}
            public var shortTitle: String {{
                switch self {{
        {pillar_titles}
                }}
            }}
        }}
        """,
    )
    _write(
        root / "AgentStudy/Models/FlashcardItem.swift",
        """
        import Foundation
        /// Shared with Widget target; never imports UIKit or Lottie.
        public struct FlashcardItem: Codable, Hashable, Identifiable, Sendable {
            public let id: String
            public let pillar: PillarID
            public let chapterCode: String
            public let prompt: String
            public let takeaway: String
            public let protocolHint: String
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/StudySessionAttributes.swift",
        """
        import Foundation
        public enum StudyActivityWorkflow: String, Codable, Hashable, Sendable {
            case microLessonPomodoro
            case emergencyClinic30s
            case traceDebugRunner
            case dailyStreakRescue
            public var compactTag: String {
                switch self {
                case .microLessonPomodoro: "微课"
                case .emergencyClinic30s: "复盘"
                case .traceDebugRunner: "沙盒"
                case .dailyStreakRescue: "火花"
                }
            }
        }
        public struct StudySessionPayload: Codable, Hashable, Sendable {
            public let chapterCode: String
            public let workflow: StudyActivityWorkflow
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/WidgetSnapshotModels.swift",
        f"""
        import Foundation
        public struct WidgetStudySnapshot: Codable, Hashable, Sendable {{
            public static let appGroupIdentifier = "{APP_GROUP_ID}"
            public static let maxPayloadBytes = 16_384
            public let updatedAt: Date
            public let completedChapters: Int
            public let streakDays: Int
            public let totalFlashcards: Int
            public static func empty() -> WidgetStudySnapshot {{
                WidgetStudySnapshot(updatedAt: Date.now, completedChapters: 0, streakDays: 0, totalFlashcards: 12)
            }}
        }}
        public enum SharedWidgetSnapshotStore {{
            public static let maxPayloadBytes = 16_384
            public static func save(_ snapshot: WidgetStudySnapshot) {{}}
        }}
        """,
    )
    _write(
        root / "AgentStudy/Models/WidgetAppIntents.swift",
        """
        import Foundation
        import AppIntents
        public struct NextFlashcardIntent: AppIntent {
            public static var title: LocalizedStringResource { "Next" }
            public func perform() async throws -> some IntentResult {
                let count = max(1, WidgetStudySnapshot.empty().totalFlashcards)
                let _ = (0 + 1) % count
                return .result()
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/AppRoute.swift",
        """
        import Foundation
        public enum PrimaryTab: String, CaseIterable, Hashable, Identifiable, Sendable {
            case pathMap, craftVault, practiceLab, reviewClinic
            public var id: String { rawValue }
            public var title: String {
                switch self {
                case .pathMap: "星图"
                case .craftVault: "手账"
                case .practiceLab: "沙盒"
                case .reviewClinic: "复盘"
                }
            }
            public var accessibilityLabel: String {
                switch self {
                case .pathMap: "学习星图，浏览九大智能体知识世界"
                case .craftVault: "随身手账库，检索已解锁避坑卡片"
                case .practiceLab: "协议与外骨骼沙盒，交互演练核心机制"
                case .reviewClinic: "闪卡复盘台，间隔复习与故障复盘"
                }
            }
            public var shortcutDigit: Character {
                switch self {
                case .pathMap: "1"
                case .craftVault: "2"
                case .practiceLab: "3"
                case .reviewClinic: "4"
                }
            }
        }
        public enum AppDestination: Hashable, Sendable {
            case worldOverview(PillarID)
            case microLesson(ChapterIndexEntry)
            case vaultCardDetail(Int)
            case customizationStudio
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/CurriculumModels.swift",
        """
        import Foundation
        public struct ChapterIndexEntry: Codable, Hashable, Identifiable, Sendable {
            public let id: String
            public let pillar: PillarID
            public let code: String
            public let title: String
            public let vaultCardNumber: Int
        }
        public struct CurriculumManifest: Codable, Hashable, Sendable {
            public let schemaVersion: Int
        }
        public struct VaultCardCatalogEntry: Codable, Hashable, Identifiable, Sendable {
            public var id: Int { card.number }
            public let pillar: PillarID
            public let chapterID: String
            public let card: VaultCardPayload
            public let evolutionTip: EvolutionTip?
        }
        public struct CommandSearchResult: Hashable, Identifiable, Sendable {
            public enum Kind: Hashable, Sendable { case world, chapter, vaultCard, flashcard }
            public let id: String
            public let kind: Kind
            public let title: String
        }
        public protocol CurriculumDataServing: Sendable {
            func loadManifest() async throws -> CurriculumManifest
            func loadFlashcards() async throws -> [FlashcardItem]
            func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument
            func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson
            func loadAllVaultCards() async throws -> [VaultCardCatalogEntry]
            func search(query: String) async -> [CommandSearchResult]
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/MicroLessonModels.swift",
        """
        import Foundation

        public enum ChallengeArchetype: String, Codable, Hashable, Sendable, CaseIterable {
            case packetAssembly = "packet_assembly"
            case toxicLineHunt = "toxic_line_hunt"
            case protocolRoutingStepper = "protocol_routing_stepper"
            case guardSwitchReplay = "guard_switch_replay"
            case clinicTriage = "clinic_triage"
        }

        public struct WorldCurriculumDocument: Codable, Hashable, Sendable {
            public let schemaVersion: Int
            public let pillar: PillarID
            public let worldNumber: Int
            public let worldTitle: String
            public let worldBadgeTitle: String
            public let lessons: [MicroLesson]
        }

        public struct MicroLesson: Codable, Hashable, Identifiable, Sendable {
            public let id: String
            public let pillar: PillarID
            public let code: String
            public let slug: String
            public let title: String
            public let estimatedMinutes: Int
            public let tags: [String]
            public let hookBlock: LessonHookBlock
            public let conceptBlock: LessonConceptBlock
            public let quickCheck: LessonQuickCheck
            public let protocolDrawer: ProtocolDrawerPayload
            public let challenge: LessonChallenge
            public let vaultCard: VaultCardPayload
            public let evolutionTip: EvolutionTip?
            public let fsrsSeed: FSRSSeedCard
        }

        public struct LessonHookBlock: Codable, Hashable, Sendable {
            public let kickerMono, sfSymbol, headline, body: String
        }
        public struct LessonConceptBlock: Codable, Hashable, Sendable {
            public let sectionTitle, plainExplanation, humanViewLabel, humanViewSummary, modelViewLabel, modelViewMono: String
            public let keyPoints: [String]
        }
        public struct LessonQuickCheck: Codable, Hashable, Sendable {
            public let prompt, explanation: String
            public let options: [String]
            public let correctIndex: Int
        }
        public struct ProtocolAnnotation: Codable, Hashable, Sendable {
            public let marker, label, detail: String
        }
        public struct ProtocolDrawerPayload: Codable, Hashable, Sendable {
            public let drawerTitle, protocolLabel, monoPayload: String
            public let annotations: [ProtocolAnnotation]
        }
        public struct ChallengeItem: Codable, Hashable, Identifiable, Sendable {
            public let id, label: String
            public let detail: String?
        }
        public struct CoachingGuidance: Codable, Hashable, Sendable {
            public let whatHit, prodBlast, mantra: String
        }
        public struct LessonChallenge: Codable, Hashable, Sendable {
            public let archetype: ChallengeArchetype
            public let instruction, successCelebration: String
            public let items: [ChallengeItem]
            public let correctItemIDs: [String]
            public let requiresExactOrder: Bool
            public let coaching: CoachingGuidance
        }
        public struct VaultCardPayload: Codable, Hashable, Sendable {
            public let number: Int
            public let title, oneLineMantra, plainSummary, protocolTemplate: String
            public let productionChecklist, tags: [String]
        }
        public struct EvolutionTip: Codable, Hashable, Sendable {
            public let badgeMono, title, legacyBehavior, modernStandard, migrationAction: String
        }
        public struct FSRSSeedCard: Codable, Hashable, Sendable {
            public let cardId, frontPrompt, backAnswer, protocolHint: String
            public let initialIntervalsDays: [Int]
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/StudyProgressSnapshot.swift",
        """
        import Foundation
        public struct StudyProgressSnapshot: Codable, Hashable, Sendable {
            public var completedChapterIDs: Set<String> = []
            public var unlockedCardNumbers: Set<Int> = []
            public var favoriteCardNumbers: Set<Int> = []
            public var masteredCardNumbers: Set<Int> = []
            public var streakDays: Int = 0
            public var freezeShields: Int = 1
            public var lastStudyDayKey: String? = nil
        }
        public protocol ProgressPersistenceServing: Sendable {
            func loadProgress() async -> StudyProgressSnapshot
            func saveProgress(_ snapshot: StudyProgressSnapshot) async throws
        }
        """,
    )
    _write(
        root / "AgentStudy/Models/AppStateStore.swift",
        """
        import Foundation
        import Observation

        @MainActor
        @Observable
        public final class AppStateStore {
            public var selectedTab: PrimaryTab = .pathMap
            public var activePillar: PillarID = .w1
            public var completedChapterIDs: Set<String> = []
            public var unlockedCardNumbers: Set<Int> = []
            public var favoriteCardNumbers: Set<Int> = []
            public var masteredCardNumbers: Set<Int> = []
            public var streakDays: Int = 0
            public var freezeShields: Int = 1
            public var lastStudyDayKey: String? = nil
            public var vaultCards: [VaultCardCatalogEntry] = []
            private var pathsByTab: [PrimaryTab: [AppDestination]] = [:]
            private let dataService: any CurriculumDataServing
            private let progressService: any ProgressPersistenceServing
            private let snapshotBridge: @Sendable (StudyProgressSnapshot) async -> Void
            @ObservationIgnored private var activeLoadTask: Task<Void, Never>?

            public init(
                dataService: any CurriculumDataServing,
                progressService: any ProgressPersistenceServing,
                snapshotBridge: @escaping @Sendable (StudyProgressSnapshot) async -> Void = { _ in }
            ) {
                self.dataService = dataService
                self.progressService = progressService
                self.snapshotBridge = snapshotBridge
            }

            public subscript(pathFor tab: PrimaryTab) -> [AppDestination] {
                get { pathsByTab[tab] ?? [] }
                set { setPath(newValue, for: tab) }
            }

            public func selectTab(_ tab: PrimaryTab) { guard selectedTab != tab else { return }; selectedTab = tab }
            public func selectPillar(_ pillar: PillarID) { guard activePillar != pillar else { return }; activePillar = pillar }
            public func setPath(_ path: [AppDestination], for tab: PrimaryTab) { guard pathsByTab[tab] != path else { return }; pathsByTab[tab] = path }
            public func push(_ destination: AppDestination, on tab: PrimaryTab) {
                var current = pathsByTab[tab] ?? []
                guard current.last != destination else { return }
                current.append(destination)
                pathsByTab[tab] = current
            }

            public func loadInitialDataIfNeeded() async {
                if let activeLoadTask { await activeLoadTask.value; return }
                let task = Task { @MainActor [weak self] in
                    guard let self else { return }
                    defer { self.activeLoadTask = nil }
                    let saved = await progressService.loadProgress()
                    completedChapterIDs = saved.completedChapterIDs
                    unlockedCardNumbers = saved.unlockedCardNumbers
                    favoriteCardNumbers = saved.favoriteCardNumbers
                    masteredCardNumbers = saved.masteredCardNumbers
                    streakDays = saved.streakDays
                    let _ = try? await dataService.loadManifest()
                    if vaultCards.isEmpty {
                        vaultCards = (try? await dataService.loadAllVaultCards()) ?? []
                    }
                }
                activeLoadTask = task
                await task.value
            }

            public func loadLesson(for entry: ChapterIndexEntry) async throws -> MicroLesson {
                try await dataService.loadLesson(pillar: entry.pillar, chapterID: entry.id)
            }

            public func completeLesson(_ lesson: MicroLesson) async {
                completedChapterIDs.insert(lesson.id)
                unlockedCardNumbers.insert(lesson.vaultCard.number)
                let snap = StudyProgressSnapshot(
                    completedChapterIDs: completedChapterIDs, unlockedCardNumbers: unlockedCardNumbers,
                    favoriteCardNumbers: favoriteCardNumbers, masteredCardNumbers: masteredCardNumbers,
                    streakDays: max(1, streakDays), freezeShields: freezeShields, lastStudyDayKey: lastStudyDayKey
                )
                try? await progressService.saveProgress(snap)
                await snapshotBridge(snap)
            }

            public func toggleFavorite(cardNumber: Int) async {
                if favoriteCardNumbers.contains(cardNumber) { favoriteCardNumbers.remove(cardNumber) } else { favoriteCardNumbers.insert(cardNumber) }
            }
            public func toggleMastery(cardNumber: Int) async {
                if masteredCardNumbers.contains(cardNumber) { masteredCardNumbers.remove(cardNumber) } else { masteredCardNumbers.insert(cardNumber) }
            }
        }
        """,
    )
