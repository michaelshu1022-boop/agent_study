import Foundation

/// Lightweight App Group snapshot shared between `AgentStudy` and `AgentStudyWidget`
/// (`<= 16 KB` budget, pure Foundation `Codable & Sendable` value types).
public struct WidgetStudySnapshot: Codable, Hashable, Sendable {
    public static let appGroupIdentifier = "group.com.michaelshu.agentstudy"
    public static let snapshotFileName = "widget-study-snapshot.json"

    public let updatedAt: Date
    public let activePillar: PillarID
    public let streakDays: Int
    public let freezeShields: Int
    public let completedChapters: Int
    public let totalChapters: Int
    public let dueReviewCount: Int
    public let activeFlashcardIndex: Int
    public let isFlashcardFlipped: Bool
    public let nextChapterCode: String
    public let nextChapterTitle: String
    public let totalFlashcards: Int
    public let studioPreference: StudioPreference
    public let lastStudyDayKey: String?
    public let lastShieldConsumedDayKey: String?
    public let previousStreakBeforeBreak: Int
    public let weekendShieldSnooze: Bool
    public let previewMoodOverride: PandaStreakMood?

    public init(
        updatedAt: Date = .now,
        activePillar: PillarID = .llmFoundations,
        streakDays: Int = 0,
        freezeShields: Int = 1,
        completedChapters: Int = 0,
        totalChapters: Int = 56,
        dueReviewCount: Int = 0,
        activeFlashcardIndex: Int = 0,
        isFlashcardFlipped: Bool = false,
        nextChapterCode: String = "1.1",
        nextChapterTitle: String = "大模型推理本质：Token、分词与计费成本",
        totalFlashcards: Int = 42,
        studioPreference: StudioPreference = .default,
        lastStudyDayKey: String? = nil,
        lastShieldConsumedDayKey: String? = nil,
        previousStreakBeforeBreak: Int = 0,
        weekendShieldSnooze: Bool = false,
        previewMoodOverride: PandaStreakMood? = nil
    ) {
        self.updatedAt = updatedAt
        self.activePillar = activePillar
        self.streakDays = max(0, streakDays)
        self.freezeShields = max(0, freezeShields)
        self.completedChapters = max(0, completedChapters)
        self.totalChapters = max(1, totalChapters)
        self.dueReviewCount = max(0, dueReviewCount)
        self.activeFlashcardIndex = max(0, activeFlashcardIndex)
        self.isFlashcardFlipped = isFlashcardFlipped
        self.nextChapterCode = nextChapterCode
        self.nextChapterTitle = nextChapterTitle
        self.totalFlashcards = max(0, totalFlashcards)
        self.studioPreference = studioPreference
        self.lastStudyDayKey = lastStudyDayKey
        self.lastShieldConsumedDayKey = lastShieldConsumedDayKey
        self.previousStreakBeforeBreak = max(0, previousStreakBeforeBreak)
        self.weekendShieldSnooze = weekendShieldSnooze
        self.previewMoodOverride = previewMoodOverride
    }

    public func updatingPreviewMood(_ override: PandaStreakMood?) -> WidgetStudySnapshot {
        var syncedPreference = studioPreference
        syncedPreference.previewMoodOverride = override
        return WidgetStudySnapshot(
            updatedAt: .now,
            activePillar: activePillar,
            streakDays: streakDays,
            freezeShields: freezeShields,
            completedChapters: completedChapters,
            totalChapters: totalChapters,
            dueReviewCount: dueReviewCount,
            activeFlashcardIndex: activeFlashcardIndex,
            isFlashcardFlipped: isFlashcardFlipped,
            nextChapterCode: nextChapterCode,
            nextChapterTitle: nextChapterTitle,
            totalFlashcards: totalFlashcards,
            studioPreference: syncedPreference,
            lastStudyDayKey: lastStudyDayKey,
            lastShieldConsumedDayKey: lastShieldConsumedDayKey,
            previousStreakBeforeBreak: previousStreakBeforeBreak,
            weekendShieldSnooze: weekendShieldSnooze,
            previewMoodOverride: override
        )
    }

