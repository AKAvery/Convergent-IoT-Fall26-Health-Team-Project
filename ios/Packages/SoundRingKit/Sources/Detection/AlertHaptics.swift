import Foundation
import Models

/// Which side a sound came from, in the four directions the body pins cover.
/// Same buckets as `NotificationPolicy.directionPhrase`.
public enum AlertDirection: String, CaseIterable, Sendable {
    case front, right, back, left

    /// Azimuth: 0 = front, 90 = right, 180 = behind, 270 = left (see Azimuth). nil = no direction.
    public init?(azimuthDeg: Float?) {
        guard let a = azimuthDeg else { return nil }
        switch Azimuth.normalized(a) {
        case 315..<360, 0..<45: self = .front
        case 45..<135: self = .right
        case 135..<225: self = .back
        default: self = .left
        }
    }
}

/// Ways of telling the direction of an urgent sound by touch. The Vibration Lab compares them
/// blind; the winner becomes the only one. Research basis (docs/haptics.md): rhythm is the
/// tactile cue people recognise best, so every scheme encodes by rhythm, not strength.
public enum HapticScheme: String, CaseIterable, Identifiable, Sendable {
    /// Urgent taps, then 1, 2, 3 or 4 pulses, clockwise from the front.
    case clockCount
    /// Urgent taps, then a shape: long (front), long-short (right), short-short (back), short-long (left).
    case rhythmShapes
    /// Urgent taps only; the direction stays on screen and in the notification.
    case urgencyOnly

    public var id: Self { self }
    public var title: String {
        switch self {
        case .clockCount: "Clock count"
        case .rhythmShapes: "Rhythm shapes"
        case .urgencyOnly: "Urgency only"
        }
    }
    public var isDirectional: Bool { self != .urgencyOnly }
}

/// One vibration. `duration` 0 = a single sharp tap; longer = a continuous buzz that can fade
/// in (`attack`) and out (`release`). Intensity and sharpness are 0...1, as in Core Haptics.
public struct HapticPulse: Equatable, Sendable {
    public var start: Double
    public var duration: Double
    public var intensity: Float
    public var sharpness: Float
    public var attack: Double = 0
    public var release: Double = 0

    /// How long a tap is felt for, for spacing checks.
    public static let tapLength = 0.03
    public var isTap: Bool { duration == 0 }
    public var end: Double { start + (isTap ? Self.tapLength : duration) }
}

/// The vibration for each alert. Pure data (no CoreHaptics), so it is unit-tested; the app's
/// HapticPlayer turns it into a Core Haptics pattern.
///
/// - Urgent sounds (siren, alarm, glass breaking, car horn): three fast sharp taps, then the
///   direction in the chosen scheme. Faster, sharper and more pulses read as more urgent.
/// - A baby crying: two slow soft swells, never directional (calm, distinct from danger).
/// - Your name: a gentle double tap.
public enum AlertHaptics {
    /// Pause between the urgent taps and the direction, so the two parts are felt separately.
    static let partGap = 0.45
    /// Space between counted pulses: well above the ~35 ms tactile gap threshold.
    static let countStep = 0.26
    static let shortBuzz = 0.10
    static let longBuzz = 0.40
    static let shapeGap = 0.16

    public static func pattern(for kind: NotificationPolicy.Kind, azimuthDeg: Float?,
                               scheme: HapticScheme) -> [HapticPulse] {
        switch kind {
        case .name: name
        case .sound(.babyCry): baby
        case .sound: urgent(AlertDirection(azimuthDeg: azimuthDeg), scheme: scheme)
        }
    }

    /// Three fast sharp taps.
    static let urgentTaps: [HapticPulse] = (0..<3).map {
        HapticPulse(start: Double($0) * 0.11, duration: 0, intensity: 1, sharpness: 1)
    }

    public static func urgent(_ direction: AlertDirection?, scheme: HapticScheme) -> [HapticPulse] {
        guard let direction, scheme.isDirectional else {
            // No direction to tell: the urgent taps three times over.
            return (0..<3).flatMap { group in
                urgentTaps.map { var p = $0; p.start += Double(group) * 0.55; return p }
            }
        }
        let tail = scheme == .clockCount ? clockCount(direction) : rhythmShape(direction)
        let offset = (urgentTaps.last?.end ?? 0) + partGap
        return urgentTaps + tail.map { var p = $0; p.start += offset; return p }
    }

    static func clockCount(_ d: AlertDirection) -> [HapticPulse] {
        let n = AlertDirection.allCases.firstIndex(of: d)! + 1    // front 1, right 2, back 3, left 4
        return (0..<n).map {
            HapticPulse(start: Double($0) * countStep, duration: 0.06, intensity: 0.85, sharpness: 0.5)
        }
    }

    static func rhythmShape(_ d: AlertDirection) -> [HapticPulse] {
        let lengths: [Double] = switch d {
        case .front: [longBuzz]
        case .right: [longBuzz, shortBuzz]
        case .back: [shortBuzz, shortBuzz]
        case .left: [shortBuzz, longBuzz]
        }
        var t = 0.0
        return lengths.map { len in
            defer { t += len + shapeGap }
            return HapticPulse(start: t, duration: len, intensity: 0.9, sharpness: 0.35)
        }
    }

    static let baby: [HapticPulse] = [0, 1.05].map {
        HapticPulse(start: $0, duration: 0.75, intensity: 0.7, sharpness: 0.1, attack: 0.35, release: 0.35)
    }

    static let name: [HapticPulse] = [0, 0.16].map {
        HapticPulse(start: $0, duration: 0, intensity: 0.6, sharpness: 0.6)
    }
}
