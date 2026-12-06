import SwiftUI

// The Halo chrome shared by every main screen (ios/design-refs/Halo-*): the round home / profile /
// add buttons, the monospaced title, the floating "Menu bar", and the white-on-grey controls.

// MARK: - Header

/// What the home button and "+" do; set once by MainTabsView so the screens don't need bindings.
private struct GoHomeKey: EnvironmentKey { nonisolated(unsafe) static let defaultValue: () -> Void = {} }
extension EnvironmentValues {
    var goHome: () -> Void {
        get { self[GoHomeKey.self] }
        set { self[GoHomeKey.self] = newValue }
    }
}

/// A round 44 pt button: grey with a white symbol, or white with a black symbol when `filled`.
struct CircleIcon: View {
    let symbol: String
    var filled = false
    var size: CGFloat = 44

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.40, weight: .semibold))
            .foregroundStyle(filled ? Theme.onAccent : Theme.text)
            .frame(width: size, height: size)
            .background(Circle().fill(filled ? Theme.accent : Theme.surface))
    }
}

/// Home button (top-left, green dot while a pin is connected), profile button (top-right), the
/// title and the "+" (add pins) under the profile button.
struct HaloHeader: View {
    let title: String
    var subtitle: String?
    @Environment(\.goHome) private var goHome
    @State private var pairing = false
    private let session = LiveSession.shared

    private var connected: Bool { session.ble.boxes.values.contains { $0.state == .connected } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button(action: goHome) {
                    CircleIcon(symbol: "house.fill", filled: true)
                        .overlay(alignment: .topTrailing) {
                            Circle().fill(connected ? Theme.online : Theme.secondaryText)
                                .frame(width: 10, height: 10)
                                .offset(x: 1, y: -1)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Home")
                Spacer()
                NavigationLink { ProfileMenuView() } label: { CircleIcon(symbol: "person") }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Profile")
            }
            HStack(alignment: .top) {
                Text(title).haloTitle()
                Spacer()
                Button { pairing = true } label: { CircleIcon(symbol: "plus", size: 40) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Add pins")
            }
            if let subtitle {
                Text(subtitle).font(.subheadline).foregroundStyle(Theme.secondaryText)
            }
        }
        .fullScreenCover(isPresented: $pairing) {
            SetupFlowView(onFinish: { pairing = false }, onCancel: { pairing = false })
        }
    }
}

extension View {
    /// The big monospaced screen title.
    func haloTitle(_ size: CGFloat = 36) -> some View {
        font(Theme.display(size)).lineLimit(2).minimumScaleFactor(0.7)
    }
}

// MARK: - Menu bar

/// The floating grey "Menu bar" card with Settings / Live / My Pins; the open one is a white circle.
/// Home is not in it: the home button is top-left on every screen.
struct MenuBar: View {
    @Binding var tab: MainTab
    private static let items: [(tab: MainTab, title: String, symbol: String)] = [
        (.settings, "Settings", "gearshape"),
        (.live, "Live", "dot.radiowaves.left.and.right"),
        (.pins, "My Pins", "point.3.connected.trianglepath.dotted"),
    ]

    @Namespace private var selection

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                ForEach(Self.items, id: \.tab) { item in
                    let selected = tab == item.tab
                    Button {
                        guard !selected else { return }
                        withAnimation(.snappy(duration: 0.25)) { tab = item.tab }
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: item.symbol)
                                .font(.system(size: 19))
                                .foregroundStyle(selected ? Theme.onAccent : Theme.text)
                                .frame(width: 46, height: 46)
                                .background {
                                    Circle().fill(Theme.surfaceRaised)
                                    if selected {
                                        // One circle that slides between items instead of jumping.
                                        Circle().fill(Theme.accent)
                                            .matchedGeometryEffect(id: "selection", in: selection)
                                    }
                                }
                            Text(item.title).font(.caption)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
            }
            .sensoryFeedback(.selection, trigger: tab)
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 26).fill(Theme.surface))
        .padding(.horizontal, 12)
        .padding(.top, 6)
        // Opaque strip behind the card down to the screen edge, so scrolled content from the open tab
        // doesn't show through under the bar (it read as a grey bar that changed with each tab).
        .background(Theme.background.ignoresSafeArea(edges: .bottom))
    }
}

extension View {
    /// Puts the menu bar under a main screen. It is stacked below the screen rather than inset over it,
    /// so a screen's scroll view ends at the bar's top edge and its last rows can always scroll into view
    /// (as an inset, the scroll views still treated the area under the bar as visible). Also hides the
    /// system tab bar, which iOS 26 only honours on the tab's own content.
    func withMenuBar(_ tab: Binding<MainTab>) -> some View {
        VStack(spacing: 0) {
            self.frame(maxHeight: .infinity)
            MenuBar(tab: tab)
        }
        .toolbar(.hidden, for: .tabBar)
    }
}

// MARK: - Controls

/// White capsule track with a dark knob, as in the design.
struct HaloToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label
            Spacer(minLength: 8)
            Button { configuration.isOn.toggle() } label: {
                Capsule()
                    .fill(configuration.isOn ? Theme.accent : Theme.surfaceRaised)
                    .frame(width: 46, height: 28)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? Theme.onAccent : Theme.secondaryText)
                            .frame(width: 20, height: 20)
                            .padding(4)
                    }
                    .animation(.easeOut(duration: 0.15), value: configuration.isOn)
            }
            .buttonStyle(.plain)
            .accessibilityElement()
            .accessibilityLabel("Toggle")
            .accessibilityValue(configuration.isOn ? "On" : "Off")
        }
    }
}

/// Slim grey track, white fill, draggable.
struct HaloSlider: View {
    @Binding var value: Double          // 0...1
    var title: String

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surface)
                Capsule().fill(Theme.accent)
                    .frame(width: max(14, geo.size.width * value))
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { g in
                value = min(1, max(0, g.location.x / max(geo.size.width, 1)))
            })
        }
        .frame(height: 14)
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(SensitivityLabel.text(value))
        .accessibilityAdjustableAction { dir in
            switch dir {
            case .increment: value = min(1, value + 0.1)
            case .decrement: value = max(0, value - 0.1)
            @unknown default: break
            }
        }
    }
}

/// A grey rounded row with a circular icon, a label and a chevron (Profile menu, Settings).
struct MenuRow: View {
    let symbol: String
    let title: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: symbol)
                .font(.system(size: 20))
                .frame(width: 52, height: 52)
                .background(Circle().fill(Theme.background.opacity(0.55)))
            Text(title).font(.callout)
            Spacer()
            Image(systemName: "arrow.right").font(.callout.weight(.semibold))
        }
        .foregroundStyle(Theme.text)
        .padding(.horizontal, 10).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 28).fill(Theme.surface))
    }
}
