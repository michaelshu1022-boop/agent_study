import Foundation

/// Curated catalog of main-app Lottie micro-animations isolated strictly inside `LottieMotionKit`.
/// Each asset enforces a strict byte budget, a dynamic `"**.AccentFill.Color"` recolor keypath,
/// and a `"reducedMotion"` end-frame marker for instant static presentation.
public enum LottieMotionAsset: String, CaseIterable, Hashable, Identifiable, Sendable {
    case masteryStamp = "mastery_stamp"
    case streakFlame = "streak_flame"
    case shieldCrystallize = "shield_crystallize"
    case packetFlow = "packet_flow"
    case clinicDiagnosis = "clinic_diagnosis"

    public var id: String { rawValue }

    public var resourceName: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .masteryStamp:
            "完成徽章"
        case .streakFlame:
            "连胜火焰"
        case .shieldCrystallize:
            "连胜保护"
        case .packetFlow:
            "数据流转"
        case .clinicDiagnosis:
            "诊断完成"
        }
    }

    public var maxByteBudget: Int {
        switch self {
        case .masteryStamp:
            46_080
        case .streakFlame:
            25_600
        case .shieldCrystallize:
            30_720
        case .packetFlow:
            35_840
        case .clinicDiagnosis:
            30_720
        }
    }

    public var accentKeypath: String {
        LottieMotionPolicy.accentColorKeypath
    }

    public var reducedMotionMarker: String {
        "reducedMotion"
    }

    public var fallbackSymbolName: String {
        switch self {
        case .masteryStamp:
            "checkmark.seal.fill"
        case .streakFlame:
            "flame.fill"
        case .shieldCrystallize:
            "shield.lefthalf.filled"
        case .packetFlow:
            "arrow.left.arrow.right.circle.fill"
        case .clinicDiagnosis:
            "checkmark.circle.trianglebadge.exclamationmark"
        }
    }
}
