import SwiftUI

/// Five bundled velvety-matte Panda mascot poses stored in `Assets.xcassets`.
public enum PandaMascotPose: String, CaseIterable, Sendable, Hashable {
    case welcome = "panda_pose_welcome"
    case celebrating = "panda_pose_celebrating"
    case debugging = "panda_pose_debugging"
    case encouraging = "panda_pose_encouraging"
    case avatar = "panda_pose_avatar"

    var defaultFloatAmplitude: CGFloat {
        switch self {
        case .welcome: 3.5
        case .celebrating: 5.0
        case .debugging: 2.0
        case .encouraging: 3.0
        case .avatar: 0
        }
    }

    var defaultTiltDegrees: Double {
        switch self {
        case .welcome: 1.4
        case .celebrating: 2.2
        case .debugging: -1.2
        case .encouraging: 1.0
        case .avatar: 0
        }
    }

    var floatDuration: Double {
        switch self {
        case .welcome: 2.4
        case .celebrating: 1.9
        case .debugging: 2.8
        case .encouraging: 2.6
        case .avatar: 0
        }
    }

    func haloColors(for colorScheme: ColorScheme) -> [Color] {
        let isDark = colorScheme == .dark
        let peakOpacity: Double = isDark ? 0.28 : 0.18
        let midOpacity: Double = isDark ? 0.12 : 0.07

        switch self {
        case .welcome:
            return [
                SharedDesignTokens.accentTerracotta.opacity(peakOpacity),
                Color(red: 0.976, green: 0.843, blue: 0.463).opacity(midOpacity),
                .clear
            ]
        case .celebrating:
            return [
                Color(red: 0.976, green: 0.843, blue: 0.463).opacity(peakOpacity + 0.04),
                SharedDesignTokens.accentTerracotta.opacity(midOpacity),
                .clear
            ]
        case .debugging:
            return [
                Color(red: 0.184, green: 0.686, blue: 0.635).opacity(peakOpacity),
                SharedDesignTokens.accentTerracotta.opacity(midOpacity * 0.8),
                .clear
            ]
        case .encouraging:
            return [
                SharedDesignTokens.statusVerified.opacity(peakOpacity),
                Color(red: 0.976, green: 0.843, blue: 0.463).opacity(midOpacity),
                .clear
            ]
        case .avatar:
            return [
                Color(red: 0.184, green: 0.686, blue: 0.635).opacity(peakOpacity),
                .clear
            ]
        }
    }
}

