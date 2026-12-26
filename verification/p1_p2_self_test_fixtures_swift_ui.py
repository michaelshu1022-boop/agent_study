from __future__ import annotations

from pathlib import Path


def _write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text.lstrip("\n"), encoding="utf-8")


def populate_swift_labs_and_pathmap(root: Path) -> None:
    """Populate InteractiveLabs, Features/PracticeLab, and Features/PathMap fixtures."""
    _write(
        root / "AgentStudy/InteractiveLabs/ProtocolSimModels.swift",
        """
        import Foundation
        public enum A2ATaskState: String, CaseIterable, Codable, Hashable, Sendable {
            case submitted, working, inputRequired = "input-required", authRequired = "auth-required"
            case completed, failed, canceled, rejected
            public var isTerminal: Bool { [.completed, .failed, .canceled, .rejected].contains(self) }
        }
        public struct A2ATaskSession: Hashable, Sendable {
            public let contextId: String
            public let state: A2ATaskState
        }
        public struct HarnessGuardSimulation: Hashable, Sendable {
            public static let allCombinationsCount = 8
            public var stepIndex: Int = 0
            public var budgetGuard: Bool = true
            public var loopBreakerGuard: Bool = true
            public var verifyGateGuard: Bool = true
        }
        """,
    )
    _write(
        root / "AgentStudy/InteractiveLabs/PracticeAttemptEvaluator.swift",
        """
        import Foundation
        public enum PracticeAttemptEvaluator: Sendable {
            public static func evaluate(selected: [String], expected: [String], requiresExactOrder: Bool) -> Bool {
                requiresExactOrder ? (selected == expected) : (Set(selected) == Set(expected))
            }
            public static func evaluate(challenge: LessonChallenge, selectedIDs: [String]) -> Bool {
                switch challenge.archetype {
                case .packetAssembly, .toxicLineHunt, .protocolRoutingStepper, .guardSwitchReplay, .clinicTriage:
                    return evaluate(selected: selectedIDs, expected: challenge.correctItemIDs, requiresExactOrder: challenge.requiresExactOrder)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/InteractiveLabs/ToxicSchemaAuditorLabView.swift",
        """
        import SwiftUI
        public struct ToxicSchemaAuditorLabView: View {
            @State private var selectedLine: String = ""
            public init() {}
            public var body: some View {
                Button("审查投毒字段") { selectedLine = "line-2" }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/InteractiveLabs/PacketCapsuleAssemblerView.swift",
        """
        import SwiftUI
        public struct PacketCapsuleAssemblerView: View {
            @State private var assembled: [String] = []
            public init() {}
            public var body: some View {
                Button("拼装协议胶囊") { assembled.append("initialize") }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/InteractiveLabs/A2ATaskLifecycleSimView.swift",
        """
        import SwiftUI
        public struct A2ATaskLifecycleSimView: View {
            @State private var currentState: A2ATaskState = .submitted
            @State private var contextId: String = "ctx-01"
            public init() {}
            public var body: some View {
                VStack {
                    Text(contextId).font(SharedTypography.monoCode)
                    Button("推进八态") {
                        if !currentState.isTerminal { currentState = .working }
                    }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/InteractiveLabs/HarnessTraceScrubberLabView.swift",
        """
        import SwiftUI
        public struct HarnessTraceScrubberLabView: View {
            @State private var sim = HarnessGuardSimulation()
            public init() {}
            public var body: some View {
                VStack {
                    Toggle("步数熔断", isOn: $sim.loopBreakerGuard)
                    Toggle("验证门禁", isOn: $sim.verifyGateGuard)
                    Toggle("成本上限", isOn: $sim.budgetGuard)
                }
            }
        }
        """,
    )

    _write(
        root / "AgentStudy/Features/PracticeLab/CoachingFeedbackSheetView.swift",
        """
        import SwiftUI
        public struct CoachingFeedbackSheetView: View {
            private let coaching: CoachingGuidance
            @State private var triggerCount: Int = 0
            public init(coaching: CoachingGuidance) { self.coaching = coaching }
            public var body: some View {
                VStack(alignment: .leading) {
                    SemanticStatusBadgeView(title: "复盘教练", symbol: "wrench.and.screwdriver", tone: .warning)
                    Text(coaching.whatHit)
                    Text(coaching.prodBlast)
                    Text(coaching.mantra)
                }
                .presentationDetents([.medium, .large])
                .sensoryFeedback(.warning, trigger: triggerCount)
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/PracticeLab/PracticeArenaHostView.swift",
        """
        import SwiftUI
        struct PracticeArenaHostView: View {
            var body: some View {
                ScrollView {
                    VStack {
                        ToxicSchemaAuditorLabView()
                        PacketCapsuleAssemblerView()
                        A2ATaskLifecycleSimView()
                        HarnessTraceScrubberLabView()
                    }
                }
            }
        }
        """,
    )

    _write(
        root / "AgentStudy/Features/PathMap/PathMapScreenView.swift",
        """
        import SwiftUI
        struct PathMapScreenView: View {
            private let hidesNavigationBar: Bool
            @Environment(AppStateStore.self) private var appState
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            init(hidesNavigationBar: Bool = true) { self.hidesNavigationBar = hidesNavigationBar }
            var body: some View {
                applyChrome {
                    ArcSpaceFrameView(pillar: appState.activePillar) {
                        ScrollView {
                            VStack {
                                StreakMomentumBarView(streakDays: appState.streakDays, freezeShields: appState.freezeShields)
                                WorldActSwitcherBarView(activePillar: appState.activePillar) { appState.selectPillar($0) }
                                WorldHeaderBannerCardView(pillar: appState.activePillar)
                                WindingSkillPathView(pillar: appState.activePillar) { entry in
                                    appState.push(.microLesson(entry), on: .pathMap)
                                }
                            }
                        }
                    }
                }
                .animation(SharedDesignTokens.standardSpring(reduceMotion: reduceMotion), value: appState.activePillar)
            }
            @ViewBuilder
            private func applyChrome<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
                if hidesNavigationBar { content().adaptiveNavigationBarHidden() } else { content() }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/PathMap/WorldActSwitcherBarView.swift",
        """
        import SwiftUI
        struct WorldActSwitcherBarView: View {
            private struct ActItem: Identifiable { let id: Int; let shortBadge: String }
            let activePillar: PillarID
            let onSelect: (PillarID) -> Void
            @Namespace private var switcherNS
            @Environment(\\.accessibilityReduceMotion) private var reduceMotion
            @Environment(\\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
            init(activePillar: PillarID, onSelect: @escaping (PillarID) -> Void) {
                self.activePillar = activePillar
                self.onSelect = onSelect
            }
            var body: some View {
                let act = ActItem(id: 1, shortBadge: "第一幕")
                let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)
                VStack {
                    Text(act.shortBadge).foregroundStyle(SharedDesignTokens.inkPrimary)
                    HStack {
                        ForEach(PillarID.allCases) { p in
                            Button(p.shortTitle) { onSelect(p) }
                                .background { worldPillBackground(isSelected: p == activePillar, accent: SharedDesignTokens.accentTerracotta, shape: shape) }
                                .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                        }
                    }
                }
                .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: activePillar)
                .sensoryFeedback(.selection, trigger: activePillar)
            }
            @ViewBuilder
            private func worldPillBackground(isSelected: Bool, accent: Color, shape: RoundedRectangle) -> some View {
                if isSelected {
                    ZStack {
                        shape.fill(SharedDesignTokens.surfaceCard)
                        shape.fill(accent.opacity(differentiateWithoutColor ? 0.10 : 0.08))
                    }
                    .matchedGeometryEffect(id: "activeWorldChip", in: switcherNS)
                } else {
                    shape.fill(SharedDesignTokens.surfaceCard)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/PathMap/WorldHeaderBannerCardView.swift",
        """
        import SwiftUI
        struct WorldHeaderBannerCardView: View {
            let pillar: PillarID
            var body: some View {
                CraftSurfaceCardView {
                    VStack(alignment: .leading) {
                        Text(pillar.shortTitle).font(SharedTypography.heroTitle)
                        SemanticStatusBadgeView(title: "进行中", symbol: "bolt.fill", tone: .verified)
                    }
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/PathMap/WindingSkillPathView.swift",
        """
        import SwiftUI
        struct WindingSkillPathView: View {
            let pillar: PillarID
            let onSelectLesson: (ChapterIndexEntry) -> Void
            var body: some View {
                VStack {
                    Canvas { ctx, size in
                        var path = Path()
                        path.move(to: CGPoint(x: size.width * 0.5, y: 0))
                        path.addQuadCurve(to: CGPoint(x: size.width * 0.5, y: size.height), control: CGPoint(x: size.width * 0.8, y: size.height * 0.5))
                        ctx.stroke(path, with: .color(SharedDesignTokens.borderHairline), style: StrokeStyle(lineWidth: 2, dash: [6, 6]))
                    }
                    ForEach(1..<8, id: \\.self) { idx in
                        SteppingStoneNodeView(index: idx) {
                            onSelectLesson(ChapterIndexEntry(id: "ch-01-01", pillar: pillar, code: "1.1", title: "节点", vaultCardNumber: idx))
                        }
                    }
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/PathMap/SteppingStoneNodeView.swift",
        """
        import SwiftUI
        struct SteppingStoneNodeView: View {
            let index: Int
            let onTap: () -> Void
            var body: some View {
                Button(action: onTap) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("第 \\(index) 节").font(SharedTypography.body)
                    }
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                }
            }
        }
        """,
    )
    _write(
        root / "AgentStudy/Features/PathMap/StreakMomentumBarView.swift",
        """
        import SwiftUI
        struct StreakMomentumBarView: View {
            let streakDays: Int
            let freezeShields: Int
            @State private var showInfo = false
            init(streakDays: Int, freezeShields: Int) {
                self.streakDays = streakDays
                self.freezeShields = freezeShields
            }
            var body: some View {
                Button("连胜 \\(streakDays) 天 · 护盾 \\(freezeShields)") { showInfo.toggle() }
                    .monospacedDigit()
                    .frame(minHeight: SharedDesignTokens.minimumTapTarget)
                    .popover(isPresented: $showInfo) { Text("连胜保护盾会自动在缺席时生效") }
            }
        }
        """,
    )
