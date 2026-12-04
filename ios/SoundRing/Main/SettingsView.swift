import Combine
import Models
import SwiftUI

/// Appearance choices (Settings > Appearance). Dark is the design, so it is the default.
enum AppearanceChoice: String, CaseIterable, Identifiable {
    case light, dark, auto
    var id: Self { self }
    var title: String { rawValue.capitalized }
    var scheme: ColorScheme? {
        switch self {
        case .light: .light
        case .dark: .dark
        case .auto: nil
        }
    }
}

/// design-refs/Halo-Settings. Every control is saved; "Sounds to detect" and "Show distance
/// labels" already change the Live screen.
struct SettingsView: View {
    @AppStorage(SettingKey.appearance) private var appearance = AppearanceChoice.dark.rawValue
    @AppStorage(SettingKey.detectionSensitivity) private var detection = 0.45
    @AppStorage(SettingKey.alertSensitivity) private var alert = 0.75
    @AppStorage(SettingKey.wristbandHaptics) private var haptics = true
    @AppStorage(SettingKey.phoneVibration) private var phoneVibration = true
    @AppStorage(SettingKey.showDistance) private var showDistance = true
    @AppStorage(SettingKey.cardinalDirections) private var cardinalDirections = false
    @AppStorage(SettingKey.detect(.urgent)) private var detectUrgent = true
    @AppStorage(SettingKey.detect(.traffic)) private var detectTraffic = true
    @AppStorage(SettingKey.detect(.speech)) private var detectSpeech = true
    @AppStorage(SettingKey.detect(.ambient)) private var detectAmbient = true
    @AppStorage(SettingKey.mutedSounds) private var mutedSounds = ""
    @State private var search = ""

    private var matchingSounds: [SoundLabel] {
        let q = search.trimmingCharacters(in: .whitespaces).lowercased()
        return SoundLabel.allCases.filter {
            q.isEmpty || (SoundCue.look[$0]?.title ?? $0.rawValue).lowercased().contains(q)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HaloHeader(title: "Settings")

                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass").font(.title3)
                    TextField("Search sounds", text: $search)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .background(Capsule().fill(Theme.surface))

                heading("Appearance")
                HStack(spacing: 10) {
                    ForEach(AppearanceChoice.allCases) { choice in appearanceTile(choice) }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 24).fill(Theme.surface))

                HStack {
                    Text("Detection sensitivity").font(.title3)
                    Spacer()
                    Text(SensitivityLabel.text(detection)).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                HaloSlider(value: $detection, title: "Detection sensitivity")

                heading("Auditory triggers")
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                    groupToggle(.urgent, $detectUrgent)
                    groupToggle(.traffic, $detectTraffic)
                    groupToggle(.speech, $detectSpeech)
                    groupToggle(.ambient, $detectAmbient)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 24).fill(Theme.surface))

                heading("Filter sounds")
                VStack(spacing: 0) {
                    ForEach(Array(matchingSounds.enumerated()), id: \.element) { i, label in
                        if i > 0 { Divider().overlay(Theme.line) }
                        soundToggle(label)
                    }
                    if matchingSounds.isEmpty {
                        Text("No sound matches \u{201C}\(search)\u{201D}")
                            .foregroundStyle(Theme.secondaryText).padding(16)
                    }
                }
                .card()
                Text("Turn a sound off to hide it from the Live view. Muting safety sounds (siren, alarm, glass breaking, car horn) means you won\u{2019}t see them.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)

                NameAlertsCard()

                heading("Alerts & Feedback")
                VStack(spacing: 0) {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Alert sensitivity").font(.headline)
                            Spacer()
                            Text(SensitivityLabel.text(alert)).font(.footnote).foregroundStyle(Theme.secondaryText)
                        }
                        HaloSlider(value: $alert, title: "Alert sensitivity")
                    }
                    .padding(16)
                    Divider().overlay(Theme.line)
                    iconToggle(symbol: "iphone.radiowaves.left.and.right", title: "Wristband haptics",
                               subtitle: "Pulse pattern by sound type", isOn: $haptics)
                    Divider().overlay(Theme.line)
                    iconToggle(symbol: "iphone.gen3.radiowaves.left.and.right", title: "Phone vibration",
                               subtitle: "A short buzz for sirens, alarms, glass, car horns, a baby crying, and your name. The pattern depends on the sound.",
                               isOn: $phoneVibration)
                    Divider().overlay(Theme.line)
                    iconToggle(symbol: "figure.stand", title: "Show distance labels",
                               subtitle: "Meters next to each recorded sound", isOn: $showDistance)
                    Divider().overlay(Theme.line)
                    iconToggle(symbol: "arrow.up.and.down.and.arrow.left.and.right", title: "4 directions only",
                               subtitle: "Arrows point front, back, left or right, never in between. Always on while a pin is missing.",
                               isOn: $cardinalDirections)
                }
                .card()
                .onChange(of: cardinalDirections) { LiveSession.shared.updateDirectionMode() }
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .toolbar(.hidden, for: .navigationBar)
        .onReceive(NotificationCenter.default.publisher(for: UserDefaults.didChangeNotification)
            .debounce(for: .seconds(1), scheduler: DispatchQueue.main)) { _ in SettingsSync.push() }
        .onDisappear { SettingsSync.push() }
    }

    private func heading(_ text: String) -> some View {
        Text(text).font(.title3).padding(.top, 6)
    }

    private func appearanceTile(_ choice: AppearanceChoice) -> some View {
        let on = appearance == choice.rawValue
        let symbol: String = switch choice {
        case .light: "sun.max"
        case .dark: "moon.fill"
        case .auto: "circle.lefthalf.filled"
        }
        return Button { appearance = choice.rawValue } label: {
            VStack(spacing: 8) {
                Image(systemName: symbol)
                    .font(.system(size: 26))
                    .frame(maxWidth: .infinity, minHeight: 84)
                    .background(RoundedRectangle(cornerRadius: 18).fill(on ? Theme.accent : Theme.surfaceRaised))
                    .foregroundStyle(on ? Theme.onAccent : Theme.text)
                    .overlay(alignment: .topTrailing) {
                        if on { Circle().fill(Theme.online).frame(width: 10, height: 10).padding(8) }
                    }
                Text(choice.title).font(.footnote)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// On = this sound shows up; off = it's muted.
    private func soundToggle(_ label: SoundLabel) -> some View {
        let look = SoundCue.look[label] ?? (title: "Sound", symbol: "waveform")
        let isOn = Binding<Bool>(
            get: { !MutedSounds.parse(mutedSounds).contains(label) },
            set: { on in
                var muted = MutedSounds.parse(mutedSounds)
                if on { muted.remove(label) } else { muted.insert(label) }
                mutedSounds = MutedSounds.serialize(muted)
            })
        return Toggle(isOn: isOn) {
            HStack(spacing: 14) {
                Image(systemName: look.symbol)
                    .font(.title3)
                    .frame(width: 36)
                Text(look.title).font(.headline)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
    }

    private func groupToggle(_ group: CueGroup, _ isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 8) {
                Circle().fill(group.color).frame(width: 10, height: 10)
                Text(group.title).font(.subheadline)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 12)
        .background(RoundedRectangle(cornerRadius: 18).fill(Theme.surfaceRaised))
    }

    private func iconToggle(symbol: String, title: String, subtitle: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            HStack(spacing: 14) {
                Image(systemName: symbol)
                    .font(.title3)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(subtitle).font(.footnote).foregroundStyle(Theme.secondaryText)
                }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 12)
    }
}
