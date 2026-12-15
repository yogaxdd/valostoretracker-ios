import SwiftUI

struct NightMarketView: View {
    @EnvironmentObject private var store: AppStore
    @State private var revealed: Set<String> = []
    @State private var showPack = false
    @State private var selectedItem: CatalogItem?

    private let columns = [GridItem(.adaptive(minimum: 330), spacing: 12)]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: "moon.fill")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color(hex: "facc15"))
                Text("Night Market")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Palette.text)
                if let offers = store.result?.bonusStore, !offers.isEmpty {
                    Button {
                        showPack = true
                    } label: {
                        PackThumb(count: offers.count)
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                if let end = store.result?.bonusEnd {
                    HStack(spacing: 6) {
                        Image(systemName: "clock")
                            .font(.system(size: 15))
                            .foregroundColor(Palette.muted)
                        CountdownText(end: end, showDays: true)
                    }
                }
            }

            if let offers = store.result?.bonusStore, !offers.isEmpty, let end = store.result?.bonusEnd {
                if !store.isNMOpened(end: end) {
                    packPrompt(count: offers.count)
                } else {
                    if revealed.count < offers.count {
                        HStack {
                            Spacer()
                            Button("Buka semua") {
                                withAnimation(.snappy(duration: 0.4)) {
                                    revealed = Set(offers.map { $0.offerId })
                                }
                                store.setNMRevealed(revealed, end: end)
                            }
                            .buttonStyle(.glass)
                            .font(.system(size: 12, weight: .semibold))
                        }
                    }
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(offers) { offer in
                            NightMarketCard(
                                offer: offer,
                                balanceVp: store.wallet?.vp,
                                currencyIcon: store.catalogs?.vpIcon,
                                hasVideo: store.catalogs?.itemByLevelId[offer.skinLevelId]?.hasVideo ?? false,
                                flipped: revealed.contains(offer.offerId),
                                onTap: {
                                    withAnimation(.snappy(duration: 0.45)) {
                                        if revealed.contains(offer.offerId) {
                                            revealed.remove(offer.offerId)
                                        } else {
                                            revealed.insert(offer.offerId)
                                        }
                                    }
                                    store.setNMRevealed(revealed, end: end)
                                },
                                onDetail: {
                                    selectedItem = store.catalogs?.itemByLevelId[offer.skinLevelId]
                                }
                            )
                        }
                    }
                }
            } else {
                EmptyStateView(text: "Night Market sedang tidak aktif.")
            }
        }
        .fullScreenCover(isPresented: $showPack) {
            PackOpeningView()
        }
        .onAppear { loadRevealed() }
        .onChange(of: store.result?.bonusEnd) { _, _ in loadRevealed() }
        .onChange(of: showPack) { _, isShown in
            if !isShown { loadRevealed() }
        }
        .sheet(item: $selectedItem) { item in
            SkinDetailView(item: item)
        }
    }

    private func loadRevealed() {
        guard let end = store.result?.bonusEnd else { return }
        revealed = store.nmRevealedIds(end: end)
    }

    private func packPrompt(count: Int) -> some View {
        Button {
            showPack = true
        } label: {
            VStack(spacing: 10) {
                PackVisual(count: count, compact: true)
                Text("Paket Night Market menunggumu")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                Text("Ketuk untuk membuka paket dan melihat \(count) skin diskon.")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 22)
            .glassEffect(.regular.tint(Color(hex: "351d36").opacity(0.6)).interactive(), in: .rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
    }
}

private struct PackThumb: View {
    let count: Int

    var body: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 5)
                .fill(
                    LinearGradient(
                        colors: [Color(hex: "2b3a67"), Color(hex: "141e28")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .frame(width: 26, height: 36)
                .overlay(
                    Image(systemName: "moon.fill")
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "c4b5fd"))
                )
            Text("\(count)")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, 4)
                .padding(.vertical, 1)
                .background(Palette.accent)
                .clipShape(Capsule())
                .offset(x: 6, y: -6)
        }
    }
}

/// Visual paket Night Market (digambar dengan SwiftUI, bukan aset VST).
struct PackVisual: View {
    let count: Int
    var compact: Bool = false
    var tearProgress: Double = 0

