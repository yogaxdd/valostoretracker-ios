import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedTab = 0
    @State private var profileThumb: UIImage?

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
        .task(id: store.profile?.cardSmallArt) {
            await loadProfileThumb()
        }
    }

    /// AsyncImage di label Tab iOS 26 mengabaikan frame dan membengkak;
    /// render thumbnail UIImage 26×26 yang ukurannya pasti.
    private func loadProfileThumb() async {
        guard let art = store.profile?.cardSmallArt, let url = URL(string: art),
              let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data) else {
            profileThumb = nil
            return
        }
        let size = CGSize(width: 26, height: 26)
        let renderer = UIGraphicsImageRenderer(size: size)
        profileThumb = renderer.image { _ in
            let scale = max(size.width / image.size.width, size.height / image.size.height)
            let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            let origin = CGPoint(x: (size.width - drawSize.width) / 2, y: (size.height - drawSize.height) / 2)
            image.draw(in: CGRect(origin: origin, size: drawSize))
        }
    }

    @ViewBuilder
    private var profileTabLabel: some View {
        if let profileThumb {
            Image(uiImage: profileThumb)
                .clipShape(RoundedRectangle(cornerRadius: 7))
            Text("Profil")
        } else {
            Label("Profil", systemImage: "person.crop.circle.fill")
        }
    }
}
