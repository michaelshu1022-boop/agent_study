import Foundation
import Observation

/// Main-actor session state engine for the Duolingo-style 4-step micro-lesson flow.
/// Coordinates async lesson loading, 4-step focused progression (`核心原理` → `快速自测` →
/// `动手练习` → `要点总结`), quick check, collapsible protocol example disclosure, 3-mode
/// challenge selection, deterministic evaluation via `PracticeAttemptEvaluator`, and
/// collision-free coaching feedback transitions.
@MainActor
@Observable
public final class MicroLessonSessionStore {
    public enum LoadState: Equatable, Sendable {
        case loading
        case loaded(MicroLesson)
        case failed(String)

        public var lesson: MicroLesson? {
            if case .loaded(let lesson) = self { return lesson }
            return nil
        }
    }

    public enum LessonStep: Int, CaseIterable, Comparable, Hashable, Identifiable, Sendable {
        case concept = 1, quickCheck = 2, challenge = 3, summary = 4

        public var id: Int { rawValue }
        public static func < (lhs: LessonStep, rhs: LessonStep) -> Bool { lhs.rawValue < rhs.rawValue }
        public var title: String {
            switch self {
            case .concept: "核心原理"
            case .quickCheck: "快速自测"
            case .challenge: "动手练习"
            case .summary: "要点总结"
            }
        }
    }

    public enum LessonSegment: Int, CaseIterable, Comparable, Hashable, Identifiable, Sendable {
        case readHook = 1, inspectConcept = 2, quickCheck = 3, protocolDrawer = 4, challenge = 5, vaultCard = 6

        public var id: Int { rawValue }
        public static func < (lhs: LessonSegment, rhs: LessonSegment) -> Bool { lhs.rawValue < rhs.rawValue }
        public var shortTitle: String {
            switch self {
            case .readHook: "问题导入"
            case .inspectConcept: "核心原理"
            case .quickCheck: "快速自测"
            case .protocolDrawer: "协议示例"
            case .challenge: "动手练习"
            case .vaultCard: "要点总结"
            }
        }
    }

    public enum ChallengeSelectionMode: Hashable, Sendable {
        case singleSelect, multiSelect(expectedCount: Int), orderedSequence(expectedCount: Int)

        public var ruleHeadline: String {
            switch self {
            case .singleSelect: "单选 · 选出 1 项"
            case .multiSelect(let n): "多选 · 选出 \(n) 项（顺序不限）"
            case .orderedSequence(let n): "按序点选 · 依次选出 \(n) 步"
            }
        }

        public var ruleSymbolName: String {
            switch self {
            case .singleSelect: "largecircle.fill.circle"
            case .multiSelect: "checklist"
            case .orderedSequence: "list.number"
            }
        }

        public var expectedCount: Int {
            switch self {
            case .singleSelect: 1
            case .multiSelect(let n), .orderedSequence(let n): n
            }
        }

        public var emptySubmitPrompt: String {
            switch self {
            case .singleSelect: "请选择 1 项"
            case .multiSelect(let n): "请选择 \(n) 项"
            case .orderedSequence(let n): "请依次选择 \(n) 步"
            }
        }

        public func counterLabel(selectedCount: Int) -> String {
            switch self {
            case .singleSelect: "已选 \(selectedCount)/1"
            case .multiSelect(let n): "已选 \(selectedCount)/\(n)"
            case .orderedSequence(let n): "已排 \(selectedCount)/\(n)"
            }
        }

        public func submitButtonTitle(for archetype: ChallengeArchetype) -> String { "检查答案" }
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

    public private(set) var selectedChallengeItemIDs: [String] = []
    public private(set) var challengeAttemptCount: Int = 0
    public private(set) var hasPassedChallenge: Bool = false

    public var coachingResult: AttemptEvaluationResult?
    public private(set) var activeRemediationCase: MistakeRemediationCase?
    public var isShowingRemediationSheet: Bool = false
    public private(set) var takeawayCard: VaultCardPayload?
    public var isTakeawaySheetPresented: Bool = false
    public private(set) var persistedChapterIDs: Set<String> = []
    public private(set) var completingChapterIDs: Set<String> = []
    @ObservationIgnored private var pendingTakeawayAfterCoachingDismiss: Bool = false
    @ObservationIgnored private var completedRemediationCaseID: String?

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
    public var canSubmitChallenge: Bool { currentLesson != nil && !selectedChallengeItemIDs.isEmpty }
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

    public var challengeSelectionMode: ChallengeSelectionMode {
        guard let challenge = currentLesson?.challenge else { return .singleSelect }
        if challenge.requiresExactOrder {
            return .orderedSequence(expectedCount: max(1, challenge.correctItemIDs.count))
        }
        return challenge.correctItemIDs.count <= 1
            ? .singleSelect
            : .multiSelect(expectedCount: challenge.correctItemIDs.count)
    }

    public var currentFormattedCardNumber: String {
        if let lesson = currentLesson { return lesson.vaultCard.formattedNumber }
        return currentCardNumber < 10 ? "#0\(currentCardNumber)" : "#\(currentCardNumber)"
    }

