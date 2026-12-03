import Testing
@testable import Detection
import Models

@Suite struct AlertHapticsTests {
    private let kinds: [NotificationPolicy.Kind] = [.sound(.siren), .sound(.alarm), .sound(.glassBreak),
                                                   .sound(.carHorn), .sound(.babyCry), .name]
    private let azimuths: [Float?] = [0, 90, 180, 270, nil]

    private func all() -> [[HapticPulse]] {
        kinds.flatMap { k in
            azimuths.flatMap { a in HapticScheme.allCases.map { AlertHaptics.pattern(for: k, azimuthDeg: a, scheme: $0) } }
        }
    }

    @Test func everyAlertHasAShortWellFormedPattern() {
        for p in all() {
            #expect(!p.isEmpty)
            #expect(p.last!.end <= 2.6)                          // long buzzes are tiring
            for x in p {
                #expect((0...1).contains(x.intensity) && (0...1).contains(x.sharpness))
                #expect(x.attack + x.release <= x.duration + 1e-9)
            }
            // In order and never overlapping, with a gap the skin can feel (> ~35 ms).
            for (a, b) in zip(p, p.dropFirst()) { #expect(b.start - a.end >= 0.06) }
        }
    }

    @Test func directionsMatchTheNotificationWords() {
        #expect(AlertDirection(azimuthDeg: 350) == .front)
        #expect(AlertDirection(azimuthDeg: 44) == .front)
        #expect(AlertDirection(azimuthDeg: 90) == .right)
        #expect(AlertDirection(azimuthDeg: 180) == .back)
        #expect(AlertDirection(azimuthDeg: -90) == .left)
        #expect(AlertDirection(azimuthDeg: nil) == nil)
    }

    @Test func clockCountIsOneToFourPulsesAfterTheUrgentTaps() {
        for (i, d) in AlertDirection.allCases.enumerated() {
            let p = AlertHaptics.urgent(d, scheme: .clockCount)
            #expect(p.count == AlertHaptics.urgentTaps.count + i + 1)
        }
    }

    @Test func eachDirectionFeelsDifferentWithinAScheme() {
        for scheme in HapticScheme.allCases where scheme.isDirectional {
            let patterns = AlertDirection.allCases.map { AlertHaptics.urgent($0, scheme: scheme) }
            for i in patterns.indices {
                for j in patterns.indices where j > i { #expect(patterns[i] != patterns[j]) }
            }
        }
    }

    @Test func everyUrgentPatternStartsWithTheSameTaps() {
        let taps = AlertHaptics.urgentTaps
        for scheme in HapticScheme.allCases {
            for d in AlertDirection.allCases + [nil] {
                #expect(Array(AlertHaptics.urgent(d, scheme: scheme).prefix(taps.count)) == taps)
            }
        }
    }

    @Test func babyAndNameNeverChangeWithDirectionOrScheme() {
        for kind in [NotificationPolicy.Kind.sound(.babyCry), .name] {
            let ref = AlertHaptics.pattern(for: kind, azimuthDeg: 0, scheme: .clockCount)
            for a in azimuths {
                for s in HapticScheme.allCases { #expect(AlertHaptics.pattern(for: kind, azimuthDeg: a, scheme: s) == ref) }
            }
        }
    }

    @Test func theThreeKindsOfAlertAreDistinct() {
        let urgent = AlertHaptics.pattern(for: .sound(.siren), azimuthDeg: nil, scheme: .clockCount)
        let baby = AlertHaptics.pattern(for: .sound(.babyCry), azimuthDeg: nil, scheme: .clockCount)
        let name = AlertHaptics.pattern(for: .name, azimuthDeg: nil, scheme: .clockCount)
        #expect(urgent != baby && urgent != name && baby != name)
        #expect(baby.allSatisfy { !$0.isTap && $0.sharpness <= 0.2 })     // soft swells, no taps
        #expect(urgent.first!.sharpness == 1 && name.first!.intensity < urgent.first!.intensity)
    }
}
