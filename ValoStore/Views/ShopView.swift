import SwiftUI

enum ShopSubTab: String, CaseIterable {
    case daily = "Toko hari ini"
    case bundle = "Bundle"
    case nightmarket = "Night Market"
    case accessory = "Aksesori"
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
                    } else {
                        switch subTab {
                        case .daily: DailyView()
                        case .bundle: BundleView()
                        case .nightmarket: NightMarketView()
                        case .accessory: AccessoryView()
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
        HStack(spacing: 10) {
            GlassEffectContainer(spacing: 6) {
                HStack(spacing: 6) {
                    ForEach(ShopSubTab.allCases, id: \.self) { tab in
                        Button {
                            withAnimation(.snappy(duration: 0.35)) { subTab = tab }
                        } label: {
                            HStack(spacing: 5) {
                                if tab == .nightmarket {
                                    Image(systemName: "moon.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(Color(hex: "facc15"))
                                }
                                Text(tab.rawValue)
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundColor(subTab == tab ? Palette.text : Palette.muted)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .glassEffect(
                                subTab == tab
                                    ? .regular.tint(Palette.accent.opacity(0.45)).interactive()
                                    : .identity,
                                in: .capsule
                            )
                            .glassEffectID(tab.rawValue, in: tabNamespace)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            Spacer()
            if store.result?.mode == "demo" {
                Text("DEMO")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(.black)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .glassEffect(.regular.tint(Color(hex: "facc15")), in: .capsule)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
