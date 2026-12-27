import Foundation
import Observation

/// Main-actor session state engine for the Duolingo-style 4-step micro-lesson flow.
/// Coordinates async lesson loading, 4-step progression (`核心原理` → `快速自测` →
/// `动手练习` → `要点总结`), session-seeded randomization across all 6 IT-native challenge
/// templates, deterministic evaluation via `PracticeAttemptEvaluator`, and mistake remediation.
@MainActor
@Observable
public final class MicroLessonSessionStore {
    public enum LoadState: Equatable, Sendable {
        case loading, loaded(MicroLesson), failed(String)
        public var lesson: MicroLesson? { if case .loaded(let lesson) = self { return lesson }; return nil }
    }

    public enum LessonStep: Int, CaseIterable, Comparable, Hashable, Identifiable, Sendable {
        case concept = 1, quickCheck = 2, challenge = 3, summary = 4
        public var id: Int { rawValue }
        public static func < (lhs: LessonStep, rhs: LessonStep) -> Bool { lhs.rawValue < rhs.rawValue }
        public var title: String {
            switch self {
            case .concept: "核心原理"; case .quickCheck: "快速自测"
            case .challenge: "动手练习"; case .summary: "要点总结"
            }
        }
    }

    public enum LessonSegment: Int, CaseIterable, Comparable, Hashable, Identifiable, Sendable {
        case readHook = 1, inspectConcept = 2, quickCheck = 3, protocolDrawer = 4, challenge = 5, vaultCard = 6
        public var id: Int { rawValue }
        public static func < (lhs: LessonSegment, rhs: LessonSegment) -> Bool { lhs.rawValue < rhs.rawValue }
        public var shortTitle: String {
            switch self {
            case .readHook: "问题导入"; case .inspectConcept: "核心原理"; case .quickCheck: "快速自测"
            case .protocolDrawer: "协议示例"; case .challenge: "动手练习"; case .vaultCard: "要点总结"
            }
        }
    }

    public enum ChallengeSelectionMode: Hashable, Sendable {
        case singleSelect, multiSelect(expectedCount: Int), orderedSequence(expectedCount: Int)
        public var expectedCount: Int {
            switch self {
            case .singleSelect: 1
            case .multiSelect(let count), .orderedSequence(let count): count
            }
        }
    }

    public enum MissedReviewSource: String, Hashable, Sendable {
        case quickCheck, challenge
        public var displayLabel: String { self == .quickCheck ? "快速自测" : "动手练习" }
    }

    public struct MissedReviewItem: Hashable, Identifiable, Sendable {
        public let id: String
        public let source: MissedReviewSource
        public let remediationCase: MistakeRemediationCase
    }

