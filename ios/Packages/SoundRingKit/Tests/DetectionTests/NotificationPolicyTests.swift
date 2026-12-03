import Foundation
import Testing
@testable import Detection
import Models

private let t0 = Date(timeIntervalSince1970: 1_000_000)

private func event(_ label: SoundLabel, conf: Float = 0.9, age: Double = 1, now: Date = t0,
                   urgent: Bool? = nil, active: Bool = true, id: UUID = UUID()) -> SoundEvent {
    let isUrgent = urgent ?? [.siren, .alarm, .carHorn, .glassBreak].contains(label)
    return SoundEvent(id: id, label: label, confidence: conf, azimuthDeg: 270, levelDb: 20,
                      startedAt: now.addingTimeInterval(-age), updatedAt: now, isActive: active,
                      isUrgent: isUrgent, categories: label == .babyCry ? [.babies] : [])
}

private func run(_ p: inout NotificationPolicy, _ events: [SoundEvent], at now: Date = t0,
                 muted: Set<SoundLabel> = []) -> [NotificationPolicy.Decision] {
    p.evaluate(events: events, muted: muted, now: now)
}

@Suite struct NotificationPolicyTests {
    @Test func urgentSoundsPushOnce() {
        var p = NotificationPolicy()
        let siren = event(.siren)
        #expect(run(&p, [siren]).count == 1)
        #expect(run(&p, [siren], at: t0.addingTimeInterval(1)).isEmpty)     // same sound, still going
    }

    @Test func everydaySoundsNeverPush() {
        var p = NotificationPolicy()
        for l in [SoundLabel.dog, .cat, .knock, .clap, .appliance, .speech, .footsteps] {
            #expect(run(&p, [event(l, age: 30)]).isEmpty)
        }
    }

    @Test func mutedSoundsNeverPush() {
        var p = NotificationPolicy()
        #expect(run(&p, [event(.siren)], muted: [.siren]).isEmpty)
    }

    @Test func anAlertGivenInTheAppIsNotRepeatedWhenTheAppCloses() {
        // The policy no longer knows about foreground: one decision, however it is presented
        // (a vibration in the app, a push outside it), and the cool-down covers both.
        var p = NotificationPolicy()
        let siren = event(.siren)
        #expect(run(&p, [siren]).count == 1)                                  // felt in the app
        #expect(run(&p, [event(.siren)], at: t0.addingTimeInterval(5)).isEmpty) // app closed, same siren
        #expect(p.evaluateName(azimuthDeg: 0, now: t0)?.kind == .name)
        #expect(p.evaluateName(azimuthDeg: 0, now: t0.addingTimeInterval(5)) == nil)
    }

    @Test func lowConfidenceAndTooBriefDoNotPush() {
        var p = NotificationPolicy()
        #expect(run(&p, [event(.siren, conf: 0.4)]).isEmpty)
        #expect(run(&p, [event(.siren, age: 0.2)]).isEmpty)               // not sustained yet
        #expect(run(&p, [event(.siren, age: 0.6)], at: t0).count == 1)    // now it has been
    }

    @Test func suddenSoundsPushOnFirstHit() {
        var p = NotificationPolicy()
        #expect(run(&p, [event(.glassBreak, age: 0)]).count == 1)
    }

    @Test func aFlappingSoundIsOnePushUntilTheCooldownPasses() {
        var p = NotificationPolicy()
        #expect(run(&p, [event(.siren)]).count == 1)
        // The siren drops out for a second and comes back as a new event.
        #expect(run(&p, [event(.siren)], at: t0.addingTimeInterval(10)).isEmpty)
        #expect(run(&p, [event(.siren)], at: t0.addingTimeInterval(61)).count == 1)
    }

    @Test func differentUrgentSoundsAreIndependent() {
        var p = NotificationPolicy()
        let out = run(&p, [event(.siren), event(.glassBreak)])
        #expect(out.count == 2)
    }

    @Test func babyCryHasALongCooldownAndARateCap() {
        var tuning = NotificationPolicy.Tuning()
        tuning.maxNonUrgent = 2
        tuning.babyCooldownS = 10
        var p = NotificationPolicy(tuning: tuning)
        #expect(run(&p, [event(.babyCry)], at: t0).count == 1)
        #expect(run(&p, [event(.babyCry)], at: t0.addingTimeInterval(5)).isEmpty)    // cool-down
        #expect(run(&p, [event(.babyCry)], at: t0.addingTimeInterval(20)).count == 1)
        #expect(run(&p, [event(.babyCry)], at: t0.addingTimeInterval(40)).isEmpty)   // cap of 2 reached
        #expect(run(&p, [event(.babyCry)], at: t0.addingTimeInterval(700)).count == 1) // window passed
    }

    @Test func theCapNeverBlocksUrgentSounds() {
        var tuning = NotificationPolicy.Tuning()
        tuning.maxNonUrgent = 0
        var p = NotificationPolicy(tuning: tuning)
        #expect(run(&p, [event(.babyCry)]).isEmpty)
        #expect(run(&p, [event(.siren)]).count == 1)
    }

    @Test func nameIsPushedWithACooldown() {
        var p = NotificationPolicy()
        #expect(p.evaluateName(azimuthDeg: 90, now: t0)?.kind == .name)
        #expect(p.evaluateName(azimuthDeg: 90, now: t0.addingTimeInterval(5)) == nil)
        #expect(p.evaluateName(azimuthDeg: 90, now: t0.addingTimeInterval(25)) != nil)
    }

    @Test func directionWords() {
        #expect(NotificationPolicy.directionPhrase(0) == "in front of you")
        #expect(NotificationPolicy.directionPhrase(350) == "in front of you")
        #expect(NotificationPolicy.directionPhrase(90) == "to your right")
        #expect(NotificationPolicy.directionPhrase(180) == "behind you")
        #expect(NotificationPolicy.directionPhrase(270) == "to your left")
        #expect(NotificationPolicy.directionPhrase(nil) == "nearby")
    }
}
