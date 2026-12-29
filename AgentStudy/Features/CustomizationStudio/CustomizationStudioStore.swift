import Foundation
import Observation

/// Main-actor observable state coordinator for the 10-Mood Panda Streak Widget & Dynamic Island Studio (`小组件设置`).
/// Keeps preference drafting, live 10-mood animated previews, Lottie aura previews, iPad floating study window
/// previews, and App Group sync under one single source of truth.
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
            case .floatingCapsule: "悬浮窗"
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

    /// Widget families supported by `PandaStreakWidget` (`Small` / `Medium`) and `QuickFocusLockScreenWidget`.
    public static let widgetStageModes: [StudioPreviewStageMode] = [
        .widgetSmall,
        .widgetMedium,
        .lockScreen
    ]

    public var selectedStageMode: StudioPreviewStageMode = .widgetMedium
    public var selectedIslandState: DynamicIslandPreviewState = .expanded
    public var draftPreference: WidgetStudySnapshot.StudioPreference
    public var selectedPreviewMood: PandaStreakMood
    public var isAutoFollowMood: Bool
    public var selectedMotionAsset: LottieMotionAsset
    public private(set) var motionReplayTick: Int = 0
    public private(set) var moodPulseTick: Int = 0
    public var isAdvancedSheetPresented: Bool = false
    public private(set) var activeCapsuleSession: FloatingStudyCapsuleSession?
    public private(set) var lastSavedAt: Date?
    public private(set) var saveStatusCaption: String = "调整完成后点击底部按钮，同步到桌面小组件"
    public private(set) var isSyncing: Bool = false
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

        let savedSnapshot = SharedWidgetSnapshotStore.load()
        var initialPreference = savedSnapshot.studioPreference
        let currentBase = appState.makeWidgetSnapshot(now: .now)
        let pinnedMood = initialPreference.previewMoodOverride ?? savedSnapshot.previewMoodOverride

        let resolvedMood: PandaStreakMood
        if let pinnedMood {
            initialPreference.previewMoodOverride = pinnedMood
            resolvedMood = pinnedMood
            self.isAutoFollowMood = false
        } else {
            initialPreference.previewMoodOverride = nil
            resolvedMood = PandaStreakMood.resolve(
                from: currentBase.updatingPreviewMood(nil),
                at: .now
            )
            self.isAutoFollowMood = true
        }

        self.selectedPreviewMood = resolvedMood
        self.draftPreference = initialPreference
        self.selectedMotionAsset = Self.motionAsset(for: resolvedMood)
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
        effectivePillar.rawValue
    }

    public var effectivePillar: PillarID {
        if let key = draftPreference.accentWorldKey, let pillar = PillarID.migrating(rawValue: key) {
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

    public var resolvedAutoMood: PandaStreakMood {
        let liveSnapshot = appState.makeWidgetSnapshot(now: .now).updatingPreviewMood(nil)
        return PandaStreakMood.resolve(from: liveSnapshot, at: .now)
    }

    public var activePreviewMood: PandaStreakMood {
        selectedPreviewMood
    }

    private var isPreviewingLiveAutoMood: Bool {
        isAutoFollowMood && selectedPreviewMood == resolvedAutoMood
    }

    public var previewStreakDays: Int {
        if isPreviewingLiveAutoMood {
            return previewSnapshot.streakDays
        }
        return selectedPreviewMood.sampleStreakDays
    }

    public var previewMissedDays: Int {
        if isPreviewingLiveAutoMood {
            return PandaStreakMood.missedDays(from: previewSnapshot.lastStudyDayKey, at: .now)
        }
        return selectedPreviewMood.sampleMissedDays
    }

    public var previewPreviousStreak: Int {
        if isPreviewingLiveAutoMood {
            return previewSnapshot.previousStreakBeforeBreak
        }
        if selectedPreviewMood == .streakBroken {
            return max(previewSnapshot.previousStreakBeforeBreak, 9)
        }
        return previewSnapshot.previousStreakBeforeBreak
    }

    public var previewCapsuleSession: FloatingStudyCapsuleSession {
        activeCapsuleSession ?? makeSampleCapsuleSession(now: .now)
    }

    public static func buildUpdatedSnapshot(
        base: WidgetStudySnapshot,
        preference: WidgetStudySnapshot.StudioPreference,
        now: Date = .now
    ) -> WidgetStudySnapshot {
        StudioPreferenceSyncService.makeUpdatedSnapshot(from: base, applying: preference, now: now)
    }

    public static func motionAsset(for mood: PandaStreakMood) -> LottieMotionAsset {
        switch mood {
        case .legendaryCrown:
            .masteryStamp
        case .day1Spark, .momentumFire, .weekBlaze, .eveningHurry:
            .streakFlame
        case .freezeShielded:
            .shieldCrystallize
        case .streakBroken, .missed2Days, .missed5Days, .missed7PlusGhost:
            .clinicDiagnosis
        }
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
        let normalizedMode: StudioPreviewStageMode = mode == .widgetLarge ? .widgetMedium : mode
        selectedStageMode = normalizedMode
        if normalizedMode.isWidgetFamilyMode {
            lastWidgetStageMode = normalizedMode
        }
        selectionFeedbackTick += 1
    }

    public func selectIslandState(_ state: DynamicIslandPreviewState) {
        selectedIslandState = state
        selectionFeedbackTick += 1
    }

    public func selectPreviewMood(_ mood: PandaStreakMood) {
        selectedPreviewMood = mood
        selectedMotionAsset = Self.motionAsset(for: mood)
        motionReplayTick += 1
        moodPulseTick += 1
        selectionFeedbackTick += 1
        if isAutoFollowMood {
            saveStatusCaption = "正在预览「\(mood.displayName)」（桌面仍自动跟随真实连胜）"
        } else {
            saveStatusCaption = "已选定固定表情「\(mood.displayName)」，待同步"
        }
    }

    public func cyclePreviewMood() {
        selectPreviewMood(activePreviewMood.nextMood)
    }

    public func toggleAutoFollowMood(_ enabled: Bool) {
        isAutoFollowMood = enabled
        if enabled {
            draftPreference.previewMoodOverride = nil
            let liveMood = resolvedAutoMood
            selectedPreviewMood = liveMood
            selectedMotionAsset = Self.motionAsset(for: liveMood)
            saveStatusCaption = "已切换为自动跟随真实学习状态，待同步"
        } else {
            draftPreference.previewMoodOverride = selectedPreviewMood
            selectedMotionAsset = Self.motionAsset(for: selectedPreviewMood)
            saveStatusCaption = "已固定小组件表情为「\(selectedPreviewMood.displayName)」，待同步"
        }
        motionReplayTick += 1
        moodPulseTick += 1
        selectionFeedbackTick += 1
    }

    public func selectFocusMode(_ mode: WidgetStudySnapshot.FocusActionMode) {
        draftPreference.focusMode = mode
        selectionFeedbackTick += 1
        saveStatusCaption = "已切换默认显示为「\(mode.displayTitle)」，待同步"
    }

    public func selectSurfaceFinish(_ finish: WidgetStudySnapshot.SurfaceFinish) {
        draftPreference.surfaceFinish = finish
        selectionFeedbackTick += 1
        saveStatusCaption = "已切换外观风格为「\(finish.displayTitle)」，待同步"
    }

    public func selectAccentWorld(_ worldKey: String?) {
        draftPreference.accentWorldKey = worldKey
        selectionFeedbackTick += 1
        if let key = worldKey, let pillar = PillarID.migrating(rawValue: key) {
            saveStatusCaption = "已固定主题色为「\(pillar.shortTitle)」，待同步"
        } else {
            saveStatusCaption = "主题色将自动跟随当前学习单元，待同步"
        }
    }

    public func selectWorkflow(_ workflow: StudyActivityWorkflow) {
        draftPreference.preferredWorkflow = workflow
        selectionFeedbackTick += 1
        saveStatusCaption = "已切换灵动岛场景为「\(FloatingStudyCapsuleSession.workflowDisplayTitle(for: workflow))」，待同步"
        if let active = activeCapsuleSession {
            let updatedSession = FloatingStudyCapsuleSession(
                sessionID: active.sessionID,
                pillar: effectivePillar,
                workflow: workflow,
                chapterCode: active.chapterCode,
                conciseTitle: active.conciseTitle,
                currentStep: active.currentStep,
                totalSteps: active.totalSteps,
                endDate: active.endDate,
                isPaused: active.isPaused,
                statusCaption: active.statusCaption,
                showTimer: draftPreference.showTimerInIsland
            )
            activeCapsuleSession = updatedSession
            let service = syncService
            Task {
                _ = await service.startOrUpdateLiveActivity(for: updatedSession)
            }
        }
    }

    public func selectMotionAsset(_ asset: LottieMotionAsset) {
        selectedMotionAsset = asset
        motionReplayTick += 1
        selectionFeedbackTick += 1
    }

    public func markPreferenceEdited() {
        selectionFeedbackTick += 1
        saveStatusCaption = "设置已更新，点击底部按钮同步生效"
        if var active = activeCapsuleSession, active.showTimer != draftPreference.showTimerInIsland {
            active.showTimer = draftPreference.showTimerInIsland
            activeCapsuleSession = active
            let updatedSession = active
            let service = syncService
            Task {
                _ = await service.startOrUpdateLiveActivity(for: updatedSession)
            }
        }
    }

    @discardableResult
    public func applyAndSyncNow(now: Date = .now) async -> Bool {
        isSyncing = true
        defer { isSyncing = false }

        draftPreference.previewMoodOverride = isAutoFollowMood ? nil : selectedPreviewMood
        let base = appState.makeWidgetSnapshot(now: now)
        let synced = await syncService.syncPreference(
            draftPreference,
            base: base,
            now: now,
            forceReload: true
        )

        if var session = activeCapsuleSession {
            session.showTimer = draftPreference.showTimerInIsland
            activeCapsuleSession = session
            _ = await syncService.startOrUpdateLiveActivity(for: session)
        }

        if synced {
            lastSavedAt = now
            syncFeedbackTick += 1
            if isAutoFollowMood {
                saveStatusCaption = "已同步到小组件（自动跟随真实状态）"
            } else {
                saveStatusCaption = "已同步到小组件（固定：\(selectedPreviewMood.displayName)）"
            }
        } else {
            saveStatusCaption = "同步到小组件失败，未写入共享容器，请检查权限或稍后重试"
        }
        return synced
    }

    public func startSampleCapsuleSession(now: Date = .now) {
        let session = makeSampleCapsuleSession(now: now)
        activeCapsuleSession = session
        selectionFeedbackTick += 1
        saveStatusCaption = topLevelMode == .dynamicIsland ? "已启动灵动岛预览" : "已开启学习悬浮窗预览"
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
        saveStatusCaption = "已关闭实时预览"
        let service = syncService
        Task {
            await service.endLiveActivities(sessionIDPrefix: "studio-capsule-")
        }
    }

    public func dismissStudioPreviewSessionIfNeeded() {
        if activeCapsuleSession?.sessionID.hasPrefix("studio-capsule-") == true {
            activeCapsuleSession = nil
        }
        let service = syncService
        Task {
            await service.endLiveActivities(sessionIDPrefix: "studio-capsule-")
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
            statusCaption: "学习进行中",
            showTimer: draftPreference.showTimerInIsland
        )
    }
}
