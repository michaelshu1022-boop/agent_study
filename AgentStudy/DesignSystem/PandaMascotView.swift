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

// MARK: - Duolingo-Style 6-Variant Saturated Celebration & Feedback Banner System

/// Six distinct visual varieties all aligned with the signature Screenshot-2 composition:
/// saturated full-bleed color stage, large centered breakout 3D panda, crisp white headline,
/// and darker-shade tactile 3D full-width CTA button.
public enum CelebrationBannerVariant: String, CaseIterable, Hashable, Sendable {
    case classicBurst
    case comboStreak
    case debugCodeFix
    case protocolFlowCleared
    case comebackVictory
    case gentleWrongAnswer

    public func palette(for colorScheme: ColorScheme) -> CelebrationBannerPalette {
        let d = colorScheme == .dark
        let badgeBg = Color.black.opacity(d ? 0.28 : 0.18)
        let body = Color.white.opacity(0.93)
        switch self {
        case .classicBurst:
            return CelebrationBannerPalette(
                bgTop: d ? Self.rgb(0.180, 0.545, 0.255) : Self.rgb(0.310, 0.765, 0.376),
                bgBottom: d ? Self.rgb(0.137, 0.435, 0.200) : Self.rgb(0.247, 0.690, 0.314),
                edgeAccent: Color.white.opacity(0.24), headline: .white, body: body, badgeBg: Color.black.opacity(d ? 0.26 : 0.16), badgeFg: .white,
                buttonFace: d ? Self.rgb(0.110, 0.345, 0.161) : Self.rgb(0.188, 0.494, 0.235),
                buttonLip: d ? Self.rgb(0.075, 0.247, 0.114) : Self.rgb(0.129, 0.369, 0.169), buttonFg: .white,
                sparklePrimary: Self.rgb(0.988, 0.816, 0.267), sparkleSecondary: Self.rgb(1.000, 0.922, 0.569)
            )
        case .comboStreak:
            return CelebrationBannerPalette(
                bgTop: d ? Self.rgb(0.710, 0.376, 0.086) : Self.rgb(0.941, 0.545, 0.165),
                bgBottom: d ? Self.rgb(0.580, 0.286, 0.055) : Self.rgb(0.875, 0.451, 0.106),
                edgeAccent: Color.white.opacity(0.26), headline: .white, body: body, badgeBg: badgeBg, badgeFg: .white,
                buttonFace: d ? Self.rgb(0.455, 0.208, 0.031) : Self.rgb(0.678, 0.306, 0.047),
                buttonLip: d ? Self.rgb(0.329, 0.141, 0.016) : Self.rgb(0.518, 0.220, 0.024), buttonFg: .white,
                sparklePrimary: Self.rgb(1.000, 0.894, 0.380), sparkleSecondary: Color.white.opacity(0.92)
            )
        case .debugCodeFix:
            return CelebrationBannerPalette(
                bgTop: d ? Self.rgb(0.118, 0.396, 0.678) : Self.rgb(0.180, 0.545, 0.886),
                bgBottom: d ? Self.rgb(0.086, 0.306, 0.549) : Self.rgb(0.125, 0.451, 0.784),
                edgeAccent: Color.white.opacity(0.24), headline: .white, body: body, badgeBg: badgeBg, badgeFg: .white,
                buttonFace: d ? Self.rgb(0.063, 0.224, 0.420) : Self.rgb(0.086, 0.310, 0.557),
                buttonLip: d ? Self.rgb(0.039, 0.153, 0.302) : Self.rgb(0.055, 0.224, 0.420), buttonFg: .white,
                sparklePrimary: Self.rgb(0.545, 0.922, 1.000), sparkleSecondary: Self.rgb(0.988, 0.827, 0.310)
            )
        case .protocolFlowCleared:
            return CelebrationBannerPalette(
                bgTop: d ? Self.rgb(0.353, 0.251, 0.690) : Self.rgb(0.478, 0.361, 0.886),
                bgBottom: d ? Self.rgb(0.275, 0.188, 0.569) : Self.rgb(0.388, 0.275, 0.792),
                edgeAccent: Color.white.opacity(0.24), headline: .white, body: body, badgeBg: badgeBg, badgeFg: .white,
                buttonFace: d ? Self.rgb(0.200, 0.129, 0.443) : Self.rgb(0.267, 0.173, 0.596),
                buttonLip: d ? Self.rgb(0.137, 0.082, 0.325) : Self.rgb(0.188, 0.114, 0.451), buttonFg: .white,
                sparklePrimary: Self.rgb(0.988, 0.835, 0.349), sparkleSecondary: Self.rgb(0.667, 0.957, 0.867)
            )
        case .comebackVictory:
            return CelebrationBannerPalette(
                bgTop: d ? Self.rgb(0.690, 0.220, 0.286) : Self.rgb(0.902, 0.361, 0.420),
                bgBottom: d ? Self.rgb(0.561, 0.161, 0.224) : Self.rgb(0.816, 0.263, 0.333),
                edgeAccent: Color.white.opacity(0.24), headline: .white, body: body, badgeBg: badgeBg, badgeFg: .white,
                buttonFace: d ? Self.rgb(0.435, 0.106, 0.161) : Self.rgb(0.608, 0.153, 0.220),
                buttonLip: d ? Self.rgb(0.314, 0.067, 0.110) : Self.rgb(0.455, 0.102, 0.157), buttonFg: .white,
                sparklePrimary: Self.rgb(0.996, 0.839, 0.345), sparkleSecondary: Color.white.opacity(0.92)
            )
        case .gentleWrongAnswer:
            return CelebrationBannerPalette(
                bgTop: d ? Self.rgb(0.643, 0.282, 0.173) : Self.rgb(0.855, 0.424, 0.275),
                bgBottom: d ? Self.rgb(0.525, 0.212, 0.125) : Self.rgb(0.769, 0.341, 0.204),
                edgeAccent: Color.white.opacity(0.22), headline: .white, body: body, badgeBg: badgeBg, badgeFg: .white,
                buttonFace: d ? Self.rgb(0.408, 0.145, 0.075) : Self.rgb(0.569, 0.212, 0.106),
                buttonLip: d ? Self.rgb(0.294, 0.098, 0.047) : Self.rgb(0.427, 0.149, 0.067), buttonFg: .white,
                sparklePrimary: Self.rgb(1.000, 0.875, 0.569), sparkleSecondary: Color.white.opacity(0.84)
            )
        }
    }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }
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
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let depressed = configuration.isPressed
        let offsetY: CGFloat = depressed && !reduceMotion ? 3.5 : 0

        configuration.label
            .background { shape.fill(faceColor) }
            .clipShape(shape)
            .overlay { shape.strokeBorder(Color.white.opacity(0.16), lineWidth: 1) }
            .offset(y: offsetY)
            .opacity(depressed && reduceMotion ? 0.86 : 1.0)
            .background { shape.fill(lipColor).offset(y: 4) }
            .padding(.bottom, 4)
            .contentShape(.rect)
            .animation(SharedDesignTokens.snappySpring(reduceMotion: reduceMotion), value: depressed)
    }
}

