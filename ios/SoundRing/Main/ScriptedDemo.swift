import Input
import Models
import SwiftUI
import UIKit

/// MOCK PRESENTATION ONLY. A fixed 60-second timeline of the "David" tech demo, so one screen
/// recording lines up with the filmed scenes without anyone touching the phone. Nothing here is
/// detected or saved: the pins, the Settings switches and the alarm are scripted. The real
/// pipeline is `LiveSession`. Start it from Settings → Scripted demo; hold 1.5 s to leave early.
///
///   0–18 s   My Pins: front, back, left, right connect one by one (4–9 s)
///   18–25 s  Settings: Speech (20 s), Traffic (21 s) and Ambient (22 s) switch off; Urgent stays on
///   25 s     Live View, empty while people walk by
///   34–54 s  alarm behind (180°)
///   62 s     closes itself
enum ScriptedDemo {
    static let length = 62.0
    static let toSettings = 18.0
    static let toLive = 25.0
    static let alarm = 34.0..<54.0

    /// Seconds each pin connects at, and a believable level for its row.
    private static let connectAt: [(BoxPosition, Double, Float)] = [
        (.front, 4, -46), (.back, 6, -44), (.left, 8, -47), (.right, 9, -45),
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

    /// Settings "Auditory triggers": only Urgent (safety) is left on.
    static func groups(at t: Double) -> [CueGroup: Bool] {
        [.urgent: true, .speech: t < 20, .traffic: t < 21, .ambient: t < 22]
    }

    /// The pin "listening" (the loudest one): back for the alarm.
    static func streaming(at t: Double) -> BoxPosition? {
        if alarm.contains(t) { return .back }
        return t >= 4 ? .front : nil
    }

    /// Same wording as `LiveSession.summary`.
    static func summary(at t: Double) -> String {
        let connected = links(at: t).values.filter { $0.state == .connected }.count
        guard connected > 0 else { return "Looking for pins\u{2026}" }
        let from = streaming(at: t).map { " \u{00B7} listening via \($0.rawValue)" } ?? ""
        return "\(connected) of 4 pins connected\(from)"
    }

    static func cues(at t: Double) -> [SoundCue] {
        guard alarm.contains(t) else { return [] }
        let wobble = sin(t * 1.3) * 3     // the real arrow moves a little
        return [SoundCue(id: "demo-alarm", title: "Alarm", symbol: "alarm.fill", group: .urgent,
                         label: .alarm, azimuthDeg: 180 + wobble)]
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

/// Plays the timeline full screen with the normal My Pins, Settings and Live screens and menu bar.
struct ScriptedDemoView: View {
    let onFinish: () -> Void
    @State private var start = Date()
    @State private var t = 0.0

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        Group {
            if t < ScriptedDemo.toSettings {
                NavigationStack {
                    PinsView(demoLinks: ScriptedDemo.links(at: t), demoStreaming: ScriptedDemo.streaming(at: t),
                             demoSummary: ScriptedDemo.summary(at: t))
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MenuBar(tab: .constant(.pins)) }
            } else if t < ScriptedDemo.toLive {
                NavigationStack {
                    SettingsView(scriptedGroups: ScriptedDemo.groups(at: t))
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MenuBar(tab: .constant(.settings)) }
            } else {
                NavigationStack {
                    LiveView(source: ScriptedCueSource(start: start), summaryOverride: ScriptedDemo.summary(at: t))
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MenuBar(tab: .constant(.live)) }
            }
        }
        .tint(Theme.accent)
        .background(Theme.background)
        .environment(\.goHome) {}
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
