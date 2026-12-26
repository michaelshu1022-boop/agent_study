import Foundation
import XCTest
@testable import AgentStudy

final class CustomizationStudioStoreTests: XCTestCase {
    @MainActor
    func testFocusModeSurfaceFinishAccentAndWorkflowMutations() {
        let appState = AppStateStore(dataService: StudioStubCurriculumService())
        let stubBridge = StubWidgetSnapshotBridge()
        let studioStore = CustomizationStudioStore(appState: appState, snapshotBridge: stubBridge)

        studioStore.selectFocusMode(.nextLesson)
        XCTAssertEqual(studioStore.draftPreference.focusMode, .nextLesson)

        studioStore.selectSurfaceFinish(.liquidGlass)
        XCTAssertEqual(studioStore.draftPreference.surfaceFinish, .liquidGlass)

        studioStore.selectAccentWorld(PillarID.a2a.rawValue)
        XCTAssertEqual(studioStore.draftPreference.accentWorldKey, PillarID.a2a.rawValue)
        XCTAssertEqual(studioStore.effectiveThemeKey, PillarID.a2a.rawValue)
        XCTAssertEqual(studioStore.effectivePillar, .a2a)

        studioStore.selectAccentWorld(nil)
        XCTAssertNil(studioStore.draftPreference.accentWorldKey)
        XCTAssertEqual(studioStore.effectiveThemeKey, appState.activePillar.rawValue)

        studioStore.selectWorkflow(.emergencyClinic30s)
        XCTAssertEqual(studioStore.draftPreference.preferredWorkflow, .emergencyClinic30s)

        let fixedNow = Date(timeIntervalSince1970: 1_766_760_000)
        let built = CustomizationStudioStore.buildUpdatedSnapshot(
            base: appState.makeWidgetSnapshot(now: fixedNow),
            preference: studioStore.draftPreference,
            now: fixedNow
        )
        XCTAssertEqual(built.studioPreference, studioStore.draftPreference)
        XCTAssertEqual(built.updatedAt, fixedNow)
        XCTAssertEqual(built.primaryDeepLinkURL?.absoluteString, "agentstudy://resume")
    }

    @MainActor
    func testApplyAndSyncNowPublishesUpdatedSnapshotWithForceReload() async throws {
        let appState = AppStateStore(dataService: StudioStubCurriculumService())
        let stubBridge = StubWidgetSnapshotBridge()
        let studioStore = CustomizationStudioStore(appState: appState, snapshotBridge: stubBridge)

        studioStore.selectFocusMode(.quickReview30s)
        studioStore.selectSurfaceFinish(.worldTinted)
        studioStore.selectAccentWorld(PillarID.piDeepSeekHarness.rawValue)
        studioStore.selectWorkflow(.traceDebugRunner)

        let syncTime = Date(timeIntervalSince1970: 1_766_765_000)
        let synced = await studioStore.applyAndSyncNow(now: syncTime)
        XCTAssertTrue(synced)
        XCTAssertFalse(studioStore.isSyncing)
        XCTAssertEqual(studioStore.lastSavedAt, syncTime)
        XCTAssertGreaterThanOrEqual(studioStore.syncFeedbackTick, 1)

        let published = await stubBridge.publishedSnapshots
        let reloadFlags = await stubBridge.forceReloadFlags
        XCTAssertEqual(published.count, 1)
        XCTAssertEqual(reloadFlags, [true])

        let savedSnapshot = try XCTUnwrap(published.first)
        XCTAssertEqual(savedSnapshot.studioPreference, studioStore.draftPreference)
        XCTAssertEqual(savedSnapshot.effectiveThemeKey, PillarID.piDeepSeekHarness.rawValue)
        XCTAssertLessThanOrEqual(
            try JSONEncoder().encode(savedSnapshot).count,
            WidgetStudySnapshot.Budget.maxSnapshotBytes
        )
    }

    @MainActor
    func testFloatingCapsuleLifecycleStartAdvancePauseAndDismiss() throws {
        let appState = AppStateStore(dataService: StudioStubCurriculumService())
        let stubBridge = StubWidgetSnapshotBridge()
        let studioStore = CustomizationStudioStore(appState: appState, snapshotBridge: stubBridge)
        let baseNow = Date(timeIntervalSince1970: 1_766_770_000)

        XCTAssertNil(studioStore.activeCapsuleSession)

        studioStore.startSampleCapsuleSession(now: baseNow)
        let started = try XCTUnwrap(studioStore.activeCapsuleSession)
        XCTAssertFalse(started.isPaused)
        let initialStep = started.currentStep

        studioStore.advanceCapsuleStep(now: baseNow.addingTimeInterval(30))
        let advanced = try XCTUnwrap(studioStore.activeCapsuleSession)
        XCTAssertEqual(advanced.currentStep, initialStep < started.totalSteps ? initialStep + 1 : 1)

        studioStore.toggleCapsulePause(now: baseNow.addingTimeInterval(45))
        let paused = try XCTUnwrap(studioStore.activeCapsuleSession)
        XCTAssertTrue(paused.isPaused)

        studioStore.toggleCapsulePause(now: baseNow.addingTimeInterval(60))
        let resumed = try XCTUnwrap(studioStore.activeCapsuleSession)
        XCTAssertFalse(resumed.isPaused)

        studioStore.dismissCapsuleSession()
        XCTAssertNil(studioStore.activeCapsuleSession)
    }

