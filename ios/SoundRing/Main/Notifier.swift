import Detection
import Foundation
import Models
import UIKit
import UserNotifications

/// Gives the alerts `NotificationPolicy` approves. The policy decides *whether*; this decides *how*:
/// with the app on screen, a vibration pattern (HapticPlayer, Settings → Vibration patterns); with it
/// in the background, a push notification (Settings → Notifications).
/// One notification per kind of sound (the request id is the kind), so a re-fire replaces the
/// banner instead of stacking a second one.
@MainActor
final class Notifier {
    static let shared = Notifier()

    private var policy = NotificationPolicy()
    private let center = UNUserNotificationCenter.current()

    private var pushEnabled: Bool {
        UserDefaults.standard.object(forKey: SettingKey.pushAlerts) as? Bool ?? true
    }

    private var inForeground: Bool { UIApplication.shared.applicationState == .active }

    /// Asks for permission the first time (the system only shows the prompt once).
    func requestPermission() {
        Task { _ = try? await center.requestAuthorization(options: [.alert, .sound]) }
    }

    func eventsChanged(_ events: [SoundEvent]) {
        let muted = MutedSounds.parse(UserDefaults.standard.string(forKey: SettingKey.mutedSounds) ?? "")
        for d in policy.evaluate(events: events, muted: muted, now: Date()) { deliver(d) }
    }

    func nameHeard(azimuthDeg: Float?) {
        if let d = policy.evaluateName(azimuthDeg: azimuthDeg, now: Date()) { deliver(d) }
    }

    private func deliver(_ d: NotificationPolicy.Decision) {
        if inForeground {
            HapticPlayer.shared.alert(d.kind, azimuthDeg: d.azimuthDeg)
        } else if pushEnabled {
            send(d)
        }
    }

    private func send(_ d: NotificationPolicy.Decision) {
        let content = UNMutableNotificationContent()
        let where_ = NotificationPolicy.directionPhrase(d.azimuthDeg)
        switch d.kind {
        case .name:
            content.title = "Someone said your name"     // never the words themselves: lock screens are public
            content.body = String(where_.prefix(1)).uppercased() + String(where_.dropFirst())
        case .sound(let label):
            let title = SoundCue.look[label]?.title ?? "Sound"
            content.title = title
            content.body = "\(title) \(where_)"
        }
        content.sound = .default      // not .defaultCritical: that needs Apple's critical-alert entitlement
        // .timeSensitive breaks through Focus; it needs the "Time Sensitive Notifications" capability,
        // without which iOS treats it as a normal notification.
        content.interruptionLevel = d.urgent ? .timeSensitive : .active
        let id: String = switch d.kind {
        case .name: "name"
        case .sound(let label): label.rawValue
        }
        content.threadIdentifier = id
        center.add(UNNotificationRequest(identifier: id, content: content, trigger: nil))
    }
}
