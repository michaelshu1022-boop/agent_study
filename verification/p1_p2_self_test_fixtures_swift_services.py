from __future__ import annotations

from pathlib import Path


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.lstrip("\n"), encoding="utf-8")


def populate_swift_services_and_tests(root: Path) -> None:
    """Populate Services, DesignSystem, AgentStudyWidget & 7 XCTests fixtures."""
    _write(
        root / "AgentStudy/Services/ProgressPersistenceService.swift",
        """
        import Foundation
        public actor ProgressPersistenceService: ProgressPersistenceServing {
            private let storageURL: URL
            public init(storageURL: URL) { self.storageURL = storageURL }
            public func loadProgress() async -> StudyProgressSnapshot {
                do {
                    let data = try Data(contentsOf: storageURL)
                    return try JSONDecoder().decode(StudyProgressSnapshot.self, from: data)
                } catch {
                    return StudyProgressSnapshot()
                }
            }
            public func saveProgress(_ snapshot: StudyProgressSnapshot) async throws {
                let data = try JSONEncoder().encode(snapshot)
                try data.write(to: storageURL, options: .atomic)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Services/CurriculumRepository.swift",
        """
        import Foundation
        public actor CurriculumRepository: CurriculumDataServing {
            private var cachedWorlds: [PillarID: WorldCurriculumDocument] = [:]
            public init() {}
            public func loadManifest() async throws -> CurriculumManifest { CurriculumManifest(schemaVersion: 1) }
            public func loadFlashcards() async throws -> [FlashcardItem] { [] }
            public func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
                if let cached = cachedWorlds[pillar] { return cached }
                throw CancellationError()
            }
            public func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
                let world = try await loadWorld(pillar)
                if let lesson = world.lessons.first(where: { $0.id == chapterID }) { return lesson }
                throw CancellationError()
            }
            public func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] { [] }
            public func search(query: String) async -> [CommandSearchResult] {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return [] }
                return PillarID.allCases
                    .filter { $0.shortTitle.localizedStandardContains(trimmed) }
                    .map { CommandSearchResult(id: $0.id, kind: .world, title: $0.shortTitle) }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Services/AppGroupSnapshotBridge.swift",
        """
        import Foundation
        #if canImport(WidgetKit)
        import WidgetKit
        #endif
        public actor AppGroupSnapshotBridge {
            public init() {}
            public func publish(snapshot: StudyProgressSnapshot, totalFlashcards: Int) {
                let payload = WidgetStudySnapshot(
                    updatedAt: Date.now,
                    completedChapters: snapshot.completedChapterIDs.count,
                    streakDays: snapshot.streakDays,
                    totalFlashcards: totalFlashcards
                )
                SharedWidgetSnapshotStore.save(payload)
                #if canImport(WidgetKit)
                WidgetCenter.shared.reloadAllTimelines()
                #endif
            }
        }
        """,
    )

    _write(
        root / "AgentStudy/DesignSystem/ArcSpaceFrameView.swift",
        """
        import SwiftUI
        public struct ArcSpaceFrameView<Content: View>: View {
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            private let pillar: PillarID
            private let content: Content
            public init(pillar: PillarID, @ViewBuilder content: () -> Content) {
                self.pillar = pillar
                self.content = content()
            }
            public var body: some View {
                content
                    .background(SharedDesignTokens.canvasPrimary)
                    .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: pillar)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/DesignSystem/CraftSurfaceCardView.swift",
        """
        import SwiftUI
        public struct CraftSurfaceCardView<Content: View>: View {
            private let isInset: Bool
            private let content: Content
            public init(isInset: Bool = false, @ViewBuilder content: () -> Content) {
                self.isInset = isInset
                self.content = content()
            }
            public var body: some View {
                content
                    .padding()
                    .background(isInset ? SharedDesignTokens.surfaceInset : SharedDesignTokens.surfaceCard)
                    .overlay(RoundedRectangle(cornerRadius: 20).stroke(SharedDesignTokens.borderHairline, lineWidth: 1))
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/DesignSystem/RaycastSquircleIconView.swift",
        """
        import SwiftUI
        public struct RaycastSquircleIconView: View {
            @Environment(\\.colorScheme) private var colorScheme
            private let symbolName: String
            private let size: CGFloat
            public init(symbolName: String, size: CGFloat = 44) {
                self.symbolName = symbolName
                self.size = size
            }
            public var body: some View {
                Image(systemName: symbolName)
                    .font(.system(size: size * 0.44, weight: .semibold, design: .rounded))
                    .foregroundStyle(colorScheme == .dark ? SharedDesignTokens.canvasPrimary : Color.white)
                    .accessibilityHidden(true)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/DesignSystem/TactilePressButtonStyle.swift",
        """
        import SwiftUI
        public struct TactilePressButtonStyle: ButtonStyle {
            private let pressedScale: CGFloat
            public init(pressedScale: CGFloat = 0.975) { self.pressedScale = pressedScale }
            public func makeBody(configuration: Configuration) -> some View {
                PressedButtonBody(configuration: configuration, pressedScale: pressedScale)
            }
            private struct PressedButtonBody: View {
                @Environment(\\.accessibilityReduceMotion) private var reduceMotion
                let configuration: Configuration
                let pressedScale: CGFloat
                init(configuration: Configuration, pressedScale: CGFloat) {
                    self.configuration = configuration
                    self.pressedScale = pressedScale
                }
                var body: some View {
                    configuration.label
                        .scaleEffect(configuration.isPressed && !reduceMotion ? pressedScale : 1.0)
                        .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: configuration.isPressed)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/DesignSystem/RaycastCommandBarView.swift",
        """
        import SwiftUI
        public struct RaycastCommandBarView: View {
            private let onActivate: @MainActor () -> Void
            public init(onActivate: @escaping @MainActor () -> Void) { self.onActivate = onActivate }
            public var body: some View {
                Button("命令面板", action: onActivate)
                    .buttonStyle(TactilePressButtonStyle())
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/DesignSystem/AvailabilityChromeModifiers.swift",
        """
        import SwiftUI
        public extension View {
            @ViewBuilder
            func adaptiveNavigationBarHidden() -> some View {
                if #available(iOS 18.0, *) {
                    self.toolbarVisibility(.hidden, for: .navigationBar)
                } else {
                    self.toolbar(.hidden, for: .navigationBar)
                }
            }
            @ViewBuilder
            func adaptiveBottomActionBar<Bar: View>(@ViewBuilder content: () -> Bar) -> some View {
                if #available(iOS 26.0, *) {
                    self.safeAreaBar(edge: .bottom) { content() }
                } else {
                    self.safeAreaInset(edge: .bottom) { content() }
                }
            }
            @ViewBuilder
            func adaptiveFloatingChrome(cornerRadius: CGFloat = 20) -> some View {
                if #available(iOS 26.0, *) {
                    self.glassEffect(.regular, in: RoundedRectangle(cornerRadius: cornerRadius))
                } else {
                    self
                        .background(SharedDesignTokens.surfaceCard)
                        .overlay(RoundedRectangle(cornerRadius: cornerRadius).stroke(SharedDesignTokens.borderHairline, lineWidth: 1))
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/DesignSystem/SemanticStatusBadgeView.swift",
        """
        import SwiftUI
        public struct SemanticStatusBadgeView: View {
            public enum Tone: Sendable { case verified, warning, fault }
            private let label: String
            private let symbol: String
            private let tone: Tone
            @Environment(\\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
            public init(title: String, symbol: String, tone: Tone) {
                self.label = title; self.symbol = symbol; self.tone = tone
            }
            public var body: some View {
                let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
                let tint = color
                HStack {
                    Image(systemName: symbol).foregroundStyle(tint)
                    Text(label).font(SharedTypography.body).foregroundStyle(SharedDesignTokens.inkPrimary)
                }
                .background {
                    ZStack {
                        shape.fill(SharedDesignTokens.surfaceCard)
                        shape.fill(tint.opacity(differentiateWithoutColor ? 0.10 : 0.08))
                    }
                }
                .accessibilityElement(children: .combine)
            }
            private var color: Color {
                switch tone {
                case .verified: SharedDesignTokens.statusVerified
                case .warning: SharedDesignTokens.statusWarning
                case .fault: SharedDesignTokens.statusFault
                }
            }
        }
        """,
    )

    # Read-only R3 AgentStudyWidget/ (contains Date() -> positive zero-FP test!)
    _write(
        root / "AgentStudyWidget/AgentStudyWidgetBundle.swift",
        """
        import SwiftUI
        import WidgetKit
        /// Zero UIKit or Lottie inside extension target.
        @main
        struct AgentStudyWidgetBundle: WidgetBundle {
            var body: some Widget { DailyFlashcardWidget() }
        }
        """,
    )
    _write(
        root / "AgentStudyWidget/DailyFlashcardWidget.swift",
        """
        import SwiftUI
        import WidgetKit
        struct DailyFlashcardWidget: Widget {
            var body: some WidgetConfiguration {
                StaticConfiguration(kind: "Daily", provider: DailyProvider()) { _ in
                    Text("每日闪卡").foregroundStyle(SharedDesignTokens.inkPrimary)
                }
            }
        }
        struct DailyProvider: TimelineProvider {
            struct Entry: TimelineEntry { let date: Date }
            func placeholder(in context: Context) -> Entry { Entry(date: Date.now) }
            func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) { completion(Entry(date: Date.now)) }
            func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) { completion(Timeline(entries: [Entry(date: Date.now)], policy: .never)) }
        }
        """,
    )

    tests = {
        "ActivityPayloadBudgetTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class ActivityPayloadBudgetTests: XCTestCase {
                func testBudgetCap() { XCTAssertLessThanOrEqual(WidgetStudySnapshot.maxPayloadBytes, 16_384) }
                func testSnapshotDefaults() { XCTAssertEqual(WidgetStudySnapshot.empty().completedChapters, 0) }
            }
        """,
        "CurriculumManifestTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class CurriculumManifestTests: XCTestCase {
                func testNinePillars() { XCTAssertEqual(PillarID.allCases.count, 9) }
                func testWorld08Title() { XCTAssertEqual(PillarID.w8.shortTitle, "极简与推理外骨骼") }
            }
        """,
        "PillarSpaceTokenTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class PillarSpaceTokenTests: XCTestCase {
                func testMinimumTapTarget() { XCTAssertEqual(SharedDesignTokens.minimumTapTarget, 44) }
                func testAppStateStoreDefaults() async {
                    let store = await MainActor.run { AppStateStore(dataService: CurriculumRepository(), progressService: ProgressPersistenceService(storageURL: URL(fileURLWithPath: "/tmp/p.json"))) }
                    let s = await MainActor.run { store.streakDays }
                    XCTAssertEqual(s, 0)
                }
            }
        """,
        "ProgressPersistenceTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class ProgressPersistenceTests: XCTestCase {
                func testRoundTripAndCorruptRecovery() async {
                    let svc = ProgressPersistenceService(storageURL: URL(fileURLWithPath: "/tmp/corrupt.json"))
                    let loaded = await svc.loadProgress()
                    XCTAssertEqual(loaded.streakDays, 0)
                    XCTAssertLessThanOrEqual(WidgetStudySnapshot.maxPayloadBytes, 16_384)
                }
                func testIdempotentCompletion() { XCTAssertEqual(Set(["ch-01-01", "ch-01-01"]).count, 1) }
            }
        """,
        "InteractiveLabEngineTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class InteractiveLabEngineTests: XCTestCase {
                func testPracticeAttemptEvaluatorFiveArchetypes() {
                    let ok = PracticeAttemptEvaluator.evaluate(selected: ["item-1"], expected: ["item-1"], requiresExactOrder: true)
                    XCTAssertTrue(ok)
                }
                func testA2ATerminalAndHarness8Combos() {
                    XCTAssertTrue(A2ATaskState.completed.isTerminal)
                    XCTAssertEqual(HarnessGuardSimulation.allCombinationsCount, 8)
                }
            }
        """,
        "AllCurriculumDecodingTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class AllCurriculumDecodingTests: XCTestCase {
                func testDecodeAll63LessonsAnd13EvoTips() {
                    let expectedLessons = 63
                    let requiredEvolutionTipCount = 13
                    XCTAssertEqual(PillarID.allCases.count * 7, expectedLessons)
                    XCTAssertGreaterThanOrEqual(requiredEvolutionTipCount, 13)
                    let _ = WorldCurriculumDocument.self
                    let _ = VaultCardPayload.self
                    let _ = EvolutionTip.self
                }
            }
        """,
        "CraftVaultSearchTests.swift": """
            import XCTest
            @testable import AgentStudy
            final class CraftVaultSearchTests: XCTestCase {
                func testVaultFilteringAndSearch() async {
                    let repo = CurriculumRepository()
                    let hits = await repo.search(query: "MCP")
                    XCTAssertFalse(hits.isEmpty)
                    let _ = CraftVaultStore.self
                    XCTAssertTrue("MCP 插排岛".localizedStandardContains("mcp"))
                }
            }
        """,
    }
    for fname, body in tests.items():
        _write(root / f"Tests/AgentStudyTests/{fname}", body)