/// Reusable velvety-matte Panda mascot view with an opt-in warm ambient glow halo
/// and tactile spring entrance / gentle floating micro-motion that honors `accessibilityReduceMotion`.
public struct PandaMascotView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pose: PandaMascotPose
    private let size: CGFloat
    private let animated: Bool
    private let showHalo: Bool

    @State private var hasAppeared = false
    @State private var isFloating = false
    @State private var posePopScale: CGFloat = 1.0

    public init(
        pose: PandaMascotPose,
        size: CGFloat = 120,
        animated: Bool = true,
        showHalo: Bool = false
    ) {
        self.pose = pose
        self.size = max(24, size)
        self.animated = animated
        self.showHalo = showHalo
    }

    private var shouldAnimateMotion: Bool {
        animated && !reduceMotion
    }

    private var verticalOffset: CGFloat {
        guard shouldAnimateMotion else { return 0 }
        let entranceOffset: CGFloat = hasAppeared ? 0 : 8
        let floatOffset: CGFloat = isFloating ? -pose.defaultFloatAmplitude : pose.defaultFloatAmplitude * 0.5
        return entranceOffset + floatOffset
    }

    private var rotationAngle: Angle {
        guard shouldAnimateMotion, pose.defaultTiltDegrees != 0 else { return .zero }
        return .degrees(isFloating ? pose.defaultTiltDegrees : -pose.defaultTiltDegrees * 0.5)
    }

    public var body: some View {
        ZStack {
            if showHalo {
                ambientHalo
            }
            mascotArtwork
        }
        .frame(width: size, height: size)
        .onAppear { startAnimationsIfNeeded() }
        .onChange(of: pose) { _, newPose in
            triggerPoseTransitionPop()
            syncFloatAnimation(for: newPose)
        }
        .onChange(of: reduceMotion) { _, newValue in
            if newValue {
                isFloating = false
                hasAppeared = true
                posePopScale = 1.0
            } else {
                startAnimationsIfNeeded()
            }
        }
        .accessibilityHidden(true)
    }

    private var ambientHalo: some View {
        let haloSize = size * 1.16
        return Circle()
            .fill(
                RadialGradient(
                    colors: pose.haloColors(for: colorScheme),
                    center: .center,
                    startRadius: size * 0.08,
                    endRadius: haloSize * 0.5
                )
            )
            .frame(width: haloSize, height: haloSize)
            .scaleEffect(shouldAnimateMotion && isFloating ? 1.04 : 0.96)
    }

    private var mascotArtwork: some View {
        let entranceScale: CGFloat = (!shouldAnimateMotion || hasAppeared) ? 1.0 : 0.88
        return Image(pose.rawValue)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .scaleEffect(entranceScale * posePopScale)
            .rotationEffect(rotationAngle)
            .offset(y: verticalOffset)
            .opacity((!shouldAnimateMotion || hasAppeared) ? 1.0 : 0.0)
            .shadow(
                color: SharedDesignTokens.inkPrimary.opacity(colorScheme == .dark ? 0.28 : 0.10),
                radius: max(4, size * 0.06),
                x: 0,
                y: max(2, size * 0.04)
            )
    }

    private func startAnimationsIfNeeded() {
        guard shouldAnimateMotion else {
            hasAppeared = true
            isFloating = false
            return
        }
        withAnimation(SharedDesignTokens.standardSpring(reduceMotion: false)) {
            hasAppeared = true
        }
        syncFloatAnimation(for: pose)
    }

    private func syncFloatAnimation(for targetPose: PandaMascotPose) {
        guard shouldAnimateMotion else {
            isFloating = false
            return
        }
        if targetPose.defaultFloatAmplitude > 0, targetPose.floatDuration > 0 {
            guard !isFloating else { return }
            withAnimation(
                .easeInOut(duration: targetPose.floatDuration)
                    .repeatForever(autoreverses: true)
            ) {
                isFloating = true
            }
        } else if isFloating {
            withAnimation(SharedDesignTokens.snappySpring(reduceMotion: false)) {
                isFloating = false
            }
        }
    }

    private func triggerPoseTransitionPop() {
        guard shouldAnimateMotion else { return }
        posePopScale = 0.92
        withAnimation(SharedDesignTokens.snappySpring(reduceMotion: false)) {
            posePopScale = 1.0
        }
    }
}

// MARK: - Duolingo-Style 5-Variant Celebration & Feedback Banner System

/// Five distinct visual & animation varieties for rising bottom celebration/feedback banners.
public enum CelebrationBannerVariant: String, CaseIterable, Hashable, Sendable {
    case classicBurst
    case comboStreak
    case debugCodeFix
    case protocolFlowCleared
    case gentleWrongAnswer