    public func load(for targetChapter: ChapterIndexEntry? = nil, forceReload: Bool = false) async {
        let resolved = targetChapter ?? chapter
        if resolved.id != chapter.id {
            resetForNewChapter(resolved)
        } else if !forceReload, case .loaded(let loaded) = loadState, loaded.id == chapter.id {
            return
        }

        loadGeneration += 1
        let generation = loadGeneration
        loadState = .loading

        do {
            let lesson = try await appState.loadLesson(for: chapter)
            guard !Task.isCancelled, generation == loadGeneration else { return }
            loadState = .loaded(lesson)
            takeawayCard = lesson.vaultCard
            appState.selectPillar(lesson.pillar)
        } catch is CancellationError {
            return
        } catch {
            guard !Task.isCancelled, generation == loadGeneration else { return }
            let message = (error as? LocalizedError)?.errorDescription ?? "加载本课内容失败，请点击重试。"
            loadState = .failed(message)
        }
    }

    public func retryLoad() async { await load(for: chapter, forceReload: true) }

    public func goToStep(_ step: LessonStep) {
        activeStep = step
        switch step {
        case .concept: markSegmentReached(.readHook)
        case .quickCheck: markSegmentReached(.inspectConcept)
        case .challenge: markSegmentReached(.challenge)
        case .summary: markSegmentReached(.vaultCard)
        }
    }

    public func advanceStep() {
        if let next = LessonStep(rawValue: activeStep.rawValue + 1) {
            goToStep(next)
        }
    }

    public func goToPreviousStep() {
        if let previous = LessonStep(rawValue: activeStep.rawValue - 1) {
            activeStep = previous
        }
    }

    public func markSegmentReached(_ segment: LessonSegment) {
        guard segment > highestReachedSegment else { return }
        highestReachedSegment = segment
    }

    public func markConceptInspected() { markSegmentReached(.inspectConcept) }

    public func selectQuickCheckOption(_ index: Int) {
        guard let lesson = currentLesson, lesson.quickCheck.options.indices.contains(index) else { return }
        selectedQuickCheckIndex = index
        quickCheckAttemptCount += 1
        markSegmentReached(.inspectConcept)
        let isCorrect = index == lesson.quickCheck.correctIndex
        if isCorrect { markSegmentReached(.quickCheck) }
        recordAttempt(
            for: lesson, source: .quickCheck, isCorrect: isCorrect,
            matchedCount: isCorrect ? 1 : 0, expectedCount: 1,
            mistakeTag: isCorrect ? nil : "quick-check"
        )
    }

    public func resetQuickCheck() { selectedQuickCheckIndex = nil }

    public func setProtocolDrawerExpanded(_ expanded: Bool) {
        if isProtocolDrawerExpanded != expanded { isProtocolDrawerExpanded = expanded }
        if expanded { markSegmentReached(.protocolDrawer) }
    }

    public func toggleProtocolDrawer() { setProtocolDrawerExpanded(!isProtocolDrawerExpanded) }

    public func openProtocolDrawerFromCoaching() {
        pendingTakeawayAfterCoachingDismiss = false
        coachingResult = nil
        activeStep = .challenge
        setProtocolDrawerExpanded(true)
        protocolDrawerFocusTrigger += 1
    }

    public func isChallengeItemSelected(_ itemID: String) -> Bool { selectedChallengeItemIDs.contains(itemID) }
    public func selectionOrderIndex(for itemID: String) -> Int? { selectedChallengeItemIDs.firstIndex(of: itemID) }

    public func selectChallengeItem(_ itemID: String) {
        guard let challenge = currentLesson?.challenge,
              challenge.items.contains(where: { $0.id == itemID }) else { return }
        let previousSelection = selectedChallengeItemIDs
        markSegmentReached(.challenge)

        switch challengeSelectionMode {
        case .singleSelect:
            selectedChallengeItemIDs = selectedChallengeItemIDs == [itemID] ? [] : [itemID]
        case .multiSelect:
            if selectedChallengeItemIDs.contains(itemID) {
                selectedChallengeItemIDs.removeAll { $0 == itemID }
            } else {
                selectedChallengeItemIDs.append(itemID)
            }
        case .orderedSequence:
            if let existing = selectedChallengeItemIDs.firstIndex(of: itemID) {
                selectedChallengeItemIDs.remove(at: existing)
            } else {
                selectedChallengeItemIDs.append(itemID)
            }
        }
        if selectedChallengeItemIDs != previousSelection { hasPassedChallenge = false }
    }

    public func removeChallengeItem(_ itemID: String) {
        let previousSelection = selectedChallengeItemIDs
        selectedChallengeItemIDs.removeAll { $0 == itemID }
        if selectedChallengeItemIDs != previousSelection { hasPassedChallenge = false }
    }

    public func resetChallengeSelection() {
        guard !selectedChallengeItemIDs.isEmpty || hasPassedChallenge else { return }
        selectedChallengeItemIDs = []
        hasPassedChallenge = false
    }

