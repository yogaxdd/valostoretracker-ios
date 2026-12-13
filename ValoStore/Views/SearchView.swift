import SwiftUI

enum SearchFilter: String, CaseIterable {
    case all = "Semua"
    case owned = "Dimiliki"
    case wishlist = "Wishlist"
    case inShop = "Di toko hari ini"
}

struct SearchView: View {
    @EnvironmentObject private var store: AppStore
    @State private var query = ""
    @State private var filter: SearchFilter = .all

    private let columns = [GridItem(.adaptive(minimum: 340), spacing: 12)]

    private var filtered: [CatalogItem] {
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        var list = store.catalog
        switch filter {
        case .all:
            break
        case .owned:
            list = list.filter { item in
                item.levelIds.contains { store.ownedLevelIds.contains($0) }
            }
        case .wishlist:
            let names = Set(store.wishlist)
            list = list.filter { names.contains($0.displayName) }
        case .inShop:
            let names = Set(store.result?.dailyOffers.map { $0.displayName } ?? [])
            list = list.filter { names.contains($0.displayName) }
        }
        if !q.isEmpty {
            list = list.filter { $0.displayName.lowercased().contains(q) }
        }
        return list
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                searchField
                filterChips
                Text("\(fmtNum(filtered.count)) hasil")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)

                if store.catalog.isEmpty {
                    LoadingView()
                } else if filtered.isEmpty {
                    EmptyStateView(text: emptyText)
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filtered) { item in
                            CatalogCard(item: item)
                        }
                    }
                }
            }
            .padding(14)
        }
        .task {
            await store.loadCatalogIfNeeded()
        }
    }

    private var emptyText: String {
        switch filter {
        case .owned where store.session == nil:
            return "Login Riot dulu di tab Profil untuk melihat skin yang kamu miliki."
        case .owned:
            return "Tidak ada skin dimiliki yang cocok."
        case .wishlist:
            return "Wishlist kosong. Tekan ♥ pada skin untuk menambahkan."
        case .inShop:
            return "Tidak ada skin katalog yang sedang di toko hari ini."
        case .all:
            return "Tidak ada hasil untuk pencarian ini."
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(Palette.muted)
            TextField("Cari skin", text: $query)
                .foregroundColor(Palette.text)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(Palette.muted)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .glassEffect(.regular, in: .rect(cornerRadius: 14))
    }

    private var filterChips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SearchFilter.allCases, id: \.self) { f in
                    Button {
                        withAnimation(.snappy(duration: 0.3)) { filter = f }
                    } label: {
                        Text(f.rawValue)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(filter == f ? Palette.text : Palette.muted)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .glassEffect(
                                filter == f
                                    ? .regular.tint(Palette.accent.opacity(0.45)).interactive()
                                    : .regular,
                                in: .capsule
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

private struct CatalogCard: View {
    @EnvironmentObject private var store: AppStore
    let item: CatalogItem

    var body: some View {
        let tier = tierStyle(forLabel: item.tierLabel, colorHex: item.tierColorHex)
        let owned = item.levelIds.contains { store.ownedLevelIds.contains($0) }
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TierBadge(style: tier)
                    if let weapon = item.weapon {
                        WeaponBadge(weapon: weapon)
                    }
                    if owned {
                        Text("Dimiliki")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .glassEffect(.regular.tint(Palette.green), in: .capsule)
                    }
                    Spacer()
                }
                ZStack {
                    RadialGradient(
                        colors: [tier.badge.opacity(0.18), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 190
                    )
                    RemoteImage(urlString: item.displayIcon, height: 110)
                }
            }
            .padding(12)

            HStack {
                Text(item.displayName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                    .lineLimit(2)
                Spacer()
                Button {
                    store.toggleWishlist(item.displayName)
                } label: {
                    Image(systemName: store.isWishlisted(item.displayName) ? "heart.fill" : "heart")
                        .foregroundColor(store.isWishlisted(item.displayName) ? Palette.accent : Palette.text)
                        .font(.system(size: 15))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.glass)
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
        }
        .glassEffect(.regular.tint(tier.top.opacity(0.55)), in: .rect(cornerRadius: 20))
    }
}