    public func palette(for colorScheme: ColorScheme) -> CelebrationBannerPalette {
        let dark = colorScheme == .dark
        switch self {
        case .classicBurst:
            return CelebrationBannerPalette(
                bgTop: dark ? Self.rgb(0.067, 0.173, 0.098) : Self.rgb(0.898, 0.976, 0.914),
                bgBottom: dark ? Self.rgb(0.047, 0.125, 0.071) : Self.rgb(0.835, 0.957, 0.859),
                edgeAccent: Self.rgb(0.275, 0.714, 0.333),
                headline: dark ? Self.rgb(0.490, 0.910, 0.545) : Self.rgb(0.086, 0.369, 0.141),
                body: dark ? Self.rgb(0.851, 0.953, 0.867) : Self.rgb(0.118, 0.290, 0.157),
                badgeBg: dark ? Self.rgb(0.118, 0.314, 0.165) : Self.rgb(0.275, 0.714, 0.333).opacity(0.18),
                badgeFg: dark ? Self.rgb(0.678, 0.961, 0.718) : Self.rgb(0.086, 0.369, 0.141),
                buttonFace: dark ? Self.rgb(0.275, 0.714, 0.333) : Self.rgb(0.149, 0.494, 0.208),
                buttonLip: dark ? Self.rgb(0.176, 0.510, 0.224) : Self.rgb(0.106, 0.365, 0.149),
                buttonFg: dark ? Self.rgb(0.043, 0.141, 0.063) : .white,
                sparklePrimary: Self.rgb(0.980, 0.769, 0.149),
                sparkleSecondary: Self.rgb(0.275, 0.714, 0.333)
            )
        case .comboStreak:
            return CelebrationBannerPalette(
                bgTop: dark ? Self.rgb(0.090, 0.165, 0.086) : Self.rgb(0.922, 0.976, 0.898),
                bgBottom: dark ? Self.rgb(0.157, 0.129, 0.055) : Self.rgb(1.000, 0.957, 0.839),
                edgeAccent: Self.rgb(0.918, 0.702, 0.031),
                headline: dark ? Self.rgb(1.000, 0.820, 0.400) : Self.rgb(0.545, 0.302, 0.000),
                body: dark ? Self.rgb(0.961, 0.933, 0.839) : Self.rgb(0.251, 0.208, 0.086),
                badgeBg: dark ? Self.rgb(0.267, 0.196, 0.043) : Self.rgb(0.961, 0.722, 0.000).opacity(0.24),
                badgeFg: dark ? Self.rgb(1.000, 0.859, 0.463) : Self.rgb(0.545, 0.302, 0.000),
                buttonFace: dark ? Self.rgb(0.961, 0.718, 0.153) : Self.rgb(0.133, 0.478, 0.200),
                buttonLip: dark ? Self.rgb(0.722, 0.510, 0.039) : Self.rgb(0.090, 0.349, 0.141),
                buttonFg: dark ? Self.rgb(0.122, 0.078, 0.000) : .white,
                sparklePrimary: Self.rgb(0.980, 0.769, 0.149),
                sparkleSecondary: Self.rgb(0.961, 0.486, 0.118)
            )
        case .debugCodeFix:
            return CelebrationBannerPalette(
                bgTop: dark ? Self.rgb(0.047, 0.153, 0.145) : Self.rgb(0.878, 0.961, 0.949),
                bgBottom: dark ? Self.rgb(0.031, 0.114, 0.110) : Self.rgb(0.824, 0.937, 0.918),
                edgeAccent: Self.rgb(0.078, 0.608, 0.545),
                headline: dark ? Self.rgb(0.302, 0.839, 0.710) : Self.rgb(0.055, 0.369, 0.322),
                body: dark ? Self.rgb(0.824, 0.945, 0.922) : Self.rgb(0.094, 0.282, 0.255),
                badgeBg: dark ? Self.rgb(0.078, 0.271, 0.247) : Self.rgb(0.055, 0.431, 0.369).opacity(0.16),
                badgeFg: dark ? Self.rgb(0.490, 0.941, 0.859) : Self.rgb(0.055, 0.369, 0.322),
                buttonFace: dark ? Self.rgb(0.204, 0.780, 0.690) : Self.rgb(0.055, 0.431, 0.369),
                buttonLip: dark ? Self.rgb(0.118, 0.561, 0.494) : Self.rgb(0.035, 0.310, 0.263),
                buttonFg: dark ? Self.rgb(0.024, 0.118, 0.106) : .white,
                sparklePrimary: Self.rgb(0.204, 0.827, 0.741),
                sparkleSecondary: Self.rgb(0.980, 0.769, 0.149)
            )
        case .protocolFlowCleared:
            return CelebrationBannerPalette(
                bgTop: dark ? Self.rgb(0.051, 0.165, 0.125) : Self.rgb(0.890, 0.969, 0.941),
                bgBottom: dark ? Self.rgb(0.039, 0.125, 0.098) : Self.rgb(0.831, 0.953, 0.910),
                edgeAccent: Self.rgb(0.125, 0.643, 0.478),
                headline: dark ? Self.rgb(0.357, 0.878, 0.686) : Self.rgb(0.059, 0.420, 0.322),
                body: dark ? Self.rgb(0.847, 0.957, 0.914) : Self.rgb(0.102, 0.310, 0.243),
                badgeBg: dark ? Self.rgb(0.090, 0.290, 0.220) : Self.rgb(0.125, 0.643, 0.478).opacity(0.16),
                badgeFg: dark ? Self.rgb(0.565, 0.949, 0.804) : Self.rgb(0.059, 0.420, 0.322),
                buttonFace: dark ? Self.rgb(0.231, 0.820, 0.624) : Self.rgb(0.059, 0.420, 0.322),
                buttonLip: dark ? Self.rgb(0.129, 0.576, 0.427) : Self.rgb(0.039, 0.302, 0.231),
                buttonFg: dark ? Self.rgb(0.027, 0.129, 0.094) : .white,
                sparklePrimary: Self.rgb(0.231, 0.820, 0.624),
                sparkleSecondary: Self.rgb(0.980, 0.769, 0.149)
            )
        case .gentleWrongAnswer:
            return CelebrationBannerPalette(
                bgTop: dark ? Self.rgb(0.180, 0.098, 0.075) : Self.rgb(1.000, 0.945, 0.910),
                bgBottom: dark ? Self.rgb(0.137, 0.071, 0.055) : Self.rgb(1.000, 0.902, 0.851),
                edgeAccent: Self.rgb(0.878, 0.427, 0.286),
                headline: dark ? Self.rgb(1.000, 0.620, 0.490) : Self.rgb(0.659, 0.216, 0.110),
                body: dark ? Self.rgb(0.961, 0.882, 0.847) : Self.rgb(0.329, 0.157, 0.106),
                badgeBg: dark ? Self.rgb(0.329, 0.157, 0.110) : Self.rgb(0.878, 0.427, 0.286).opacity(0.16),
                badgeFg: dark ? Self.rgb(1.000, 0.745, 0.643) : Self.rgb(0.659, 0.216, 0.110),
                buttonFace: dark ? Self.rgb(0.949, 0.482, 0.341) : Self.rgb(0.722, 0.251, 0.137),
                buttonLip: dark ? Self.rgb(0.729, 0.322, 0.204) : Self.rgb(0.541, 0.180, 0.090),
                buttonFg: dark ? Self.rgb(0.137, 0.047, 0.024) : .white,
                sparklePrimary: Self.rgb(0.949, 0.569, 0.369),
                sparkleSecondary: Self.rgb(0.980, 0.769, 0.149)
            )
        }
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color {
        Color(red: r, green: g, blue: b)
    }
}

/// Calibrated Light/Dark palette tokens for a `CelebrationBannerVariant`.
public struct CelebrationBannerPalette: Sendable, Equatable {
    public let bgTop: Color
    public let bgBottom: Color
    public let edgeAccent: Color
    public let headline: Color
    public let body: Color
    public let badgeBg: Color
    public let badgeFg: Color
    public let buttonFace: Color
    public let buttonLip: Color
    public let buttonFg: Color
    public let sparklePrimary: Color
    public let sparkleSecondary: Color
}

/// Self-contained payload rendered by `DuolingoCelebrationBannerView`.
public struct LessonFeedbackBannerPayload: Identifiable, Hashable, Sendable {
    public let id: String
    public let variant: CelebrationBannerVariant
    public let isPassed: Bool
    public let badgeLabel: String
    public let badgeSymbol: String
    public let comboCount: Int
    public let isRecovery: Bool
    public let headline: String
    public let takeaway: String
    public let whyWrong: String?
    public let footerNote: String?
    public let primaryActionTitle: String
    public let secondaryActionTitle: String?
    public let secondaryActionSymbol: String?
    public let pandaPose: PandaMascotPose
    public let stepChainLabels: [String]