    public var effectiveThemeKey: String {
        studioPreference.accentWorldKey ?? activePillar.rawValue
    }

    public var primaryDeepLinkURL: URL? {
        URL(string: studioPreference.focusMode.deepLinkPath)
    }

    private enum CodingKeys: String, CodingKey {
        case updatedAt, activePillar, streakDays, freezeShields, completedChapters, totalChapters
        case dueReviewCount, activeFlashcardIndex, isFlashcardFlipped, nextChapterCode, nextChapterTitle
        case totalFlashcards, studioPreference, lastStudyDayKey, lastShieldConsumedDayKey
        case previousStreakBeforeBreak, weekendShieldSnooze, previewMoodOverride
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            updatedAt: try container.decodeIfPresent(Date.self, forKey: .updatedAt) ?? .now,
            activePillar: (try? container.decodeIfPresent(PillarID.self, forKey: .activePillar)) ?? .llmFoundations,
            streakDays: try container.decodeIfPresent(Int.self, forKey: .streakDays) ?? 0,
            freezeShields: try container.decodeIfPresent(Int.self, forKey: .freezeShields) ?? 1,
            completedChapters: try container.decodeIfPresent(Int.self, forKey: .completedChapters) ?? 0,
            totalChapters: try container.decodeIfPresent(Int.self, forKey: .totalChapters) ?? 56,
            dueReviewCount: try container.decodeIfPresent(Int.self, forKey: .dueReviewCount) ?? 0,
            activeFlashcardIndex: try container.decodeIfPresent(Int.self, forKey: .activeFlashcardIndex) ?? 0,
            isFlashcardFlipped: try container.decodeIfPresent(Bool.self, forKey: .isFlashcardFlipped) ?? false,
            nextChapterCode: try container.decodeIfPresent(String.self, forKey: .nextChapterCode) ?? "1.1",
            nextChapterTitle: try container.decodeIfPresent(String.self, forKey: .nextChapterTitle) ?? "大模型推理本质：Token、分词与计费成本",
            totalFlashcards: try container.decodeIfPresent(Int.self, forKey: .totalFlashcards) ?? 42,
            studioPreference: try container.decodeIfPresent(StudioPreference.self, forKey: .studioPreference) ?? .default,
            lastStudyDayKey: try container.decodeIfPresent(String.self, forKey: .lastStudyDayKey),
            lastShieldConsumedDayKey: try container.decodeIfPresent(String.self, forKey: .lastShieldConsumedDayKey),
            previousStreakBeforeBreak: try container.decodeIfPresent(Int.self, forKey: .previousStreakBeforeBreak) ?? 0,
            weekendShieldSnooze: try container.decodeIfPresent(Bool.self, forKey: .weekendShieldSnooze) ?? false,
            previewMoodOverride: try container.decodeIfPresent(PandaStreakMood.self, forKey: .previewMoodOverride)
        )
    }

    public static let fallback = WidgetStudySnapshot(updatedAt: .distantPast)
}

public extension WidgetStudySnapshot {
    /// First-principles primary 2-second action presented on Home Screen & Lock Screen widgets.
    enum FocusActionMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
        case streakCompanion = "streak-companion"
        case nextLesson = "next-lesson"
        case quickReview30s = "quick-review-30s"

        public var id: String { rawValue }

        public var displayTitle: String {
            switch self {
            case .streakCompanion: "连胜熊猫"
            case .nextLesson: "继续学习"
            case .quickReview30s: "快速复习"
            }
        }

        public var conciseActionLabel: String {
            switch self {
            case .streakCompanion: "去学习"
            case .nextLesson: "继续学习"
            case .quickReview30s: "开始复习"
            }
        }

