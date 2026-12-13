import SwiftUI

struct WishlistView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedItem: CatalogItem?

    private let columns = [GridItem(.adaptive(minimum: 330), spacing: 12)]

    private var items: [CatalogItem] {
        store.wishlist.compactMap { store.catalogByName[$0] }
    }

    private var totalEstimate: Int {
        items.compactMap { $0.estimatedPriceVp }.reduce(0, +)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Wishlist (\(store.wishlist.count))")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Palette.text)

                if !store.wishlistInShop.isEmpty {
                    HStack(spacing: 8) {
                        Image(systemName: "heart.fill").foregroundColor(Palette.accent)
                        Text("Muncul di toko hari ini: \(store.wishlistInShop.joined(separator: ", "))")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Palette.text)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .glassEffect(.regular.tint(Color(hex: "3b1c32").opacity(0.7)), in: .rect(cornerRadius: 12))
                }

                if store.wishlist.isEmpty {
                    EmptyStateView(text: "Belum ada skin di wishlist. Tekan ikon hati pada skin untuk menambahkan.")
                } else {
                    GlassCard {
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Perkiraan total harga wishlist")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Palette.muted)
                            HStack(spacing: 8) {
                                CurrencyIconView(iconUrl: store.catalogs?.vpIcon, currency: "VP", size: 20)
                                Text("\(fmtNum(totalEstimate)) VP")
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundColor(Palette.text)
                                Spacer()
                                if let vp = store.wallet?.vp {
                                    if vp >= totalEstimate {
                                        Text("Saldo cukup untuk semuanya")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Palette.green)
                                    } else {
                                        Text("Kurang \(fmtNum(totalEstimate - vp)) VP")
                                            .font(.system(size: 11, weight: .semibold))
                                            .foregroundColor(Palette.accent)
                                    }
                                }
                            }
                            Text("Harga perkiraan dari tier skin; harga asli mengikuti toko saat muncul.")
                                .font(.system(size: 11))
                                .foregroundColor(Palette.muted)
                        }
                    }

                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(items) { item in
                            CatalogSkinCard(
                                item: item,
                                isWishlisted: true,
                                isOwned: isOwned(item),
                                onToggleWishlist: { store.toggleWishlist(item.displayName) },
                                onTap: { selectedItem = item }
                            )
                        }
                    }
                }
            }
            .padding(14)
        }
        .sheet(item: $selectedItem) { item in
            SkinDetailView(item: item)
        }
        .task { await store.loadCatalogIfNeeded() }
    }

    private func isOwned(_ item: CatalogItem) -> Bool {
        !Set(item.levelIds).isDisjoint(with: store.ownedLevelIds)
    }
}
