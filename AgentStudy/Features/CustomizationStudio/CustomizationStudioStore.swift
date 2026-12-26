import Foundation
import Observation

/// Main-actor observable state coordinator for the Widget & Dynamic Island Customization Studio
/// (`组件与灵动岛工坊`). Keeps preference drafting, live WYSIWYG previews, Lottie motion previews,
/// iPadOS 17.7 Floating Study Capsule trials, and atomic App Group sync under one single source of truth.
@MainActor
@Observable
public final class CustomizationStudioStore {
    /// Three concise top-level segments enforcing anti-clutter single visual focus.
    public enum TopLevelStudioMode: String, CaseIterable, Hashable, Identifiable, Sendable {
        case widget
        case dynamicIsland
        case floatingCapsule

        public var id: String { rawValue }

        public var displayTitle: String {
            switch self {
            case .widget: "小组件"
            case .dynamicIsland: "灵动岛"
            case .floatingCapsule: "悬浮胶囊"
            }
        }

        public var symbolName: String {
            switch self {
            case .widget: "square.grid.2x2.fill"
            case .dynamicIsland: "capsule.inset.filled"
            case .floatingCapsule: "pip.enter"
            }
        }
    }

    public static let widgetStageModes: [StudioPreviewStageMode] = [
        .widgetSmall,
        .widgetMedium,
        .widgetLarge,
        .lockScreen
    ]

    public var selectedStageMode: StudioPreviewStageMode = .widgetMedium
    public var selectedIslandState: DynamicIslandPreviewState = .expanded
    public var draftPreference: WidgetStudySnapshot.StudioPreference
    public var selectedMotionAsset: LottieMotionAsset = .masteryStamp
    public private(set) var motionReplayTick: Int = 0
    public var isAdvancedSheetPresented: Bool = false
    public private(set) var activeCapsuleSession: FloatingStudyCapsuleSession?
    public private(set) var lastSavedAt: Date?
    public private(set) var saveStatusCaption: String = "调整完成后轻点底部按钮，原子同步至桌面与灵动岛"
    public private(set) var isSyncing: Bool = false
    public private(set) var previewCardFlipped: Bool = false
    public private(set) var selectionFeedbackTick: Int = 0
    public private(set) var syncFeedbackTick: Int = 0

    private let appState: AppStateStore
    private let syncService: StudioPreferenceSyncService
    private var lastWidgetStageMode: StudioPreviewStageMode = .widgetMedium

    public init(
        appState: AppStateStore,
        snapshotBridge: any WidgetSnapshotPublishing = AppGroupSnapshotBridge()
    ) {
        self.appState = appState
        self.syncService = StudioPreferenceSyncService(snapshotBridge: snapshotBridge)
        self.draftPreference = SharedWidgetSnapshotStore.load().studioPreference
    }

    public var topLevelMode: TopLevelStudioMode {
        switch selectedStageMode {
        case .widgetSmall, .widgetMedium, .widgetLarge, .lockScreen:
            .widget
        case .dynamicIsland:
            .dynamicIsland
        case .padFloatingCapsule:
            .floatingCapsule
        }
    }

    public var effectiveThemeKey: String {
        draftPreference.accentWorldKey ?? appState.activePillar.rawValue
    }

    public var effectivePillar: PillarID {
        if let key = draftPreference.accentWorldKey, let pillar = PillarID(rawValue: key) {
            return pillar
        }
        return appState.activePillar
    }

    public var previewSnapshot: WidgetStudySnapshot {
        Self.buildUpdatedSnapshot(
            base: appState.makeWidgetSnapshot(now: .now),
            preference: draftPreference,
            now: .now
        )
    }

    public var activePreviewFlashcard: FlashcardItem {
        if let matched = appState.flashcards.first(where: { $0.pillar == effectivePillar }) {
            return matched
        }
        if let first = appState.flashcards.first {
            return first
        }
        return FlashcardItem(
            id: "studio-sample-card",
            pillar: effectivePillar,
            chapterCode: "1.1",
            prompt: "为什么 MCP 要把权限边界留在 Host，而不是交给远端 Server？",
            takeaway: "Host 掌握用户授权与本地上下文，工具端只负责声明能力与执行白名单调用。",
            protocolHint: "tools/list -> Host 审批 -> tools/call"
        )
    }

    public var previewCapsuleSession: FloatingStudyCapsuleSession {
        activeCapsuleSession ?? makeSampleCapsuleSession(now: .now)
    }

    public static func buildUpdatedSnapshot(
        base: WidgetStudySnapshot,
        preference: WidgetStudySnapshot.StudioPreference,
        now: Date = .now
    ) -> WidgetStudySnapshot {
        WidgetStudySnapshot(
            updatedAt: now,
            activePillar: base.activePillar,
            streakDays: base.streakDays,
            freezeShields: base.freezeShields,
            completedChapters: base.completedChapters,
            totalChapters: base.totalChapters,
            dueReviewCount: base.dueReviewCount,
            activeFlashcardIndex: base.activeFlashcardIndex,
            isFlashcardFlipped: base.isFlashcardFlipped,
            nextChapterCode: base.nextChapterCode,
            nextChapterTitle: base.nextChapterTitle,
            totalFlashcards: base.totalFlashcards,
            studioPreference: preference
        )
    }

    public func selectTopLevelMode(_ mode: TopLevelStudioMode) {
        switch mode {
        case .widget:
            selectedStageMode = lastWidgetStageMode
        case .dynamicIsland:
            selectedStageMode = .dynamicIsland
        case .floatingCapsule:
            selectedStageMode = .padFloatingCapsule
        }
        selectionFeedbackTick += 1
    }

