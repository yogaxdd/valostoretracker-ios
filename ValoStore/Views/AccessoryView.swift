import SwiftUI

struct AccessoryView: View {
    @EnvironmentObject private var store: AppStore

    private let columns = [GridItem(.adaptive(minimum: 330), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Aksesori", end: store.result?.accessoryEnd, showDays: true)

            if let items = store.result?.accessoryStore, !items.isEmpty {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(items) { item in
                        AccessoryCard(item: item, balanceKc: store.wallet?.kc, currencyIcon: store.catalogs?.kcIcon)
                    }
                }
            } else {
                EmptyStateView(text: "Tidak ada aksesori saat ini.")
            }
        }
    }
}

private struct AccessoryCard: View {
    let item: AccessoryOffer
    var balanceKc: Int?
    var currencyIcon: String?

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [Color(hex: "1c2a38"), Color(hex: "141e28")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                // Strip seni: spray menampilkan variannya, kartu menampilkan
                // wide + large + small art (seperti VST).
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(Array(arts.enumerated()), id: \.offset) { _, art in
                            ArtImage(urlString: art, height: 130)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 22)
                }
                Text(item.displayName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.7), radius: 4, y: 1)
                    .lineLimit(1)
                    .padding(12)
            }
            .frame(height: 180)

            HStack {
                Spacer()
                PriceLine(cost: item.costKc, balance: balanceKc, currency: "KC", currencyIcon: currencyIcon)
            }
            .padding(12)
            .background(Color.black.opacity(0.32))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .glassEffect(.regular.tint(Palette.card.opacity(0.55)), in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Palette.border.opacity(0.6), lineWidth: 1)
        )
    }

    private var arts: [String] {
        if !item.arts.isEmpty { return item.arts }
        return [item.displayIcon].compactMap { $0 }
    }
}

private struct ArtImage: View {
    let urlString: String
    var height: CGFloat

    var body: some View {
        if let url = URL(string: urlString) {
            AsyncImage(url: url) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().scaledToFit()
                default:
                    Color.black.opacity(0.2)
                }
            }
            .frame(height: height)
        }
    }
}