    public private(set) var chapter: ChapterIndexEntry
    private let appState: AppStateStore
    public private(set) var loadState: LoadState = .loading
    @ObservationIgnored private var loadGeneration: Int = 0
    public private(set) var activeStep: LessonStep = .concept
    public private(set) var highestReachedSegment: LessonSegment = .readHook
    public private(set) var selectedQuickCheckIndex: Int?
    public private(set) var quickCheckAttemptCount: Int = 0
    public var isProtocolDrawerExpanded: Bool = false
    public private(set) var protocolDrawerFocusTrigger: Int = 0
    public private(set) var sessionSeed: UInt64 = 0
    public private(set) var orderedChallengeItems: [ChallengeItem] = []
    public private(set) var shuffledInlineTokens: [ChallengeItem] = []
    public private(set) var selectedChallengeItemIDs: [String] = []
    public private(set) var inlineBlankSelections: [String: String] = [:]
    public private(set) var simSliderValues: [String: Double] = [:]
    public private(set) var simEnabledToggles: Set<String> = []
    public private(set) var hasSubmittedChallenge: Bool = false
    public private(set) var hasCompletedChallengeAttempt: Bool = false
    public private(set) var challengeAttemptCount: Int = 0
    public private(set) var hasPassedChallenge: Bool = false
    public private(set) var correctStreakCount: Int = 0
    public var activeFeedbackBanner: LessonFeedbackBannerPayload?
    public var coachingResult: AttemptEvaluationResult?
    public private(set) var missedReviewQueue: [MissedReviewItem] = []
    public private(set) var activeMissedReviewItem: MissedReviewItem?
    public private(set) var activeRemediationCase: MistakeRemediationCase?
    public private(set) var completedMissedReviewCount: Int = 0
    public private(set) var totalMissedReviewCount: Int = 0
    public var isShowingRemediationSheet: Bool = false
    public private(set) var takeawayCard: VaultCardPayload?
    public var isTakeawaySheetPresented: Bool = false
    public private(set) var persistedChapterIDs: Set<String> = []
    public private(set) var completingChapterIDs: Set<String> = []
    @ObservationIgnored private var pendingTakeawayAfterCoachingDismiss: Bool = false
    @ObservationIgnored private var pendingMissedReviewAfterCoachingDismiss: Bool = false
    @ObservationIgnored private var pendingSummaryAfterRemediationDismiss: Bool = false
    @ObservationIgnored private var enqueuedMissedSources: Set<MissedReviewSource> = []
    @ObservationIgnored private var resolvedMissedItemIDs: Set<String> = []

    public init(chapter: ChapterIndexEntry, appState: AppStateStore) {
        self.chapter = chapter
        self.appState = appState
    }