    var body: some View {
        let width: CGFloat = compact ? 130 : 230
        let height: CGFloat = compact ? 185 : 330
        ZStack(alignment: .topTrailing) {
            VStack(spacing: 0) {
                crimp
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: "1b2a4a"), Color(hex: "0d1526"), Color(hex: "2b1b4a")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    AngularGradient(
                        colors: [
                            Color(hex: "7dd3fc").opacity(0.35),
                            Color(hex: "c4b5fd").opacity(0.25),
                            Color.clear,
                            Color(hex: "f0abfc").opacity(0.2),
                            Color(hex: "7dd3fc").opacity(0.35),
                        ],
                        center: .center
                    )
                    VStack(spacing: compact ? 6 : 12) {
                        Text("NIGHT\nMARKET")
                            .font(.system(size: compact ? 20 : 34, weight: .black))
                            .italic()
                            .multilineTextAlignment(.center)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [.white, Color(hex: "a5b4fc")],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                        ZStack {
                            Image(systemName: "moon.fill")
                                .font(.system(size: compact ? 44 : 76))
                                .foregroundStyle(
                                    LinearGradient(
                                        colors: [Color(hex: "e0e7ff"), Color(hex: "818cf8")],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    )
                                )
                            Image(systemName: "sparkle")
                                .font(.system(size: compact ? 16 : 26))
                                .foregroundColor(.white)
                                .offset(x: compact ? 14 : 24, y: compact ? -8 : -14)
                        }
                    }
                    .padding(.vertical, compact ? 14 : 26)
                }
                crimp
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .stroke(Color.white.opacity(0.25), lineWidth: 1)
            )
            .overlay(alignment: .top) {
                // Garis robekan yang tumbuh saat ditahan.
                Rectangle()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: width * tearProgress, height: 2)
                    .offset(y: 14)
            }
            .shadow(color: Color(hex: "6366f1").opacity(0.45), radius: 24, y: 8)

            Text("\(count)")
                .font(.system(size: compact ? 13 : 18, weight: .bold))
                .foregroundColor(.white)
                .padding(.horizontal, compact ? 8 : 12)
                .padding(.vertical, compact ? 4 : 6)
                .background(Color(hex: "141e28"))
                .clipShape(RoundedRectangle(cornerRadius: 10))
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .stroke(Color.white.opacity(0.4), lineWidth: 1)
                )
                .offset(x: 14, y: -10)
        }
    }

    private var crimp: some View {
        HStack(spacing: 2) {
            ForEach(0..<24, id: \.self) { _ in
                Rectangle()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 2, height: 12)
            }
        }
        .frame(maxWidth: .infinity)
        .background(Color(hex: "94a3b8").opacity(0.35))
        .clipped()
    }
}

// MARK: - Layar buka paket (tahan untuk merobek)

struct PackOpeningView: View {
    @EnvironmentObject private var store: AppStore
    @Environment(\.dismiss) private var dismiss
    @GestureState private var pressing = false
    @State private var tearProgress: Double = 0
    @State private var torn = false
    @State private var bursting = false
    @State private var hintText: String?
    @State private var revealedCount = 0

