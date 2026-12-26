import Foundation
import SwiftUI
#if canImport(Lottie)
@preconcurrency import Lottie
#endif

/// Runtime policy and memory guardrails for main-app Lottie playback.
/// Strictly avoids UIKit/UIColor by resolving SwiftUI colors via iOS 17 `Color.resolve(in:)`.
public enum LottieMotionPolicy: Sendable {
    public static let maxCacheEntries: Int = 12
    public static let accentColorKeypath: String = "**.AccentFill.Color"

    @MainActor
    private static var hasAppliedCacheBudget = false

    /// Returns `true` when playback should bypass animation frames and present the static end-frame graphic.
    public static func shouldUseStaticFallback(
        reduceMotion: Bool,
        isLowPowerMode: Bool
    ) -> Bool {
        reduceMotion || isLowPowerMode
    }

    /// Resolves any dynamic SwiftUI `Color` (including Asset Catalog Display P3 light/dark tones)
    /// into normalized RGBA channels suitable for `LottieColor`.
    public static func resolvedRGBA(
        for color: Color,
        in environment: EnvironmentValues
    ) -> (red: Double, green: Double, blue: Double, alpha: Double) {
        let resolved = color.resolve(in: environment)
        return (
            red: clampChannel(Double(resolved.red)),
            green: clampChannel(Double(resolved.green)),
            blue: clampChannel(Double(resolved.blue)),
            alpha: clampChannel(Double(resolved.opacity))
        )
    }

    /// Caps Lottie's shared animation cache to protect 4 GB RAM devices such as iPad Pro 10.5" (iPadOS 17.7).
    @MainActor
    public static func applyCacheBudgetIfNeeded() {
        guard !hasAppliedCacheBudget else { return }
        hasAppliedCacheBudget = true
        #if canImport(Lottie)
        DefaultAnimationCache.sharedCache.cacheSize = maxCacheEntries
        #endif
    }

    private static func clampChannel(_ value: Double) -> Double {
        min(max(value, 0.0), 1.0)
    }
}