    public init(
        id: String, variant: CelebrationBannerVariant, isPassed: Bool,
        badgeLabel: String, badgeSymbol: String, comboCount: Int = 0, isRecovery: Bool = false,
        headline: String, takeaway: String, whyWrong: String? = nil, footerNote: String? = nil,
        primaryActionTitle: String, secondaryActionTitle: String? = nil,
        secondaryActionSymbol: String? = nil, pandaPose: PandaMascotPose,
        stepChainLabels: [String] = []
    ) {
        self.id = id; self.variant = variant; self.isPassed = isPassed
        self.badgeLabel = badgeLabel; self.badgeSymbol = badgeSymbol
        self.comboCount = comboCount; self.isRecovery = isRecovery
        self.headline = headline; self.takeaway = takeaway
        self.whyWrong = whyWrong; self.footerNote = footerNote
        self.primaryActionTitle = primaryActionTitle
        self.secondaryActionTitle = secondaryActionTitle
        self.secondaryActionSymbol = secondaryActionSymbol
        self.pandaPose = pandaPose; self.stepChainLabels = stepChainLabels
    }
}

/// Chunky Duolingo-style tactile 3D CTA button with raised lip and spring press physics.
public struct DuolingoBanner3DButtonStyle: ButtonStyle {
    public let faceColor: Color
    public let lipColor: Color
    public let reduceMotion: Bool