    @MainActor
    func testTriggerMotionPreviewAndAssetSelectionIncrementReplayTick() {
        let appState = AppStateStore(dataService: StudioStubCurriculumService())
        let studioStore = CustomizationStudioStore(appState: appState, snapshotBridge: StubWidgetSnapshotBridge())

        let initialTick = studioStore.motionReplayTick
        studioStore.triggerMotionPreview()
        XCTAssertEqual(studioStore.motionReplayTick, initialTick + 1)

        studioStore.triggerMotionPreview()
        XCTAssertEqual(studioStore.motionReplayTick, initialTick + 2)

        studioStore.selectMotionAsset(.packetFlow)
        XCTAssertEqual(studioStore.selectedMotionAsset, .packetFlow)
        XCTAssertEqual(studioStore.motionReplayTick, initialTick + 3)
    }

    @MainActor
    func testAppStateStoreHandleDeepLinkRoutesStudioReviewAndRejectsInvalid() throws {
        let appState = AppStateStore(dataService: StudioStubCurriculumService())

        let studioURL = try XCTUnwrap(URL(string: "agentstudy://studio"))
        XCTAssertTrue(appState.handleDeepLink(studioURL))
        XCTAssertEqual(appState.path(for: appState.selectedTab).last, .customizationStudio)

        let reviewURL = try XCTUnwrap(URL(string: "agentstudy://review"))
        XCTAssertTrue(appState.handleDeepLink(reviewURL))
        XCTAssertEqual(appState.selectedTab, .reviewClinic)

        let commandURL = try XCTUnwrap(URL(string: "agentstudy://command"))
        XCTAssertTrue(appState.handleDeepLink(commandURL))
        XCTAssertTrue(appState.isCommandPalettePresented)

        let invalidURL = try XCTUnwrap(URL(string: "https://example.com/studio"))
        XCTAssertFalse(appState.handleDeepLink(invalidURL))
    }
}

private actor StubWidgetSnapshotBridge: WidgetSnapshotPublishing {
    var publishedSnapshots: [WidgetStudySnapshot] = []
    var forceReloadFlags: [Bool] = []

    func publish(_ snapshot: WidgetStudySnapshot, forceReload: Bool) async -> Bool {
        publishedSnapshots.append(snapshot)
        forceReloadFlags.append(forceReload)
        return true
    }
}

private struct StudioStubCurriculumService: CurriculumDataServing {
    func loadManifest() async throws -> CurriculumManifest {
        let chapters = (1...3).map { index in
            ChapterIndexEntry(
                id: "ch-01-0\(index)",
                pillar: .mcp,
                code: "1.\(index)",
                title: "MCP 示例章节 1.\(index)",
                estimatedMinutes: 4,
                vaultCardNumber: index,
                vaultCardTitle: "MCP 手账卡 #0\(index)",
                keywords: ["MCP"]
            )
        }
        let world = WorldSummary(
            id: .mcp,
            title: "MCP 插排岛",
            tagline: "给大模型接上安全可控的外部工具插排",
            dataFile: "mcp.json",
            chapters: chapters
        )
        return CurriculumManifest(schemaVersion: 1, totalWorlds: 1, totalChapters: 63, worlds: [world])
    }

    func loadFlashcards() async throws -> [FlashcardItem] {
        [
            FlashcardItem(
                id: "fc-studio-1",
                pillar: .mcp,
                chapterCode: "1.1",
                prompt: "Host 与 Server 权限边界",
                takeaway: "敏感调用必须由 Host 审批执行",
                protocolHint: "tools/call"
            )
        ]
    }

    func loadWorld(_ pillar: PillarID) async throws -> WorldCurriculumDocument {
        throw CurriculumRepositoryError.resourceNotFound("\(pillar.rawValue).json")
    }

    func loadLesson(pillar: PillarID, chapterID: String) async throws -> MicroLesson {
        throw CurriculumRepositoryError.lessonNotFound(pillar: pillar, chapterID: chapterID)
    }

    func loadAllVaultCards() async throws -> [VaultCardCatalogEntry] { [] }

    func search(query: String) async -> [CommandSearchResult] { [] }
}
