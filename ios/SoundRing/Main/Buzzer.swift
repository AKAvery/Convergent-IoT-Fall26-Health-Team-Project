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
/// The pattern depends on the sound, so it can be told apart without looking:
///   siren / alarm: three firm taps      glass breaking: one sharp tap     car horn: two quick taps
///   your name: a double tap             baby crying: two soft, slow pulses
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
            buzz(d.kind)
        }
    }

    func nameHeard(azimuthDeg: Float?) {
        guard enabled,
              let d = policy.evaluateName(azimuthDeg: azimuthDeg, appInForeground: false, now: Date())
        else { return }
        buzz(d.kind)
    }

    // MARK: - Patterns

    private struct Tap {
        let at: TimeInterval
        let intensity: Float
        let sharpness: Float
    }

    private static func taps(for kind: NotificationPolicy.Kind) -> [Tap] {
        switch kind {
        case .name:
            [Tap(at: 0, intensity: 0.7, sharpness: 0.6), Tap(at: 0.15, intensity: 0.7, sharpness: 0.6)]
        case .sound(.siren), .sound(.alarm):
            [Tap(at: 0, intensity: 0.8, sharpness: 0.7), Tap(at: 0.2, intensity: 0.8, sharpness: 0.7),
             Tap(at: 0.4, intensity: 0.8, sharpness: 0.7)]
        case .sound(.glassBreak):
            [Tap(at: 0, intensity: 1, sharpness: 1)]
        case .sound(.carHorn):
            [Tap(at: 0, intensity: 0.8, sharpness: 0.8), Tap(at: 0.12, intensity: 0.8, sharpness: 0.8)]
        case .sound(.babyCry):
            [Tap(at: 0, intensity: 0.35, sharpness: 0.2), Tap(at: 0.45, intensity: 0.35, sharpness: 0.2)]
        case .sound:
            [Tap(at: 0, intensity: 0.6, sharpness: 0.5)]
        }
    }

    // MARK: - Playing

    private func buzz(_ kind: NotificationPolicy.Kind) {
        if UIApplication.shared.applicationState == .active, play(Self.taps(for: kind)) { return }
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
    }

    /// Core Haptics. False if this device or the current app state can't do it.
    private func play(_ taps: [Tap]) -> Bool {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return false }
        do {
            let engine = try CHHapticEngine()
            let events = taps.map {
                CHHapticEvent(eventType: .hapticTransient,
                              parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: $0.intensity),
                                           CHHapticEventParameter(parameterID: .hapticSharpness, value: $0.sharpness)],
                              relativeTime: $0.at)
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