    public var currentLesson: MicroLesson? { loadState.lesson }
    public var currentStepNumber: Int { activeStep.rawValue }
    public var totalStepCount: Int { LessonStep.allCases.count }
    public var stepProgressFraction: Double { Double(activeStep.rawValue) / Double(totalStepCount) }
    public var canGoToPreviousStep: Bool { activeStep.rawValue > 1 }
    public var completedSegmentCount: Int { highestReachedSegment.rawValue }
    public var totalSegmentCount: Int { LessonSegment.allCases.count }
    public var progressFraction: Double { Double(completedSegmentCount) / Double(totalSegmentCount) }
    public var isQuickCheckAnswered: Bool { selectedQuickCheckIndex != nil }
    public var hasPendingMissedReview: Bool { !missedReviewQueue.isEmpty }
    public var currentMissedReviewNumber: Int { min(completedMissedReviewCount + 1, max(1, totalMissedReviewCount)) }
    public var canAdvanceFromChallenge: Bool { hasPassedChallenge || (hasSubmittedChallenge && hasCompletedChallengeAttempt) }
    public var currentCardNumber: Int { currentLesson?.vaultCard.number ?? chapter.vaultCardNumber }
    public var isCurrentCardFavorited: Bool { appState.isCardFavorited(currentCardNumber) }
    public var isCurrentCardUnlocked: Bool { appState.isCardUnlocked(currentCardNumber) }
    public var isCurrentLessonCompleted: Bool { appState.isChapterCompleted(chapter.id) }
    public var isCompletingLesson: Bool { completingChapterIDs.contains(chapter.id) }
    public var hasPersistedCompletionInSession: Bool { persistedChapterIDs.contains(chapter.id) }
    public var nextChapterInWorld: ChapterIndexEntry? { nextChapter(in: appState) }
    public var isQuickCheckPassed: Bool {
        guard let lesson = currentLesson, let selected = selectedQuickCheckIndex else { return false }
        return selected == lesson.quickCheck.correctIndex
    }
    public var coachingPrimaryActionTitle: String {
        if coachingResult?.isPassed == false { return "继续" }
        return hasPendingMissedReview ? "继续 · 错题回炉" : "保存知识卡 \(currentFormattedCardNumber)"
    }
    public var hasActiveChallengeInput: Bool {
        guard let challenge = currentLesson?.challenge else { return false }
        switch challenge.resolvedTemplate {
        case .inlineCodeBlank where challenge.exercisePayload?.inlineBlank != nil: return !inlineBlankSelections.isEmpty
        case .paramGuardSimulator where challenge.exercisePayload?.paramSim != nil: return true
        default: return !selectedChallengeItemIDs.isEmpty
        }
    }
    public var canSubmitChallenge: Bool {
        guard let challenge = currentLesson?.challenge else { return false }
        switch challenge.resolvedTemplate {
        case .inlineCodeBlank:
            if let inlineBlank = challenge.exercisePayload?.inlineBlank {
                return !inlineBlank.blanks.isEmpty && inlineBlank.blanks.allSatisfy { inlineBlankSelections[$0.id] != nil }
            }
            return !selectedChallengeItemIDs.isEmpty
        case .paramGuardSimulator:
            return challenge.exercisePayload?.paramSim != nil ? true : !selectedChallengeItemIDs.isEmpty
        case .parsonsCodeBuilder, .debugLineHunt, .traceStepPredict, .pipelineOrdering:
            return !selectedChallengeItemIDs.isEmpty
        }
    }
    public var challengeSubmitButtonTitle: String {
        if canAdvanceFromChallenge {
            if hasPendingMissedReview { return "继续 · 错题回炉" }
            return hasPassedChallenge ? "查看本节总结" : "继续"
        }
        guard let challenge = currentLesson?.challenge else { return "检查答案" }
        if !canSubmitChallenge {
            switch challenge.resolvedTemplate {
            case .parsonsCodeBuilder: return "请先拼装代码块"
            case .inlineCodeBlank: return challenge.exercisePayload?.inlineBlank != nil ? "请填满全部代码空位" : "请先选择选项"
            case .debugLineHunt: return "请点选问题代码行"
            case .traceStepPredict: return "请选择预测结果"
            case .paramGuardSimulator: return "验证参数配置"
            case .pipelineOrdering: return "请按序排列步骤"
            }
        }
        return challenge.resolvedTemplate == .paramGuardSimulator && challenge.exercisePayload?.paramSim != nil
            ? "验证参数配置" : "检查答案"
    }
    public var challengeSelectionMode: ChallengeSelectionMode {
        guard let challenge = currentLesson?.challenge else { return .singleSelect }
        switch challenge.resolvedTemplate {
        case .parsonsCodeBuilder, .pipelineOrdering:
            return .orderedSequence(expectedCount: max(1, challenge.correctItemIDs.count))
        case .debugLineHunt:
            let expectedBugs = challenge.exercisePayload?.debugHunt?.bugLineIDs.count ?? challenge.correctItemIDs.count
            return expectedBugs <= 1 ? .singleSelect : .multiSelect(expectedCount: expectedBugs)
        case .traceStepPredict, .inlineCodeBlank, .paramGuardSimulator:
            if challenge.requiresExactOrder { return .orderedSequence(expectedCount: max(1, challenge.correctItemIDs.count)) }
            return challenge.correctItemIDs.count <= 1 ? .singleSelect : .multiSelect(expectedCount: challenge.correctItemIDs.count)
        }
    }
    public var currentFormattedCardNumber: String {
        if let lesson = currentLesson { return lesson.vaultCard.formattedNumber }
        return currentCardNumber < 10 ? "#0\(currentCardNumber)" : "#\(currentCardNumber)"
    }

    public func load(for targetChapter: ChapterIndexEntry? = nil, forceReload: Bool = false) async {
        let resolved = targetChapter ?? chapter
        if resolved.id != chapter.id { resetForNewChapter(resolved) }
        else if !forceReload, case .loaded(let loaded) = loadState, loaded.id == chapter.id { return }
        loadGeneration += 1; let generation = loadGeneration; loadState = .loading
        do {
            let lesson = try await appState.loadLesson(for: chapter)
            guard !Task.isCancelled, generation == loadGeneration else { return }
            loadState = .loaded(lesson); takeawayCard = lesson.vaultCard
            configureExerciseState(for: lesson, reshuffle: true); appState.selectPillar(lesson.pillar)
        } catch is CancellationError { return }
        catch {
            guard !Task.isCancelled, generation == loadGeneration else { return }
            loadState = .failed((error as? LocalizedError)?.errorDescription ?? "加载本课内容失败，请点击重试。")
        }
    }

