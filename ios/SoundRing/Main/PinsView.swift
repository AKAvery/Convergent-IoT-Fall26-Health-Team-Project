import Input
import Models
import SwiftUI

/// "My Pins" (design-refs/Halo-Pins): the four pins, how many are connected, then each pin.
struct PinsView: View {
    private let session = LiveSession.shared
    /// The scripted demo's pins; nil = the real ones.
    var demoLinks: [BoxPosition: BoxLinkStatus]?
    var demoStreaming: BoxPosition?
    var demoSummary: String?

    init(demoLinks: [BoxPosition: BoxLinkStatus]? = nil, demoStreaming: BoxPosition? = nil,
         demoSummary: String? = nil) {
        self.demoLinks = demoLinks
        self.demoStreaming = demoStreaming
        self.demoSummary = demoSummary
    }

    private func link(_ box: BoxPosition) -> BoxLinkStatus {
        if let demoLinks { return demoLinks[box] ?? BoxLinkStatus() }
        return session.ble.boxes[box] ?? BoxLinkStatus()
    }

    private func isStreaming(_ box: BoxPosition) -> Bool {
        demoLinks != nil ? demoStreaming == box : session.status.streamingBox == box
    }

    private var connected: Int { BoxPosition.allCases.filter { link($0).state == .connected }.count }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HaloHeader(title: "My Pins", connectedOverride: demoLinks == nil ? nil : connected > 0)

                // Kept short so all four pin rows fit above the menu bar without scrolling (the demo is recorded hands-off).
                PinCluster().scaleEffect(0.68).frame(height: 170).frame(maxWidth: .infinity)
                VStack(spacing: 10) {
                    Text("Halo Presence Pins")
                        .font(Theme.display(24)).multilineTextAlignment(.center)
                    ProgressView(value: Double(connected), total: 4)
                        .tint(Theme.online)
                        .frame(width: 110)
                    Text("\(connected) \(connected == 1 ? "pin" : "pins") connected")
                        .font(.footnote)
                }
                .frame(maxWidth: .infinity)

                ForEach(BoxPosition.allCases, id: \.self) { box in
                    PinRow(box: box, link: link(box), streaming: isStreaming(box))
                }
                Text(demoSummary ?? session.summary)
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
        .onAppear { if demoLinks == nil { session.start() } }
    }
}

/// The four pins floating in a cluster (drawn, not the render in the design).
struct PinCluster: View {
    private let pins: [(color: Color, x: CGFloat, y: CGFloat, angle: Double)] = [
        (Color(white: 0.86), -70, -20, -35), (Color(red: 0.62, green: 0.78, blue: 0.68), 55, -75, 25),
        (Color(white: 0.16), -10, 35, -20), (Color(red: 0.66, green: 0.62, blue: 0.86), 85, 30, 35),
    ]

    var body: some View {
        ZStack {
            ForEach(Array(pins.enumerated()), id: \.offset) { _, pin in
                RoundedRectangle(cornerRadius: 34)
                    .fill(LinearGradient(colors: [pin.color, pin.color.opacity(0.78)], startPoint: .top, endPoint: .bottom))
                    .frame(width: 96, height: 124)
                    .overlay(Capsule().fill(Theme.radar).frame(width: 3, height: 34).shadow(color: Theme.radar, radius: 5))
                    .rotationEffect(.degrees(pin.angle))
                    .offset(x: pin.x, y: pin.y)
            }
        }
        .accessibilityHidden(true)
    }
}

/// One box: which body position, whether it is connected, its last level, and whether it is the
/// one streaming audio to the classifier.
struct PinRow: View {
    let box: BoxPosition
    let link: BoxLinkStatus
    let streaming: Bool

    private var stateText: String {
        switch link.state {
        case .connected: streaming ? "Connected \u{00B7} listening" : "Connected"
        case .connecting: "Connecting\u{2026}"
        case .notFound: "Not found"
        }
    }

    private var levelText: String? {
        guard link.state == .connected, let db = link.lastPeakDbfs else { return nil }
        return String(format: "%.0f dBFS", db)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Image(systemName: "paperclip")
                .font(.title2)
                .foregroundStyle(link.state == .connected ? Theme.accent : Theme.secondaryText)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Theme.background.opacity(0.55)))
            VStack(alignment: .leading, spacing: 2) {
                Text("\(box.rawValue.capitalized) pin").font(.headline)
                // The level rides on the status line so a connected row is no taller than the others.
                Text(levelText.map { "\(stateText) \u{00B7} \($0)" } ?? stateText)
                    .font(.subheadline.monospacedDigit()).foregroundStyle(Theme.secondaryText)
                    .lineLimit(1).minimumScaleFactor(0.8)
            }
            Spacer()
            Image(systemName: link.lowBattery ? "battery.25" : "battery.100")
                .font(.title3)
                .foregroundStyle(link.lowBattery ? Theme.urgent : Theme.secondaryText)
                .frame(height: 44)
                .accessibilityLabel(link.lowBattery ? "Battery low" : "Battery OK")
        }
        .padding(8)
        .card(radius: 22, stroke: streaming ? Theme.accent.opacity(0.6) : .clear)
        .accessibilityElement(children: .combine)
    }
}
