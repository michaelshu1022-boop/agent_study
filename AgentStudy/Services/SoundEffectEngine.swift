import Foundation
import Observation
#if canImport(AVFoundation)
import AVFoundation
#endif

/// Tactile, musical study sound cues synthesized in-memory for instant zero-bundle-bloat playback.
public enum StudySoundEffect: String, CaseIterable, Hashable, Sendable {
    case answerCorrect
    case comboStreak
    case answerGentleMiss
    case cardFlip
    case lessonComplete
    case buttonTap
}

/// Synthesizes warm marimba-chime 16-bit mono PCM WAV audio in memory and plays it through
/// an `.ambient` `AVAudioSession` so hardware mute switches and background music are always respected.
@MainActor
@Observable
public final class SoundEffectEngine {
    public static let shared = SoundEffectEngine()
    public static let enabledDefaultsKey = "agentstudy.soundEffectsEnabled"

    private static let sampleRate: Double = 44_100.0
    private static let maxConcurrentPlayers = 8

    public var isEnabled: Bool = (UserDefaults.standard.object(forKey: SoundEffectEngine.enabledDefaultsKey) as? Bool) ?? true {
        didSet {
            if isEnabled != oldValue {
                UserDefaults.standard.set(isEnabled, forKey: SoundEffectEngine.enabledDefaultsKey)
            }
        }
    }

    @ObservationIgnored private var wavCache: [String: Data] = [:]
    #if canImport(AVFoundation)
    @ObservationIgnored private var activePlayers: [AVAudioPlayer] = []
    @ObservationIgnored private var didConfigureAudioSession = false
    #endif

    public init() {}

    public func setEnabled(_ enabled: Bool) {
        guard isEnabled != enabled else { return }
        isEnabled = enabled
    }

    public func play(_ effect: StudySoundEffect, comboLevel: Int = 0) {
        guard isEnabled else { return }
        let clampedCombo = effect == .comboStreak ? min(5, max(0, comboLevel)) : 0
        let cacheKey = effect == .comboStreak ? "\(effect.rawValue)-\(clampedCombo)" : effect.rawValue
        let wavData: Data
        if let cached = wavCache[cacheKey] {
            wavData = cached
        } else {
            let generated = Self.synthesizeWAV(for: effect, comboLevel: clampedCombo)
            wavCache[cacheKey] = generated
            wavData = generated
        }
        playWAVData(wavData)
    }

    // MARK: - Playback & Session Management

    #if canImport(AVFoundation)
    private func configureAudioSessionIfNeeded() {
        guard !didConfigureAudioSession else { return }
        didConfigureAudioSession = true
        #if os(iOS) || os(tvOS) || os(watchOS) || os(visionOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        #endif
    }

    private func playWAVData(_ data: Data) {
        configureAudioSessionIfNeeded()
        activePlayers.removeAll { !$0.isPlaying }
        if activePlayers.count >= Self.maxConcurrentPlayers {
            activePlayers.first?.stop()
            activePlayers.removeFirst()
        }
        guard let player = try? AVAudioPlayer(data: data) else { return }
        player.prepareToPlay()
        if player.play() {
            activePlayers.append(player)
        }
    }
    #else
    private func playWAVData(_ data: Data) {
        _ = data
    }
    #endif

    // MARK: - Musical Marimba-Chime PCM Synthesis

    private struct MarimbaNote: Sendable {
        let frequency: Double
        let startTime: Double
        let duration: Double
        let gain: Double
        let harmonicMix: Double
        let attack: Double
        let decayRate: Double
    }