    public func selectStageMode(_ mode: StudioPreviewStageMode) {
        selectedStageMode = mode
        if mode.isWidgetFamilyMode {
            lastWidgetStageMode = mode
        }
        selectionFeedbackTick += 1
    }

    public func selectIslandState(_ state: DynamicIslandPreviewState) {
        selectedIslandState = state
        selectionFeedbackTick += 1
    }

    public func selectFocusMode(_ mode: WidgetStudySnapshot.FocusActionMode) {
        draftPreference.focusMode = mode
        previewCardFlipped = false
        selectionFeedbackTick += 1
        saveStatusCaption = "已切换首屏焦点为「\(mode.displayTitle)」，待同步"
    }

    public func selectSurfaceFinish(_ finish: WidgetStudySnapshot.SurfaceFinish) {
        draftPreference.surfaceFinish = finish
        selectionFeedbackTick += 1
        saveStatusCaption = "已切换表面材质为「\(finish.displayTitle)」，待同步"
    }

    public func selectAccentWorld(_ worldKey: String?) {
        draftPreference.accentWorldKey = worldKey
        selectionFeedbackTick += 1
        if let key = worldKey, let pillar = PillarID(rawValue: key) {
            saveStatusCaption = "已锁定世界配色为「\(pillar.shortTitle)」，待同步"
        } else {
            saveStatusCaption = "配色将自动跟随当前学习世界，待同步"
        }
    }

    public func selectWorkflow(_ workflow: StudyActivityWorkflow) {
        draftPreference.preferredWorkflow = workflow
        selectionFeedbackTick += 1
        saveStatusCaption = "已切换灵动岛模式为「\(FloatingStudyCapsuleSession.workflowDisplayTitle(for: workflow))」，待同步"
        if let active = activeCapsuleSession {
            activeCapsuleSession = FloatingStudyCapsuleSession(
                sessionID: active.sessionID,
                pillar: effectivePillar,
                workflow: workflow,
                chapterCode: active.chapterCode,
                conciseTitle: active.conciseTitle,
                currentStep: active.currentStep,
                totalSteps: active.totalSteps,
                endDate: active.endDate,
                isPaused: active.isPaused,
                statusCaption: active.statusCaption
            )
        }
    }

    public func selectMotionAsset(_ asset: LottieMotionAsset) {
        selectedMotionAsset = asset
        motionReplayTick += 1
        selectionFeedbackTick += 1
    }

    public func togglePreviewFlashcardFlip() {
        previewCardFlipped.toggle()
        selectionFeedbackTick += 1
    }

    public func markPreferenceEdited() {
        selectionFeedbackTick += 1
        saveStatusCaption = "细节偏好已更新，轻点底部按钮同步生效"
    }

    @discardableResult
    public func applyAndSyncNow(now: Date = .now) async -> Bool {
        isSyncing = true
        defer { isSyncing = false }

        let base = appState.makeWidgetSnapshot(now: now)
        let updated = Self.buildUpdatedSnapshot(base: base, preference: draftPreference, now: now)
        let synced = await syncService.syncSnapshot(updated, forceReload: true)

        if let session = activeCapsuleSession {
            _ = await syncService.startOrUpdateLiveActivity(for: session)
        }

        if synced {
            lastSavedAt = now
            syncFeedbackTick += 1
            saveStatusCaption = "已同步至桌面小组件与灵动岛 · 载荷 \(StudioPreferenceSyncService.encodedSnapshotByteCount(for: updated)) B"
        } else {
            saveStatusCaption = "App Group 容器当前不可用，配置已在应用内保留"
        }
        return synced
    }

    public func startSampleCapsuleSession(now: Date = .now) {
        let session = makeSampleCapsuleSession(now: now)
        activeCapsuleSession = session
        selectionFeedbackTick += 1
        saveStatusCaption = "已开启应用内悬浮学习胶囊试运行"
        let service = syncService
        Task {
            _ = await service.startOrUpdateLiveActivity(for: session)
        }
    }

    public func advanceCapsuleStep(now: Date = .now) {
        let base = activeCapsuleSession ?? makeSampleCapsuleSession(now: now)
        let next = base.advanced(now: now)
        activeCapsuleSession = next
        selectionFeedbackTick += 1
        let service = syncService
        Task {
            _ = await service.startOrUpdateLiveActivity(for: next)
        }
    }

    public func toggleCapsulePause(now: Date = .now) {
        let base = activeCapsuleSession ?? makeSampleCapsuleSession(now: now)
        let next = base.toggledPause(now: now)
        activeCapsuleSession = next
        selectionFeedbackTick += 1
        let service = syncService
        Task {
            _ = await service.startOrUpdateLiveActivity(for: next)
        }
    }

    public func dismissCapsuleSession() {
        activeCapsuleSession = nil
        selectionFeedbackTick += 1
        let service = syncService
        Task {
            await service.endAllLiveActivities()
        }
    }

    public func triggerMotionPreview() {
        motionReplayTick += 1
        selectionFeedbackTick += 1
    }

    private func makeSampleCapsuleSession(now: Date) -> FloatingStudyCapsuleSession {
        let baseSnapshot = appState.makeWidgetSnapshot(now: now)
        return FloatingStudyCapsuleSession(
            sessionID: "studio-capsule-\(effectivePillar.rawValue)",
            pillar: effectivePillar,
            workflow: draftPreference.preferredWorkflow,
            chapterCode: baseSnapshot.nextChapterCode,
            conciseTitle: baseSnapshot.nextChapterTitle,
            currentStep: 2,
            totalSteps: 5,
            endDate: now.addingTimeInterval(240),
            isPaused: false,
            statusCaption: "进行中 · 步进直达微课核心"
        )
    }
}
