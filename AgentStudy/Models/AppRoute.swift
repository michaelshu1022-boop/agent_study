import Foundation

/// Top-level primary navigation tabs aligned with the 4-bar adaptive shell
/// and Raycast-style iPadOS keyboard shortcuts (`⌘1`–`⌘4`).
public enum PrimaryTab: String, CaseIterable, Hashable, Identifiable, Sendable {
    case pathMap
    case craftVault
    case practiceLab
    case reviewClinic

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .pathMap: "星图"
        case .craftVault: "手账"
        case .practiceLab: "沙盒"
        case .reviewClinic: "复盘"
        }
    }

    public var accessibilityLabel: String {
        switch self {
        case .pathMap: "学习星图，浏览九大智能体知识世界"
        case .craftVault: "随身手账库，检索已解锁避坑卡片"
        case .practiceLab: "协议与外骨骼沙盒，交互演练核心机制"
        case .reviewClinic: "闪卡复盘台，间隔复习与故障复盘"
        }
    }

    public var symbolName: String {
        switch self {
        case .pathMap: "map.fill"
        case .craftVault: "books.vertical.fill"
        case .practiceLab: "slider.horizontal.3"
        case .reviewClinic: "arrow.counterclockwise.circle.fill"
        }
    }

    public var shortcutDigit: Character {
        switch self {
        case .pathMap: "1"
        case .craftVault: "2"
        case .practiceLab: "3"
        case .reviewClinic: "4"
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
}

/// Strictly validated `agentstudy://` deep links shared across Widgets, Dynamic Island, and Control Center.
public enum AppDeepLink: Equatable, Hashable, Sendable {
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
