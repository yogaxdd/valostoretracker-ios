import SwiftUI

// MARK: - Latar ambient (maroon VST di atas navy, bahan refraksi kaca)

struct AmbientBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "241118"), Palette.bg, Palette.bgDeep],
                startPoint: .top,
                endPoint: .bottom
            )
            RadialGradient(
                colors: [Palette.accent.opacity(0.22), .clear],
                center: .top,
                startRadius: 40,
                endRadius: 560
            )
            RadialGradient(
                colors: [Color(hex: "5b3df5").opacity(0.14), .clear],
                center: .bottomTrailing,
                startRadius: 40,
                endRadius: 560
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - Badge (gaya VST: solid, sudut membulat)

struct TierBadge: View {
    let style: TierStyle

    var body: some View {
        Text(style.label)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.black)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(style.badge)
            .clipShape(RoundedRectangle(cornerRadius: 7))
    }
}

struct WeaponBadge: View {
    let weapon: String

    var body: some View {
        Text(weapon)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(Palette.text)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.45))
            .clipShape(Capsule())
    }
}

struct DiscountBadge: View {
    let percent: Int

    var body: some View {
        Text("-\(percent)%")
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Palette.accent)
            .clipShape(RoundedRectangle(cornerRadius: 9))
    }
}

struct EpisodeChip: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(Palette.text)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .overlay(
                RoundedRectangle(cornerRadius: 7)
                    .stroke(Palette.muted.opacity(0.7), lineWidth: 1)
            )
    }
}

// MARK: - Gambar remote

struct RemoteImage: View {
    let urlString: String?
    var height: CGFloat = 110

    var body: some View {
        Group {
            if let urlString, let url = URL(string: urlString) {
                AsyncImage(url: url) { phase in
                    switch phase {
                    case .success(let image):
                        image
                            .resizable()
                            .scaledToFit()
                    case .failure:
                        placeholder
                    default:
                        ProgressView()
                            .tint(Palette.muted)
                    }
                }
            } else {
                placeholder
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
    }

    private var placeholder: some View {
        Text("No Icon")
            .font(.system(size: 12))
            .foregroundColor(Palette.muted)
    }
}

// MARK: - Ikon mata uang (asli dari katalog, fallback gambar tangan)

struct CurrencyIconView: View {
    let iconUrl: String?
    let currency: String // "VP" | "RP" | "KC"
    var size: CGFloat = 16

    var body: some View {
        if let iconUrl, let url = URL(string: iconUrl) {
            AsyncImage(url: url) { phase in
                if case .success(let image) = phase {
                    image.resizable().scaledToFit()
                } else {
                    fallback
                }
            }
            .frame(width: size, height: size)
        } else {
            fallback
        }
    }

    private var fallback: some View {
        ZStack {
            if currency == "KC" {
                RoundedRectangle(cornerRadius: 3)
                    .stroke(Palette.muted, lineWidth: 1.2)
                    .frame(width: size * 0.8, height: size * 0.8)
                    .rotationEffect(.degrees(45))
            } else {
                Circle()
                    .stroke(Palette.muted, lineWidth: 1.2)
                    .frame(width: size, height: size)
            }
            Text(String(currency.prefix(1)))
                .font(.system(size: size * 0.55, weight: .bold))
                .foregroundColor(Palette.muted)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Harga & saldo

struct PriceLine: View {
    let cost: Int
    var baseCost: Int? = nil
    var discountPercent: Int = 0
    let balance: Int?
    let currency: String
    var currencyIcon: String? = nil

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 6) {
                if discountPercent > 0 {
                    Text("-\(discountPercent)%")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Palette.accent)
                }
                if let baseCost, baseCost > cost {
                    Text("\(fmtNum(baseCost)) \(currency)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Palette.muted)
                        .strikethrough()
                }
                CurrencyIconView(iconUrl: currencyIcon, currency: currency)
                Text("\(fmtNum(cost)) \(currency)")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
            }
            if let balance {
                if balance >= cost {
                    Text("Saldo setelah pembelian: \(fmtNum(balance - cost)) \(currency)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Palette.green)
                } else {
                    Text("Kurang \(fmtNum(cost - balance)) \(currency)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Palette.accent)
                }
            }
        }
    }
}

// MARK: - Countdown

struct CountdownText: View {
    let end: Date
    var showDays: Bool = false

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(format(max(0, end.timeIntervalSince(context.date))))
                .font(.system(size: 16, weight: .semibold))
                .foregroundColor(Palette.text)
                .monospacedDigit()
        }
    }

    private func format(_ seconds: TimeInterval) -> String {
        let total = Int(seconds)
        let days = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        let s = total % 60
        let hms = String(format: "%02d:%02d:%02d", h, m, s)
        if showDays && days > 0 {
            return "\(days) hari \(hms)"
        }
        if days > 0 {
            return String(format: "%02d:%02d:%02d", days * 24 + h, m, s)
        }
        return hms
    }
}

struct SectionHeader: View {
    let title: String
    var end: Date?
    var showDays: Bool = false
    var leadingIcon: String? = nil

    var body: some View {
        HStack(spacing: 8) {
            if let leadingIcon {
                Image(systemName: leadingIcon)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Color(hex: "facc15"))
            }
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(Palette.text)
            Spacer()
            if let end {
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .font(.system(size: 15))
                        .foregroundColor(Palette.muted)
                    CountdownText(end: end, showDays: showDays)
                }
            }
        }
    }
}

