import SwiftUI

struct AccessoryView: View {
    @EnvironmentObject private var store: AppStore

    private let columns = [GridItem(.adaptive(minimum: 320), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Aksesori", end: store.result?.accessoryEnd, showDays: true)

            if let items = store.result?.accessoryStore, !items.isEmpty {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(items) { item in
                        AccessoryCard(item: item, balanceKc: store.wallet?.kc)
                    }
                }
            } else {
                EmptyStateView(text: "Tidak ada aksesori minggu ini.")
            }
        }
    }
}

private struct AccessoryCard: View {
    let item: AccessoryOffer
    var balanceKc: Int?

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(item.displayName)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(Palette.text)
                        .lineLimit(2)
                    Spacer()
                    Text(item.kind)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Palette.muted)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .glassEffect(.regular, in: .capsule)
                }
                RemoteImage(urlString: item.displayIcon, height: item.kind == "Card" ? 190 : 140)
            }
            .padding(12)

            HStack {
                Spacer()
                PriceLine(cost: item.costKc, balance: balanceKc, currency: "KC")
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
    }
}
