import Foundation

/// Learner self-assessment ratings powering the FSRS anti-backlog review curve.
public enum FSRSReviewRating: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case again10m
    case good3d
    case easy14d

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .again10m: "重来（10分钟）"
        case .good3d: "记得（3天）"
        case .easy14d: "熟练（14天）"
        }
    }

    public var subtitle: String {
        switch self {
        case .again10m: "稍后重新巩固这张卡片"
        case .good3d: "按计划逐步拉长复习间隔"
        case .easy14d: "已熟练掌握，延长至长期复习"
        }
    }

    public var systemImage: String {
        switch self {
        case .again10m: "arrow.counterclockwise"
        case .good3d: "checkmark.circle"
        case .easy14d: "sparkles"
        }
    }
}

/// Persisted FSRS scheduling state for a single flashcard.
public struct FSRSCardState: Codable, Hashable, Sendable {
    public static let intervalLadderDays: [Int] = [1, 3, 7, 21, 60]
    public static let againDelaySeconds: TimeInterval = 600
    public static let secondsPerDay: TimeInterval = 86_400

    public let cardID: String
    public var stabilityDays: Double
    public var intervalDays: Int
    public var repetitions: Int
    public var lapses: Int
    public var dueAt: Date
    public var lastReviewedAt: Date
    public var needsLessonReview: Bool

    public init(
        cardID: String,
        stabilityDays: Double,
        intervalDays: Int,
        repetitions: Int,
        lapses: Int,
        dueAt: Date,
        lastReviewedAt: Date,
        needsLessonReview: Bool = false
    ) {
        self.cardID = cardID
        self.stabilityDays = stabilityDays.isFinite ? min(365.0, max(0.1, stabilityDays)) : 0.4
        self.intervalDays = max(0, intervalDays)
        self.repetitions = max(0, repetitions)
        self.lapses = max(0, lapses)
        self.dueAt = dueAt
        self.lastReviewedAt = lastReviewedAt
        self.needsLessonReview = needsLessonReview
    }

    public func isDue(at now: Date = .now) -> Bool { dueAt <= now }

    /// Computes the next deterministic FSRS state along the `1 -> 3 -> 7 -> 21 -> 60` day ladder.
    public static func evolved(
        cardID: String,
        current: FSRSCardState?,
        rating: FSRSReviewRating,
        now: Date = .now
    ) -> FSRSCardState {
        let ladder = Self.intervalLadderDays
        let maxInterval = ladder.last ?? 60

        switch rating {
        case .again10m:
            return FSRSCardState(
                cardID: cardID,
                stabilityDays: 0.4,
                intervalDays: 0,
                repetitions: 0,
                lapses: (current?.lapses ?? 0) + 1,
                dueAt: now.addingTimeInterval(Self.againDelaySeconds),
                lastReviewedAt: now,
                needsLessonReview: true
            )

        case .good3d:
            let nextInterval = current.map { prev in
                ladder.first(where: { $0 > prev.intervalDays }) ?? maxInterval
            } ?? 3
            let nextStability: Double
            if let prev = current, prev.intervalDays >= maxInterval {
                nextStability = min(120.0, max(Double(maxInterval), prev.stabilityDays + 10.0))
            } else {
                nextStability = Double(nextInterval)
            }
            return FSRSCardState(
                cardID: cardID,
                stabilityDays: nextStability,
                intervalDays: nextInterval,
                repetitions: (current?.repetitions ?? 0) + 1,
                lapses: current?.lapses ?? 0,
                dueAt: now.addingTimeInterval(TimeInterval(nextInterval) * Self.secondsPerDay),
                lastReviewedAt: now,
                needsLessonReview: false
            )

        case .easy14d:
            let nextInterval: Int
            let nextStability: Double
            if let prev = current {
                let accelerated: Int
                if let idx = ladder.firstIndex(where: { $0 > prev.intervalDays }) {
                    accelerated = ladder[min(ladder.count - 1, idx + 1)]
                } else {
                    accelerated = maxInterval
                }
                nextInterval = min(maxInterval, max(14, accelerated))
                nextStability = min(120.0, max(Double(nextInterval), prev.stabilityDays * 1.6))
            } else {
                nextInterval = 14
                nextStability = 14.0
            }
            return FSRSCardState(
                cardID: cardID,
                stabilityDays: nextStability,
                intervalDays: nextInterval,
                repetitions: (current?.repetitions ?? 0) + 1,
                lapses: current?.lapses ?? 0,
                dueAt: now.addingTimeInterval(TimeInterval(nextInterval) * Self.secondsPerDay),
                lastReviewedAt: now,
                needsLessonReview: false
            )
        }
    }
}

