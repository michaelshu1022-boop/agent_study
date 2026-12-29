import Foundation

/// Pure-Foundation adaptive FSRS review scheduler implementing the `1 -> 3 -> 7 -> 21 -> 60` day
/// interval ladder, accuracy-modulated spacing, consecutive-miss prioritization, pace-scaled anti-backlog
/// daily capping, and automatic freeze-shield / weekend-snooze streak protection.
public struct FSRSSchedulerService: Sendable {
    public static let intervalLadderDays: [Int] = [1, 3, 7, 21, 60]

    public init() {}

    /// Evolves a single card's adaptive FSRS memory state deterministically with zero NaN or overflow risk.
    public func schedule(
        cardID: String,
        current: FSRSCardState?,
        rating: FSRSReviewRating,
        now: Date = .now
    ) -> FSRSCardState {
        FSRSCardState.evolved(
            cardID: cardID,
            current: current,
            rating: rating,
            now: now
        )
    }

    /// Convenience overload evolving an existing `FSRSCardState` directly using its `cardID`.
    public func schedule(
        current: FSRSCardState,
        rating: FSRSReviewRating,
        now: Date = .now
    ) -> FSRSCardState {
        schedule(cardID: current.cardID, current: current, rating: rating, now: now)
    }

    /// Computes the live interval label displayed on FSRS rating buttons so previews always match
    /// the actual next-review interval scheduled by `FSRSCardState.evolved(...)`.
    public static func previewIntervalLabel(
        cardID: String,
        current: FSRSCardState?,
        rating: FSRSReviewRating,
        now: Date = .now
    ) -> String {
        switch rating {
        case .again10m:
            return "10 分钟"
        case .good3d, .easy14d:
            let evolved = FSRSCardState.evolved(
                cardID: cardID,
                current: current,
                rating: rating,
                now: now
            )
            return "\(max(1, evolved.intervalDays)) 天"
        }
    }

    /// Computes a pace-scaled daily review cap that prevents overwhelm after long absences.
    /// - 5 min pace: gentle cap (`3` cards max)
    /// - 15 min pace: standard cap (`baseCap`, gently buffered by at most `+1` under heavy backlog)
    /// - 30 min pace: expanded cap (`baseCap + 3`, gently buffered up to `10` under heavy backlog)
    public static func adaptiveDailyCap(
        baseCap: Int,
        dailyPaceMinutes: Int,
        overdueCount: Int
    ) -> Int {
        let safeBase = max(1, baseCap)
        let safeOverdue = max(0, overdueCount)
        let heavyBacklog = safeOverdue >= 12

        if dailyPaceMinutes <= 5 {
            return max(2, min(safeBase, 3))
        }
        if dailyPaceMinutes <= 15 {
            let backlogBump = heavyBacklog ? 1 : 0
            return min(max(safeBase, safeBase + backlogBump), max(safeBase, 6))
        }
        let expandedBase = max(safeBase, min(10, safeBase + 3))
        let backlogBump = heavyBacklog ? 1 : 0
        return min(10, expandedBase + backlogBump)
    }

    /// Builds today's capped anti-backlog flashcard queue:
    /// high consecutive-miss & lapsed remediation (`bucket = 0`, `consecutiveMisses` desc -> `dueAt` asc)
    /// -> overdue scheduled (`bucket = 1`) -> unreviewed (`bucket = 2`) -> stable `id` tiebreaker.
    public func buildDailyQueue(
        cards: [FlashcardItem],
        states: [String: FSRSCardState],
        ledger: DailyReviewLedger?,
        now: Date = .now,
        calendar: Calendar = .current,
        dailyCapOverride: Int? = nil
    ) -> [FlashcardItem] {
        let todayKey = Self.dayKey(for: now, calendar: calendar)
        let activeLedger = (ledger?.dayKey == todayKey) ? ledger : nil
        let completedToday = activeLedger?.completedFlashcardIDs ?? []
        let effectiveCap = dailyCapOverride.map { max(1, $0) } ?? DailyReviewLedger.maxDailyFlashcards
        let remainingQuota = max(0, effectiveCap - completedToday.count)

        guard remainingQuota > 0, !cards.isEmpty else { return [] }

        var candidates: [QueueCandidate] = []
        candidates.reserveCapacity(cards.count)

        for card in cards {
            guard !completedToday.contains(card.id) else { continue }
            if let state = states[card.id] {
                guard state.dueAt <= now else { continue }
                let isRemediation = state.consecutiveMisses >= 2 || state.needsLessonReview || state.lapses > 0
                let bucket = isRemediation ? 0 : 1
                candidates.append(
                    QueueCandidate(
                        card: card,
                        bucket: bucket,
                        consecutiveMisses: state.consecutiveMisses,
                        dueAt: state.dueAt,
                        lapses: state.lapses
                    )
                )
            } else {
                candidates.append(
                    QueueCandidate(
                        card: card,
                        bucket: 2,
                        consecutiveMisses: 0,
                        dueAt: .distantFuture,
                        lapses: 0
                    )
                )
            }
        }

        candidates.sort(by: Self.isHigherPriority)
        return candidates.prefix(remainingQuota).map(\.card)
    }

    /// Counts how many bundled cards are currently due or awaiting their first review.
    public func dueCount(
        cards: [FlashcardItem],
        states: [String: FSRSCardState],
        now: Date = .now
    ) -> Int {
        cards.reduce(0) { total, card in
            if let state = states[card.id] {
                return total + (state.dueAt <= now ? 1 : 0)
            }
            return total + 1
        }
    }

    /// Evaluates streak continuity across same-day, consecutive-day, 1-day gap,
    /// weekend-snooze, and 0-shield multi-day reset scenarios.
    public func evaluateShieldProtection(
        streakDays: Int,
        lastStudyDayKey: String?,
        freezeShields: Int,
        weekendSnoozeEnabled: Bool,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> FSRSShieldOutcome {
        FSRSShieldOutcome.evaluate(
            streakDays: streakDays,
            lastStudyDayKey: lastStudyDayKey,
            freezeShields: freezeShields,
            weekendSnoozeEnabled: weekendSnoozeEnabled,
            now: now,
            calendar: calendar
        )
    }

    /// Formats a calendar-local `YYYY-MM-DD` day key without depending on `AppStateStore`.
    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = zeroPad(parts.year ?? 1970, width: 4)
        let month = zeroPad(parts.month ?? 1, width: 2)
        let day = zeroPad(parts.day ?? 1, width: 2)
        return "\(year)-\(month)-\(day)"
    }

    private struct QueueCandidate {
        let card: FlashcardItem
        let bucket: Int
        let consecutiveMisses: Int
        let dueAt: Date
        let lapses: Int
    }

    private static func isHigherPriority(_ lhs: QueueCandidate, _ rhs: QueueCandidate) -> Bool {
        if lhs.bucket != rhs.bucket {
            return lhs.bucket < rhs.bucket
        }
        if lhs.bucket == 0, lhs.consecutiveMisses != rhs.consecutiveMisses {
            return lhs.consecutiveMisses > rhs.consecutiveMisses
        }
        if lhs.dueAt != rhs.dueAt {
            return lhs.dueAt < rhs.dueAt
        }
        if lhs.lapses != rhs.lapses {
            return lhs.lapses > rhs.lapses
        }
        return lhs.card.id < rhs.card.id
    }

    private static func zeroPad(_ value: Int, width: Int) -> String {
        let raw = "\(max(0, value))"
        guard raw.count < width else { return raw }
        return String(repeating: "0", count: width - raw.count) + raw
    }
}
