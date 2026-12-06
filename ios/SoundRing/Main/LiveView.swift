import SwiftUI

@MainActor @Observable
final class LiveModel {
    var cues: [SoundCue] = []

    func listen(to source: any CueSource) async {
        for await snapshot in source.cues { cues = snapshot }
    }
}

struct LiveView: View {
    var source: any CueSource = LiveCueSource()
    /// Replaces the pins line at the bottom (the scripted demo).
    var summaryOverride: String? = nil
    private let session = LiveSession.shared
    @State private var model = LiveModel()
    @State private var filter: LiveFilter = .all
    @AppStorage(SettingKey.showDistance) private var showDistance = true
    @AppStorage(SettingKey.detect(.urgent)) private var detectUrgent = true
    @AppStorage(SettingKey.detect(.traffic)) private var detectTraffic = true
    @AppStorage(SettingKey.detect(.speech)) private var detectSpeech = true
    @AppStorage(SettingKey.detect(.ambient)) private var detectAmbient = true
    @AppStorage(SettingKey.mutedSounds) private var mutedSounds = ""

    init(source: any CueSource = LiveCueSource(), summaryOverride: String? = nil) {
        self.source = source
        self.summaryOverride = summaryOverride
    }

    /// Settings "Sounds to detect" and "Filter sounds" first, then this screen's filter.
    private var visible: [SoundCue] {
        // The scripted demo decides itself what shows; the phone's saved filters don't apply.
        if summaryOverride != nil { return model.cues.filter { filter.includes($0) } }
        let muted = MutedSounds.parse(mutedSounds)
        return model.cues.filter { cue in
            if let label = cue.label, muted.contains(label) { return false }
            let enabled = switch cue.group {
            case .urgent: detectUrgent
            case .traffic: detectTraffic
            case .speech: detectSpeech
            case .ambient: detectAmbient
            }
            return enabled && filter.includes(cue)
        }
    }

    /// The card shows the most important sound: urgent first, then the nearest.
    private var main: SoundCue? {
        visible.min { a, b in
            if a.isUrgent != b.isUrgent { return a.isUrgent }
            return (a.distanceM ?? .infinity) < (b.distanceM ?? .infinity)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HaloHeader(title: "Live View", connectedOverride: summaryOverride == nil ? nil : true)
                HStack(spacing: 10) {
                    ForEach(LiveFilter.allCases) { f in
                        Button { filter = f } label: {
                            HStack(spacing: 6) {
                                Text(f.rawValue)
                                Image(systemName: "arrowtriangle.down.fill").font(.system(size: 9))
                            }
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(Capsule().fill(filter == f ? Theme.accent : Theme.surface))
                            .foregroundStyle(filter == f ? Theme.onAccent : Theme.text)
                        }
                    }
                }
                .buttonStyle(.plain)
                LivePanel(cues: visible, filter: $filter, showDistance: showDistance)
                    .padding(.vertical, 6)
                if let main {
                    LiveSoundCard(cue: main, showDistance: showDistance)
                }
                Text(summaryOverride ?? session.summary)
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .toolbar(.hidden, for: .navigationBar)
        .task { await model.listen(to: source) }
    }
}

/// The loudest or most urgent sound: its name, then a waveform in a dark pill (design-refs/Halo-Live).
struct LiveSoundCard: View {
    let cue: SoundCue
    let showDistance: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(cue.title).font(.callout)
                Text(cue.longDetail(showDistance: showDistance))
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
                    .lineLimit(1).minimumScaleFactor(0.8)
                Spacer()
                if cue.isUrgent {
                    Text("High priority").font(.footnote.weight(.semibold)).foregroundStyle(cue.group.color)
                }
            }
            Waveform(color: cue.group.color)
                .frame(height: 56)
                .padding(.horizontal, 12)
                .background(Capsule().fill(Theme.surface))
        }
        .accessibilityElement(children: .combine)
    }
}