    private static func synthesizeWAV(for effect: StudySoundEffect, comboLevel: Int) -> Data {
        let samples: [Double] = switch effect {
        case .answerCorrect:
            // Crisp warm ascending major third (C5 -> E5, ~220ms).
            renderNotes(
                totalDuration: 0.220,
                notes: [
                    MarimbaNote(frequency: 523.25, startTime: 0.000, duration: 0.135, gain: 0.42, harmonicMix: 0.22, attack: 0.004, decayRate: 18.0),
                    MarimbaNote(frequency: 659.25, startTime: 0.075, duration: 0.145, gain: 0.48, harmonicMix: 0.26, attack: 0.004, decayRate: 15.0)
                ]
            )

        case .comboStreak:
            // Bright joyful rising triad arpeggio (C5 -> E5 -> G5), transposing +1 semitone per combo level (0...5).
            renderComboTriad(comboLevel: comboLevel)

        case .answerGentleMiss:
            // Soft mellow descending whole-step nudge (D4 -> C4, low gain, never jarring).
            renderNotes(
                totalDuration: 0.260,
                notes: [
                    MarimbaNote(frequency: 293.66, startTime: 0.000, duration: 0.125, gain: 0.26, harmonicMix: 0.12, attack: 0.006, decayRate: 16.0),
                    MarimbaNote(frequency: 261.63, startTime: 0.095, duration: 0.165, gain: 0.22, harmonicMix: 0.10, attack: 0.006, decayRate: 14.0)
                ]
            )

        case .cardFlip:
            // Ultra-short crisp soft woody click (~35ms filtered impulse).
            renderWoodyCardFlip(duration: 0.035)

        case .lessonComplete:
            // Celebratory warm 4-note major-9th fanfare (C5 -> E5 -> G5 -> C6 with soft D6 ninth shimmer, ~520ms).
            renderNotes(
                totalDuration: 0.520,
                notes: [
                    MarimbaNote(frequency: 523.25, startTime: 0.000, duration: 0.180, gain: 0.34, harmonicMix: 0.22, attack: 0.004, decayRate: 14.0),
                    MarimbaNote(frequency: 659.25, startTime: 0.085, duration: 0.195, gain: 0.36, harmonicMix: 0.24, attack: 0.004, decayRate: 13.0),
                    MarimbaNote(frequency: 783.99, startTime: 0.170, duration: 0.220, gain: 0.40, harmonicMix: 0.26, attack: 0.004, decayRate: 11.5),
                    MarimbaNote(frequency: 1046.50, startTime: 0.255, duration: 0.265, gain: 0.44, harmonicMix: 0.28, attack: 0.004, decayRate: 9.5),
                    MarimbaNote(frequency: 1174.66, startTime: 0.270, duration: 0.250, gain: 0.14, harmonicMix: 0.16, attack: 0.006, decayRate: 11.0)
                ]
            )

        case .buttonTap:
            // Subtle soft tactile tick (~22ms).
            renderNotes(
                totalDuration: 0.022,
                notes: [
                    MarimbaNote(frequency: 780.0, startTime: 0.000, duration: 0.022, gain: 0.20, harmonicMix: 0.18, attack: 0.001, decayRate: 210.0)
                ]
            )
        }
        return encodePCM16WAV(samples: samples)
    }

    private static func renderComboTriad(comboLevel: Int) -> [Double] {
        let clamped = min(5, max(0, comboLevel))
        let pitchScale = pow(2.0, Double(clamped) / 12.0)
        return renderNotes(
            totalDuration: 0.330,
            notes: [
                MarimbaNote(frequency: 523.25 * pitchScale, startTime: 0.000, duration: 0.130, gain: 0.38, harmonicMix: 0.24, attack: 0.004, decayRate: 18.0),
                MarimbaNote(frequency: 659.25 * pitchScale, startTime: 0.068, duration: 0.145, gain: 0.42, harmonicMix: 0.26, attack: 0.004, decayRate: 16.0),
                MarimbaNote(frequency: 783.99 * pitchScale, startTime: 0.136, duration: 0.194, gain: 0.48, harmonicMix: 0.30, attack: 0.004, decayRate: 13.0)
            ]
        )
    }