    public func retryLoad() async { await load(for: chapter, forceReload: true) }
    public func goToStep(_ step: LessonStep) {
        activeFeedbackBanner = nil; activeStep = step
        switch step {
        case .concept: markSegmentReached(.readHook); case .quickCheck: markSegmentReached(.inspectConcept)
        case .challenge: markSegmentReached(.challenge); case .summary: markSegmentReached(.vaultCard)
        }
    }
    public func advanceStep() { if let next = LessonStep(rawValue: activeStep.rawValue + 1) { goToStep(next) } }
    public func goToPreviousStep() { if let prev = LessonStep(rawValue: activeStep.rawValue - 1) { activeFeedbackBanner = nil; activeStep = prev } }
    public func markSegmentReached(_ segment: LessonSegment) { if segment > highestReachedSegment { highestReachedSegment = segment } }
    public func markConceptInspected() { markSegmentReached(.inspectConcept) }
    public func resetQuickCheck() { selectedQuickCheckIndex = nil; if activeStep == .quickCheck { activeFeedbackBanner = nil } }
    public func toggleProtocolDrawer() { setProtocolDrawerExpanded(!isProtocolDrawerExpanded) }

    public func selectQuickCheckOption(_ index: Int) {
        guard let lesson = currentLesson, lesson.quickCheck.options.indices.contains(index) else { return }
        selectedQuickCheckIndex = index; quickCheckAttemptCount += 1; markSegmentReached(.inspectConcept)
        let isCorrect = index == lesson.quickCheck.correctIndex
        correctStreakCount = isCorrect ? (correctStreakCount + 1) : 0
        if isCorrect {
            markSegmentReached(.quickCheck); removeMissedReviewItem(for: .quickCheck)
        } else if enqueuedMissedSources.insert(.quickCheck).inserted {
            let remCase = LessonMissedReviewBuilder.makeQuickCheckCase(lesson: lesson, bundledFlashcards: appState.flashcards)
            missedReviewQueue.append(MissedReviewItem(id: remCase.id, source: .quickCheck, remediationCase: remCase))
        }
        activeFeedbackBanner = LessonCelebrationBannerFactory.makeQuickCheckBanner(
            lesson: lesson, selectedIndex: index, isCorrect: isCorrect,
            streakCount: correctStreakCount, attemptCount: quickCheckAttemptCount
        )
        recordAttempt(
            for: lesson, source: .quickCheck, isCorrect: isCorrect,
            matchedCount: isCorrect ? 1 : 0, expectedCount: 1, mistakeTag: isCorrect ? nil : "quick-check"
        )
    }

    public func setProtocolDrawerExpanded(_ expanded: Bool) {
        if isProtocolDrawerExpanded != expanded { isProtocolDrawerExpanded = expanded }
        if expanded { markSegmentReached(.protocolDrawer) }
    }

    public func openProtocolDrawerFromCoaching() {
        pendingTakeawayAfterCoachingDismiss = false; pendingMissedReviewAfterCoachingDismiss = false
        activeFeedbackBanner = nil; coachingResult = nil; activeStep = .challenge
        setProtocolDrawerExpanded(true); protocolDrawerFocusTrigger += 1
    }

    public func isChallengeItemSelected(_ itemID: String) -> Bool { selectedChallengeItemIDs.contains(itemID) }
    public func selectionOrderIndex(for itemID: String) -> Int? { selectedChallengeItemIDs.firstIndex(of: itemID) }

