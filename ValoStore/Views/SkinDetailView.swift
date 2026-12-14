import AVKit
import SwiftUI

/// Detail skin gaya VST: poster + tombol play, video custom controls,
/// kotak level bernomor + label + biaya RP, varian warna 15 RP,
/// tombol wishlist pink menempel di bawah.
struct SkinDetailView: View {
    @EnvironmentObject private var store: AppStore
    let item: CatalogItem
    @Environment(\.dismiss) private var dismiss

    @State private var selectedLevelIndex = 0
    @State private var selectedChromaIndex: Int? = nil

    // Video
    @State private var player: AVPlayer?
    @State private var showVideo = false
    @State private var isPlaying = false
    @State private var isMuted = true
    @State private var currentTime: Double = 0
    @State private var duration: Double = 0
    @State private var isScrubbing = false
    @State private var showFullscreen = false
    @State private var timeObserver: Any?
    @State private var endObserver: NSObjectProtocol?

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

    private var posterUrl: String? {
        currentChroma?.fullRender ?? currentLevel?.displayIcon ?? item.displayIcon
    }

    private var shopOffer: DailyOffer? {
        store.result?.dailyOffers.first(where: { $0.displayName == item.displayName })
    }

    private var isOwned: Bool {
        !Set(item.levelIds).isDisjoint(with: store.ownedLevelIds)
    }

