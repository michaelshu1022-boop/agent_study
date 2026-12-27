import Foundation

/// Top-level primary navigation tabs aligned with the 5-bar adaptive shell
/// and iPadOS keyboard shortcuts (`⌘1`–`⌘5`).
public enum PrimaryTab: String, CaseIterable, Hashable, Identifiable, Sendable {
    case today
    case pathMap
    case practiceLab
    case craftVault
    case profile

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .today: "今日"
        case .pathMap: "课程"
        case .practiceLab: "练习"
        case .craftVault: "笔记"
        case .profile: "我的"
        }
    }

    public var accessibilityLabel: String {
        switch self {
        case .today: "今日学习，查看每日学习计划与推荐任务"
        case .pathMap: "课程路线，浏览全部 9 个学习单元"
        case .practiceLab: "专项练习，闪卡间隔复习与互动实验"
        case .craftVault: "知识笔记，检索与收藏课程卡片"
        case .profile: "我的成长，查看掌握进度、节奏与设置"
        }
    }

    public var symbolName: String {
        switch self {
        case .today: "calendar"
        case .pathMap: "map.fill"
        case .practiceLab: "dumbbell.fill"
        case .craftVault: "text.book.closed.fill"
        case .profile: "person.crop.circle.fill"
        }
    }

    public var shortcutDigit: Character {
        switch self {
        case .today: "1"
        case .pathMap: "2"
        case .practiceLab: "3"
        case .craftVault: "4"
        case .profile: "5"
        }
    }
}

/// Top-level mode switcher inside the unified `练习` tab (`PracticeHubScreenView`).
public enum PracticeHubSegment: String, CaseIterable, Hashable, Identifiable, Sendable {
    case flashcardReview
    case interactiveLabs
    case playground

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .flashcardReview: "闪卡复习"
        case .interactiveLabs: "互动实验"
        case .playground: "自由实验"
        }
    }

    public var symbolName: String {
        switch self {
        case .flashcardReview: "rectangle.stack.fill"
        case .interactiveLabs: "wrench.and.screwdriver.fill"
        case .playground: "cpu.fill"
        }
    }
}

/// Value-typed navigation destinations pushed onto `NavigationStack`.
public enum AppDestination: Hashable, Sendable {
    case worldOverview(PillarID)
    case microLesson(ChapterIndexEntry)
    case vaultCardDetail(Int)
    case customizationStudio
    case careerArena
    case buildProjectsHub
    case buildProjectDetail(PillarID)
}

/// Strictly validated `agentstudy://` deep links shared across Widgets, Dynamic Island, and Control Center.
public enum AppDeepLink: Equatable, Hashable, Sendable {
    case today
    case profile
    case resumeNextLesson
    case microLesson(chapterID: String)
    case reviewDesk
    case quickReviewDrill
    case craftVault
    case vaultCard(number: Int)
    case practiceLab(labID: String)
    case customizationStudio
    case careerArena
    case commandPalette

    public static func parse(_ url: URL) -> AppDeepLink? {
        guard url.scheme?.lowercased() == "agentstudy",
              let host = url.host?.lowercased(), !host.isEmpty else {
            return nil
        }
        let segments = url.pathComponents.filter { $0 != "/" && !$0.isEmpty }
        switch host {
        case "today":
            return segments.isEmpty ? .today : nil
        case "profile":
            return segments.isEmpty ? .profile : nil
        case "resume":
            return segments.isEmpty ? .resumeNextLesson : nil
        case "lesson":
            guard segments.count == 1, !segments[0].isEmpty else { return nil }
            return .microLesson(chapterID: segments[0])
        case "review":
            if segments.isEmpty { return .reviewDesk }
            if segments.count == 1, segments[0].lowercased() == "drill" { return .quickReviewDrill }
            return nil
        case "vault":
            if segments.isEmpty { return .craftVault }
            if segments.count == 1, let number = Int(segments[0]), number > 0 {
                return .vaultCard(number: number)
            }
            return nil
        case "lab":
            guard segments.count == 1, !segments[0].isEmpty else { return nil }
            return .practiceLab(labID: segments[0])
        case "studio":
            return segments.isEmpty ? .customizationStudio : nil
        case "career":
            return segments.isEmpty ? .careerArena : nil
        case "command":
            return segments.isEmpty ? .commandPalette : nil
        default:
            return nil
        }
    }

    public var url: URL? {
        let segmentAllowed = CharacterSet.urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))
        let raw: String
        switch self {
        case .today:
            raw = "agentstudy://today"
        case .profile:
            raw = "agentstudy://profile"
        case .resumeNextLesson:
            raw = "agentstudy://resume"
        case .microLesson(let chapterID):
            let encoded = chapterID.addingPercentEncoding(withAllowedCharacters: segmentAllowed) ?? chapterID
            raw = "agentstudy://lesson/\(encoded)"
        case .reviewDesk:
            raw = "agentstudy://review"
        case .quickReviewDrill:
            raw = "agentstudy://review/drill"
        case .craftVault:
            raw = "agentstudy://vault"
        case .vaultCard(let number):
            raw = "agentstudy://vault/\(number)"
        case .practiceLab(let labID):
            let encoded = labID.addingPercentEncoding(withAllowedCharacters: segmentAllowed) ?? labID
            raw = "agentstudy://lab/\(encoded)"
        case .customizationStudio:
            raw = "agentstudy://studio"
        case .careerArena:
            raw = "agentstudy://career"
        case .commandPalette:
            raw = "agentstudy://command"
        }
        return URL(string: raw)
    }
}
