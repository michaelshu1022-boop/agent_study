import Foundation
import Observation
import SwiftUI

/// User preference store controlling tactile haptic feedback (`sensoryFeedback`) across the app.
/// Mirrors `SoundEffectEngine`'s persistence contract while exposing a `nonisolated` read path
/// so SwiftUI `.sensoryFeedback` closures stay strictly Swift 6 concurrency-safe.
@MainActor
@Observable
public final class HapticFeedbackPreferences {
    public static let shared = HapticFeedbackPreferences()
    public nonisolated static let enabledDefaultsKey = "agentstudy.hapticsEnabled"

    public var isEnabled: Bool = (UserDefaults.standard.object(forKey: HapticFeedbackPreferences.enabledDefaultsKey) as? Bool) ?? true {
        didSet {
            if isEnabled != oldValue {
                UserDefaults.standard.set(isEnabled, forKey: HapticFeedbackPreferences.enabledDefaultsKey)
            }
        }
    }

    public init() {}

    public func setEnabled(_ enabled: Bool) {
        guard isEnabled != enabled else { return }
        isEnabled = enabled
    }

    /// Thread-safe `nonisolated` read used inside SwiftUI `.sensoryFeedback` predicates.
    public nonisolated static var isEnabled: Bool {
        (UserDefaults.standard.object(forKey: enabledDefaultsKey) as? Bool) ?? true
    }
}

public extension View {
    /// Emits `feedback` whenever `trigger` changes, gated by `HapticFeedbackPreferences.isEnabled`.
    func appSensoryFeedback<T: Equatable>(
        _ feedback: SensoryFeedback,
        trigger: T
    ) -> some View {
        sensoryFeedback(feedback, trigger: trigger) { _, _ in
            HapticFeedbackPreferences.isEnabled
        }
    }

    /// Emits `feedback` when `trigger` changes and `condition` returns `true`,
    /// gated by `HapticFeedbackPreferences.isEnabled`.
    func appSensoryFeedback<T: Equatable>(
        _ feedback: SensoryFeedback,
        trigger: T,
        condition: @escaping (T, T) -> Bool
    ) -> some View {
        sensoryFeedback(feedback, trigger: trigger) { oldValue, newValue in
            HapticFeedbackPreferences.isEnabled && condition(oldValue, newValue)
        }
    }

    /// Emits dynamic sensory feedback computed from `(oldValue, newValue)`,
    /// gated by `HapticFeedbackPreferences.isEnabled`.
    func appSensoryFeedback<T: Equatable>(
        trigger: T,
        _ feedback: @escaping (T, T) -> SensoryFeedback?
    ) -> some View {
        sensoryFeedback(trigger: trigger) { oldValue, newValue in
            HapticFeedbackPreferences.isEnabled ? feedback(oldValue, newValue) : nil
        }
    }
}