    @discardableResult
    public func submitChallengeAttempt(bundledFlashcards: [FlashcardItem]? = nil) -> AttemptEvaluationResult? {
        guard let lesson = currentLesson else { return nil }
        markSegmentReached(.challenge)
        challengeAttemptCount += 1

        let result = PracticeAttemptEvaluator.evaluate(challenge: lesson.challenge, selectedItemIDs: selectedChallengeItemIDs)
        recordAttempt(
            for: lesson, source: .lessonChallenge, isCorrect: result.isPassed,
            matchedCount: result.matchedCount, expectedCount: max(1, result.expectedCount),
            mistakeTag: result.isPassed ? nil : lesson.challenge.archetype.rawValue
        )

        if result.isPassed {
            hasPassedChallenge = true
            takeawayCard = lesson.vaultCard
            markSegmentReached(.vaultCard)
            activeRemediationCase = nil
            completedRemediationCaseID = nil
            isShowingRemediationSheet = false
            coachingResult = result
        } else {
            coachingResult = nil
            completedRemediationCaseID = nil
            activeRemediationCase = MistakeRemediationEngine.buildCase(
                lesson: lesson, evaluation: result, bundledFlashcards: bundledFlashcards ?? appState.flashcards
            )
            isShowingRemediationSheet = true
        }
        return result
    }

    public func completeRemediationLoop(passedVerification: Bool) {
        isShowingRemediationSheet = false
        resetChallengeSelection()
        guard let remediationCase = activeRemediationCase,
              completedRemediationCaseID != remediationCase.id else { return }
        completedRemediationCaseID = remediationCase.id
        Task { await appState.enqueueMistakeRemediation(for: remediationCase, passedVerification: passedVerification) }
    }

    public func handleRemediationSheetDismissed() {
        if !isShowingRemediationSheet {
            activeRemediationCase = nil
            completedRemediationCaseID = nil
        }
    }

    public func retryChallengeFromCoaching() {
        pendingTakeawayAfterCoachingDismiss = false
        coachingResult = nil
        resetChallengeSelection()
    }

    /// Synchronously arms the post-dismiss Step 4 summary handoff before `CoachingFeedbackSheetView`
    /// completes its dismiss transition, preventing modal sheet collision races on iOS 17–26.
    public func prepareTakeawayFromCoaching() {
        guard let lesson = currentLesson else { return }
        takeawayCard = lesson.vaultCard
        markSegmentReached(.vaultCard)
        pendingTakeawayAfterCoachingDismiss = true
        coachingResult = nil
    }

    public func persistLessonCompletionIfNeeded() async {
        guard let lesson = currentLesson else { return }
        let lessonID = lesson.id
        guard !persistedChapterIDs.contains(lessonID), !completingChapterIDs.contains(lessonID) else { return }
        completingChapterIDs.insert(lessonID)
        defer { completingChapterIDs.remove(lessonID) }
        await appState.completeLesson(lesson)
        persistedChapterIDs.insert(lessonID)
    }

    public func completeLessonAndPresentTakeaway() async {
        guard let lesson = currentLesson else { return }
        takeawayCard = lesson.vaultCard
        markSegmentReached(.vaultCard)
        await persistLessonCompletionIfNeeded()
        if coachingResult != nil {
            pendingTakeawayAfterCoachingDismiss = true
            coachingResult = nil
        } else {
            activeStep = .summary
        }
    }

    public func handleCoachingSheetDismissed() {
        guard pendingTakeawayAfterCoachingDismiss else { return }
        pendingTakeawayAfterCoachingDismiss = false
        activeStep = .summary
    }

    public func toggleCurrentCardFavorite() async {
        await appState.toggleFavorite(cardNumber: currentCardNumber)
    }

    public func nextChapter(in appState: AppStateStore) -> ChapterIndexEntry? {
        guard let world = appState.manifest?.worlds.first(where: { $0.id == chapter.pillar }),
              let index = world.chapters.firstIndex(where: { $0.id == chapter.id }),
              index + 1 < world.chapters.count else { return nil }
        return world.chapters[index + 1]
    }

    public func openNextChapterIfAvailable() {
        guard let next = nextChapter(in: appState), appState.isPillarUnlocked(next.pillar) else { return }
        isTakeawaySheetPresented = false
        appState.selectPillar(next.pillar)
        let tab = appState.selectedTab
        var path = appState.path(for: tab)
        if path.last == .microLesson(chapter) {
            path[path.count - 1] = .microLesson(next)
            appState.setPath(path, for: tab)
        } else {
            appState.push(.microLesson(next), on: tab)
        }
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
        chapter = newChapter
        activeStep = .concept
        highestReachedSegment = .readHook
        selectedQuickCheckIndex = nil
        quickCheckAttemptCount = 0
        isProtocolDrawerExpanded = false
        selectedChallengeItemIDs = []
        challengeAttemptCount = 0
        hasPassedChallenge = false
        coachingResult = nil
        activeRemediationCase = nil
        completedRemediationCaseID = nil
        isShowingRemediationSheet = false
        takeawayCard = nil
        isTakeawaySheetPresented = false
        pendingTakeawayAfterCoachingDismiss = false
    }
}
