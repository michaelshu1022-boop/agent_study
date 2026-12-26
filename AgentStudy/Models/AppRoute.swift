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