        public var symbolName: String {
            switch self {
            case .streakCompanion: "flame.fill"
            case .nextLesson: "play.circle.fill"
            case .quickReview30s: "bolt.circle.fill"
            }
        }

        public var deepLinkPath: String {
            switch self {
            case .streakCompanion: "agentstudy://resume"
            case .nextLesson: "agentstudy://resume"
            case .quickReview30s: "agentstudy://review/drill"
            }
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            let raw = (try? container.decode(String.self)) ?? ""
            switch raw {
            case Self.streakCompanion.rawValue, "flashcard-flip":
                self = .streakCompanion
            case Self.nextLesson.rawValue:
                self = .nextLesson
            case Self.quickReview30s.rawValue:
                self = .quickReview30s
            default:
                self = .streakCompanion
            }
        }
    }

    /// Calibrated widget surface material preference with iOS 17–26 progressive adaptation.
    enum SurfaceFinish: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
        case atelierPaper = "atelier-paper"
        case worldTinted = "world-tinted"
        case liquidGlass = "liquid-glass"

        public var id: String { rawValue }

        public var displayTitle: String {
            switch self {
            case .atelierPaper: "简约纸感"
            case .worldTinted: "课程主题色"
            case .liquidGlass: "液态玻璃"
            }
        }
    }

    /// Lightweight customization payload shared atomically across Track A (main app) and Track B (extension).
    struct StudioPreference: Codable, Hashable, Sendable {
        public var focusMode: FocusActionMode
        public var surfaceFinish: SurfaceFinish
        public var accentWorldKey: String?
        public var preferredWorkflow: StudyActivityWorkflow
        public var showFloatingCapsuleOnPad: Bool
        public var showTimerInIsland: Bool
        public var previewMoodOverride: PandaStreakMood?

        public static let `default` = StudioPreference()

        public init(
            focusMode: FocusActionMode = .streakCompanion,
            surfaceFinish: SurfaceFinish = .atelierPaper,
            accentWorldKey: String? = nil,
            preferredWorkflow: StudyActivityWorkflow = .microLessonPomodoro,
            showFloatingCapsuleOnPad: Bool = true,
            showTimerInIsland: Bool = true,
            previewMoodOverride: PandaStreakMood? = nil
        ) {
            self.focusMode = focusMode
            self.surfaceFinish = surfaceFinish
            self.accentWorldKey = accentWorldKey
            self.preferredWorkflow = preferredWorkflow
            self.showFloatingCapsuleOnPad = showFloatingCapsuleOnPad
            self.showTimerInIsland = showTimerInIsland
            self.previewMoodOverride = previewMoodOverride
        }

        private enum CodingKeys: String, CodingKey {
            case focusMode
            case surfaceFinish
            case accentWorldKey
            case preferredWorkflow
            case showFloatingCapsuleOnPad
            case showTimerInIsland
            case previewMoodOverride
        }

        public init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            let focusMode = try container.decodeIfPresent(FocusActionMode.self, forKey: .focusMode) ?? .streakCompanion
            let surfaceFinish = try container.decodeIfPresent(SurfaceFinish.self, forKey: .surfaceFinish) ?? .atelierPaper
            let accentWorldKey = try container.decodeIfPresent(String.self, forKey: .accentWorldKey)
            let preferredWorkflow = try container.decodeIfPresent(StudyActivityWorkflow.self, forKey: .preferredWorkflow) ?? .microLessonPomodoro
            let showFloatingCapsuleOnPad = try container.decodeIfPresent(Bool.self, forKey: .showFloatingCapsuleOnPad) ?? true
            let showTimerInIsland = try container.decodeIfPresent(Bool.self, forKey: .showTimerInIsland) ?? true
            let previewMoodOverride = try container.decodeIfPresent(PandaStreakMood.self, forKey: .previewMoodOverride)
            self.init(
                focusMode: focusMode,
                surfaceFinish: surfaceFinish,
                accentWorldKey: accentWorldKey,
                preferredWorkflow: preferredWorkflow,
                showFloatingCapsuleOnPad: showFloatingCapsuleOnPad,
                showTimerInIsland: showTimerInIsland,
                previewMoodOverride: previewMoodOverride
            )
        }
    }

    /// Hard performance, memory, and first-principles signal budgets for Track B extensions.
    enum Budget: Sendable {
        public static let maxSnapshotBytes = 16_384
        public static let maxActivityPayloadBytes = 2_560
        public static let maxLockScreenHeightPoints: Double = 160.0
        public static let maxExtensionRAMMegabytes = 24
        public static let maxPrimarySignalsPerSmallWidget = 1
        public static let maxPrimaryActionsPerWidget = 2
    }
}

