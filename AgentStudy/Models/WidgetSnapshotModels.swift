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
        totalFlashcards: Int = 36,
        studioPreference: StudioPreference = .default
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
        self.totalFlashcards = max(1, totalFlashcards)
        self.studioPreference = studioPreference
    }

    public var effectiveThemeKey: String {
        studioPreference.accentWorldKey ?? activePillar.rawValue
    }

    public var primaryDeepLinkURL: URL? {
        URL(string: studioPreference.focusMode.deepLinkPath)
    }

    private enum CodingKeys: String, CodingKey {
        case updatedAt
        case activePillar
        case streakDays
        case freezeShields
        case completedChapters
        case totalChapters
        case dueReviewCount
        case activeFlashcardIndex
        case isFlashcardFlipped
        case nextChapterCode
        case nextChapterTitle
        case totalFlashcards
        case studioPreference
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        let activePillar = (try? container.decodeIfPresent(PillarID.self, forKey: .activePillar)) ?? .llmFoundations
        let streakDays = try container.decode(Int.self, forKey: .streakDays)
        let freezeShields = try container.decode(Int.self, forKey: .freezeShields)
        let completedChapters = try container.decode(Int.self, forKey: .completedChapters)
        let totalChapters = try container.decode(Int.self, forKey: .totalChapters)
        let dueReviewCount = try container.decode(Int.self, forKey: .dueReviewCount)
        let activeFlashcardIndex = try container.decode(Int.self, forKey: .activeFlashcardIndex)
        let isFlashcardFlipped = try container.decode(Bool.self, forKey: .isFlashcardFlipped)
        let nextChapterCode = try container.decode(String.self, forKey: .nextChapterCode)
        let nextChapterTitle = try container.decode(String.self, forKey: .nextChapterTitle)
        let decodedFlashcards = try container.decodeIfPresent(Int.self, forKey: .totalFlashcards) ?? 36
        let decodedPreference = try container.decodeIfPresent(StudioPreference.self, forKey: .studioPreference) ?? .default

        self.init(
            updatedAt: updatedAt,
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
            totalFlashcards: decodedFlashcards,
            studioPreference: decodedPreference
        )
    }

    public static let fallback = WidgetStudySnapshot(updatedAt: .distantPast)
}

public extension WidgetStudySnapshot {
    /// First-principles primary 2-second action presented on Home Screen & Lock Screen widgets.
    enum FocusActionMode: String, CaseIterable, Codable, Hashable, Identifiable, Sendable {
        case flashcardFlip = "flashcard-flip"
        case nextLesson = "next-lesson"
        case quickReview30s = "quick-review-30s"

        public var id: String { rawValue }

        public var displayTitle: String {
            switch self {
            case .flashcardFlip: "每日闪卡"
            case .nextLesson: "继续学习"
            case .quickReview30s: "快速复习"
            }
        }

        public var conciseActionLabel: String {
            switch self {
            case .flashcardFlip: "查看答案"
            case .nextLesson: "继续学习"
            case .quickReview30s: "开始复习"
            }
        }

        public var symbolName: String {
            switch self {
            case .flashcardFlip: "rectangle.portrait.and.arrow.right"
            case .nextLesson: "play.circle.fill"
            case .quickReview30s: "bolt.circle.fill"
            }
        }

        public var deepLinkPath: String {
            switch self {
            case .flashcardFlip: "agentstudy://review"
            case .nextLesson: "agentstudy://resume"
            case .quickReview30s: "agentstudy://review/drill"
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

        public static let `default` = StudioPreference()

        public init(
            focusMode: FocusActionMode = .flashcardFlip,
            surfaceFinish: SurfaceFinish = .atelierPaper,
            accentWorldKey: String? = nil,
            preferredWorkflow: StudyActivityWorkflow = .microLessonPomodoro,
            showFloatingCapsuleOnPad: Bool = true,
            showTimerInIsland: Bool = true
        ) {
            self.focusMode = focusMode
            self.surfaceFinish = surfaceFinish
            self.accentWorldKey = accentWorldKey
            self.preferredWorkflow = preferredWorkflow
            self.showFloatingCapsuleOnPad = showFloatingCapsuleOnPad
            self.showTimerInIsland = showTimerInIsland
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

/// Pure Foundation file helper usable inside both main app and WidgetKit extension.
public enum SharedWidgetSnapshotStore: Sendable {
    public static let maxPayloadBytes = 16_384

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
}
