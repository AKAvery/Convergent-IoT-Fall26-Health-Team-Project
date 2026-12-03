import Detection
import SwiftUI

/// Settings → Vibration Lab: feel every alert pattern, pick how urgent sounds tell their
/// direction, and a blind quiz to compare the schemes (the winner becomes the only one).
struct VibrationLabView: View {
    @AppStorage(SettingKey.hapticScheme) private var active = HapticScheme.clockCount.rawValue
    @State private var quizScheme = HapticScheme.clockCount
    @State private var trial: Trial?
    @State private var verdict: String?
    @State private var scores: [HapticScheme: Score] = [:]
    private let player = HapticPlayer.shared

    private struct Trial { let direction: AlertDirection; let scheme: HapticScheme; let playedAt: Date }
    private struct Score { var correct = 0; var total = 0; var seconds = 0.0 }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("Vibration Lab").haloTitle().padding(.bottom, 2)
                Text("Every alert has its own rhythm, so you can tell what it is without looking. These play while Halo is open; with the app closed you get the normal notification buzz for now.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
                if !player.supported {
                    Text("This device can\u{2019}t play custom vibrations (the Simulator can\u{2019}t). Try it on an iPhone.")
                        .font(.footnote.weight(.semibold)).foregroundStyle(Theme.urgent)
                }

                heading("Feel each alert")
                VStack(spacing: 0) {
                    feelRow(symbol: "figure.and.child.holdinghands", title: "Baby crying", detail: "two slow, soft swells") {
                        player.play(AlertHaptics.pattern(for: .sound(.babyCry), azimuthDeg: nil, scheme: .clockCount))
                    }
                    Divider().overlay(Theme.line)
                    feelRow(symbol: "person.wave.2", title: "Your name", detail: "a gentle double tap") {
                        player.play(AlertHaptics.pattern(for: .name, azimuthDeg: nil, scheme: .clockCount))
                    }
                }
                .card()

                heading("Urgent sounds: which way?")
                Text("Sirens, alarms, glass and car horns start with three fast, sharp taps. Then the direction, one of these ways. The one you choose is what live alerts use.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
                ForEach(HapticScheme.allCases) { schemeCard($0) }

                heading("Blind quiz")
                quizCard
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .tint(Theme.text)
    }

    // MARK: - Feel

    private func heading(_ text: String) -> some View {
        Text(text).font(.title3).padding(.top, 6)
    }

    private func feelRow(symbol: String, title: String, detail: String, play: @escaping () -> Void) -> some View {
        Button(action: play) {
            HStack(spacing: 14) {
                Image(systemName: symbol).font(.title3).frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                Spacer()
                Image(systemName: "play.circle.fill").font(.title2)
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func schemeCard(_ scheme: HapticScheme) -> some View {
        let isActive = active == scheme.rawValue
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(scheme.title).font(.headline)
                    Text(scheme.explanation).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                Spacer()
                Button { active = scheme.rawValue } label: {
                    Text(isActive ? "In use" : "Use")
                        .font(.footnote.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(Capsule().fill(isActive ? Theme.accent : Theme.surfaceRaised))
                        .foregroundStyle(isActive ? Theme.onAccent : Theme.text)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isActive ? .isSelected : [])
            }
            if scheme.isDirectional {
                HStack(spacing: 8) {
                    ForEach(AlertDirection.allCases, id: \.self) { d in
                        pill(d.title, symbol: d.symbol) { player.play(AlertHaptics.urgent(d, scheme: scheme)) }
                    }
                }
            } else {
                pill("Play", symbol: "exclamationmark.triangle.fill") { player.play(AlertHaptics.urgent(nil, scheme: scheme)) }
            }
        }
        .padding(16)
        .card(stroke: isActive ? Theme.accent.opacity(0.6) : .clear)
    }

    private func pill(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol).font(.headline)
                Text(title).font(.caption)
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(RoundedRectangle(cornerRadius: 14).fill(Theme.surfaceRaised))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Quiz

    private var quizCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Hand the phone to someone, or close your eyes. Play a random direction, then tap where you think it came from.")
                .font(.footnote).foregroundStyle(Theme.secondaryText)
            Picker("Scheme", selection: $quizScheme) {
                ForEach(HapticScheme.allCases.filter(\.isDirectional)) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .onChange(of: quizScheme) { trial = nil; verdict = nil }

            HStack(spacing: 8) {
                Button { playRandom() } label: { quizButton("Play random", symbol: "shuffle", filled: true) }
                Button { if let t = trial { player.play(AlertHaptics.urgent(t.direction, scheme: t.scheme)) } } label: {
                    quizButton("Again", symbol: "arrow.counterclockwise", filled: false)
                }
                .disabled(trial == nil)
                .opacity(trial == nil ? 0.4 : 1)
            }
            .buttonStyle(.plain)

            HStack(spacing: 8) {
                ForEach(AlertDirection.allCases, id: \.self) { d in
                    pill(d.title, symbol: d.symbol) { answer(d) }
                        .disabled(trial == nil)
                        .opacity(trial == nil ? 0.4 : 1)
                }
            }

            if let verdict {
                Text(verdict).font(.headline)
            }

            Divider().overlay(Theme.line)
            ForEach(HapticScheme.allCases.filter(\.isDirectional)) { s in
                let sc = scores[s] ?? Score()
                HStack {
                    Text(s.title).font(.subheadline)
                    Spacer()
                    if sc.total == 0 {
                        Text("no tries yet").font(.footnote).foregroundStyle(Theme.secondaryText)
                    } else {
                        Text("\(sc.correct)/\(sc.total) right (\(Int((Double(sc.correct) / Double(sc.total) * 100).rounded()))%) · \(String(format: "%.1f", sc.seconds / Double(sc.total))) s")
                            .font(.footnote.monospacedDigit())
                    }
                }
            }
            if !scores.isEmpty {
                Button("Reset scores") { scores = [:]; verdict = nil; trial = nil }
                    .font(.footnote)
            }
        }
        .padding(16)
        .card()
    }

    private func quizButton(_ title: String, symbol: String, filled: Bool) -> some View {
        Label(title, systemImage: symbol)
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(Capsule().fill(filled ? Theme.accent : Theme.surfaceRaised))
            .foregroundStyle(filled ? Theme.onAccent : Theme.text)
    }

    private func playRandom() {
        let d = AlertDirection.allCases.randomElement()!
        trial = Trial(direction: d, scheme: quizScheme, playedAt: Date())
        verdict = nil
        player.play(AlertHaptics.urgent(d, scheme: quizScheme))
    }

    private func answer(_ guess: AlertDirection) {
        guard let t = trial else { return }
        var sc = scores[t.scheme] ?? Score()
        sc.total += 1
        sc.seconds += Date().timeIntervalSince(t.playedAt)
        if guess == t.direction {
            sc.correct += 1
            verdict = "Right: \(t.direction.title.lowercased())"
        } else {
            verdict = "It was \(t.direction.title.lowercased()), not \(guess.title.lowercased())"
        }
        scores[t.scheme] = sc
        trial = nil
    }
}

extension AlertDirection {
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .front: "arrow.up"
        case .right: "arrow.right"
        case .back: "arrow.down"
        case .left: "arrow.left"
        }
    }
}

extension HapticScheme {
    var explanation: String {
        switch self {
        case .clockCount: "Then 1 to 4 pulses, clockwise: front 1, right 2, back 3, left 4"
        case .rhythmShapes: "Then a shape: front long, right long-short, back short-short, left short-long"
        case .urgencyOnly: "The taps three times; look at the screen for the direction"
        }
    }
}