    private static func renderNotes(totalDuration: Double, notes: [MarimbaNote]) -> [Double] {
        let frameCount = max(1, Int((totalDuration * sampleRate).rounded()))
        var buffer = [Double](repeating: 0.0, count: frameCount)
        let twoPi = 2.0 * Double.pi

        for note in notes {
            let startIndex = max(0, Int((note.startTime * sampleRate).rounded()))
            let noteFrames = max(1, Int((note.duration * sampleRate).rounded()))
            let endIndex = min(frameCount, startIndex + noteFrames)
            let releaseWindow = min(0.008, note.duration * 0.25)

            for idx in startIndex..<endIndex {
                let t = Double(idx - startIndex) / sampleRate
                let attackEnv = t < note.attack ? (0.5 - 0.5 * cos(Double.pi * t / max(0.0005, note.attack))) : 1.0
                let timeRemaining = note.duration - t
                let releaseEnv = timeRemaining < releaseWindow
                    ? max(0.0, 0.5 - 0.5 * cos(Double.pi * timeRemaining / max(0.0005, releaseWindow)))
                    : 1.0
                let decayEnv = exp(-note.decayRate * t)
                let fundamental = sin(twoPi * note.frequency * t)
                let secondHarmonic = note.harmonicMix * sin(twoPi * note.frequency * 2.0 * t) * exp(-note.decayRate * 1.8 * t)
                let shimmer = 0.05 * note.harmonicMix * sin(twoPi * note.frequency * 3.0 * t) * exp(-note.decayRate * 3.0 * t)
                buffer[idx] += note.gain * attackEnv * decayEnv * releaseEnv * (fundamental + secondHarmonic + shimmer)
            }
        }
        return buffer
    }

    private static func renderWoodyCardFlip(duration: Double) -> [Double] {
        let frameCount = max(1, Int((duration * sampleRate).rounded()))
        var buffer = [Double](repeating: 0.0, count: frameCount)
        let twoPi = 2.0 * Double.pi
        var prngState: UInt64 = 0x5EED_CAFE_1234_5678
        var lowpassNoise = 0.0

        for idx in 0..<frameCount {
            let t = Double(idx) / sampleRate
            prngState = prngState &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            let white = (Double(prngState >> 33) / Double(UInt32.max)) * 2.0 - 1.0
            lowpassNoise = 0.72 * lowpassNoise + 0.28 * white

            let attack = t < 0.0015 ? (t / 0.0015) : 1.0
            let tailFade = (duration - t) < 0.005 ? max(0.0, (duration - t) / 0.005) : 1.0
            let bodyEnv = exp(-140.0 * t)
            let transientEnv = exp(-260.0 * t)

            let woodBody = 0.62 * sin(twoPi * 410.0 * t) + 0.38 * sin(twoPi * 1160.0 * t)
            buffer[idx] = 0.28 * attack * tailFade * (bodyEnv * woodBody + 0.45 * transientEnv * lowpassNoise)
        }
        return buffer
    }

    // MARK: - 16-bit Mono PCM WAV Serialization

    private static func encodePCM16WAV(samples: [Double]) -> Data {
        let dataByteCount = UInt32(samples.count * MemoryLayout<Int16>.size)
        let chunkSize = UInt32(36) + dataByteCount
        let sampleRateUInt = UInt32(sampleRate)
        let byteRate = sampleRateUInt * 2

        var data = Data(capacity: 44 + Int(dataByteCount))
        data.append(contentsOf: [0x52, 0x49, 0x46, 0x46]) // "RIFF"
        appendLittleEndian(chunkSize, to: &data)
        data.append(contentsOf: [0x57, 0x41, 0x56, 0x45]) // "WAVE"
        data.append(contentsOf: [0x66, 0x6D, 0x74, 0x20]) // "fmt "
        appendLittleEndian(UInt32(16), to: &data)
        appendLittleEndian(UInt16(1), to: &data)
        appendLittleEndian(UInt16(1), to: &data)
        appendLittleEndian(sampleRateUInt, to: &data)
        appendLittleEndian(byteRate, to: &data)
        appendLittleEndian(UInt16(2), to: &data)
        appendLittleEndian(UInt16(16), to: &data)
        data.append(contentsOf: [0x64, 0x61, 0x74, 0x61]) // "data"
        appendLittleEndian(dataByteCount, to: &data)

        for rawSample in samples {
            let limited = tanh(rawSample)
            let clamped = max(-1.0, min(1.0, limited))
            let scaled = Int16((clamped * 32_767.0).rounded())
            appendLittleEndian(scaled, to: &data)
        }
        return data
    }

    private static func appendLittleEndian<T: FixedWidthInteger>(_ value: T, to data: inout Data) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { bytes in
            data.append(contentsOf: bytes)
        }
    }
}
