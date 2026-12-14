import SwiftUI

enum ShopSubTab: String, CaseIterable {
    case daily = "Toko hari ini"
    case bundle = "Bundle"
    case nightmarket = "Night Market"
    case accessory = "Aksesori"
    case esports = "E-Sports"
}

struct ShopView: View {
    @EnvironmentObject private var store: AppStore
    @State private var subTab: ShopSubTab = .daily
    @Namespace private var tabNamespace

    var body: some View {
        VStack(spacing: 0) {
            subTabHeader
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    if let error = store.errorMessage {
                        ErrorBanner(message: error)
                    }
                    if store.isLoading && store.result == nil {
                        LoadingView()
                    } else if store.session == nil {
                        EmptyStateView(text: "Login Riot dulu di tab Profil untuk melihat toko kamu.")
                    } else {
                        switch subTab {
                        case .daily: DailyView()
                        case .bundle: BundleView(esports: false)
                        case .nightmarket: NightMarketView()
                        case .accessory: AccessoryView()
                        case .esports: BundleView(esports: true)
                        }
                    }
                }
                .padding(14)
            }
            .refreshable {
                await store.refresh()
            }
        }
    }

    private var subTabHeader: some View {
        HStack(spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(ShopSubTab.allCases, id: \.self) { tab in
                        Button {
                            withAnimation(.snappy(duration: 0.3)) { subTab = tab }
                        } label: {
                            VStack(spacing: 5) {
                                HStack(spacing: 5) {
                                    if tab == .nightmarket {
                                        Image(systemName: "moon.fill")
                                            .font(.system(size: 12))
                                            .foregroundColor(Color(hex: "facc15"))
                                    }
                                    Text(tab.rawValue)
                                        .font(.system(size: 15, weight: .bold))
                                        .foregroundColor(subTab == tab ? Palette.accent : Palette.muted)
                                        .lineLimit(1)
                                }
                                ZStack {
                                    Capsule()
                                        .fill(Color.clear)
                                        .frame(width: 26, height: 3)
                                    if subTab == tab {
                                        Capsule()
                                            .fill(Palette.accent)
                                            .frame(width: 26, height: 3)
                                            .matchedGeometryEffect(id: "shopTabUnderline", in: tabNamespace)
                                    }
                                }
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 2)
            }

            ShareLink(item: store.shareText) {
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(Palette.text)
                    .frame(width: 34, height: 34)
            }
            .buttonStyle(.glass)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}
