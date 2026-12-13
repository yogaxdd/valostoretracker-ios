import AVKit
import SwiftUI

struct SkinDetailView: View {
    @EnvironmentObject private var store: AppStore
    let item: CatalogItem
    @Environment(\.dismiss) private var dismiss
    @State private var selectedLevelIndex = 0
    @State private var selectedChromaIndex: Int? = nil
    @State private var player: AVPlayer?

    private var tier: TierStyle { tierStyle(forLabel: item.tierLabel, colorHex: item.tierColorHex) }

    private var currentLevel: SkinLevelInfo? {
        guard item.levels.indices.contains(selectedLevelIndex) else { return item.levels.first }
        return item.levels[selectedLevelIndex]
    }

    private var currentChroma: SkinChromaInfo? {
        guard let idx = selectedChromaIndex, item.chromas.indices.contains(idx) else { return nil }
        return item.chromas[idx]
    }

    private var videoUrl: String? {
        currentChroma?.streamedVideo ?? currentLevel?.streamedVideo
    }

    private var shopOffer: DailyOffer? {
        store.result?.dailyOffers.first(where: { $0.displayName == item.displayName })
    }

    private var isOwned: Bool {
        !Set(item.levelIds).isDisjoint(with: store.ownedLevelIds)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    mediaSection
                    levelChromaSection
                    infoSection
                }
                .padding(14)
            }
            .background(AmbientBackground())
            .navigationTitle(item.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        store.toggleWishlist(item.displayName)
                    } label: {
                        Image(systemName: store.isWishlisted(item.displayName) ? "heart.fill" : "heart")
                            .foregroundColor(store.isWishlisted(item.displayName) ? Palette.accent : Palette.muted)
                    }
                }
                ToolbarItem(placement: .topBarLeading) {
                    Button("Tutup") { dismiss() }
                }
            }
        }
        .onChange(of: videoUrl) { _, newValue in
            setupPlayer(newValue)
        }
        .onAppear { setupPlayer(videoUrl) }
        .onDisappear { player?.pause() }
    }

    private func setupPlayer(_ urlString: String?) {
        player?.pause()
        guard let urlString, let url = URL(string: urlString) else {
            player = nil
            return
        }
        let p = AVPlayer(url: url)
        p.isMuted = true
        player = p
        p.play()
    }

    private var mediaSection: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [tier.top, Color(hex: "141e28")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                if let player {
                    VideoPlayer(player: player)
                        .frame(height: 230)
                } else {
                    RemoteImage(urlString: currentChroma?.fullRender ?? currentLevel?.displayIcon ?? item.displayIcon, height: 190)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 20)
                }
                HStack(spacing: 8) {
                    TierBadge(style: tier)
                    if let weapon = item.weapon { WeaponBadge(weapon: weapon) }
                    if isOwned {
                        Text("Dimiliki")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Palette.green)
                            .clipShape(RoundedRectangle(cornerRadius: 7))
                    }
                }
                .padding(12)
            }
            .frame(height: 230)
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .glassEffect(.regular.tint(tier.top.opacity(0.5)), in: .rect(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(tier.badge.opacity(0.35), lineWidth: 1))
    }

    private var levelChromaSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if item.levels.count > 1 {
                Text("Level")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Palette.text)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(Array(item.levels.enumerated()), id: \.offset) { idx, level in
                            Button(level.displayName) {
                                selectedLevelIndex = idx
                                selectedChromaIndex = nil
                            }
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(selectedLevelIndex == idx ? Palette.accent : Palette.text)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .overlay(Capsule().stroke(selectedLevelIndex == idx ? Palette.accent : Palette.border, lineWidth: 1))
                            .clipShape(Capsule())
                        }
                    }
                }
            }

            if !item.chromas.isEmpty {
                Text("Chroma")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundColor(Palette.text)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(item.chromas.enumerated()), id: \.offset) { idx, chroma in
                            Button {
                                selectedChromaIndex = selectedChromaIndex == idx ? nil : idx
                            } label: {
                                VStack(spacing: 4) {
                                    if let swatch = chroma.swatch, let url = URL(string: swatch) {
                                        AsyncImage(url: url) { phase in
                                            if case .success(let image) = phase {
                                                image.resizable().scaledToFit()
                                            } else {
                                                Color.black.opacity(0.3)
                                            }
                                        }
                                        .frame(width: 44, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(selectedChromaIndex == idx ? Palette.accent : Palette.border, lineWidth: 1.5)
                                        )
                                    } else {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.black.opacity(0.3))
                                            .frame(width: 44, height: 44)
                                    }
                                    Text(chroma.displayName.isEmpty ? "Chroma \(idx + 1)" : chroma.displayName)
                                        .font(.system(size: 9))
                                        .foregroundColor(Palette.muted)
                                        .lineLimit(1)
                                        .frame(width: 56)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private var infoSection: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                infoRow(label: "Tier", value: tier.label)
                if let weapon = item.weapon {
                    infoRow(label: "Senjata", value: weapon)
                }
                if let episode = item.episodeName, !episode.isEmpty {
                    infoRow(label: "Episode", value: episode)
                }
                infoRow(label: "Rotasi toko", value: item.inRotation ? "Dalam rotasi" : "Di luar rotasi")
                Divider().overlay(Palette.border.opacity(0.5))
                if let shopOffer {
                    HStack {
                        Text("Harga di toko hari ini")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Palette.muted)
                        Spacer()
                        PriceLine(cost: shopOffer.costVp, balance: store.wallet?.vp, currency: "VP", currencyIcon: store.catalogs?.vpIcon)
                    }
                } else if item.estimatedPriceVp > 0 {
                    HStack {
                        Text("Perkiraan harga")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(Palette.muted)
                        Spacer()
                        HStack(spacing: 6) {
                            CurrencyIconView(iconUrl: store.catalogs?.vpIcon, currency: "VP")
                            Text("\(fmtNum(item.estimatedPriceVp)) VP")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(Palette.text)
                        }
                    }
                    Text("Perkiraan dari tier skin; harga asli mengikuti toko Riot.")
                        .font(.system(size: 11))
                        .foregroundColor(Palette.muted)
                }

                Button {
                    store.toggleWishlist(item.displayName)
                } label: {
                    HStack {
                        Image(systemName: store.isWishlisted(item.displayName) ? "heart.fill" : "heart")
                        Text(store.isWishlisted(item.displayName) ? "Hapus dari Wishlist" : "Tambah ke Wishlist")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                }
                .buttonStyle(.glass)
            }
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(Palette.muted)
            Spacer()
            Text(value)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Palette.text)
        }
    }
}
