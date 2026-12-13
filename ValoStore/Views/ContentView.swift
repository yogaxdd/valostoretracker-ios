import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab = 0

    var body: some View {
        ZStack {
            AmbientBackground()
            TabView(selection: $selectedTab) {
                ShopView()
                    .tabItem { Label("Shop", systemImage: "bag.fill") }
                    .tag(0)
                WishlistView()
                    .tabItem { Label("Wishlist", systemImage: "heart.fill") }
                    .tag(1)
                HistoryView()
                    .tabItem { Label("Catatan", systemImage: "calendar") }
                    .tag(2)
                SearchView()
                    .tabItem { Label("Cari", systemImage: "magnifyingglass") }
                    .tag(3)
                SettingsView()
                    .tabItem { Label("Atur", systemImage: "slider.horizontal.3") }
                    .tag(4)
                ProfileView()
                    .tabItem { Label("Profil", systemImage: "person.crop.circle.fill") }
                    .tag(5)
            }
            .tint(Palette.accent)
        }
        .task {
            await store.bootstrap()
        }
    }
}
