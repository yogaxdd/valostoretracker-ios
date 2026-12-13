import SwiftUI

struct BundleView: View {
    @EnvironmentObject private var store: AppStore
    var esports: Bool = false
    @State private var selectedItem: CatalogItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SectionHeader(title: esports ? "E-Sports" : "Bundle")
            let bundles = esports ? (store.result?.esportsBundles ?? []) : (store.result?.featuredBundles ?? [])
            if bundles.isEmpty {
                EmptyStateView(text: esports ? "Tidak ada bundle E-Sports saat ini." : "Tidak ada bundle aktif.")
            } else {
                ForEach(bundles) { bundle in
                    BundleCard(bundle: bundle) { item in
                        selectedItem = item
                    }
                }
            }
        }
        .sheet(item: $selectedItem) { item in
            SkinDetailView(item: item)
        }
    }
}

private struct BundleCard: View {
    @EnvironmentObject private var store: AppStore
    let bundle: FeaturedBundle
    var onSelectSkin: (CatalogItem) -> Void

    var body: some View {
        VStack(spacing: 0) {
            // Hero
            ZStack(alignment: .topLeading) {
                if let icon = bundle.displayIcon, let url = URL(string: icon) {
                    AsyncImage(url: url) { phase in
                        switch phase {
                        case .success(let image):
                            image.resizable().scaledToFill()
                        default:
                            Color(hex: "1c2f47")
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 190)
                    .clipped()
                } else {
                    LinearGradient(
                        colors: [Color(hex: "1c2f47"), Color(hex: "141e28")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 120)
                }
                HStack(alignment: .top) {
                    Text(bundle.name)
                        .font(.system(size: 17, weight: .bold))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.6), radius: 4, y: 1)
                    Spacer()
                    if bundle.discountPercent > 0 {
                        DiscountBadge(percent: bundle.discountPercent)
                    }
                }
                .padding(12)
            }

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Image(systemName: "clock")
                                .font(.system(size: 13))
                                .foregroundColor(Palette.muted)
                            if let result = store.result {
                                CountdownText(end: result.bundleEnd(bundle), showDays: true)
                            }
                        }
                        Text("\(bundle.items.count) item")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundColor(Palette.text)
                    }
                    Spacer()
                    PriceLine(
                        cost: bundle.priceVp,
                        baseCost: bundle.basePriceVp > bundle.priceVp ? bundle.basePriceVp : nil,
                        discountPercent: bundle.discountPercent,
                        balance: store.wallet?.vp,
                        currency: "VP",
                        currencyIcon: store.catalogs?.vpIcon
                    )
                }

                ForEach(bundle.items) { item in
                    Divider().overlay(Palette.border.opacity(0.5))
                    BundleItemRow(item: item) {
                        if let catalogItem = store.catalogs?.itemByLevelId[item.skinLevelId] {
                            onSelectSkin(catalogItem)
                        }
                    }
                }
            }
            .padding(14)
            .background(Color.black.opacity(0.25))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .glassEffect(.regular.tint(Palette.card.opacity(0.6)), in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(Palette.accent.opacity(0.25), lineWidth: 1)
        )
    }
}

private struct BundleItemRow: View {
    @EnvironmentObject private var store: AppStore
    let item: BundleItem
    var onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                ZStack {
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.black.opacity(0.35))
                    if let icon = item.displayIcon, let url = URL(string: icon) {
                        AsyncImage(url: url) { phase in
                            if case .success(let image) = phase {
                                image.resizable().scaledToFit().padding(4)
                            }
                        }
                    }
                }
                .frame(width: 74, height: 46)

                VStack(alignment: .leading, spacing: 4) {
                    Text(item.displayName)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    Text(store.catalogs?.kindLabel(item.kind) ?? item.kind)
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(Palette.muted)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.07))
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }

                Spacer()

                VStack(alignment: .trailing, spacing: 2) {
                    if item.isPromo {
                        if item.baseCostVp > 0 {
                            Text("\(fmtNum(item.baseCostVp)) VP")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Palette.muted)
                                .strikethrough()
                        }
                        Text("Termasuk")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Palette.accent)
                    } else {
                        if item.baseCostVp > item.costVp {
                            Text("\(fmtNum(item.baseCostVp)) VP")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundColor(Palette.muted)
                                .strikethrough()
                        }
                        Text("\(fmtNum(item.costVp)) VP")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Palette.text)
                    }
                }

                if item.kind == "Skin" {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Palette.muted)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(item.kind != "Skin")
    }
}
