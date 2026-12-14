import SwiftUI

struct DailyView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedItem: CatalogItem?

    private let columns = [GridItem(.adaptive(minimum: 330), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Toko hari ini", end: store.result?.dailyEnd)

            if !store.wishlistInShop.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "heart.fill")
                        .foregroundColor(Palette.accent)
                    Text("Skin wishlist kamu muncul di toko hari ini: \(store.wishlistInShop.joined(separator: ", "))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Palette.text)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .glassEffect(.regular.tint(Color(hex: "3b1c32").opacity(0.7)), in: .rect(cornerRadius: 12))
            }

            if let result = store.result {
                if result.dailyOffers.isEmpty {
                    EmptyStateView(text: "Tidak ada penawaran harian.")
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(result.dailyOffers) { offer in
                            ShopOfferCard(
                                name: offer.displayName,
                                iconUrl: offer.displayIcon,
                                tier: tierStyle(forLabel: offer.tierLabel, colorHex: offer.tierColorHex),
                                weapon: offer.weapon,
                                costVp: offer.costVp,
                                balanceVp: store.wallet?.vp,
                                currencyIcon: store.catalogs?.vpIcon,
                                isWishlisted: store.isWishlisted(offer.displayName),
                                hasVideo: store.catalogs?.itemByLevelId[offer.skinLevelId]?.hasVideo ?? false,
                                onToggleWishlist: { store.toggleWishlist(offer.displayName) },
                                onTap: { selectedItem = store.catalogs?.itemByLevelId[offer.skinLevelId] ?? store.catalogByName[offer.displayName] }
                            )
                        }
                    }
                }
            }
        }
        .sheet(item: $selectedItem) { item in
            SkinDetailView(item: item)
        }
    }
}
