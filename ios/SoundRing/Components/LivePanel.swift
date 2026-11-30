import SwiftUI

/// Which sounds the Live screen shows. The same three options as the chips and the menu.
enum LiveFilter: String, CaseIterable, Identifiable {
    case all = "All sounds", urgent = "Urgent", speech = "Speech"
    var id: Self { self }

    func includes(_ cue: SoundCue) -> Bool {
        switch self {
        case .all: true
        case .urgent: cue.isUrgent
        case .speech: cue.group == .speech
        }
    }
}

/// The radar. The compact one (Profile feed post) also carries the filter menu and the
/// "N active" pill; on the Live screen those are the chips above it.
struct LivePanel: View {
    let cues: [SoundCue]
    @Binding var filter: LiveFilter
    var showDistance = true
    var compact = false

    var body: some View {
        ZStack(alignment: .bottom) {
            RadarDial(cues: cues, compact: compact)
                .padding(compact ? 8 : 0)
                .padding(.bottom, compact ? 24 : 0)
            if compact {
                HStack {
                    Menu {
                        Picker("Show", selection: $filter) {
                            ForEach(LiveFilter.allCases) { Text($0.rawValue).tag($0) }
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Text(filter.rawValue)
                            Image(systemName: "chevron.down").font(.caption2.bold())
                        }
                        .font(Font.caption.weight(.semibold))
                        .foregroundStyle(Theme.text)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.surfaceRaised))
                    }
                    Spacer()
                    Text("\(cues.count) active")
                        .font(Font.caption.weight(.semibold))
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Capsule().fill(Theme.surfaceRaised))
                }
                .padding(8)
            }
        }
        .background(RoundedRectangle(cornerRadius: 22).fill(compact ? Theme.surface : .clear))
    }
}
