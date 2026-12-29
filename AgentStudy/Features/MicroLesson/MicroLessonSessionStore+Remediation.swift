import Foundation

/// Missed-review remediation queue & FSRS weakness flush helpers for `MicroLessonSessionStore`.
extension MicroLessonSessionStore {
    public func beginMissedReviewQueueIfNeeded() {
        guard let next = missedReviewQueue.first else {
            finishLessonIntoSummary()
            return
        }
        totalMissedReviewCount = max(totalMissedReviewCount, completedMissedReviewCount + missedReviewQueue.count)
        activeMissedReviewItem = next
        activeRemediationCase = next.remediationCase
        isShowingRemediationSheet = true
    }

    public func completeRemediationLoop(passedVerification: Bool) {
        resolveActiveMissedReview(passedVerification: passedVerification)
    }

    public func skipActiveMissedReview() {
        resolveActiveMissedReview(passedVerification: false)
    }

    public func handleRemediationSheetDismissed() {
        guard !isShowingRemediationSheet else { return }
        if !missedReviewQueue.isEmpty {
            flushPendingMissedReviewsToFSRS()
            pendingSummaryAfterRemediationDismiss = true
        }
        if pendingSummaryAfterRemediationDismiss {
            pendingSummaryAfterRemediationDismiss = false
            finishLessonIntoSummary()
        }
    }

    /// Flushes any unresolved missed-review items into FSRS weakness scheduling idempotently,
    /// ensuring mid-lesson exit or swipe-back never silently drops failed items.
    public func flushPendingMissedReviewsToFSRS() {
        guard !missedReviewQueue.isEmpty else { return }
        for item in missedReviewQueue {
            enqueueFSRSWeaknessIfNeeded(for: item, passedVerification: false)
        }
        missedReviewQueue = []
        activeMissedReviewItem = nil
        activeRemediationCase = nil
    }

    internal func finishLessonIntoSummary() {
        guard let lesson = currentLesson else { return }
        takeawayCard = lesson.vaultCard
        markSegmentReached(.vaultCard)
        activeStep = .summary
        Task { await persistLessonCompletionIfNeeded() }
    }

    internal func removeMissedReviewItem(for source: MissedReviewSource) {
        missedReviewQueue.removeAll { $0.source == source }
        enqueuedMissedSources.remove(source)
    }

    private func resolveActiveMissedReview(passedVerification: Bool) {
        if let active = activeMissedReviewItem ?? missedReviewQueue.first {
            enqueueFSRSWeaknessIfNeeded(for: active, passedVerification: passedVerification)
            missedReviewQueue.removeAll { $0.id == active.id }
            completedMissedReviewCount += 1
        }
        if let next = missedReviewQueue.first {
            activeMissedReviewItem = next
            activeRemediationCase = next.remediationCase
        } else {
            activeMissedReviewItem = nil
            activeRemediationCase = nil
            pendingSummaryAfterRemediationDismiss = true
            isShowingRemediationSheet = false
        }
    }

    private func enqueueFSRSWeaknessIfNeeded(for item: MissedReviewItem, passedVerification: Bool) {
        guard resolvedMissedItemIDs.insert(item.id).inserted else { return }
        let remediationCase = item.remediationCase
        Task { await appState.enqueueMistakeRemediation(for: remediationCase, passedVerification: passedVerification) }
    }
}