    public func selectChallengeItem(_ itemID: String) {
        guard let challenge = currentLesson?.challenge, isValidChallengeSelectableID(itemID, in: challenge) else { return }
        let previous = selectedChallengeItemIDs; markSegmentReached(.challenge)
        switch challengeSelectionMode {
        case .singleSelect: selectedChallengeItemIDs = selectedChallengeItemIDs == [itemID] ? [] : [itemID]
        case .multiSelect, .orderedSequence:
            if let existing = selectedChallengeItemIDs.firstIndex(of: itemID) { selectedChallengeItemIDs.remove(at: existing) }
            else { selectedChallengeItemIDs.append(itemID) }
        }
        if selectedChallengeItemIDs != previous { hasPassedChallenge = false; hasSubmittedChallenge = false; activeFeedbackBanner = nil }
    }

    public func assignInlineBlank(blankID: String, tokenID: String?) {
        guard let inlineBlank = currentLesson?.challenge.exercisePayload?.inlineBlank,
              inlineBlank.blanks.contains(where: { $0.id == blankID }) else { return }
        markSegmentReached(.challenge)
        if let tokenID {
            guard inlineBlank.tokenBank.contains(where: { $0.id == tokenID }) else { return }
            inlineBlankSelections[blankID] = tokenID
        } else { inlineBlankSelections.removeValue(forKey: blankID) }
        hasPassedChallenge = false; hasSubmittedChallenge = false; activeFeedbackBanner = nil
    }

    public func updateSimSlider(id: String, value: Double) {
        guard let rule = currentLesson?.challenge.exercisePayload?.paramSim?.sliders.first(where: { $0.id == id }) else { return }
        markSegmentReached(.challenge); simSliderValues[id] = min(max(value, rule.minValue), rule.maxValue)
        hasPassedChallenge = false; hasSubmittedChallenge = false; activeFeedbackBanner = nil
    }

    public func toggleSimGuard(id: String) {
        guard let toggles = currentLesson?.challenge.exercisePayload?.paramSim?.toggles,
              toggles.contains(where: { $0.id == id }) else { return }
        markSegmentReached(.challenge)
        if simEnabledToggles.contains(id) { simEnabledToggles.remove(id) } else { simEnabledToggles.insert(id) }
        hasPassedChallenge = false; hasSubmittedChallenge = false; activeFeedbackBanner = nil
    }

    public func resetChallengeSelection() {
        selectedChallengeItemIDs = []; inlineBlankSelections = [:]; hasSubmittedChallenge = false
        hasPassedChallenge = false; activeFeedbackBanner = nil
        initializeSimulatorDefaults(from: currentLesson?.challenge.exercisePayload?.paramSim)
    }

    public func retryChallenge() {
        selectedChallengeItemIDs = []; inlineBlankSelections = [:]; hasSubmittedChallenge = false
        hasPassedChallenge = false; activeFeedbackBanner = nil
        if let lesson = currentLesson { configureExerciseState(for: lesson, reshuffle: true) }
    }

