import SwiftUI

struct BundleView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "Bundle", end: store.result?.bundleEnd, showDays: true)

            if let bundle = store.result?.featuredBundle {
                VStack(alignment: .leading, spacing: 0) {
                    if let icon = bundle.displayIcon {
                        RemoteImage(urlString: icon, height: 190)
                            .background(Color.black.opacity(0.20))
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top) {
                            Text(bundle.name)
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(Palette.text)
                            Spacer()
                            PriceLine(cost: bundle.priceVp, balance: store.wallet?.vp, currency: "VP")
                        }
                        ForEach(bundle.items) { item in
                            HStack(spacing: 10) {
                                RemoteImage(urlString: item.displayIcon, height: 36)
                                    .frame(width: 84)
                                Text(item.displayName)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(Palette.text)
                                    .lineLimit(2)
                                Spacer()
                                VStack(alignment: .trailing, spacing: 1) {
                                    if item.baseCostVp > item.costVp {
                                        Text("\(fmtNum(item.baseCostVp)) VP")
                                            .font(.system(size: 11))
                                            .foregroundColor(Palette.muted)
                                            .strikethrough()
                                    }
                                    Text("\(fmtNum(item.costVp)) VP")
                                        .font(.system(size: 13, weight: .bold))
                                        .foregroundColor(Palette.text)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .glassEffect(.regular, in: .rect(cornerRadius: 12))
                        }
                    }
                    .padding(14)
                }
                .glassEffect(.regular, in: .rect(cornerRadius: 20))
            } else {
                EmptyStateView(text: "Tidak ada bundle aktif.")
            }
        }
    }
}
