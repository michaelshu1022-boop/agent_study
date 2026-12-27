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