    @discardableResult
    public func submitChallengeAttempt(bundledFlashcards: [FlashcardItem]? = nil) -> AttemptEvaluationResult? {
        guard let lesson = currentLesson else { return nil }
        markSegmentReached(.challenge); challengeAttemptCount += 1
        hasSubmittedChallenge = true; hasCompletedChallengeAttempt = true

        let result = evaluateCurrentChallenge(lesson.challenge)
        correctStreakCount = result.isPassed ? (correctStreakCount + 1) : 0
        recordAttempt(
            for: lesson, source: .lessonChallenge, isCorrect: result.isPassed,
            matchedCount: result.matchedCount, expectedCount: max(1, result.expectedCount),
            mistakeTag: result.isPassed ? nil : lesson.challenge.resolvedTemplate.rawValue
        )

        takeawayCard = lesson.vaultCard
        if result.isPassed {
            hasPassedChallenge = true; markSegmentReached(.vaultCard); removeMissedReviewItem(for: .challenge)
        } else {
            hasPassedChallenge = false
            if enqueuedMissedSources.insert(.challenge).inserted {
                let remCase = LessonMissedReviewBuilder.makeChallengeCase(
                    lesson: lesson, evaluation: result,
                    bundledFlashcards: bundledFlashcards ?? appState.flashcards,
                    avoidQuickCheckPrompt: enqueuedMissedSources.contains(.quickCheck)
                )
                missedReviewQueue.append(MissedReviewItem(id: remCase.id, source: .challenge, remediationCase: remCase))
            }
        }
        coachingResult = result
        activeFeedbackBanner = LessonCelebrationBannerFactory.makeChallengeBanner(
            lesson: lesson, result: result, streakCount: correctStreakCount,
            attemptCount: challengeAttemptCount, hasPendingMissedReview: hasPendingMissedReview,
            formattedCardNumber: currentFormattedCardNumber
        )
        return result
    }

