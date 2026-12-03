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
        TabView(selection: $tab) {
            NavigationStack { HomeView(tab: $tab) }.tag(MainTab.home)
            NavigationStack { LiveView() }.tag(MainTab.live)
            NavigationStack { PinsView() }.tag(MainTab.pins)
            NavigationStack { SettingsView() }.tag(MainTab.settings)
        }
        .toolbar(.hidden, for: .tabBar)
        .environment(\.goHome) { tab = .home }
        .safeAreaInset(edge: .bottom, spacing: 0) { MenuBar(tab: $tab) }
        .background(Theme.background)
    }
}
