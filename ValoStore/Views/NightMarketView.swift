import SwiftUI

struct NightMarketView: View {
    @EnvironmentObject private var store: AppStore
    @State private var revealed: Set<String> = []

    private let columns = [GridItem(.adaptive(minimum: 340), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Night Market", end: store.result?.bonusEnd, showDays: true)
            if let offers = store.result?.bonusStore, !offers.isEmpty, revealed.count < offers.count {
                HStack {
                    Spacer()
                    Button("Buka semua") {
                        withAnimation(.snappy(duration: 0.4)) {
                            revealed = Set(offers.map { $0.offerId })
                        }
                    }
                    .buttonStyle(.glass)
                    .font(.system(size: 12, weight: .semibold))
                }
            }

            if let offers = store.result?.bonusStore, !offers.isEmpty {
                LazyVGrid(columns: columns, spacing: 12) {
                    ForEach(offers) { offer in
                        NightMarketCard(
                            offer: offer,
                            balanceVp: store.wallet?.vp,
                            flipped: revealed.contains(offer.offerId)
                        ) {
                            withAnimation(.snappy(duration: 0.45)) {
                                if revealed.contains(offer.offerId) {
                                    revealed.remove(offer.offerId)
                                } else {
                                    revealed.insert(offer.offerId)
                                }
                            }
                        }
                    }
                }
            } else {
                EmptyStateView(text: "Night Market sedang tidak aktif.")
            }
        }
    }
}

private struct NightMarketCard: View {
    let offer: BonusOffer
    var balanceVp: Int?
    let flipped: Bool
    let onTap: () -> Void

    var body: some View {
        ZStack {
            front
                .rotation3DEffect(.degrees(flipped ? 0 : 90), axis: (x: 0, y: 1, z: 0))
                .opacity(flipped ? 1 : 0)
            back
                .rotation3DEffect(.degrees(flipped ? -90 : 0), axis: (x: 0, y: 1, z: 0))
                .opacity(flipped ? 0 : 1)
        }
        .onTapGesture(perform: onTap)
    }

    private var back: some View {
        VStack(spacing: 12) {
            Image(systemName: "moon.stars.fill")
                .font(.system(size: 44))
                .foregroundStyle(
                    LinearGradient(
                        colors: [Color(hex: "c4b5fd"), Color(hex: "818cf8")],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            Text("NIGHT MARKET")
                .font(.system(size: 15, weight: .heavy))
                .foregroundColor(Palette.text)
                .tracking(2)
            Text("Ketuk untuk membuka")
                .font(.system(size: 12))
                .foregroundColor(Palette.muted)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 230)
        .glassEffect(.regular.tint(Color(hex: "351d36").opacity(0.65)).interactive(), in: .rect(cornerRadius: 20))
    }

    private var front: some View {
        let tier = tierStyle(forCost: offer.costVp)
        return VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    DiscountBadge(percent: offer.discountPercent)
                    TierBadge(style: tier)
                    if let weapon = offer.weapon {
                        WeaponBadge(weapon: weapon)
                    }
                    Spacer()
                }
                ZStack {
                    RadialGradient(
                        colors: [Color(hex: "a78bfa").opacity(0.22), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 190
                    )
                    RemoteImage(urlString: offer.displayIcon, height: 100)
                }
            }
            .padding(12)

            HStack(alignment: .top) {
                Text(offer.displayName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                    .lineLimit(2)
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    HStack(spacing: 5) {
                        Text("\(fmtNum(offer.costVp)) VP")
                            .font(.system(size: 12))
                            .foregroundColor(Palette.muted)
                            .strikethrough()
                        Text("\(fmtNum(offer.discountCostVp)) VP")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                    }
                    if let balanceVp {
                        if balanceVp >= offer.discountCostVp {
                            Text("Saldo setelah pembelian: \(fmtNum(balanceVp - offer.discountCostVp)) VP")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Palette.green)
                        } else {
                            Text("Kurang \(fmtNum(offer.discountCostVp - balanceVp)) VP")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Palette.accentSoft)
                        }
                    }
                }
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
        }
        .frame(height: 230)
        .glassEffect(.regular.tint(Color(hex: "351d36").opacity(0.55)), in: .rect(cornerRadius: 20))
    }
}
