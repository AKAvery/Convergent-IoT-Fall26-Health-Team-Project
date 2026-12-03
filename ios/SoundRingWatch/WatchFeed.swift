import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// What the Watch shows: the iPhone's live sounds, sent by `WatchLink` and received by `PhoneLink`.
@MainActor @Observable
final class WatchFeed {
    /// Longer than this without a packet (the phone resends every `WatchPacket.heartbeatS`) means
    /// the iPhone app isn't running, so old arrows are cleared instead of left frozen.
    static let staleS = 5.0

    private(set) var cues: [SoundCue] = []
    private(set) var phoneConnected = false
    private var lastHeard: Date?

    /// The one sound the Watch talks about: urgent first, then the nearest (same rule as the
    /// iPhone Live card).
    var primary: SoundCue? { Self.ranked(cues).first }

    /// Most important first, for the list page.
    var ranked: [SoundCue] { Self.ranked(cues) }

    func update(_ new: [SoundCue]) {
        let oldPrimary = primary?.id
        cues = new
        // Tap the wrist when a new sound takes the top spot; a stronger tap if it is urgent.
        if let p = primary, p.id != oldPrimary { Self.tap(urgent: p.isUrgent) }
    }

    func received(_ packet: WatchPacket) {
        // A context saved while Halo was closed can be old: don't show (or tap for) old sounds.
        guard Date().timeIntervalSince(packet.sentAt) < Self.staleS else { return }
        lastHeard = Date()
        phoneConnected = true
        update(packet.cues)
    }

    /// Notices when the iPhone stops sending. Runs while the watch app is open.
    func watchForSilence() async {
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            let alive = lastHeard.map { Date().timeIntervalSince($0) < Self.staleS } ?? false
            if !alive {
                phoneConnected = false
                if !cues.isEmpty { cues = [] }
            }
        }
    }

    /// Cycles through a few scenes so the demo looks alive. For previews; the app shows only real sounds.
    func playDemo() async {
        var i = 0
        while !Task.isCancelled {
            update(Self.demoScenes[i % Self.demoScenes.count])
            i += 1
            try? await Task.sleep(for: .seconds(6))
        }
    }

    static func ranked(_ cues: [SoundCue]) -> [SoundCue] {
        cues.sorted { a, b in
            if a.isUrgent != b.isUrgent { return a.isUrgent }
            return (a.distanceM ?? .infinity) < (b.distanceM ?? .infinity)
        }
    }

    private static func tap(urgent: Bool) {
        #if os(watchOS)
        WKInterfaceDevice.current().play(urgent ? .notification : .click)
        #endif
    }

    static let demoScenes: [[SoundCue]] = [
        DemoData.welcomeScene,
        [DemoData.heyAlex, DemoData.dogBark],
        [],
        [DemoData.bikeBell],
    ]
}
