import Foundation
import OSLog
import WatchConnectivity

/// iPhone → Watch: sends the Live screen's sounds to the Halo watch app. The phone does all the
/// listening; the watch only draws arrows and taps the wrist (docs/architecture.md).
///
/// A new or ended sound goes out at once; direction changes at most every `minGapS`; and the same
/// sounds again every `WatchPacket.heartbeatS`, so the watch can tell "quiet" from "phone gone".
/// `sendMessageData` while the watch app is open (fast); otherwise `updateApplicationContext`,
/// which the watch gets when Halo next opens.
@MainActor
final class WatchLink: NSObject {
    static let shared = WatchLink()

    private static let minGapS = 0.25
    nonisolated private static let log = Logger(subsystem: "edu.utexas.convergent.soundring", category: "watch")

    private var lastSent: [SoundCue]?
    private var lastSentAt = Date.distantPast

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func publish(_ cues: [SoundCue]) {
        guard WCSession.isSupported() else { return }
        let session = WCSession.default
        guard session.activationState == .activated, session.isPaired else { return }

        let now = Date()
        let since = now.timeIntervalSince(lastSentAt)
        let sameSounds = lastSent.map { $0.map(\.id) == cues.map(\.id) } ?? false
        let due = !sameSounds
            || (cues != lastSent && since >= Self.minGapS)
            || since >= WatchPacket.heartbeatS
        guard due, let data = try? WatchPacket(sentAt: now, cues: cues).encoded() else { return }
        lastSent = cues
        lastSentAt = now

        if session.isReachable {
            session.sendMessageData(data, replyHandler: nil) { error in
                Self.log.debug("watch message failed: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            do {
                try session.updateApplicationContext([WatchPacket.contextKey: data])
            } catch {
                Self.log.debug("watch context failed: \(error.localizedDescription, privacy: .public)")
            }
        }
    }
}

extension WatchLink: WCSessionDelegate {
    nonisolated func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState,
                             error: Error?) {
        Self.log.info("""
            watch session: state \(state.rawValue), paired \(session.isPaired), \
            app installed \(session.isWatchAppInstalled), error \(error?.localizedDescription ?? "none", privacy: .public)
            """)
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {}

    /// The wearer switched to another watch: activate again so the new one gets the sounds.
    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        WCSession.default.activate()
    }
}