/// Daily anti-backlog ledger capping daily work to 5 flashcards + 1 fault drill.
public struct DailyReviewLedger: Codable, Hashable, Sendable {
    public static let maxDailyFlashcards = 5
    public static let maxDailyDrills = 1

    public let dayKey: String
    public var completedFlashcardIDs: Set<String>
    public var completedDrillCount: Int

    public init(
        dayKey: String,
        completedFlashcardIDs: Set<String> = [],
        completedDrillCount: Int = 0
    ) {
        self.dayKey = dayKey
        self.completedFlashcardIDs = completedFlashcardIDs
        self.completedDrillCount = max(0, completedDrillCount)
    }

    public var remainingFlashcardQuota: Int {
        max(0, Self.maxDailyFlashcards - completedFlashcardIDs.count)
    }

    public var remainingDrillQuota: Int {
        max(0, Self.maxDailyDrills - completedDrillCount)
    }

    public var isFlashcardQuotaComplete: Bool { remainingFlashcardQuota == 0 }
    public var isDailyGoalComplete: Bool { remainingFlashcardQuota == 0 && remainingDrillQuota == 0 }

    public static func active(from current: DailyReviewLedger?, dayKey: String) -> DailyReviewLedger {
        guard let current, current.dayKey == dayKey else {
            return DailyReviewLedger(dayKey: dayKey)
        }
        return current
    }
}

/// Result of evaluating automatic freeze-shield and weekend-snooze streak protection.
public struct FSRSShieldOutcome: Codable, Hashable, Sendable {
    public let preservedStreak: Bool
    public let consumedShields: Int
    public let remainingShields: Int
    public let updatedStreakDays: Int

    public init(
        preservedStreak: Bool,
        consumedShields: Int,
        remainingShields: Int,
        updatedStreakDays: Int
    ) {
        self.preservedStreak = preservedStreak
        self.consumedShields = max(0, consumedShields)
        self.remainingShields = max(0, remainingShields)
        self.updatedStreakDays = max(0, updatedStreakDays)
    }

    /// Evaluates streak continuity with automatic 1-shield gap recovery and optional weekend snooze.
    public static func evaluate(
        streakDays: Int,
        lastStudyDayKey: String?,
        freezeShields: Int,
        weekendSnoozeEnabled: Bool,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> FSRSShieldOutcome {
        let safeStreak = max(0, streakDays)
        let safeShields = min(StudyProgressSnapshot.maxFreezeShields, max(0, freezeShields))
        let todayStart = calendar.startOfDay(for: now)
        let todayKey = formatDayKey(for: todayStart, calendar: calendar)

        func outcome(_ preserved: Bool, _ consumed: Int, _ remaining: Int, _ streak: Int) -> FSRSShieldOutcome {
            FSRSShieldOutcome(preservedStreak: preserved, consumedShields: consumed, remainingShields: remaining, updatedStreakDays: streak)
        }

        guard let previousKey = lastStudyDayKey else { return outcome(true, 0, safeShields, max(1, safeStreak)) }
        if previousKey == todayKey || previousKey > todayKey { return outcome(true, 0, safeShields, max(1, safeStreak)) }
        guard let previousStart = parseDayKey(previousKey, calendar: calendar) else { return outcome(false, 0, safeShields, 1) }

        let dayGap = calendar.dateComponents([.day], from: previousStart, to: todayStart).day ?? 0
        if dayGap <= 0 { return outcome(true, 0, safeShields, max(1, safeStreak)) }
        if dayGap == 1 { return outcome(true, 0, safeShields, max(1, safeStreak) + 1) }
        if dayGap > 14 { return outcome(false, 0, safeShields, 1) }

        var unexcusedMissedDays = 0
        for offset in 1..<dayGap {
            if let missedDate = calendar.date(byAdding: .day, value: offset, to: previousStart),
               weekendSnoozeEnabled && calendar.isDateInWeekend(missedDate) {
                continue
            }
            unexcusedMissedDays += 1
        }

        if unexcusedMissedDays == 0 { return outcome(true, 0, safeShields, max(1, safeStreak) + 1) }
        if unexcusedMissedDays == 1, safeShields >= 1 { return outcome(true, 1, safeShields - 1, max(1, safeStreak) + 1) }
        return outcome(false, 0, safeShields, 1)
    }

    public static func formatDayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(zeroPad(parts.year ?? 1970, width: 4))-\(zeroPad(parts.month ?? 1, width: 2))-\(zeroPad(parts.day ?? 1, width: 2))"
    }

    private static func parseDayKey(_ key: String, calendar: Calendar) -> Date? {
        let parts = key.split(separator: "-")
        guard parts.count == 3, let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]) else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    private static func zeroPad(_ value: Int, width: Int) -> String {
        let raw = "\(max(0, value))"
        return raw.count < width ? String(repeating: "0", count: width - raw.count) + raw : raw
    }
}
