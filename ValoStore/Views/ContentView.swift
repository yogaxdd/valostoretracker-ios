import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab = 0

    var body: some View {
        ZStack {
            AmbientBackground()
            TabView(selection: $selectedTab) {
                Tab(value: 0) {
                    ShopView()
                } label: {
                    Label("Shop", systemImage: "cart.fill")
                }
                Tab(value: 1) {
                    WishlistView()
                } label: {
                    Label("Wishlist", systemImage: "heart.fill")
                }
                Tab(value: 2) {
                    HistoryView()
                } label: {
                    Label("Catatan", systemImage: "calendar")
                }
                Tab(value: 3) {
                    SearchView()
                } label: {
                    Label("Cari", systemImage: "magnifyingglass")
                }
                Tab(value: 4) {
                    SettingsView()
                } label: {
                    Label("Atur", systemImage: "slider.horizontal.3")
                }
                Tab(value: 5) {
                    ProfileView()
                } label: {
                    profileTabLabel
                }
            }
            .tint(Palette.accent)
        }
        .task {
            await store.bootstrap()
        }
    }

    @ViewBuilder
    private var profileTabLabel: some View {
        if let art = store.profile?.cardSmallArt, let url = URL(string: art) {
            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFill()
                } else {
                    Image(systemName: "person.crop.circle.fill")
                }
            }
            .frame(width: 26, height: 26)
            .clipShape(RoundedRectangle(cornerRadius: 7))
            Text("Profil")
        } else {
            Label("Profil", systemImage: "person.crop.circle.fill")
        }
    }
}
