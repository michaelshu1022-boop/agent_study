import Foundation

/// Deep-link routing, cold-start replay queue, and focused practice workspace
/// handoff helpers extracted from `AppStateStore.swift` to keep state files modular.
extension AppStateStore {
    @discardableResult
    public func handleDeepLink(_ url: URL) -> Bool {
        guard let link = AppDeepLink.parse(url) else { return false }

        guard hasLoadedInitialProgress,
              manifest != nil,
              !shouldPresentFirstLaunchOnboarding else {
            pendingDeepLinkURL = url
            return true
        }

        if link != .commandPalette {
            isCommandPalettePresented = false
        }

        switch link {
        case .profile:
            setPath([], for: .profile)
            selectTab(.profile)
        case .resumeNextLesson:
            selectTab(.pathMap)
            if let next = resolveNextUncompletedChapterEntry() {
                selectPillar(next.pillar)
                push(.microLesson(next), on: .pathMap)
            }
        case .microLesson(let chapterID):
            selectTab(.pathMap)
            if let chapter = manifest?.worlds.flatMap(\.chapters).first(where: { $0.id == chapterID || $0.code == chapterID }) {
                selectPillar(chapter.pillar)
                if isPillarUnlocked(chapter.pillar) {
                    push(.microLesson(chapter), on: .pathMap)
                } else {
                    setPath([], for: .pathMap)
                }
            }
        case .reviewDesk, .quickReviewDrill:
            openFlashcardReview()
        case .craftVault:
            setPath([], for: .craftVault)
            selectTab(.craftVault)
        case .vaultCard(let number):
            selectTab(.craftVault)
            push(.vaultCardDetail(number), on: .craftVault)
        case .practiceLab(let labID):
            requestPracticeLab(labID, pillar: activePillar)
        case .customizationStudio:
            push(.customizationStudio, on: selectedTab)
        case .careerArena:
            push(.careerArena, on: selectedTab)
        case .commandPalette:
            openCommandPalette()
        }
        return true
    }

    public func consumePendingDeepLinkIfReady() {
        guard hasLoadedInitialProgress,
              manifest != nil,
              !shouldPresentFirstLaunchOnboarding,
              let url = pendingDeepLinkURL else {
            return
        }
        pendingDeepLinkURL = nil
        _ = handleDeepLink(url)
    }

    public func requestPracticeLab(_ labRawValue: String, pillar: PillarID) {
        isCommandPalettePresented = false
        pendingPracticeWorkspaceSegment = nil
        selectedPracticeSegment = .interactiveLabs
        pendingPracticeLabID = labRawValue
        selectPillar(pillar)
        setPath([], for: .practiceLab)
        selectTab(.practiceLab)
    }

    @discardableResult
    public func consumePendingPracticeLabID() -> String? {
        let requested = pendingPracticeLabID
        pendingPracticeLabID = nil
        return requested
    }

    @discardableResult
    public func consumePendingPracticeWorkspaceSegment() -> PracticeHubSegment? {
        let requested = pendingPracticeWorkspaceSegment
        pendingPracticeWorkspaceSegment = nil
        return requested
    }

    @discardableResult
    public func consumePendingReviewStartsWeakDrill() -> Bool {
        let shouldStart = pendingReviewStartsWeakDrill
        pendingReviewStartsWeakDrill = false
        return shouldStart
    }
}
