import AppIntents
import SwiftUI
import WidgetKit

/// Timeline entry powering the 10-mood animated Duolingo-grade Panda Streak Home Screen widget.
public struct PandaStreakEntry: TimelineEntry, Sendable {
    public let date: Date
    public let snapshot: WidgetStudySnapshot
    public let mood: PandaStreakMood
    public let effectiveStreakDays: Int
    public let effectiveMissedDays: Int
    public let isPreviewMode: Bool
    public let animationPhase: Int
    public let midnightDeadline: Date

    public init(
        date: Date,
        snapshot: WidgetStudySnapshot,
        mood: PandaStreakMood,
        effectiveStreakDays: Int,
        effectiveMissedDays: Int,
        isPreviewMode: Bool,
        animationPhase: Int,
        midnightDeadline: Date
    ) {
        self.date = date
        self.snapshot = snapshot
        self.mood = mood
        self.effectiveStreakDays = max(0, effectiveStreakDays)
        self.effectiveMissedDays = max(0, effectiveMissedDays)
        self.isPreviewMode = isPreviewMode
        self.animationPhase = ((animationPhase % 4) + 4) % 4
        self.midnightDeadline = max(date.addingTimeInterval(60), midnightDeadline)
    }
}

/// Pure SwiftUI / WidgetKit timeline provider scheduling subtle 4-phase ambient shifts
/// alongside exact 18:00 urgency and 00:01 midnight auto-transitions.
public struct PandaStreakProvider: TimelineProvider {
    private static let phaseOffsetsMinutes: [Int] = [0, 30, 60, 90]

    public init() {}

    public func placeholder(in context: Context) -> PandaStreakEntry {
        let snapshot = SharedWidgetSnapshotStore.load()
        if snapshot.updatedAt == .distantPast && snapshot.previewMoodOverride == nil {
            return makeGallerySampleEntry(snapshot: snapshot, at: .now)
        }
        return makeEntry(snapshot: snapshot, at: .now, phase: 0)
    }

    public func getSnapshot(in context: Context, completion: @escaping (PandaStreakEntry) -> Void) {
        let snapshot = SharedWidgetSnapshotStore.load()
        if context.isPreview, snapshot.updatedAt == .distantPast, snapshot.previewMoodOverride == nil {
            completion(makeGallerySampleEntry(snapshot: snapshot, at: .now))
            return
        }
        completion(makeEntry(snapshot: snapshot, at: .now, phase: 0))
    }

    public func getTimeline(in context: Context, completion: @escaping (Timeline<PandaStreakEntry>) -> Void) {
        let now = Date.now
        let calendar = Calendar.current
        let snapshot = SharedWidgetSnapshotStore.load()
        let nextTransitionDate = PandaStreakMood.nextMoodTransitionDate(
            from: snapshot,
            after: now,
            calendar: calendar
        )

        var entries: [PandaStreakEntry] = []
        entries.reserveCapacity(6)

        for (phase, minutesOffset) in Self.phaseOffsetsMinutes.enumerated() {
            let phaseDate = calendar.date(byAdding: .minute, value: minutesOffset, to: now)
                ?? now.addingTimeInterval(Double(minutesOffset * 60))
            if phase > 0, nextTransitionDate > now, phaseDate >= nextTransitionDate {
                break
            }
            entries.append(
                makeEntry(
                    snapshot: snapshot,
                    at: phaseDate,
                    phase: phase,
                    calendar: calendar
                )
            )
        }

        if nextTransitionDate > now {
            entries.append(
                makeEntry(
                    snapshot: snapshot,
                    at: nextTransitionDate,
                    phase: 0,
                    calendar: calendar
                )
            )

            let followingTransition = PandaStreakMood.nextMoodTransitionDate(
                from: snapshot,
                after: nextTransitionDate,
                calendar: calendar
            )
            let maxHorizon = now.addingTimeInterval(24 * 3600)
            if followingTransition > nextTransitionDate, followingTransition <= maxHorizon {
                entries.append(
                    makeEntry(
                        snapshot: snapshot,
                        at: followingTransition,
                        phase: 0,
                        calendar: calendar
                    )
                )
            }
        }

        let reloadDate = nextTransitionDate > now
            ? nextTransitionDate
            : now.addingTimeInterval(3600)
        completion(Timeline(entries: entries, policy: .after(reloadDate)))
    }

    private func makeEntry(
        snapshot: WidgetStudySnapshot,
        at date: Date,
        phase: Int,
        calendar: Calendar = .current
    ) -> PandaStreakEntry {
        let isPreviewMode = snapshot.previewMoodOverride != nil
        let mood = PandaStreakMood.resolve(from: snapshot, at: date, calendar: calendar)
        let effectiveStreakDays = isPreviewMode ? mood.sampleStreakDays : snapshot.streakDays
        let effectiveMissedDays = isPreviewMode
            ? mood.sampleMissedDays
            : PandaStreakMood.missedDays(from: snapshot.lastStudyDayKey, at: date, calendar: calendar)

        return PandaStreakEntry(
            date: date,
            snapshot: snapshot,
            mood: mood,
            effectiveStreakDays: effectiveStreakDays,
            effectiveMissedDays: effectiveMissedDays,
            isPreviewMode: isPreviewMode,
            animationPhase: phase,
            midnightDeadline: computeMidnightDeadline(for: date, calendar: calendar)
        )
    }

    private func makeGallerySampleEntry(
        snapshot: WidgetStudySnapshot,
        at date: Date,
        calendar: Calendar = .current
    ) -> PandaStreakEntry {
        let sampleMood = PandaStreakMood.momentumFire
        return PandaStreakEntry(
            date: date,
            snapshot: snapshot,
            mood: sampleMood,
            effectiveStreakDays: sampleMood.sampleStreakDays,
            effectiveMissedDays: sampleMood.sampleMissedDays,
            isPreviewMode: false,
            animationPhase: 0,
            midnightDeadline: computeMidnightDeadline(for: date, calendar: calendar)
        )
    }

    private func computeMidnightDeadline(for date: Date, calendar: Calendar) -> Date {
        let startOfToday = calendar.startOfDay(for: date)
        let startOfTomorrow = calendar.date(byAdding: .day, value: 1, to: startOfToday)
            ?? date.addingTimeInterval(3600)
        return max(date.addingTimeInterval(60), startOfTomorrow)
    }
}

/// Full-bleed Duolingo-grade 10-mood Panda Streak widget for Small & Medium Home Screen slots.
public struct PandaStreakWidget: Widget {
    public let kind: String = "PandaStreakWidget"

    public init() {}

    public var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: PandaStreakProvider()) { entry in
            PandaStreakWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("熊猫连胜")
        .description("10 种动态熊猫连胜表情，实时陪伴你的每日 Agent 学习节奏。")
        .supportedFamilies([.systemSmall, .systemMedium])
        .contentMarginsDisabled()
    }
}
