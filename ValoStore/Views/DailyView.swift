import SwiftUI

struct DailyView: View {
    @EnvironmentObject private var store: AppStore

    private let columns = [GridItem(.adaptive(minimum: 340), spacing: 12)]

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
                .background(Color(hex: "3b1c32"))
                .clipShape(RoundedRectangle(cornerRadius: 10))
            }

            if let result = store.result {
                if result.dailyOffers.isEmpty {
                    EmptyStateView(text: "Tidak ada penawaran harian.")
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(result.dailyOffers) { offer in
                            OfferCardView(
                                offer: offer,
                                balanceVp: store.wallet?.vp,
                                isWishlisted: store.isWishlisted(offer.displayName),
                                onToggleWishlist: { store.toggleWishlist(offer.displayName) }
                            )
                        }
                    }
                }
            }
        }
    }
}