    private var shareText: String {
        var lines = ["\(item.displayName) — \(tier.label)\(item.weapon.map { " • \($0)" } ?? "")"]
        if let shopOffer {
            lines.append("\(fmtNum(shopOffer.costVp)) VP di toko hari ini")
        } else if item.estimatedPriceVp > 0 {
            lines.append("Perkiraan harga \(fmtNum(item.estimatedPriceVp)) VP")
        }
        lines.append("Dibagikan dari ValoStore Tracker")
        return lines.joined(separator: "\n")
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    mediaSection
                    if !item.hasVideo {
                        HStack(spacing: 6) {
                            Image(systemName: "video.slash")
                                .font(.system(size: 11))
                            Text("Skin ini tidak punya video preview dari Riot.")
                                .font(.system(size: 12))
                        }
                        .foregroundColor(Palette.muted)
                    }
                    levelSection
                    chromaSection
                    infoSection
                }
                .padding(14)
                .padding(.bottom, 8)
            }
            .background(AmbientBackground())
            .navigationTitle(item.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 15, weight: .bold))
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    ShareLink(item: shareText) {
                        Image(systemName: "square.and.arrow.up")
                    }
                }
            }
            .safeAreaInset(edge: .bottom) {
                wishlistBar
            }
        }
        .fullScreenCover(isPresented: $showFullscreen) {
            if let player {
                VideoPlayer(player: player)
                    .ignoresSafeArea()
                    .overlay(alignment: .topTrailing) {
                        Button {
                            showFullscreen = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 15, weight: .bold))
                                .foregroundColor(.white)
                                .frame(width: 36, height: 36)
                                .background(Color.black.opacity(0.55))
                                .clipShape(Circle())
                        }
                        .padding(14)
                    }
                    .onAppear { player.play() }
            }
        }
        .onChange(of: videoUrl) { _, newValue in
            if showVideo {
                loadVideo(newValue, autoplay: true)
            } else {
                teardownPlayer()
            }
        }
        .onDisappear { teardownPlayer() }
    }

    // MARK: Media (poster / video)

    private var mediaSection: some View {
        ZStack {
            LinearGradient(
                colors: [tier.top.opacity(0.85), Color(hex: "141e28")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            if showVideo, let player {
                PlayerLayerView(player: player)
                videoControls
            } else {
                RemoteImage(urlString: posterUrl, height: 190)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 20)
                if videoUrl != nil {
                    Button {
                        showVideo = true
                        loadVideo(videoUrl, autoplay: true)
                    } label: {
                        Image(systemName: "play.fill")
                            .font(.system(size: 26))
                            .foregroundColor(.white)
                            .frame(width: 64, height: 64)
                            .background(Color.black.opacity(0.65))
                            .clipShape(Circle())
                    }
                }
            }
        }
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).stroke(tier.badge.opacity(0.35), lineWidth: 1))
    }

    private var videoControls: some View {
        VStack {
            HStack {
                Spacer()
                Button {
                    showVideo = false
                    teardownPlayer()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 34, height: 34)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                }
            }
            Spacer()
            HStack(spacing: 10) {
                Button {
                    togglePlay()
                } label: {
                    Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 16))
                        .foregroundColor(.white)
                        .frame(width: 30, height: 30)
                }
                Text(timeLabel(currentTime))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Slider(
                    value: Binding(
                        get: { duration > 0 ? currentTime / duration : 0 },
                        set: { fraction in
                            currentTime = fraction * duration
                        }
                    ),
                    in: 0...1,
                    onEditingChanged: { editing in
                        isScrubbing = editing
                        if !editing {
                            player?.seek(to: CMTime(seconds: currentTime, preferredTimescale: 600))
                        }
                    }
                )
                .tint(Palette.accent)
                Text(timeLabel(duration))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.white)
                    .monospacedDigit()
                Button {
                    isMuted.toggle()
                    player?.isMuted = isMuted
                } label: {
                    Image(systemName: isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                        .font(.system(size: 14))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                }
                Button {
                    showFullscreen = true
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(width: 28, height: 28)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Color.black.opacity(0.45))
        }
        .padding(8)
    }

    private func timeLabel(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    private func loadVideo(_ urlString: String?, autoplay: Bool) {
        teardownPlayer()
        guard let urlString, let url = URL(string: urlString) else { return }
        let p = AVPlayer(url: url)
        p.isMuted = isMuted
        player = p
        currentTime = 0
        duration = 0
        timeObserver = p.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.25, preferredTimescale: 600), queue: .main) { time in
            if !isScrubbing {
                currentTime = time.seconds
            }
            if let dur = p.currentItem?.duration.seconds, dur.isFinite, dur > 0 {
                duration = dur
            }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: p.currentItem,
            queue: .main
        ) { _ in
            p.seek(to: .zero)
            p.play()
        }
        if autoplay {
            p.play()
            isPlaying = true
        }
    }

    private func teardownPlayer() {
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
        if let endObserver {
            NotificationCenter.default.removeObserver(endObserver)
        }
        endObserver = nil
        player?.pause()
        player = nil
        isPlaying = false
    }

    private func togglePlay() {
        guard let player else { return }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            player.play()
            isPlaying = true
        }
    }

    // MARK: Level (kotak bernomor gaya VST)

    private var levelSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Level")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Palette.text)
            if item.levels.isEmpty {
                EmptyStateView(text: "Level skin tidak tersedia.")
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(Array(item.levels.enumerated()), id: \.offset) { idx, level in
                            Button {
                                selectedLevelIndex = idx
                                selectedChromaIndex = nil
                            } label: {
                                VStack(spacing: 5) {
                                    ZStack(alignment: .bottomTrailing) {
                                        RoundedRectangle(cornerRadius: 10)
                                            .fill(Color.white.opacity(selectedLevelIndex == idx ? 0.08 : 0.03))
                                            .frame(width: 64, height: 64)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 10)
                                                    .stroke(selectedLevelIndex == idx ? Palette.accentSoft : Palette.border, lineWidth: selectedLevelIndex == idx ? 2 : 1)
                                            )
                                        Text("\(idx + 1)")
                                            .font(.system(size: 22, weight: .bold))
                                            .foregroundColor(selectedLevelIndex == idx ? Palette.accentSoft : Palette.text)
                                            .frame(width: 64, height: 64)
                                        if level.streamedVideo != nil {
                                            Image(systemName: "play.fill")
                                                .font(.system(size: 8))
                                                .foregroundColor(selectedLevelIndex == idx ? Palette.accentSoft : Palette.muted)
                                                .padding(5)
                                        }
                                    }
                                    Text(level.shortLabel)
                                        .font(.system(size: 11))
                                        .foregroundColor(Palette.muted)
                                        .lineLimit(1)
                                    if idx > 0 {
                                        Text("10 RP")
                                            .font(.system(size: 11))
                                            .foregroundColor(Palette.muted)
                                    }
                                }
                                .frame(width: 76)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    // MARK: Varian warna

    private var chromaSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !item.chromas.isEmpty {
                Text("Varian warna")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 14) {
                        ForEach(Array(item.chromas.enumerated()), id: \.offset) { idx, chroma in
                            Button {
                                selectedChromaIndex = idx == 0 ? nil : idx
                            } label: {
                                VStack(spacing: 5) {
                                    if let swatch = chroma.swatch, let url = URL(string: swatch) {
                                        AsyncImage(url: url) { phase in
                                            if case .success(let image) = phase {
                                                image.resizable().scaledToFit()
                                            } else {
                                                Color.black.opacity(0.3)
                                            }
                                        }
                                        .frame(width: 56, height: 56)
                                        .clipShape(RoundedRectangle(cornerRadius: 8))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 8)
                                                .stroke(isChromaSelected(idx) ? Palette.accentSoft : Palette.border, lineWidth: isChromaSelected(idx) ? 2 : 1)
                                        )
                                    } else {
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(Color.black.opacity(0.3))
                                            .frame(width: 56, height: 56)
                                    }
                                    if idx > 0 {
                                        Text("15 RP")
                                            .font(.system(size: 11))
                                            .foregroundColor(Palette.muted)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
    }

    private func isChromaSelected(_ idx: Int) -> Bool {
        if idx == 0 { return selectedChromaIndex == nil }
        return selectedChromaIndex == idx
    }

    // MARK: Info

    private var infoSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(item.displayName)
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(Palette.text)
            HStack(spacing: 8) {
                TierBadge(style: tier)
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
            VStack(spacing: 10) {
                if let weapon = item.weapon {
                    infoRow(label: "Senjata", value: weapon)
                }
                infoRow(label: "Tier", value: tier.label)
                if let episode = item.episodeName, !episode.isEmpty {
                    infoRow(label: "Episode", value: episode)
                }
                infoRow(label: "Rotasi toko", value: item.inRotation ? "Dalam rotasi" : "Di luar rotasi")
                if let shopOffer {
                    HStack {
                        Text("Harga di toko hari ini")
                            .font(.system(size: 14))
                            .foregroundColor(Palette.muted)
                        Spacer()
                        PriceLine(cost: shopOffer.costVp, balance: store.wallet?.vp, currency: "VP", currencyIcon: store.catalogs?.vpIcon)
                    }
                } else if item.estimatedPriceVp > 0 {
                    HStack {
                        Text("Perkiraan harga")
                            .font(.system(size: 14))
                            .foregroundColor(Palette.muted)
                        Spacer()
                        HStack(spacing: 6) {
                            CurrencyIconView(iconUrl: store.catalogs?.vpIcon, currency: "VP")
                            Text("\(fmtNum(item.estimatedPriceVp)) VP")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundColor(Palette.text)
                        }
                    }
                }
            }
        }
    }

    private func infoRow(label: String, value: String) -> some View {
        HStack {
            Text(label)
                .font(.system(size: 14))
                .foregroundColor(Palette.muted)
            Spacer()
            Text(value)
                .font(.system(size: 15, weight: .bold))
                .foregroundColor(Palette.text)
        }
    }

    // MARK: Tombol wishlist (sticky bawah, gaya VST)

    private var wishlistBar: some View {
        Button {
            store.toggleWishlist(item.displayName)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: store.isWishlisted(item.displayName) ? "heart.fill" : "heart")
                    .font(.system(size: 17))
                Text(store.isWishlisted(item.displayName) ? "Hapus dari daftar keinginan" : "Tambahkan ke daftar keinginan")
                    .font(.system(size: 16, weight: .bold))
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(Palette.accentSoft)
            .clipShape(RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Palette.bgDeep.opacity(0.92))
    }
}

// MARK: - AVPlayerLayer view

private struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        view.backgroundColor = .black
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        uiView.playerLayer.player = player
    }

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}
