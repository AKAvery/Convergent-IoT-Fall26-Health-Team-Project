import Foundation
import WatchConnectivity

/// Watch side of `WatchLink`: takes the iPhone's `WatchPacket`s and hands the sounds to the feed.
/// Messages arrive while Halo is open on the watch; the application context carries the latest
/// sounds for when it opens.
final class PhoneLink: NSObject, WCSessionDelegate, @unchecked Sendable {
    private let feed: WatchFeed

    init(feed: WatchFeed) {
        self.feed = feed
    }

    func activate() {
        guard WCSession.isSupported() else { return }
        WCSession.default.delegate = self
        WCSession.default.activate()
    }

    func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
        // The phone may have sent a context while Halo was closed.
        if state == .activated { received(session.receivedApplicationContext) }
    }

    func session(_ session: WCSession, didReceiveMessageData data: Data) {
        received(data)
    }

    func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
        received(context)
    }

    private func received(_ context: [String: Any]) {
        if let data = context[WatchPacket.contextKey] as? Data { received(data) }
    }

    private func received(_ data: Data) {
        guard let packet = try? WatchPacket.decode(data) else { return }
        let feed = feed
        Task { @MainActor in feed.received(packet) }
    }
}
