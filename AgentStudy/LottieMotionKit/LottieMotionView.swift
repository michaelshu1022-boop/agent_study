import Combine
import Foundation
import SwiftUI
#if canImport(Lottie)
@preconcurrency import Lottie
#endif

/// Main-app-only SwiftUI view rendering a CoreAnimation-backed Lottie micro-animation
/// with dynamic 9-world Display P3 recoloring and automatic static fallback for
/// Reduce Motion, Low Power Mode, or missing bundle resources.
public struct LottieMotionView: View {
    public let asset: LottieMotionAsset
    public let themeKey: String
    public let playbackTrigger: Int
    public let size: CGFloat
    public let accessibilityLabel: String?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.self) private var environment
    @Environment(\.colorScheme) private var colorScheme
    @State private var isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

    public init(
        asset: LottieMotionAsset,
        themeKey: String,
        playbackTrigger: Int = 0,
        size: CGFloat = 64,
        accessibilityLabel: String? = nil
    ) {
        self.asset = asset
        self.themeKey = themeKey
        self.playbackTrigger = playbackTrigger
        self.size = size
        self.accessibilityLabel = accessibilityLabel
    }

    public var body: some View {
        motionContent
            .frame(width: size, height: size)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityLabel ?? asset.displayTitle)
            .task {
                LottieMotionPolicy.applyCacheBudgetIfNeeded()
            }
            .onReceive(
                NotificationCenter.default
                    .publisher(for: .NSProcessInfoPowerStateDidChange)
                    .receive(on: RunLoop.main)
            ) { _ in
                isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
    }

    private var shouldRenderStaticFallback: Bool {
        LottieMotionPolicy.shouldUseStaticFallback(
            reduceMotion: reduceMotion,
            isLowPowerMode: isLowPowerMode
        )
    }

    private var colorSchemeTag: String {
        colorScheme == .dark ? "dark" : "light"
    }

    private var themeRenderIdentity: String {
        "\(asset.rawValue)-\(themeKey)-\(colorSchemeTag)"
    }

    private var resolvedAccentRGBA: (red: Double, green: Double, blue: Double, alpha: Double) {
        let palette = SharedDesignTokens.spacePalette(for: themeKey)
        return LottieMotionPolicy.resolvedRGBA(for: palette.accent, in: environment)
    }

    @ViewBuilder
    private var motionContent: some View {
        #if canImport(Lottie)
        if !shouldRenderStaticFallback,
           let animation = loadBundledAnimation() {
            let rgba = resolvedAccentRGBA
            LottieView(animation: animation)
                .configuration(LottieConfiguration(renderingEngine: .coreAnimation))
                .valueProvider(
                    ColorValueProvider(
                        LottieColor(r: rgba.red, g: rgba.green, b: rgba.blue, a: rgba.alpha)
                    ),
                    for: AnimationKeypath(keypath: asset.accentKeypath)
                )
                .playing(loopMode: .playOnce)
                .reloadAnimationTrigger(playbackTrigger)
                .resizable()
                .scaledToFit()
                .id(themeRenderIdentity)
        } else {
            LottieFallbackGraphicView(asset: asset, themeKey: themeKey, size: size)
        }
        #else
        LottieFallbackGraphicView(asset: asset, themeKey: themeKey, size: size)
        #endif
    }

    #if canImport(Lottie)
    private func loadBundledAnimation() -> LottieAnimation? {
        LottieAnimation.named(asset.resourceName, bundle: .main)
            ?? LottieAnimation.named(asset.resourceName, bundle: .main, subdirectory: "Lottie")
    }
    #endif
}
