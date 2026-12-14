import SwiftUI

/// Top level: the system tab bar (Liquid Glass on iOS 26), one NavigationStack per tab.
struct RootView: View {
    @State private var tab: AppTab = .home

    var body: some View {
        TabView(selection: $tab) {
            Tab("Home", systemImage: "house", value: AppTab.home) {
                HomeView()
            }
            Tab("Art", systemImage: "photo.on.rectangle.angled", value: AppTab.art) {
                ArtView()
            }
            Tab("Settings", systemImage: "gearshape", value: AppTab.settings) {
                SettingsView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
    }
}

enum AppTab: Hashable {
    case home, art, settings
}

#Preview {
    RootView()
}