    public init(faceColor: Color, lipColor: Color, reduceMotion: Bool) {
        self.faceColor = faceColor; self.lipColor = lipColor; self.reduceMotion = reduceMotion
    }

    public func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 15, style: .continuous)
        let depressed = configuration.isPressed
        let offsetY: CGFloat = depressed && !reduceMotion ? 3.5 : 0

        configuration.label
            .background { shape.fill(faceColor) }
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 1) }
            .offset(y: offsetY)
            .opacity(depressed && reduceMotion ? 0.86 : 1.0)
            .background { shape.fill(lipColor).offset(y: 4) }
            .padding(.bottom, 4)
            .contentShape(.rect)
            .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: depressed)
    }
}

/// Animated gold/emerald 4-point sparkle & confetti burst around a celebrating panda.
public struct CelebrationSparkleBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let primary: Color
    private let secondary: Color
    private let triggerID: String
    @State private var burstExpanded = false

    public init(primary: Color, secondary: Color, triggerID: String) {
        self.primary = primary; self.secondary = secondary; self.triggerID = triggerID
    }

    public var body: some View {
        let s: CGFloat = (burstExpanded || reduceMotion) ? 1.0 : 0.32
        ZStack {
            sparkleGlyph("sparkle", size: 15, color: primary, x: -40 * s, y: -28 * s, deg: -12)
            sparkleGlyph("sparkle", size: 11, color: secondary, x: 42 * s, y: -22 * s, deg: 14)
            sparkleGlyph("star.fill", size: 8, color: primary, x: -34 * s, y: 12 * s, deg: 20)
            Circle().fill(primary).frame(width: 6, height: 6).offset(x: 34 * s, y: -36 * s)
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(secondary).frame(width: 7, height: 4)
                .rotationEffect(.degrees(burstExpanded ? 32 : 0))
                .offset(x: -14 * s, y: -42 * s)
            Circle().fill(secondary.opacity(0.85)).frame(width: 5, height: 5).offset(x: 40 * s, y: 8 * s)
        }
        .opacity(burstExpanded || reduceMotion ? 1.0 : 0.0)
        .onAppear { triggerBurst() }
        .onChange(of: triggerID) { _, _ in triggerBurst() }
        .accessibilityHidden(true)
    }

    private func sparkleGlyph(_ name: String, size: CGFloat, color: Color, x: CGFloat, y: CGFloat, deg: Double) -> some View {
        Image(systemName: name).font(.system(size: size, weight: .bold))
            .foregroundStyle(color).rotationEffect(.degrees(deg)).offset(x: x, y: y)
    }

    private func triggerBurst() {
        guard !reduceMotion else { burstExpanded = true; return }
        burstExpanded = false
        withAnimation(.spring(response: 0.44, dampingFraction: 0.62)) { burstExpanded = true }
    }
}