    private var offers: [BonusOffer] { store.result?.bonusStore ?? [] }

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "0d1b2e"), Color(hex: "0a1220")],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            VStack(spacing: 18) {
                HStack {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Palette.text)
                            .frame(width: 34, height: 34)
                    }
                    .buttonStyle(.glass)
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "moon.fill")
                            .foregroundColor(Color(hex: "facc15"))
                        Text("Night Market")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                    }
                    Spacer()
                    Color.clear.frame(width: 34, height: 34)
                }
                .padding(.horizontal, 14)

                if !torn {
                    Spacer()
                    ZStack {
                        // Cahaya yang membesar seiring robekan.
                        Circle()
                            .fill(
                                RadialGradient(
                                    colors: [Color(hex: "818cf8").opacity(0.55), Color.clear],
                                    center: .center,
                                    startRadius: 10,
                                    endRadius: 190
                                )
                            )
                            .frame(width: 380, height: 380)
                            .scaleEffect(0.6 + tearProgress * 0.7)
                            .opacity(bursting ? 0 : 0.35 + tearProgress * 0.65)
                        PackVisual(count: offers.count, tearProgress: tearProgress)
                            .scaleEffect(bursting ? 1.18 : (pressing ? 1.03 : 1.0))
                            .rotationEffect(.degrees(pressing ? sin(tearProgress * 28) * 2.2 : 0))
                            .opacity(bursting ? 0 : 1)
                            .gesture(tearGesture)
                    }
                    Spacer()
                    if let hintText {
                        Text(hintText)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Color(hex: "c4b5fd"))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 24)
                    }
                    HStack(spacing: 12) {
                        Button("Petunjuk kelangkaan") { hintText = rarityHint }
                            .buttonStyle(.glass)
                            .font(.system(size: 13, weight: .semibold))
                        Button("Petunjuk senjata") { hintText = weaponHint }
                            .buttonStyle(.glass)
                            .font(.system(size: 13, weight: .semibold))
                    }
                    Text("Tahan paket untuk merobek bungkusnya")
                        .font(.system(size: 13))
                        .foregroundColor(Palette.muted)
                        .padding(.bottom, 18)
                } else {
                    ScrollView {
                        VStack(spacing: 12) {
                            Text("Isi paketmu")
                                .font(.system(size: 18, weight: .bold))
                                .foregroundColor(Palette.text)
                            ForEach(Array(offers.enumerated()), id: \.element.id) { idx, offer in
                                if idx < revealedCount {
                                    ShopOfferCard(
                                        name: offer.displayName,
                                        iconUrl: offer.displayIcon,
                                        tier: tierStyle(forLabel: offer.tierLabel, colorHex: offer.tierColorHex),
                                        weapon: offer.weapon,
                                        costVp: offer.discountCostVp,
                                        baseCostVp: offer.costVp,
                                        discountPercent: offer.discountPercent,
                                        balanceVp: store.wallet?.vp,
                                        currencyIcon: store.catalogs?.vpIcon,
                                        isWishlisted: store.isWishlisted(offer.displayName),
                                        hasVideo: store.catalogs?.itemByLevelId[offer.skinLevelId]?.hasVideo ?? false,
                                        onToggleWishlist: { store.toggleWishlist(offer.displayName) }
                                    )
                                    .transition(
                                        .asymmetric(
                                            insertion: .scale(scale: 0.82)
                                                .combined(with: .opacity)
                                                .combined(with: .move(edge: .bottom)),
                                            removal: .opacity
                                        )
                                    )
                                }
                            }
                            Button {
                                if let end = store.result?.bonusEnd {
                                    store.markNMOpened(end: end)
                                    // Kartu sudah terlihat di reveal; di toko
                                    // tampil terbuka, bukan tertutup lagi.
                                    store.setNMRevealed(Set(offers.map { $0.offerId }), end: end)
                                }
                                dismiss()
                            } label: {
                                Text("Lihat di toko")
                                    .font(.system(size: 15, weight: .bold))
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 6)
                            }
                            .buttonStyle(.glassProminent)
                            .tint(Palette.accent)
                            .padding(.top, 8)
                        }
                        .padding(16)
                    }
                }
            }
        }
        .onChange(of: pressing) { _, isPressing in
            if isPressing {
                withAnimation(.linear(duration: 1.2)) { tearProgress = 1 }
            } else if !torn {
                withAnimation(.easeOut(duration: 0.25)) { tearProgress = 0 }
            }
        }
    }

    private var tearGesture: some Gesture {
        LongPressGesture(minimumDuration: 1.2, maximumDistance: 60)
            .updating($pressing) { _, state, _ in state = true }
            .onEnded { _ in
                // Paket meledak cahaya dulu, baru kartu muncul bergiliran.
                withAnimation(.easeOut(duration: 0.38)) { bursting = true }
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.38) {
                    withAnimation(.snappy(duration: 0.4)) { torn = true }
                    revealStaggered()
                }
            }
    }

    private func revealStaggered() {
        for i in 1...max(offers.count, 1) {
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.18) {
                withAnimation(.spring(duration: 0.45, bounce: 0.25)) { revealedCount = i }
            }
        }
    }

    private var rarityHint: String {
        var counts: [String: Int] = [:]
        for offer in offers {
            let label = tierStyle(forLabel: offer.tierLabel, colorHex: offer.tierColorHex).label
            counts[label, default: 0] += 1
        }
        let order = ["Ultra", "Exclusive", "Premium", "Deluxe", "Select"]
        let parts = order.compactMap { label -> String? in
            guard let c = counts[label] else { return nil }
            return "\(c)× \(label)"
        }
        return "Kelangkaan isi paket: " + parts.joined(separator: ", ")
    }

    private var weaponHint: String {
        let weapons = offers.compactMap { $0.weapon }
        return "Senjata di dalam paket: " + weapons.joined(separator: ", ")
    }
}

// MARK: - Kartu Night Market (flip)

private struct NightMarketCard: View {
    let offer: BonusOffer
    var balanceVp: Int?
    var currencyIcon: String?
    var hasVideo: Bool = false
    let flipped: Bool
    let onTap: () -> Void
    var onDetail: () -> Void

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
        .frame(height: 248)
        .background(
            ZStack {
                LinearGradient(
                    colors: [Color(hex: "241a3d"), Color(hex: "141e28"), Color(hex: "1b2a4a")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                AngularGradient(
                    colors: [
                        Color(hex: "7dd3fc").opacity(0.22),
                        Color(hex: "c4b5fd").opacity(0.18),
                        Color.clear,
                        Color(hex: "f0abfc").opacity(0.14),
                        Color(hex: "7dd3fc").opacity(0.22),
                    ],
                    center: .center
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 20))
        .overlay(
            RoundedRectangle(cornerRadius: 20)
                .stroke(
                    LinearGradient(
                        colors: [Color(hex: "818cf8").opacity(0.8), Color(hex: "c4b5fd").opacity(0.35)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 1.5
                )
        )
        .shadow(color: Color(hex: "6366f1").opacity(0.35), radius: 14, y: 6)
    }

    private var front: some View {
        ShopOfferCard(
            name: offer.displayName,
            iconUrl: offer.displayIcon,
            tier: tierStyle(forLabel: offer.tierLabel, colorHex: offer.tierColorHex),
            weapon: offer.weapon,
            costVp: offer.discountCostVp,
            baseCostVp: offer.costVp,
            discountPercent: offer.discountPercent,
            balanceVp: balanceVp,
            currencyIcon: currencyIcon,
            hasVideo: hasVideo,
            onTap: onDetail
        )
    }
}
