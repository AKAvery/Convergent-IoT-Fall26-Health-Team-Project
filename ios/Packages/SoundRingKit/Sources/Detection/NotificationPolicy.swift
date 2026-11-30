import Foundation
import Models

/// Decides which sounds are worth a push notification. Pure logic (no UserNotifications import),
/// so it is unit-tested. The rules, in the order they are checked (docs/notifications.md):
///
/// 1. Only things you'd want to be interrupted for: the urgent labels (siren, alarm, car horn,
///    glass breaking), a baby crying, and someone saying your name. Dogs, knocks, appliances,
///    footsteps, claps and speech are never pushed; they stay on the Live screen.
/// 2. Not for sounds the user muted.
/// 3. Confident enough, and (except for sudden sounds) it has lasted a moment, so one stray
///    detector hit doesn't buzz the phone.
/// 4. One push per sound, then a per-kind cool-down: a siren that lasts two minutes, or a baby that
///    cries in bursts, is one notification, not twenty.
/// 5. Baby-cry pushes share a rate cap, so a restless night can't flood the phone. Urgent sounds
///    and names are not capped (only their own cool-down).
public struct NotificationPolicy: Sendable {
    public enum Kind: Hashable, Sendable {
        case sound(SoundLabel)
        case name
    }

    public struct Decision: Equatable, Sendable {
        public let kind: Kind
        /// Urgent pushes use the loud, time-sensitive style; the rest are normal.
        public let urgent: Bool
        public let azimuthDeg: Float?
    }

    public struct Tuning: Sendable {
        public var minConfidence: Float = 0.6
        /// How long a sound must have lasted before it is pushed.
        public var sustainS: Double = 0.5
        /// Sounds that are over in a fraction of a second: pushed on the first confident hit.
        public var suddenLabels: Set<SoundLabel> = [.glassBreak, .carHorn]
        public var urgentCooldownS: Double = 60
        public var babyCooldownS: Double = 180
        public var nameCooldownS: Double = 20
        /// Non-urgent pushes (baby) allowed per window.
        public var maxNonUrgent = 4
        public var windowS: Double = 600
        public init() {}
    }

    public var tuning: Tuning
    private var notifiedEvents: Set<UUID> = []
    private var lastPushed: [Kind: Date] = [:]
    private var nonUrgentTimes: [Date] = []

    public init(tuning: Tuning = Tuning()) { self.tuning = tuning }

    /// Call on every event snapshot. Returns the pushes to send now (usually none).
    /// `appInForeground`: the Live screen already shows everything, so nothing is pushed.
    public mutating func evaluate(events: [SoundEvent], muted: Set<SoundLabel>,
                                  appInForeground: Bool, now: Date) -> [Decision] {
        // Forget events that have left the snapshot.
        notifiedEvents.formIntersection(events.map(\.id))
        guard !appInForeground else { return [] }

        var out: [Decision] = []
        for e in events where e.isActive && !notifiedEvents.contains(e.id) {
            let urgent = e.isUrgent
            guard urgent || e.categories.contains(.babies), !muted.contains(e.label) else { continue }
            guard e.confidence >= tuning.minConfidence else { continue }
            let sudden = tuning.suddenLabels.contains(e.label)
            guard sudden || now.timeIntervalSince(e.startedAt) >= tuning.sustainS else { continue }
            if let d = admit(.sound(e.label), urgent: urgent, azimuth: e.azimuthDeg, now: now) {
                notifiedEvents.insert(e.id)
                out.append(d)
            }
        }
        return out
    }

    /// Someone said the wearer's name. Urgent style (it is meant for them, right now), with
    /// its own short cool-down and no repeat while they keep talking.
    public mutating func evaluateName(azimuthDeg: Float?, appInForeground: Bool, now: Date) -> Decision? {
        guard !appInForeground else { return nil }
        return admit(.name, urgent: true, azimuth: azimuthDeg, now: now)
    }

    private mutating func admit(_ kind: Kind, urgent: Bool, azimuth: Float?, now: Date) -> Decision? {
        if let last = lastPushed[kind], now.timeIntervalSince(last) < cooldown(kind) { return nil }
        if !urgent {
            nonUrgentTimes.removeAll { now.timeIntervalSince($0) >= tuning.windowS }
            guard nonUrgentTimes.count < tuning.maxNonUrgent else { return nil }
            nonUrgentTimes.append(now)
        }
        lastPushed[kind] = now
        return Decision(kind: kind, urgent: urgent, azimuthDeg: azimuth)
    }

    private func cooldown(_ kind: Kind) -> Double {
        switch kind {
        case .name: tuning.nameCooldownS
        case .sound(.babyCry): tuning.babyCooldownS
        case .sound: tuning.urgentCooldownS
        }
    }

    /// "in front of you", "behind you", "to your left", "to your right", or "nearby" (no direction).
    /// Azimuth: 0 = front, 90 = right, 180 = behind, 270 = left (see Azimuth).
    public static func directionPhrase(_ azimuthDeg: Float?) -> String {
        guard let a = azimuthDeg else { return "nearby" }
        switch Azimuth.normalized(a) {
        case 315..<360, 0..<45: return "in front of you"
        case 45..<135: return "to your right"
        case 135..<225: return "behind you"
        default: return "to your left"
        }
    }
}
