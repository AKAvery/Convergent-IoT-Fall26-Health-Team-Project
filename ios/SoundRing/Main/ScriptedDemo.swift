import Input
import Models
import SwiftUI
import UIKit

/// MOCK PRESENTATION ONLY. A fixed timeline that matches the edited "Orbit Live Demo" video
/// second for second, so the phone's screen recording sits beside it without manual syncing.
/// Nothing here is detected or saved: the pins, the alerts and the Settings switches are scripted.
/// The real pipeline is `LiveSession`. Start it from Settings → Scripted demo (0:00 = the moment it
/// opens, which is 0:00 of the video); hold anywhere for 1.5 s to leave early.
///
/// Always light mode. Arrows never move: each sound keeps one fixed direction.
///
///   0:00–0:09.5  My Pins: front, back, left, right connect (3, 4.5, 6, 7.5 s)
///   0:09.5       Live View
///   0:16.2–0:20  "Your name" from BEHIND (friend calls "Ethan!")
///   0:20.1–0:25.8  Clap from the LEFT: noisy table
///   0:25.8–0:28.6  Settings: Speech, Ambient, Traffic switch off; only Urgent stays on
///   0:28.6       Live View, quiet
///   0:32.1–0:39.6  Alarm from the FRONT
///   0:54         closes itself (video ends at 0:52)
enum ScriptedDemo {
    static let length = 54.0
    static let toLive = 9.5
    static let settings = 25.8..<28.6
    static let name = 16.2..<20.0
    static let clap = 20.1..<25.8
    static let alarm = 32.1..<39.6

    /// Seconds each pin connects at, and the level its row shows (fixed, no flicker).
    private static let connectAt: [(BoxPosition, Double, Float)] = [
        (.front, 3, -46), (.back, 4.5, -44), (.left, 6, -47), (.right, 7.5, -45),
    ]

    static func links(at t: Double) -> [BoxPosition: BoxLinkStatus] {
        var out: [BoxPosition: BoxLinkStatus] = [:]
        for (box, c, level) in connectAt {
            var s = BoxLinkStatus()
            s.state = t >= c ? .connected : t >= c - 1 ? .connecting : .notFound
            if t >= c { s.lastPeakDbfs = level }
            out[box] = s
        }
        return out
    }

    /// Settings "Auditory triggers": the noise goes off one by one; only Urgent (safety) stays on.
    static func groups(at t: Double) -> [CueGroup: Bool] {
        [.urgent: true, .speech: t < 26.4, .ambient: t < 26.7, .traffic: t < 27.0]
    }

    /// The pin "listening" (the loudest one).
    static func streaming(at t: Double) -> BoxPosition? {
        if alarm.contains(t) { return .front }
        if name.contains(t) { return .back }
        if clap.contains(t) { return .left }
        return t >= 3 ? .front : nil
    }

    /// Same wording as `LiveSession.summary`.
    static func summary(at t: Double) -> String {
        let connected = links(at: t).values.filter { $0.state == .connected }.count
        guard connected > 0 else { return "Looking for pins\u{2026}" }
        let from = streaming(at: t).map { " \u{00B7} listening via \($0.rawValue)" } ?? ""
        return "\(connected) of 4 pins connected\(from)"
    }

    /// Fixed angles: 0° ahead, 90° right, 180° behind, 270° left.
    static func cues(at t: Double) -> [SoundCue] {
        var out: [SoundCue] = []
        if alarm.contains(t) {
            out.append(SoundCue(id: "demo-alarm", title: "Alarm", symbol: "alarm.fill", group: .urgent,
                                label: .alarm, azimuthDeg: 0))
        }
        if name.contains(t) {
            out.append(SoundCue(id: "demo-name", title: "Your name", kind: SoundCue.quote("Ethan!"),
                                symbol: "person.wave.2.fill", group: .urgent, azimuthDeg: 180))
        }
        if clap.contains(t) {
            out.append(SoundCue(id: "demo-clap", title: "Clap", symbol: "hands.clap.fill", group: .ambient,
                                label: .clap, azimuthDeg: 270))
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
            if t < ScriptedDemo.toLive {
                NavigationStack {
                    PinsView(demoLinks: ScriptedDemo.links(at: t), demoStreaming: ScriptedDemo.streaming(at: t),
                             demoSummary: ScriptedDemo.summary(at: t))
                }
                .safeAreaInset(edge: .bottom, spacing: 0) { MenuBar(tab: .constant(.pins)) }
            } else if ScriptedDemo.settings.contains(t) {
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
        .environment(\.colorScheme, .light)
        .preferredColorScheme(.light)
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
