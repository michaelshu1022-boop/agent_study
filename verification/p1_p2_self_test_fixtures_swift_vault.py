from __future__ import annotations

from pathlib import Path


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.lstrip("\n"), encoding="utf-8")


def populate_swift_lesson_vault_app(root: Path) -> None:
    """Populate Features/MicroLesson and Features/CraftDeck fixtures."""
    _write(
        root / "AgentStudy/Features/MicroLesson/MicroLessonSessionStore.swift",
        """
        import Foundation
        import Observation
        @MainActor
        @Observable
        final class MicroLessonSessionStore {
            var stepIndex: Int = 0
            var selectedIDs: [String] = []
            var showCoaching: Bool = false
            var showTakeaway: Bool = false
            func evaluate(_ challenge: LessonChallenge) -> Bool {
                PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedIDs: selectedIDs)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/MicroLesson/MicroLessonRunnerView.swift",
        """
        import SwiftUI
        struct MicroLessonRunnerView: View {
            let lesson: MicroLesson
            @Environment(AppStateStore.self) private var appState
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            @State private var session = MicroLessonSessionStore()
            init(lesson: MicroLesson) { self.lesson = lesson }
            var body: some View {
                ScrollView {
                    VStack {
                        HStack {
                            ForEach(0..<6, id: \\.self) { seg in
                                Capsule().fill(seg <= session.stepIndex ? SharedDesignTokens.accentTerracotta : SharedDesignTokens.borderHairline)
                                    .frame(height: 4)
                            }
                        }
                        CraftHookAndConceptView(hook: lesson.hookBlock, quickCheck: lesson.quickCheck)
                        DualPerspectiveCardView(concept: lesson.conceptBlock)
                        ProtocolTraceDrawerView(drawer: lesson.protocolDrawer)
                        MicroLessonChallengeView(challenge: lesson.challenge, session: session)
                    }
                }
                .adaptiveBottomActionBar {
                    Button("完成本节") {
                        Task {
                            await appState.completeLesson(lesson)
                            session.showTakeaway = true
                        }
                    }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                }
                .sheet(isPresented: $session.showCoaching) {
                    CoachingFeedbackSheetView(coaching: lesson.challenge.coaching)
                }
                .sheet(isPresented: $session.showTakeaway) {
                    MicroLessonTakeawaySheetView(vaultCard: lesson.vaultCard, evolutionTip: lesson.evolutionTip)
                }
                .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: session.stepIndex)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/MicroLesson/CraftHookAndConceptView.swift",
        """
        import SwiftUI
        struct CraftHookAndConceptView: View {
            let hook: LessonHookBlock
            let quickCheck: LessonQuickCheck
            @State private var pickedIndex: Int? = nil
            init(hook: LessonHookBlock, quickCheck: LessonQuickCheck) {
                self.hook = hook
                self.quickCheck = quickCheck
            }
            var body: some View {
                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading) {
                        Text(hook.headline).font(SharedTypography.heroTitle)
                        Text(hook.body).font(SharedTypography.body)
                        Text(quickCheck.prompt)
                        Button("校验直觉") { pickedIndex = quickCheck.correctIndex }
                    }
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/MicroLesson/DualPerspectiveCardView.swift",
        """
        import SwiftUI
        struct DualPerspectiveCardView: View {
            let concept: LessonConceptBlock
            @State private var showModelView = false
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            init(concept: LessonConceptBlock) { self.concept = concept }
            var body: some View {
                CraftSurfaceCardView {
                    VStack(alignment: .leading) {
                        Button(showModelView ? "模型视角 JSON" : "人类视角 UI") { showModelView.toggle() }
                        Text(showModelView ? concept.modelViewMono : concept.humanViewSummary)
                            .font(showModelView ? SharedTypography.protocolCode : SharedTypography.body)
                    }
                }
                .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: showModelView)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/MicroLesson/ProtocolTraceDrawerView.swift",
        """
        import SwiftUI
        struct ProtocolTraceDrawerView: View {
            let drawer: ProtocolDrawerPayload
            @State private var isExpanded = false
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            init(drawer: ProtocolDrawerPayload) { self.drawer = drawer }
            var body: some View {
                VStack(alignment: .leading) {
                    Button(drawer.drawerTitle) { isExpanded.toggle() }
                    if isExpanded {
                        Text(drawer.monoPayload).font(SharedTypography.monoCode)
                        ForEach(drawer.annotations, id: \\.marker) { ann in
                            Text("\\(ann.marker) \\(ann.label)")
                        }
                    }
                }
                .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: isExpanded)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/MicroLesson/MicroLessonChallengeView.swift",
        """
        import SwiftUI
        struct MicroLessonChallengeView: View {
            let challenge: LessonChallenge
            let session: MicroLessonSessionStore
            var body: some View {
                VStack(alignment: .leading) {
                    Text(challenge.instruction)
                    Button("提交挑战") {
                        let passed = session.evaluate(challenge)
                        session.showCoaching = !passed
                    }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/MicroLesson/MicroLessonTakeawaySheetView.swift",
        """
        import SwiftUI
        struct MicroLessonTakeawaySheetView: View {
            let vaultCard: VaultCardPayload
            let evolutionTip: EvolutionTip?
            var body: some View {
                VStack(alignment: .leading) {
                    Text(vaultCard.title).font(SharedTypography.heroTitle)
                    Text(vaultCard.oneLineMantra)
                    if let tip = evolutionTip { Text(tip.title) }
                }
            }
        }
        """,
    )

    _write(
        root / "AgentStudy/Features/CraftDeck/CraftVaultStore.swift",
        """
        import Foundation
        import Observation
        @MainActor
        @Observable
        final class CraftVaultStore {
            enum StatusFilter: String, CaseIterable, Sendable {
                case all = "全部", unlocked = "已解锁", favorite = "已收藏", mastered = "已掌握", evolution = "含版本演进"
            }
            var selectedWorld: PillarID? = nil
            var selectedTag: String? = nil
            var statusFilter: StatusFilter = .all
            var searchQuery: String = ""
            func filtered(_ entries: [VaultCardCatalogEntry]) -> [VaultCardCatalogEntry] {
                entries.filter { entry in
                    (selectedWorld == nil || entry.pillar == selectedWorld)
                        && (selectedTag == nil || entry.card.tags.contains(selectedTag ?? ""))
                        && (searchQuery.isEmpty || entry.card.title.localizedStandardContains(searchQuery))
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/CraftDeck/CraftVaultBrowserView.swift",
        """
        import SwiftUI
        struct CraftVaultBrowserView: View {
            @Environment(AppStateStore.self) private var appState
            @Environment(\\.horizontalSizeClass) private var horizontalSizeClass
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            @State private var store = CraftVaultStore()
            var body: some View {
                let items = store.filtered(appState.vaultCards)
                ScrollView {
                    Text("\\(items.count) / 63").monospacedDigit()
                    if items.isEmpty {
                        ContentUnavailableView.search(text: store.searchQuery)
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: horizontalSizeClass == .regular ? 320 : 280))]) {
                            ForEach(items) { entry in
                                VaultCardRowView(entry: entry)
                            }
                        }
                    }
                }
                .searchable(text: $store.searchQuery)
                .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: store.statusFilter)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/CraftDeck/VaultCardRowView.swift",
        """
        import SwiftUI
        struct VaultCardRowView: View {
            let entry: VaultCardCatalogEntry
            var body: some View {
                CraftSurfaceCardView {
                    VStack(alignment: .leading) {
                        Text(entry.card.title).font(SharedTypography.body)
                        SemanticStatusBadgeView(title: "典藏卡", symbol: "bookmark.fill", tone: .verified)
                    }
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/CraftDeck/VaultCardDetailView.swift",
        """
        import SwiftUI
        struct VaultCardDetailView: View {
            let entry: VaultCardCatalogEntry
            @Environment(AppStateStore.self) private var appState
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            @State private var showProtocol = false
            init(entry: VaultCardCatalogEntry) { self.entry = entry }
            var body: some View {
                ScrollView {
                    VStack(alignment: .leading) {
                        Button(showProtocol ? "标准协议报文版" : "极简人话版") { showProtocol.toggle() }
                        Text(showProtocol ? entry.card.protocolTemplate : entry.card.plainSummary)
                        Button("收藏") { Task { await appState.toggleFavorite(cardNumber: entry.card.number) } }
                        Button("已掌握") { Task { await appState.toggleMastery(cardNumber: entry.card.number) } }
                        ShareLink(item: entry.card.oneLineMantra)
                        Button("回到微课") {
                            appState.push(.microLesson(ChapterIndexEntry(id: entry.chapterID, pillar: entry.pillar, code: "1.1", title: entry.card.title, vaultCardNumber: entry.card.number)), on: .craftVault)
                        }
                        if let tip = entry.evolutionTip { EvolutionTipCardView(tip: tip) }
                    }
                }
                .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: showProtocol)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/CraftDeck/EvolutionTipCardView.swift",
        """
        import SwiftUI
        struct EvolutionTipCardView: View {
            let tip: EvolutionTip
            var body: some View {
                CraftSurfaceCardView(isInset: true) {
                    VStack(alignment: .leading) {
                        Text(tip.badgeMono).font(SharedTypography.monoCode)
                        Text(tip.legacyBehavior)
                        Text(tip.modernStandard)
                        Text(tip.migrationAction)
                    }
                }
            }
        }
        """,
    )
