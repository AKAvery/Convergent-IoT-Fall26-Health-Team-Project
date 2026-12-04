import AudioToolbox
import CoreHaptics
import Detection
import Foundation
import Models
import UIKit

/// A short buzz on the phone instead of a notification banner. `NotificationPolicy` still decides
/// *whether* (urgent sounds, a baby crying, your name; confidence, cool-downs, rate cap), so a long
/// siren is one buzz, not a stream of them. This only picks the pattern and plays it.
///
/// Three patterns, each a chime (a tap that rings out and fades) with uneven spacing, so they can
/// be told apart by rhythm without looking:
///   your name:      da-da ... dum            two quick notes, a pause, a long soft one
///   urgent sounds:  DUM ..... da-da-da       one strong ringing note, a pause, a quick rising triplet
///   everything else: a bouncing ball   four soft taps that speed up as they fade
///
/// With the app open it plays through Core Haptics. In the background (the Bluetooth link keeps the
/// app running) iOS blocks Core Haptics, so it falls back to the plain system vibration, which has
/// no custom pattern.
@MainActor
final class Buzzer {
    static let shared = Buzzer()

    private var policy = NotificationPolicy()
    private var engine: CHHapticEngine?

    private var enabled: Bool {
        UserDefaults.standard.object(forKey: SettingKey.phoneVibration) as? Bool ?? true
    }

    func eventsChanged(_ events: [SoundEvent]) {
        guard enabled else { return }
        let muted = MutedSounds.parse(UserDefaults.standard.string(forKey: SettingKey.mutedSounds) ?? "")
        // appInForeground: false. The Live screen is a dial you may not be looking at, so buzz anyway.
        for d in policy.evaluate(events: events, muted: muted, appInForeground: false, now: Date()) {
            buzz(Self.pattern(for: d))
        }
    }

    func nameHeard(azimuthDeg: Float?) {
        guard enabled,
              let d = policy.evaluateName(azimuthDeg: azimuthDeg, appInForeground: false, now: Date())
        else { return }
        buzz(Self.pattern(for: d))
    }

    // MARK: - Patterns

    /// One chime note: a sharp tap at `at`, then (if `ringS` > 0) a soft hum that fades over `ringS`.
    private struct Note {
        let at: TimeInterval
        let intensity: Float
        let sharpness: Float
        var ringS: TimeInterval = 0
    }

    private static func pattern(for d: NotificationPolicy.Decision) -> [Note] {
        if d.kind == .name {
            return [Note(at: 0, intensity: 0.5, sharpness: 0.6),
                    Note(at: 0.12, intensity: 0.7, sharpness: 0.7),
                    Note(at: 0.65, intensity: 0.9, sharpness: 0.3, ringS: 0.35)]
        }
        if d.urgent {
            return [Note(at: 0, intensity: 1, sharpness: 0.8, ringS: 0.4),
                    Note(at: 0.8, intensity: 0.6, sharpness: 0.7),
                    Note(at: 0.92, intensity: 0.8, sharpness: 0.8),
                    Note(at: 1.04, intensity: 1, sharpness: 0.9)]
        }
        // A bouncing ball: four taps that speed up while fading. iOS's own alerts are a single tap
        // or an even double/triple, so this uneven, accelerating roll isn't mistaken for them.
        return [Note(at: 0, intensity: 0.8, sharpness: 0.4),
                Note(at: 0.36, intensity: 0.65, sharpness: 0.4),
                Note(at: 0.62, intensity: 0.5, sharpness: 0.4),
                Note(at: 0.78, intensity: 0.35, sharpness: 0.4)]
    }

    // MARK: - Playing

    private func buzz(_ notes: [Note]) {
        if UIApplication.shared.applicationState == .active, play(notes) { return }
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    /// Core Haptics. False if this device or the current app state can't do it.
    private func play(_ notes: [Note]) -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        do {
            let engine = try CHHapticEngine()
            var events: [CHHapticEvent] = []
            for n in notes {
                events.append(CHHapticEvent(
                    eventType: .hapticTransient,
                    parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: n.intensity),
                                 CHHapticEventParameter(parameterID: .hapticSharpness, value: n.sharpness)],
                    relativeTime: n.at))
                if n.ringS > 0 {
                    // The ring: soft, dull, and fading to nothing (sustained 0 + decay), like a struck bell.
                    events.append(CHHapticEvent(
                        eventType: .hapticContinuous,
                        parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: n.intensity * 0.5),
                                     CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.1),
                                     CHHapticEventParameter(parameterID: .sustained, value: 0),
                                     CHHapticEventParameter(parameterID: .decayTime, value: Float(n.ringS))],
                        relativeTime: n.at, duration: n.ringS))
                }
            }
            try engine.start()
            let player = try engine.makePlayer(with: CHHapticPattern(events: events, parameters: []))
            try player.start(atTime: CHHapticTimeImmediate)
            self.engine = engine            // keep it alive while the pattern plays
            engine.notifyWhenPlayersFinished { _ in .stopEngine }
            return true
        } catch {
            return false
        }
    }
}
