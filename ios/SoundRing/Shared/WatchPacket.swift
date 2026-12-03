import Foundation

/// What the iPhone sends the Watch over WatchConnectivity: the sounds on the Live screen right now.
/// The iPhone resends at least every `heartbeatS`, so a Watch that hears nothing for longer knows
/// the phone has gone away instead of freezing on old arrows.
struct WatchPacket: Codable, Sendable {
    static let heartbeatS = 2.0
    /// Key for `updateApplicationContext`, whose payload must be a property-list dictionary.
    static let contextKey = "packet"

    var sentAt: Date
    var cues: [SoundCue]

    func encoded() throws -> Data { try JSONEncoder().encode(self) }
    static func decode(_ data: Data) throws -> WatchPacket { try JSONDecoder().decode(Self.self, from: data) }
}