// MARK: - Kartu offer toko (gaya VST)

struct ShopOfferCard: View {
    let name: String
    let iconUrl: String?
    let tier: TierStyle
    var weapon: String?
    let costVp: Int
    var baseCostVp: Int? = nil
    var discountPercent: Int = 0
    var balanceVp: Int?
    var currencyIcon: String? = nil
    var isWishlisted: Bool = false
    var hasVideo: Bool = false
    var onToggleWishlist: (() -> Void)?
    var onTap: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [tier.top, Color(hex: "141e28")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [tier.badge.opacity(0.22), .clear],
                    center: .center,
                    startRadius: 10,
                    endRadius: 200
                )
                RemoteImage(urlString: iconUrl, height: 140)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 18)
                HStack(spacing: 8) {
                    TierBadge(style: tier)
                    if let weapon {
                        WeaponBadge(weapon: weapon)
                    }
                }
                .padding(12)
            }
            .overlay(alignment: .topTrailing) {
                if hasVideo {
                    VideoBadge()
                        .padding(12)
                }
            }

            HStack(alignment: .top, spacing: 8) {
                Text(name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                    .lineLimit(2)
                Spacer()
                PriceLine(cost: costVp, baseCost: baseCostVp, discountPercent: discountPercent, balance: balanceVp, currency: "VP", currencyIcon: currencyIcon)
                if let onToggleWishlist {
                    Button(action: onToggleWishlist) {
                        Image(systemName: isWishlisted ? "heart.fill" : "heart")
                            .foregroundColor(isWishlisted ? Palette.accent : Palette.muted)
                            .font(.system(size: 16))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(Color.black.opacity(0.32))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .glassEffect(.regular.tint(tier.top.opacity(0.5)), in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(tier.badge.opacity(0.35), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
    }
}

// MARK: - Kartu katalog (pencarian/wishlist, gaya VST)

struct CatalogSkinCard: View {
    let item: CatalogItem
    var isWishlisted: Bool = false
    var isOwned: Bool = false
    var onToggleWishlist: (() -> Void)?
    var onTap: (() -> Void)?

    var body: some View {
        let tier = tierStyle(forLabel: item.tierLabel, colorHex: item.tierColorHex)
        VStack(spacing: 0) {
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [tier.top, Color(hex: "141e28")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RadialGradient(
                    colors: [tier.badge.opacity(0.22), .clear],
                    center: .center,
                    startRadius: 10,
                    endRadius: 200
                )
                RemoteImage(urlString: item.displayIcon, height: 130)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 16)
                HStack(spacing: 8) {
                    TierBadge(style: tier)
                    if let weapon = item.weapon {
                        WeaponBadge(weapon: weapon)
                    }
                    Spacer()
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
                if let episode = item.episodeName, !episode.isEmpty {
                    VStack {
                        Spacer()
                        HStack {
                            EpisodeChip(text: episode)
                            Spacer()
                        }
                    }
                    .padding(12)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if item.hasVideo {
                    VideoBadge()
                        .padding(12)
                }
            }

            HStack(spacing: 8) {
                Text(item.displayName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                    .lineLimit(1)
                Spacer()
                if let onToggleWishlist {
                    Button(action: onToggleWishlist) {
                        Image(systemName: isWishlisted ? "heart.fill" : "heart")
                            .foregroundColor(isWishlisted ? Palette.accent : Palette.muted)
                            .font(.system(size: 17))
                            .frame(width: 30, height: 30)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(12)
            .background(Color.black.opacity(0.32))
        }
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .glassEffect(.regular.tint(tier.top.opacity(0.5)), in: .rect(cornerRadius: 18))
        .overlay(
            RoundedRectangle(cornerRadius: 18)
                .stroke(tier.badge.opacity(0.35), lineWidth: 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { onTap?() }
    }
}

// MARK: - Kartu kaca generik

struct GlassCard<Content: View>: View {
    var tint: Color? = nil
    @ViewBuilder var content: Content

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .glassEffect(.regular.tint(tint), in: .rect(cornerRadius: 20))
    }
}

// MARK: - Badge video (skin punya video preview)

struct VideoBadge: View {
    var body: some View {
        Image(systemName: "play.fill")
            .font(.system(size: 10))
            .foregroundColor(.white)
            .frame(width: 26, height: 26)
            .background(Color.black.opacity(0.6))
            .clipShape(Circle())
            .overlay(Circle().stroke(Color.white.opacity(0.35), lineWidth: 1))
    }
}

// MARK: - Lainnya

struct ErrorBanner: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(Palette.accentSoft)
            Text(message)
                .font(.system(size: 12))
                .foregroundColor(Palette.errorText)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(10)
        .glassEffect(.regular.tint(Palette.accent.opacity(0.35)), in: .rect(cornerRadius: 14))
    }
}

struct EmptyStateView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundColor(Palette.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 8)
    }
}

struct LoadingView: View {
    var body: some View {
        VStack(spacing: 10) {
            ProgressView()
                .tint(Palette.accent)
            Text("Mengambil toko...")
                .font(.system(size: 13))
                .foregroundColor(Palette.muted)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }
}
