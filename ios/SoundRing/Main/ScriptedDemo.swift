import Input
import Models
import SwiftUI
import UIKit

/// MOCK PRESENTATION ONLY. A fixed 60-second timeline of the "David" tech demo, so the phone's
/// screen recording lines up with the filmed actors without anyone touching the phone. Nothing
/// here is detected: the pins, the car horn and the name alert are scripted. The real pipeline is
/// `LiveSession`. Start it from Settings → Scripted demo; hold anywhere for 1.5 s to leave early.
///
///   0–9 s    Pins screen: front, back, left, right connect one by one
///   9 s      switches to Live
///   14–24 s  car horn behind (180°)
///   33–39 s  "Your name" from the left (270°)
///   62 s     closes itself
enum ScriptedDemo {
    static let length = 62.0
    static let toLive = 9.0
    static let horn = 14.0..<24.0
    static let name = 33.0..<39.0

    /// Seconds each pin connects at, and a believable level for its row.
    private static let connectAt: [(BoxPosition, Double, Float)] = [
        (.front, 3, -46), (.back, 5, -44), (.left, 7, -47), (.right, 7.5, -45),
    ]

    static func links(at t: Double) -> [BoxPosition: BoxLinkStatus] {
        var out: [BoxPosition: BoxLinkStatus] = [:]
        for (box, c, level) in connectAt {
            var s = BoxLinkStatus()
            s.state = t >= c ? .connected : t >= c - 1 ? .connecting : .notFound
            if t >= c { s.lastPeakDbfs = level + Float(sin(t * 3 + c)) * 2 }
            out[box] = s
        }
        return out
    }

    /// The pin "listening" (the loudest one): back for the horn, left for the name.
    static func streaming(at t: Double) -> BoxPosition? {
        if horn.contains(t) { return .back }
        if name.contains(t) { return .left }
        return t >= 3 ? .front : nil
    }

    /// Same wording as `LiveSession.summary`.
    static func summary(at t: Double) -> String {
        let connected = links(at: t).values.filter { $0.state == .connected }.count
        guard connected > 0 else { return "Looking for pins\u{2026}" }
        let from = streaming(at: t).map { " \u{00B7} listening via \($0.rawValue)" } ?? ""
        return "\(connected) of 4 pins connected\(from)"
    }

    static func cues(at t: Double) -> [SoundCue] {
        let wobble = sin(t * 1.3) * 3     // the real arrow moves a little
        var out: [SoundCue] = []
        if name.contains(t) {
            out.append(SoundCue(id: "demo-name", title: "Your name", kind: SoundCue.quote("Hey David, over here!"),
                                symbol: "person.wave.2.fill", group: .urgent, azimuthDeg: 270 + wobble, isName: true))
        }
        if horn.contains(t) {
            out.append(SoundCue(id: "demo-horn", title: "Car horn", symbol: "car.fill", group: .urgent,
                                label: .carHorn, azimuthDeg: 180 + wobble))
        }
        return out
    }
}

/// The Live screen's sounds from the script, timed from `start`.
struct ScriptedCueSource: CueSource {
    let start: Date

    var cues: AsyncStream<[SoundCue]> {
        AsyncStream { continuation in
            let task = Task {
                while !Task.isCancelled {
                    continuation.yield(ScriptedDemo.cues(at: Date().timeIntervalSince(start)))
                    try? await Task.sleep(for: .milliseconds(100))
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

/// Plays the timeline full screen with the normal Pins and Live screens and tab bar.
struct ScriptedDemoView: View {
    let onFinish: () -> Void
    @State private var start = Date()
    @State private var t = 0.0

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        Group {
            if t < ScriptedDemo.toLive {
                NavigationStack {
                    PinsView(demoLinks: ScriptedDemo.links(at: t), demoStreaming: ScriptedDemo.streaming(at: t),
                             demoSummary: ScriptedDemo.summary(at: t))
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MainTabBar(tab: .constant(.pins)) }
            } else {
                NavigationStack {
                    LiveView(source: ScriptedCueSource(start: start), summaryOverride: ScriptedDemo.summary(at: t))
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MainTabBar(tab: .constant(.live)) }
            }
        }
        .tint(Theme.accent)
        .onLongPressGesture(minimumDuration: 1.5) { onFinish() }
        .task {
            UIApplication.shared.isIdleTimerDisabled = true
            start = Date()
            t = 0
            while !Task.isCancelled, t < ScriptedDemo.length {
                try? await Task.sleep(for: .milliseconds(100))
                t = Date().timeIntervalSince(start)
            }
            UIApplication.shared.isIdleTimerDisabled = false
            if !Task.isCancelled { onFinish() }
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}
