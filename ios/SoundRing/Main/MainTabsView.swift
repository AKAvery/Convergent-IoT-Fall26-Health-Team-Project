import SwiftUI

enum MainTab: String, CaseIterable, Identifiable {
    case home = "Home", live = "Live", pins = "Pins", settings = "Settings"
    var id: Self { self }
}

/// The four screens. Home is reached with the round home button top-left on every screen; the
/// floating menu bar switches between Settings, Live and My Pins (design-refs/Halo-*).
struct MainTabsView: View {
    @State private var tab: MainTab = .home

    var body: some View {
        // The menu bar and the hidden system tab bar are set on each tab, not on the TabView: iOS 26
        // ignores the hidden tab bar there and kept drawing its own grey bar under ours.
        TabView(selection: $tab) {
            NavigationStack { HomeView(tab: $tab) }.withMenuBar($tab).tag(MainTab.home)
            NavigationStack { LiveView() }.withMenuBar($tab).tag(MainTab.live)
            NavigationStack { PinsView() }.withMenuBar($tab).tag(MainTab.pins)
            NavigationStack { SettingsView() }.withMenuBar($tab).tag(MainTab.settings)
        }
        .environment(\.goHome) { tab = .home }
        .background(Theme.background)
    }
}
