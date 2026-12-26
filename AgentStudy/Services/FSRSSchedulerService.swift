import Foundation

/// Pure-Foundation FSRS review scheduler implementing the `1 -> 3 -> 7 -> 21 -> 60` day
/// interval ladder, daily anti-backlog (`5` cards + `1` drill) queue capping, and
/// automatic freeze-shield / weekend-snooze streak protection.
public struct FSRSSchedulerService: Sendable {
    public static let intervalLadderDays: [Int] = [1, 3, 7, 21, 60]

    public init() {}

    /// Evolves a single card's FSRS memory state deterministically with zero NaN or overflow risk.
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

    /// Builds today's capped anti-backlog flashcard queue:
    /// due & lapsed first -> most overdue -> unreviewed -> stable `id` tiebreaker.
    public func buildDailyQueue(
        cards: [FlashcardItem],
        states: [String: FSRSCardState],
        ledger: DailyReviewLedger?,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> [FlashcardItem] {
        let todayKey = Self.dayKey(for: now, calendar: calendar)
        let activeLedger = (ledger?.dayKey == todayKey) ? ledger : nil
        let completedToday = activeLedger?.completedFlashcardIDs ?? []
        let remainingQuota = activeLedger?.remainingFlashcardQuota ?? DailyReviewLedger.maxDailyFlashcards

        guard remainingQuota > 0, !cards.isEmpty else { return [] }

        var candidates: [QueueCandidate] = []
        candidates.reserveCapacity(cards.count)

        for card in cards {
            guard !completedToday.contains(card.id) else { continue }
            if let state = states[card.id] {
                guard state.dueAt <= now else { continue }
                let bucket = (state.needsLessonReview || state.lapses > 0) ? 0 : 1
                candidates.append(
                    QueueCandidate(
                        card: card,
                        bucket: bucket,
                        dueAt: state.dueAt,
                        lapses: state.lapses
                    )
                )
            } else {
                candidates.append(
                    QueueCandidate(
                        card: card,
                        bucket: 2,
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
        let dueAt: Date
        let lapses: Int
    }

    private static func isHigherPriority(_ lhs: QueueCandidate, _ rhs: QueueCandidate) -> Bool {
        if lhs.bucket != rhs.bucket {
            return lhs.bucket < rhs.bucket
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
