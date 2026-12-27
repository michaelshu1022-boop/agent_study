import Foundation

/// High-level semantic bucket for the 10-mood Panda Streak widget system.
public enum PandaStreakMoodCategory: String, Codable, Hashable, Sendable {
    case activeMilestone
    case urgencyAndShield
    case broken
    case inactive
}

/// Deterministic 10-mood Duolingo-grade Panda streak companion model shared across
/// both `AgentStudy` (main app) and `AgentStudyWidgetExtension` (pure Foundation).
public enum PandaStreakMood: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
    case day1Spark = "day1_spark"
    case momentumFire = "momentum_fire"
    case weekBlaze = "week_blaze"
    case legendaryCrown = "legendary_crown"
    case eveningHurry = "evening_hurry"
    case freezeShielded = "freeze_shielded"
    case streakBroken = "streak_broken"
    case missed2Days = "missed_2_days"
    case missed5Days = "missed_5_days"
    case missed7PlusGhost = "missed_7plus_ghost"

    public var id: String { rawValue }

    public var assetName: String {
        switch self {
        case .day1Spark: "panda_streak_day1_spark"
        case .momentumFire: "panda_streak_momentum_fire"
        case .weekBlaze: "panda_streak_week_blaze"
        case .legendaryCrown: "panda_streak_legendary_crown"
        case .eveningHurry: "panda_streak_evening_hurry"
        case .freezeShielded: "panda_streak_freeze_shielded"
        case .streakBroken: "panda_streak_broken"
        case .missed2Days: "panda_streak_missed_2_days"
        case .missed5Days: "panda_streak_missed_5_days"
        case .missed7PlusGhost: "panda_streak_missed_7plus_ghost"
        }
    }

    public var category: PandaStreakMoodCategory {
        switch self {
        case .day1Spark, .momentumFire, .weekBlaze, .legendaryCrown:
            .activeMilestone
        case .eveningHurry, .freezeShielded:
            .urgencyAndShield
        case .streakBroken:
            .broken
        case .missed2Days, .missed5Days, .missed7PlusGhost:
            .inactive
        }
    }

    public var displayName: String {
        switch self {
        case .day1Spark: "起步点火"
        case .momentumFire: "手感正热"
        case .weekBlaze: "周连胜高燃"
        case .legendaryCrown: "传奇连胜"
        case .eveningHurry: "晚间催学"
        case .freezeShielded: "护盾保级"
        case .streakBroken: "连胜中断"
        case .missed2Days: "2天未学"
        case .missed5Days: "5天未学"
        case .missed7PlusGhost: "失联变幽灵"
        }
    }

    public var shortBadgeLabel: String {
        switch self {
        case .day1Spark: "起步"
        case .momentumFire: "正热"
        case .weekBlaze: "高燃"
        case .legendaryCrown: "传奇"
        case .eveningHurry: "今晚冲刺"
        case .freezeShielded: "护盾中"
        case .streakBroken: "已中断"
        case .missed2Days: "想你了"
        case .missed5Days: "快回来"
        case .missed7PlusGhost: "已失联"
        }
    }

    public var defaultNudge: String {
        switch self {
        case .day1Spark: "起步点火！继续保持"
        case .momentumFire: "手感正热 · 势头拉满"
        case .weekBlaze: "周连胜高燃中！"
        case .legendaryCrown: "传奇连胜 · 大师气场"
        case .eveningHurry: "今晚还没学 · 快守住连胜！"
        case .freezeShielded: "护盾已保住连胜 · 快回来学"
        case .streakBroken: "连胜中断了 · 马上重燃"
        case .missed2Days: "2 天没见你了，来学 3 分钟？"
        case .missed5Days: "5 天没来了，终端都凉透了…"
        case .missed7PlusGhost: "失联这么久…再不来我就变幽灵啦"
        }
    }

    public var ctaTitle: String {
        switch self {
        case .day1Spark: "继续学习"
        case .momentumFire: "乘胜追击"
        case .weekBlaze: "保持高燃"
        case .legendaryCrown: "延续传奇"
        case .eveningHurry: "保住连胜"
        case .freezeShielded: "解冻续火"
        case .streakBroken: "马上重燃"
        case .missed2Days: "去学 3 分钟"
        case .missed5Days: "暖暖终端"
        case .missed7PlusGhost: "唤醒熊猫"
        }
    }

    public var symbolName: String {
        switch self {
        case .day1Spark: "flame.fill"
        case .momentumFire: "flame.fill"
        case .weekBlaze: "flame.circle.fill"
        case .legendaryCrown: "crown.fill"
        case .eveningHurry: "exclamationmark.triangle.fill"
        case .freezeShielded: "snowflake"
        case .streakBroken: "flame.slash.fill"
        case .missed2Days: "moon.stars.fill"
        case .missed5Days: "drop.fill"
        case .missed7PlusGhost: "sparkles"
        }
    }

    public var isUrgent: Bool {
        self == .eveningHurry || self == .freezeShielded || self == .streakBroken
    }

    public var isInactive: Bool { category == .inactive }

    public var sampleStreakDays: Int {
        switch self {
        case .day1Spark: 1
        case .momentumFire: 5
        case .weekBlaze: 14
        case .legendaryCrown: 42
        case .eveningHurry: 12
        case .freezeShielded: 9
        case .streakBroken, .missed2Days, .missed5Days, .missed7PlusGhost: 0
        }
    }

    public var sampleMissedDays: Int {
        switch self {
        case .day1Spark, .momentumFire, .weekBlaze, .legendaryCrown: 0
        case .eveningHurry, .freezeShielded: 1
        case .streakBroken: 2
        case .missed2Days: 3
        case .missed5Days: 5
        case .missed7PlusGhost: 9
        }
    }

    public var nextMood: PandaStreakMood {
        let cases = Self.allCases
        guard let index = cases.firstIndex(of: self) else { return .day1Spark }
        return cases[(index + 1) % cases.count]
    }

    // MARK: - Day-Key Helpers (Zero FSRSModels Dependency)

    public static func dayKey(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(zeroPad(parts.year ?? 1970, width: 4))-\(zeroPad(parts.month ?? 1, width: 2))-\(zeroPad(parts.day ?? 1, width: 2))"
    }

    public static func parseDayKey(_ key: String?, calendar: Calendar = .current) -> Date? {
        guard let key else { return nil }
        let parts = key.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "-")
        guard parts.count == 3,
              let year = Int(parts[0]), let month = Int(parts[1]), let day = Int(parts[2]),
              (1...12).contains(month), (1...31).contains(day) else { return nil }
        return calendar.date(from: DateComponents(year: year, month: month, day: day))
    }

    public static func missedDays(from lastStudyDayKey: String?, at now: Date = .now, calendar: Calendar = .current) -> Int {
        guard let lastStart = parseDayKey(lastStudyDayKey, calendar: calendar) else { return 0 }
        let todayStart = calendar.startOfDay(for: now)
        return max(0, calendar.dateComponents([.day], from: lastStart, to: todayStart).day ?? 0)
    }

    // MARK: - Deterministic Mood & Timeline Resolution

    public static func resolve(
        from snapshot: WidgetStudySnapshot,
        at now: Date = .now,
        calendar: Calendar = .current
    ) -> PandaStreakMood {
        if let override = snapshot.previewMoodOverride { return override }

        let streak = max(0, snapshot.streakDays)
        let shields = max(0, snapshot.freezeShields)
        let previousStreak = max(0, snapshot.previousStreakBeforeBreak)
        let todayStart = calendar.startOfDay(for: now)
        let yesterdayKey = calendar.date(byAdding: .day, value: -1, to: todayStart)
            .map { dayKey(for: $0, calendar: calendar) }

        guard let lastStudyDayKey = snapshot.lastStudyDayKey,
              let lastStudyStart = parseDayKey(lastStudyDayKey, calendar: calendar) else {
            return (streak == 0 && previousStreak > 0) ? .streakBroken : activeMilestoneMood(for: streak)
        }

        let dayGap = max(0, calendar.dateComponents([.day], from: lastStudyStart, to: todayStart).day ?? 0)
        let hour = calendar.component(.hour, from: now)

        if let consumedKey = snapshot.lastShieldConsumedDayKey, let yesterdayKey,
           consumedKey == yesterdayKey, dayGap <= 2 {
            return .freezeShielded
        }
        if dayGap == 0 {
            return (streak == 0 && previousStreak > 0) ? .streakBroken : activeMilestoneMood(for: streak)
        }
        if dayGap == 1 {
            return hour >= 18 ? .eveningHurry : activeMilestoneMood(for: streak)
        }
        if snapshot.weekendShieldSnooze && dayGap >= 2 && streak > 0,
           allIntermediateDaysAreWeekend(from: lastStudyStart, dayGap: dayGap, calendar: calendar) {
            return .freezeShielded
        }
        if dayGap == 2 {
            if shields >= 1 && streak > 0 { return .freezeShielded }
            return (streak > 0 || previousStreak > 0) ? .streakBroken : .missed2Days
        }
        if dayGap <= 4 { return .missed2Days }
        if dayGap <= 6 { return .missed5Days }
        return .missed7PlusGhost
    }

    public static func nextMoodTransitionDate(
        from snapshot: WidgetStudySnapshot,
        after now: Date = .now,
        calendar: Calendar = .current
    ) -> Date {
        let todayStart = calendar.startOfDay(for: now)
        let tomorrowRefresh = calendar.date(byAdding: .day, value: 1, to: todayStart)
            .flatMap { calendar.date(byAdding: .second, value: 60, to: $0) }
            ?? now.addingTimeInterval(3_600)

        guard snapshot.previewMoodOverride == nil, let lastStudyDayKey = snapshot.lastStudyDayKey else {
            return tomorrowRefresh
        }
        let dayGap = missedDays(from: lastStudyDayKey, at: now, calendar: calendar)
        let hour = calendar.component(.hour, from: now)
        if dayGap == 1 && hour < 18,
           let sixPM = calendar.date(bySettingHour: 18, minute: 0, second: 0, of: now), sixPM > now {
            return sixPM
        }
        return tomorrowRefresh
    }

    // MARK: - Formatted Display Copy

    public func formattedCounterText(streakDays: Int, missedDays: Int, previousStreak: Int) -> String {
        let safeStreak = max(0, streakDays)
        switch self {
        case .day1Spark, .momentumFire, .weekBlaze, .legendaryCrown, .eveningHurry, .freezeShielded:
            return "\(safeStreak)"
        case .streakBroken:
            return "0"
        case .missed2Days:
            return "\(max(2, missedDays))天未学"
        case .missed5Days:
            return "\(max(5, missedDays))天未学"
        case .missed7PlusGhost:
            return "\(max(7, missedDays))天失联"
        }
    }

    public func resolvedHeadline(streakDays: Int, missedDays: Int, previousStreak: Int) -> String {
        switch self {
        case .missed2Days:
            return "\(max(2, missedDays)) 天没见你了，来学 3 分钟？"
        case .missed5Days:
            return "\(max(5, missedDays)) 天没来了，终端都凉透了…"
        case .missed7PlusGhost:
            return "失联 \(max(7, missedDays)) 天…再不来我就变幽灵啦"
        case .day1Spark, .momentumFire, .weekBlaze, .legendaryCrown, .eveningHurry, .freezeShielded, .streakBroken:
            return defaultNudge
        }
    }

    public func resolvedSubtitle(streakDays: Int, missedDays: Int, previousStreak: Int) -> String? {
        let safeStreak = max(0, streakDays)
        let lostStreak = max(max(0, previousStreak), safeStreak)
        switch self {
        case .day1Spark:
            return safeStreak == 0 ? "完成今天第 1 节，点亮连胜火花" : "今日已点火，保持手感"
        case .momentumFire:
            return "连续打卡中，距离周连胜还差 \(max(1, 7 - safeStreak)) 天"
        case .weekBlaze:
            return "已连续高燃 \(max(7, safeStreak)) 天，状态在线"
        case .legendaryCrown:
            return "已达成 \(max(30, safeStreak)) 天传奇连胜"
        case .eveningHurry:
            return safeStreak > 0 ? "今晚完成 1 节，守住 \(safeStreak) 天连胜" : "今晚花 3 分钟点亮第 1 天连胜"
        case .freezeShielded:
            return "冰盾已为你守住连胜，回来续火"
        case .streakBroken:
            return lostStreak > 0 ? "原 \(lostStreak) 天连胜，马上重燃" : "现在学 1 节，重新点燃火花"
        case .missed2Days:
            return "来学 3 分钟，找回手感吧"
        case .missed5Days:
            return "终端都凉透了，快来暖暖我"
        case .missed7PlusGhost:
            return "熊猫要透明了，快来救救我"
        }
    }

    /// Compact top-left counter for Small Home Screen widgets (`7`, `30`, `12`, `0`, `2天`, `7天`).
    public func smallCounterText(streakDays: Int, missedDays: Int) -> String {
        let safeStreak = max(0, streakDays)
        switch self {
        case .day1Spark, .momentumFire, .weekBlaze, .legendaryCrown, .eveningHurry, .freezeShielded:
            return "\(safeStreak)"
        case .streakBroken:
            return "0"
        case .missed2Days:
            return "\(max(2, missedDays))天"
        case .missed5Days:
            return "\(max(5, missedDays))天"
        case .missed7PlusGhost:
            return "\(max(7, missedDays))天"
        }
    }

    /// Crisp 1-line bottom status caption for Small Home Screen widgets.
    public var smallBottomCaption: String {
        switch self {
        case .day1Spark: "起步点火"
        case .momentumFire: "手感正热"
        case .weekBlaze: "超燃连胜"
        case .legendaryCrown: "传奇连胜"
        case .eveningHurry: "今晚冲刺"
        case .freezeShielded: "护盾已守护"
        case .streakBroken: "连胜中断 · 重燃"
        case .missed2Days: "有点想你了"
        case .missed5Days: "终端快凉了"
        case .missed7PlusGhost: "要变透明了"
        }
    }

    /// Bold left-column hero headline for Medium Home Screen widgets (`1 天`, `7 天`, `7 天没见`).
    public func mediumHeroHeadline(streakDays: Int, missedDays: Int) -> String {
        let safeStreak = max(0, streakDays)
        switch self {
        case .day1Spark:
            return safeStreak == 0 ? "今日起步" : "\(safeStreak) 天"
        case .momentumFire, .weekBlaze, .legendaryCrown, .freezeShielded:
            return "\(max(1, safeStreak)) 天"
        case .eveningHurry:
            return safeStreak > 0 ? "\(safeStreak) 天" : "今晚冲刺"
        case .streakBroken:
            return "连胜中断"
        case .missed2Days:
            return "\(max(2, missedDays)) 天没见"
        case .missed5Days:
            return "\(max(5, missedDays)) 天没见"
        case .missed7PlusGhost:
            return "\(max(7, missedDays)) 天没见"
        }
    }

    /// Whether the Medium widget's hero headline pairs with an inline badge icon beside the text.
    public var showsMediumHeroBadge: Bool {
        switch self {
        case .day1Spark, .momentumFire, .weekBlaze, .legendaryCrown, .eveningHurry, .freezeShielded:
            true
        case .streakBroken, .missed2Days, .missed5Days, .missed7PlusGhost:
            false
        }
    }

    /// Single concise, warm human subtitle for Medium Home Screen widgets.
    public func mediumWarmSubtitle(streakDays: Int, missedDays: Int, previousStreak: Int) -> String {
        let safeStreak = max(0, streakDays)
        let lostStreak = max(max(0, previousStreak), safeStreak)
        switch self {
        case .day1Spark:
            return safeStreak == 0 ? "学 1 节微课，点亮今日火花" : "今日已点火，保持手感"
        case .momentumFire:
            return "手感正热，势头拉满"
        case .weekBlaze:
            return "超燃周连胜，状态在线"
        case .legendaryCrown:
            return "传奇大师气场，继续领跑"
        case .eveningHurry:
            return "今晚还没学，快守住连胜"
        case .freezeShielded:
            return "护盾已为你保住连胜"
        case .streakBroken:
            return lostStreak > 0 ? "原 \(lostStreak) 天连胜，点此重燃" : "现在开始，重新点燃连胜"
        case .missed2Days:
            return "来学 3 分钟，找回手感吧"
        case .missed5Days:
            return "终端都凉透了，快来暖暖我"
        case .missed7PlusGhost:
            return "熊猫要透明了，快来救救我"
        }
    }

    // MARK: - Private Helpers

    private static func activeMilestoneMood(for streakDays: Int) -> PandaStreakMood {
        if streakDays >= 30 { return .legendaryCrown }
        if streakDays >= 7 { return .weekBlaze }
        if streakDays >= 3 { return .momentumFire }
        return .day1Spark
    }

    private static func allIntermediateDaysAreWeekend(
        from lastStudyStart: Date,
        dayGap: Int,
        calendar: Calendar
    ) -> Bool {
        guard dayGap >= 2 else { return false }
        for offset in 1..<min(dayGap, 14) {
            guard let missedDate = calendar.date(byAdding: .day, value: offset, to: lastStudyStart),
                  calendar.isDateInWeekend(missedDate) else { return false }
        }
        return true
    }

    private static func zeroPad(_ value: Int, width: Int) -> String {
        let raw = "\(max(0, value))"
        return raw.count < width ? String(repeating: "0", count: width - raw.count) + raw : raw
    }
}