    public func continueFromFeedbackBanner() {
        let step = activeStep; activeFeedbackBanner = nil; coachingResult = nil
        if step == .quickCheck { advanceStep() }
        else if step == .challenge {
            if let lesson = currentLesson { takeawayCard = lesson.vaultCard; markSegmentReached(.vaultCard) }
            if hasPendingMissedReview { beginMissedReviewQueueIfNeeded() } else { finishLessonIntoSummary() }
        }
    }
    public func handleSecondaryBannerAction() {
        if activeStep == .quickCheck { resetQuickCheck() } else if activeStep == .challenge { openProtocolDrawerFromCoaching() }
    }
    public func continueAfterCoaching() { continueFromFeedbackBanner() }
    public func prepareTakeawayFromCoaching() { continueFromFeedbackBanner() }
    public func retryChallengeFromCoaching() {
        pendingTakeawayAfterCoachingDismiss = false; pendingMissedReviewAfterCoachingDismiss = false; coachingResult = nil; retryChallenge()
    }
    public func handleCoachingSheetDismissed() {
        if pendingMissedReviewAfterCoachingDismiss { pendingMissedReviewAfterCoachingDismiss = false; beginMissedReviewQueueIfNeeded() }
        else if pendingTakeawayAfterCoachingDismiss { pendingTakeawayAfterCoachingDismiss = false; finishLessonIntoSummary() }
    }
    public func advanceFromChallengeStep() async {
        activeFeedbackBanner = nil
        if hasPendingMissedReview { beginMissedReviewQueueIfNeeded() } else { await completeLessonAndPresentTakeaway() }
    }
    public func beginMissedReviewQueueIfNeeded() {
        guard let next = missedReviewQueue.first else { finishLessonIntoSummary(); return }
        totalMissedReviewCount = max(totalMissedReviewCount, completedMissedReviewCount + missedReviewQueue.count)
        activeMissedReviewItem = next; activeRemediationCase = next.remediationCase; isShowingRemediationSheet = true
    }
    public func completeRemediationLoop(passedVerification: Bool) { resolveActiveMissedReview(passedVerification: passedVerification) }
    public func skipActiveMissedReview() { resolveActiveMissedReview(passedVerification: false) }
    public func handleRemediationSheetDismissed() {
        guard !isShowingRemediationSheet else { return }
        if !missedReviewQueue.isEmpty {
            for item in missedReviewQueue { enqueueFSRSWeaknessIfNeeded(for: item, passedVerification: false) }
            missedReviewQueue = []; activeMissedReviewItem = nil; activeRemediationCase = nil; pendingSummaryAfterRemediationDismiss = true
        }
        if pendingSummaryAfterRemediationDismiss { pendingSummaryAfterRemediationDismiss = false; finishLessonIntoSummary() }
    }
    public func persistLessonCompletionIfNeeded() async {
        guard let lesson = currentLesson else { return }
        let lessonID = lesson.id
        guard !persistedChapterIDs.contains(lessonID), !completingChapterIDs.contains(lessonID) else { return }
        completingChapterIDs.insert(lessonID); defer { completingChapterIDs.remove(lessonID) }
        await appState.completeLesson(lesson); persistedChapterIDs.insert(lessonID)
    }
    public func completeLessonAndPresentTakeaway() async {
        guard let lesson = currentLesson else { return }
        takeawayCard = lesson.vaultCard; markSegmentReached(.vaultCard); await persistLessonCompletionIfNeeded()
        if coachingResult != nil { pendingTakeawayAfterCoachingDismiss = true; coachingResult = nil } else { activeStep = .summary }
    }
    public func toggleCurrentCardFavorite() async { await appState.toggleFavorite(cardNumber: currentCardNumber) }
    public func nextChapter(in appState: AppStateStore) -> ChapterIndexEntry? {
        guard let world = appState.manifest?.worlds.first(where: { $0.id == chapter.pillar }),
              let index = world.chapters.firstIndex(where: { $0.id == chapter.id }),
              index + 1 < world.chapters.count else { return nil }
        return world.chapters[index + 1]
    }
    public func openNextChapterIfAvailable() {
        guard let next = nextChapter(in: appState), appState.isPillarUnlocked(next.pillar) else { return }
        isTakeawaySheetPresented = false; appState.selectPillar(next.pillar)
        let tab = appState.selectedTab; var path = appState.path(for: tab)
        if path.last == .microLesson(chapter) { path[path.count - 1] = .microLesson(next); appState.setPath(path, for: tab) }
        else { appState.push(.microLesson(next), on: tab) }
    }
    private func resolveActiveMissedReview(passedVerification: Bool) {
        if let active = activeMissedReviewItem ?? missedReviewQueue.first {
            enqueueFSRSWeaknessIfNeeded(for: active, passedVerification: passedVerification)
            missedReviewQueue.removeAll { $0.id == active.id }; completedMissedReviewCount += 1
        }
        if let next = missedReviewQueue.first { activeMissedReviewItem = next; activeRemediationCase = next.remediationCase }
        else { activeMissedReviewItem = nil; activeRemediationCase = nil; pendingSummaryAfterRemediationDismiss = true; isShowingRemediationSheet = false }
    }
    private func enqueueFSRSWeaknessIfNeeded(for item: MissedReviewItem, passedVerification: Bool) {
        guard resolvedMissedItemIDs.insert(item.id).inserted else { return }
        let remediationCase = item.remediationCase
        Task { await appState.enqueueMistakeRemediation(for: remediationCase, passedVerification: passedVerification) }
    }
    private func finishLessonIntoSummary() {
        guard let lesson = currentLesson else { return }
        takeawayCard = lesson.vaultCard; markSegmentReached(.vaultCard); activeStep = .summary
        Task { await persistLessonCompletionIfNeeded() }
    }
    private func removeMissedReviewItem(for source: MissedReviewSource) {
        missedReviewQueue.removeAll { $0.source == source }; enqueuedMissedSources.remove(source)
    }
    private func evaluateCurrentChallenge(_ challenge: LessonChallenge) -> AttemptEvaluationResult {
        switch challenge.resolvedTemplate {
        case .inlineCodeBlank where challenge.exercisePayload?.inlineBlank != nil:
            return PracticeAttemptEvaluator.evaluateInlineBlanks(challenge: challenge, selections: inlineBlankSelections)
        case .paramGuardSimulator where challenge.exercisePayload?.paramSim != nil:
            return PracticeAttemptEvaluator.evaluateParamSimulator(challenge: challenge, sliderValues: simSliderValues, enabledToggles: simEnabledToggles)
        case .debugLineHunt where challenge.exercisePayload?.debugHunt != nil:
            return PracticeAttemptEvaluator.evaluateDebugLines(challenge: challenge, selectedLineIDs: selectedChallengeItemIDs)
        default:
            return PracticeAttemptEvaluator.evaluate(challenge: challenge, selectedItemIDs: selectedChallengeItemIDs)
        }
    }
    private func configureExerciseState(for lesson: MicroLesson, reshuffle: Bool) {
        if reshuffle {
            let seed = LessonExerciseRandomizer.sessionSeed(lessonID: lesson.id, attemptCount: challengeAttemptCount)
            sessionSeed = seed; orderedChallengeItems = LessonExerciseRandomizer.seededShuffle(lesson.challenge.items, seed: seed)
            if let inlineBlank = lesson.challenge.exercisePayload?.inlineBlank {
                shuffledInlineTokens = LessonExerciseRandomizer.seededShuffle(inlineBlank.tokenBank, seed: seed &+ 17)
            } else { shuffledInlineTokens = [] }
        }
        initializeSimulatorDefaults(from: lesson.challenge.exercisePayload?.paramSim)
    }

