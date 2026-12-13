import SwiftUI

enum SearchChip: String, CaseIterable {
    case all = "Semua"
    case owned = "Dimiliki"
    case inRotation = "Dalam rotasi"
    case outRotation = "Di luar rotasi"
    case wishlist = "Wishlist"
}

enum SearchSort: String, CaseIterable {
    case name = "Nama A–Z"
    case tierDesc = "Tier tertinggi"
    case weapon = "Senjata"
}

struct SearchView: View {
    @EnvironmentObject private var store: AppStore
    @State private var query = ""
    @State private var chip: SearchChip = .all
    @State private var sort: SearchSort = .name
    @State private var showFilters = false
    @State private var selectedWeapons: Set<String> = []
    @State private var selectedTiers: Set<String> = []
    @State private var selectedItem: CatalogItem?

    private let columns = [GridItem(.adaptive(minimum: 330), spacing: 12)]

    private var tierOrder: [String: Int] {
        ["Ultra": 5, "Exclusive": 4, "Premium": 3, "Deluxe": 2, "Select": 1]
    }

    private var allWeapons: [String] {
        Array(Set(store.catalog.compactMap { $0.weapon })).sorted()
    }

    private var filtered: [CatalogItem] {
        var list = store.catalog
        let q = query.trimmingCharacters(in: .whitespaces).lowercased()
        if !q.isEmpty {
            list = list.filter {
                $0.displayName.lowercased().contains(q)
                    || ($0.weapon ?? "").lowercased().contains(q)
            }
        }
        switch chip {
        case .all: break
        case .owned:
            list = list.filter { !Set($0.levelIds).isDisjoint(with: store.ownedLevelIds) }
        case .inRotation:
            list = list.filter { $0.inRotation }
        case .outRotation:
            list = list.filter { !$0.inRotation }
        case .wishlist:
            list = list.filter { store.wishlist.contains($0.displayName) }
        }
        if !selectedWeapons.isEmpty {
            list = list.filter { selectedWeapons.contains($0.weapon ?? "") }
        }
        if !selectedTiers.isEmpty {
            list = list.filter { selectedTiers.contains($0.tierLabel ?? "") }
        }
        switch sort {
        case .name:
            list.sort { $0.displayName < $1.displayName }
        case .tierDesc:
            list.sort {
                let a = tierOrder[$0.tierLabel ?? ""] ?? 0
                let b = tierOrder[$1.tierLabel ?? ""] ?? 0
                return a != b ? a > b : $0.displayName < $1.displayName
            }
        case .weapon:
            list.sort {
                ($0.weapon ?? "", $0.displayName) < ($1.weapon ?? "", $1.displayName)
            }
        }
        return list
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundColor(Palette.muted)
                        TextField("Cari skin", text: $query)
                            .font(.system(size: 14))
                            .foregroundColor(Palette.text)
                            .autocorrectionDisabled()
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .glassEffect(.regular, in: .rect(cornerRadius: 12))

                    Menu {
                        ForEach(SearchSort.allCases, id: \.self) { option in
                            Button {
                                sort = option
                            } label: {
                                Label(option.rawValue, systemImage: sort == option ? "checkmark" : "arrow.up.arrow.down")
                            }
                        }
                    } label: {
                        Image(systemName: "arrow.up.arrow.down")
                            .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.glass)

                    Button {
                        showFilters = true
                    } label: {
                        Image(systemName: "line.3.horizontal.decrease")
                            .frame(width: 38, height: 38)
                    }
                    .buttonStyle(.glass)
                }

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(SearchChip.allCases, id: \.self) { option in
                            Button(option.rawValue) { chip = option }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(chip == option ? Palette.accent : Palette.text)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .overlay(
                                    Capsule().stroke(chip == option ? Palette.accent : Palette.border, lineWidth: 1)
                                )
                                .background(Color.white.opacity(chip == option ? 0.04 : 0.02))
                                .clipShape(Capsule())
                        }
                    }
                }

                Text("\(fmtNum(filtered.count)) hasil")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Palette.muted)

                if filtered.isEmpty {
                    EmptyStateView(text: store.catalog.isEmpty ? "Memuat katalog skin..." : "Tidak ada skin yang cocok.")
                } else {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(filtered) { item in
                            CatalogSkinCard(
                                item: item,
                                isWishlisted: store.isWishlisted(item.displayName),
                                isOwned: !Set(item.levelIds).isDisjoint(with: store.ownedLevelIds),
                                onToggleWishlist: { store.toggleWishlist(item.displayName) },
                                onTap: { selectedItem = item }
                            )
                        }
                    }
                }
            }
            .padding(14)
        }
        .sheet(item: $selectedItem) { item in
            SkinDetailView(item: item)
        }
        .sheet(isPresented: $showFilters) {
            FilterSheet(
                weapons: allWeapons,
                selectedWeapons: $selectedWeapons,
                selectedTiers: $selectedTiers
            )
        }
        .task { await store.loadCatalogIfNeeded() }
    }
}

private struct FilterSheet: View {
    let weapons: [String]
    @Binding var selectedWeapons: Set<String>
    @Binding var selectedTiers: Set<String>
    @Environment(\.dismiss) private var dismiss

    private let tiers = ["Ultra", "Exclusive", "Premium", "Deluxe", "Select"]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Tier")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                        FlowChips(options: tiers, selected: selectedTiers) { tier in
                            toggle(tier, in: &selectedTiers)
                        }
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Senjata")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                        FlowChips(options: weapons, selected: selectedWeapons) { weapon in
                            toggle(weapon, in: &selectedWeapons)
                        }
                    }
                    Button("Bersihkan filter") {
                        selectedWeapons = []
                        selectedTiers = []
                    }
                    .buttonStyle(.glass)
                    .font(.system(size: 13, weight: .semibold))
                }
                .padding(16)
            }
            .background(Palette.bg)
            .navigationTitle("Filter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Selesai") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func toggle(_ value: String, in set: inout Set<String>) {
        if set.contains(value) { set.remove(value) } else { set.insert(value) }
    }
}

private struct FlowChips: View {
    let options: [String]
    let selected: Set<String>
    var onTap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(options, id: \.self) { option in
                Button(option) { onTap(option) }
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(selected.contains(option) ? Palette.accent : Palette.text)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .overlay(Capsule().stroke(selected.contains(option) ? Palette.accent : Palette.border, lineWidth: 1))
                    .clipShape(Capsule())
            }
        }
    }
}