/// Signature Screenshot-2 ribbon confetti & sparkle burst radiating around the breakout panda.
public struct CelebrationSparkleBurstView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let primary: Color
    private let secondary: Color
    private let triggerID: String
    private let isGentle: Bool
    @State private var burstExpanded = false

    public init(primary: Color, secondary: Color, triggerID: String, isGentle: Bool = false) {
        self.primary = primary; self.secondary = secondary; self.triggerID = triggerID; self.isGentle = isGentle
    }

    public var body: some View {
        let s: CGFloat = (burstExpanded || reduceMotion) ? 1.0 : 0.35
        ZStack {
            if isGentle {
                Circle().fill(primary.opacity(0.85)).frame(width: 8, height: 8).offset(x: -74 * s, y: -22 * s)
                Circle().fill(secondary.opacity(0.75)).frame(width: 6, height: 6).offset(x: 72 * s, y: -26 * s)
                sparkleGlyph("sparkle", size: 13, color: primary, x: -56 * s, y: -50 * s, deg: -10)
                sparkleGlyph("sparkle", size: 11, color: secondary, x: 58 * s, y: -46 * s, deg: 14)
            } else {
                ribbonStroke(primary, width: 5, x: -72 * s, y: -46 * s, deg: -26)
                ribbonStroke(primary, width: 5, x: 70 * s, y: -48 * s, deg: 28)
                ribbonDash(secondary, w: 18, h: 4.5, x: -84 * s, y: -8 * s, deg: -18)
                ribbonDash(primary, w: 16, h: 4.5, x: 84 * s, y: -6 * s, deg: 18)
                ribbonDash(primary, w: 14, h: 4, x: -74 * s, y: 26 * s, deg: -36)
                ribbonDash(secondary, w: 15, h: 4, x: 74 * s, y: 24 * s, deg: 34)
                ribbonDash(primary, w: 12, h: 4, x: -24 * s, y: -74 * s, deg: -72)
                ribbonDash(secondary, w: 12, h: 4, x: 26 * s, y: -72 * s, deg: 70)
                sparkleGlyph("sparkle", size: 14, color: primary, x: -52 * s, y: -66 * s, deg: -12)
                sparkleGlyph("sparkle", size: 13, color: secondary, x: 54 * s, y: -64 * s, deg: 15)
                Circle().fill(primary).frame(width: 6, height: 6).offset(x: -88 * s, y: -30 * s)
                Circle().fill(secondary).frame(width: 6, height: 6).offset(x: 88 * s, y: -28 * s)
                Circle().fill(primary.opacity(0.9)).frame(width: 5, height: 5).offset(x: 64 * s, y: 42 * s)
                Circle().fill(secondary.opacity(0.9)).frame(width: 5, height: 5).offset(x: -64 * s, y: 40 * s)
            }
        }
        .opacity(burstExpanded || reduceMotion ? 1.0 : 0.0)
        .onAppear { triggerBurst() }
        .onChange(of: triggerID) { _, _ in triggerBurst() }
        .accessibilityHidden(true)
    }

    private func ribbonStroke(_ color: Color, width: CGFloat, x: CGFloat, y: CGFloat, deg: Double) -> some View {
        CelebrationRibbonWaveShape()
            .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            .frame(width: 14, height: 30)
            .rotationEffect(.degrees(deg))
            .offset(x: x, y: y)
    }

    private func ribbonDash(_ color: Color, w: CGFloat, h: CGFloat, x: CGFloat, y: CGFloat, deg: Double) -> some View {
        Capsule()
            .fill(color)
            .frame(width: w, height: h)
            .rotationEffect(.degrees(deg))
            .offset(x: x, y: y)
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

private struct CelebrationRibbonWaveShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX - 4, y: rect.minY))
        path.addCurve(
            to: CGPoint(x: rect.midX + 4, y: rect.midY),
            control1: CGPoint(x: rect.maxX + 2, y: rect.height * 0.18),
            control2: CGPoint(x: rect.minX - 2, y: rect.height * 0.36)
        )
        path.addCurve(
            to: CGPoint(x: rect.midX - 3, y: rect.maxY),
            control1: CGPoint(x: rect.maxX + 2, y: rect.height * 0.68),
            control2: CGPoint(x: rect.minX - 2, y: rect.height * 0.86)
        )
        return path
    }
}
