import CoreHaptics
import Detection
import Foundation
import os

/// Plays the alert vibrations (AlertHaptics) with Core Haptics. Core Haptics only plays while the
/// app is on screen (Apple stops the engine when the app goes to the background), so this is the
/// in-app path; outside the app the notification's own buzz is what the user feels.
@MainActor
final class HapticPlayer {
    static let shared = HapticPlayer()

    private nonisolated static let log = Logger(subsystem: "edu.utexas.convergent.soundring", category: "haptics")
    private var engine: CHHapticEngine?
    private var player: CHHapticPatternPlayer?

    /// False on the Simulator and on iPhones without a Taptic Engine.
    let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

    /// Settings → "Vibration patterns".
    var enabled: Bool { UserDefaults.standard.object(forKey: SettingKey.wristbandHaptics) as? Bool ?? true }

    /// How urgent sounds tell their direction (Settings → Vibration Lab).
    var scheme: HapticScheme {
        HapticScheme(rawValue: UserDefaults.standard.string(forKey: SettingKey.hapticScheme) ?? "") ?? .clockCount
    }

    /// A live alert: respects the setting and the chosen scheme.
    func alert(_ kind: NotificationPolicy.Kind, azimuthDeg: Float?) {
        guard enabled else { return }
        play(AlertHaptics.pattern(for: kind, azimuthDeg: azimuthDeg, scheme: scheme))
    }

    /// Plays now, cutting off whatever is still playing (the newest alert wins).
    func play(_ pulses: [HapticPulse]) {
        guard supported, !pulses.isEmpty else { return }
        do {
            let engine = try engine ?? Self.makeEngine()
            self.engine = engine
            try engine.start()      // a no-op when running; needed after auto-shutdown or a reset
            try? player?.stop(atTime: CHHapticTimeImmediate)
            let p = try engine.makePlayer(with: Self.pattern(pulses))
            try p.start(atTime: CHHapticTimeImmediate)
            player = p
        } catch {
            Self.log.error("haptic failed: \(error.localizedDescription, privacy: .public)")
            engine = nil            // rebuild next time
        }
    }

    /// Nonisolated so the handlers, which Core Haptics calls on its own queue, aren't main-actor closures.
    private nonisolated static func makeEngine() throws -> CHHapticEngine {
        let e = try CHHapticEngine()
        e.playsHapticsOnly = true           // no audio: lower latency
        e.isAutoShutdownEnabled = true      // sleeps between alerts; play() restarts it
        e.stoppedHandler = { reason in
            log.info("haptic engine stopped: \(reason.rawValue, privacy: .public)")
        }
        e.resetHandler = {}                 // play() starts it again and makes a new player each time
        return e
    }

    private nonisolated static func pattern(_ pulses: [HapticPulse]) throws -> CHHapticPattern {
        var curves: [CHHapticParameterCurve] = []
        let events = pulses.map { p -> CHHapticEvent in
            let params = [CHHapticEventParameter(parameterID: .hapticIntensity, value: p.intensity),
                          CHHapticEventParameter(parameterID: .hapticSharpness, value: p.sharpness)]
            if p.isTap {
                return CHHapticEvent(eventType: .hapticTransient, parameters: params, relativeTime: p.start)
            }
            if p.attack > 0 || p.release > 0 {
                // Fade in and out by scaling intensity; back to full right after so later pulses aren't muted.
                let pts: [(Double, Float)] = [(0, p.attack > 0 ? 0 : 1), (p.attack, 1),
                                              (p.duration - p.release, 1), (p.duration, p.release > 0 ? 0 : 1),
                                              (p.duration + 0.01, 1)]
                curves.append(CHHapticParameterCurve(
                    parameterID: .hapticIntensityControl,
                    controlPoints: pts.map { .init(relativeTime: $0.0, value: $0.1) },
                    relativeTime: p.start))
            }
            return CHHapticEvent(eventType: .hapticContinuous, parameters: params,
                                 relativeTime: p.start, duration: p.duration)
        }
        return try CHHapticPattern(events: events, parameterCurves: curves)
    }
}
