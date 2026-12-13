import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Wishlist (\(store.wishlist.count))")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Palette.text)

                if store.wishlist.isEmpty {
                    EmptyStateView(text: "Belum ada skin di wishlist. Tekan ikon ♥ pada skin untuk menambahkan.")
                } else {
                    ForEach(store.wishlist, id: \.self) { name in
                        WishlistRow(name: name)
                    }
                }
            }
            .padding(14)
        }
        .task {
            await store.loadCatalogIfNeeded()
        }
    }
}

private struct WishlistRow: View {
    @EnvironmentObject private var store: AppStore
    let name: String

    var body: some View {
        let item = store.catalogByName[name]
        let inShop = store.wishlistInShop.contains(name)
        HStack(spacing: 12) {
            RemoteImage(urlString: item?.displayIcon, height: 44)
                .frame(width: 96)
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(Palette.text)
                    .lineLimit(2)
                if inShop {
                    Text("Ada di toko hari ini!")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Palette.accentSoft)
                }
            }
            Spacer()
            Button("Hapus") {
                store.toggleWishlist(name)
            }
            .buttonStyle(.glass)
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(Palette.accentSoft)
        }
        .padding(12)
        .glassEffect(
            inShop ? .regular.tint(Palette.accent.opacity(0.30)) : .regular,
            in: .rect(cornerRadius: 16)
        )
    }
}