/// Pure Foundation notification names shared safely across main app and WidgetKit targets.
public extension Notification.Name {
    static let agentStudyPendingDeepLink = Notification.Name("com.michaelshu.agentstudy.pendingDeepLink")
}

/// Pure Foundation file helper usable inside both main app and WidgetKit extension.
public enum SharedWidgetSnapshotStore: Sendable {
    public static let maxPayloadBytes = 16_384
    public static let pendingDeepLinkFileName = "pending-deep-link.json"
    public static let pendingDeepLinkTTL: TimeInterval = 30

    private struct PendingDeepLinkPayload: Codable, Sendable {
        let url: String
        let createdAt: Date
    }

    public static func load() -> WidgetStudySnapshot {
        guard
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            )
        else {
            return .fallback
        }
        let fileURL = container.appending(path: WidgetStudySnapshot.snapshotFileName)
        guard
            let data = try? Data(contentsOf: fileURL),
            let decoded = try? JSONDecoder().decode(WidgetStudySnapshot.self, from: data)
        else {
            return .fallback
        }
        return decoded
    }

    @discardableResult
    public static func save(_ snapshot: WidgetStudySnapshot) -> Bool {
        let byteCap = min(maxPayloadBytes, WidgetStudySnapshot.Budget.maxSnapshotBytes)
        guard
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            ),
            let data = try? JSONEncoder().encode(snapshot),
            data.count <= byteCap
        else {
            return false
        }
        let fileURL = container.appending(path: WidgetStudySnapshot.snapshotFileName)
        do {
            try data.write(to: fileURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    public static func enqueuePendingDeepLink(_ urlString: String, now: Date = .now) {
        guard
            let url = URL(string: urlString),
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            ),
            let data = try? JSONEncoder().encode(PendingDeepLinkPayload(url: url.absoluteString, createdAt: now))
        else {
            return
        }
        let fileURL = container.appending(path: pendingDeepLinkFileName)
        try? data.write(to: fileURL, options: .atomic)
    }

    public static func consumePendingDeepLink(now: Date = .now) -> URL? {
        guard
            let container = FileManager.default.containerURL(
                forSecurityApplicationGroupIdentifier: WidgetStudySnapshot.appGroupIdentifier
            )
        else {
            return nil
        }
        let fileURL = container.appending(path: pendingDeepLinkFileName)
        let claimedURL = container.appending(path: "\(pendingDeepLinkFileName).\(UUID().uuidString)")
        do {
            try FileManager.default.moveItem(at: fileURL, to: claimedURL)
        } catch {
            return nil
        }
        defer { try? FileManager.default.removeItem(at: claimedURL) }
        guard
            let data = try? Data(contentsOf: claimedURL),
            let payload = try? JSONDecoder().decode(PendingDeepLinkPayload.self, from: data)
        else {
            return nil
        }
        let age = now.timeIntervalSince(payload.createdAt)
        guard age >= -5, age <= pendingDeepLinkTTL else {
            return nil
        }
        return URL(string: payload.url)
    }
}

public typealias WidgetSnapshotStore = SharedWidgetSnapshotStore