    private func initializeSimulatorDefaults(from paramSim: ParamSimPayload?) {
        guard let paramSim else { simSliderValues = [:]; simEnabledToggles = []; return }
        simSliderValues = Dictionary(uniqueKeysWithValues: paramSim.sliders.map { ($0.id, $0.initialValue) })
        simEnabledToggles = Set(paramSim.toggles.filter(\.initialOn).map(\.id))
    }

    private func isValidChallengeSelectableID(_ itemID: String, in challenge: LessonChallenge) -> Bool {
        if challenge.resolvedTemplate == .debugLineHunt, let lines = challenge.exercisePayload?.debugHunt?.lines {
            return lines.contains(where: { $0.id == itemID })
        }
        return challenge.items.contains(where: { $0.id == itemID })
    }

    private func recordAttempt(
        for lesson: MicroLesson, source: LearningAttemptSource, isCorrect: Bool,
        matchedCount: Int, expectedCount: Int, mistakeTag: String?
    ) {
        let attempt = LearningAttemptRecord(
            id: "\(source.rawValue)-\(lesson.id)-\(UUID().uuidString)", timestamp: .now,
            pillar: lesson.pillar, chapterID: lesson.id,
            objectiveID: LearningObjectiveCatalogBuilder.objectiveID(forChapterID: lesson.id),
            source: source, isCorrect: isCorrect, matchedCount: matchedCount,
            expectedCount: expectedCount, mistakeTag: mistakeTag
        )
        Task { await appState.recordLearningAttempt(attempt) }
    }

    private func resetForNewChapter(_ newChapter: ChapterIndexEntry) {
        chapter = newChapter; activeStep = .concept; highestReachedSegment = .readHook
        selectedQuickCheckIndex = nil; quickCheckAttemptCount = 0; isProtocolDrawerExpanded = false
        sessionSeed = 0; orderedChallengeItems = []; shuffledInlineTokens = []
        selectedChallengeItemIDs = []; inlineBlankSelections = [:]; simSliderValues = [:]; simEnabledToggles = []
        hasSubmittedChallenge = false; hasCompletedChallengeAttempt = false; challengeAttemptCount = 0; hasPassedChallenge = false
        correctStreakCount = 0; activeFeedbackBanner = nil; coachingResult = nil
        missedReviewQueue = []; activeMissedReviewItem = nil; activeRemediationCase = nil
        completedMissedReviewCount = 0; totalMissedReviewCount = 0; isShowingRemediationSheet = false
        takeawayCard = nil; isTakeawaySheetPresented = false
        pendingTakeawayAfterCoachingDismiss = false; pendingMissedReviewAfterCoachingDismiss = false
        pendingSummaryAfterRemediationDismiss = false; enqueuedMissedSources = []; resolvedMissedItemIDs = []
    }
}
