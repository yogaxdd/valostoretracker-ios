import SwiftUI

// MARK: - Latar ambient (biar kaca punya bahan refraksi)

struct AmbientBackground: View {
    var body: some View {
        ZStack {
            Color(hex: "0b0f16")
            RadialGradient(
                colors: [Palette.accent.opacity(0.28), .clear],
                center: .topLeading,
                startRadius: 40,
                endRadius: 520
            )
            RadialGradient(
                colors: [Color(hex: "5b3df5").opacity(0.22), .clear],
                center: .bottomTrailing,
                startRadius: 40,
                endRadius: 560
            )
            RadialGradient(
                colors: [Color(hex: "1c4ed8").opacity(0.16), .clear],
                center: .center,
                startRadius: 60,
                endRadius: 640
            )
        }
        .ignoresSafeArea()
    }
}

// MARK: - Badge kaca

struct TierBadge: View {
    let style: TierStyle

    var body: some View {
        Text(style.label)
            .font(.system(size: 11, weight: .bold))
            .foregroundColor(.black)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .glassEffect(.regular.tint(style.badge), in: .capsule)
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
            .glassEffect(.regular, in: .capsule)
    }
}

struct DiscountBadge: View {
    let percent: Int

    var body: some View {
        Text("-\(percent)%")
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .glassEffect(.regular.tint(Palette.accent), in: .capsule)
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

// MARK: - Harga & saldo

struct VPCoinIcon: View {
    var body: some View {
        ZStack {
            Circle()
                .stroke(Palette.muted, lineWidth: 1.2)
                .frame(width: 16, height: 16)
            Text("V")
                .font(.system(size: 9, weight: .bold))
                .foregroundColor(Palette.muted)
        }
    }
}

struct PriceLine: View {
    let cost: Int
    let balance: Int?
    let currency: String // "VP" | "KC"

    var body: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 5) {
                if currency == "VP" { VPCoinIcon() }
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
                        .foregroundColor(Palette.accentSoft)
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
                .font(.system(size: 15, weight: .semibold))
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

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 20, weight: .bold))
                .foregroundColor(Palette.text)
            Spacer()
            if let end {
                HStack(spacing: 6) {
                    Image(systemName: "clock")
                        .foregroundColor(Palette.muted)
                    CountdownText(end: end, showDays: showDays)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .glassEffect(.regular, in: .capsule)
            }
        }
    }
}

// MARK: - Kartu offer kaca (toko harian)

struct OfferCardView: View {
    let offer: DailyOffer
    var balanceVp: Int?
    var isWishlisted: Bool = false
    var onToggleWishlist: (() -> Void)?

    var body: some View {
        let tier = tierStyle(forCost: offer.costVp)
        VStack(spacing: 0) {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TierBadge(style: tier)
                    if let weapon = offer.weapon {
                        WeaponBadge(weapon: weapon)
                    }
                    Spacer()
                    if let onToggleWishlist {
                        Button(action: onToggleWishlist) {
                            Image(systemName: isWishlisted ? "heart.fill" : "heart")
                                .foregroundColor(isWishlisted ? Palette.accent : Palette.text)
                                .font(.system(size: 15))
                                .frame(width: 34, height: 34)
                        }
                        .buttonStyle(.glass)
                    }
                }
                ZStack {
                    RadialGradient(
                        colors: [tier.badge.opacity(0.20), .clear],
                        center: .center,
                        startRadius: 10,
                        endRadius: 190
                    )
                    RemoteImage(urlString: offer.displayIcon, height: 110)
                }
            }
            .padding(12)

            HStack(alignment: .top) {
                Text(offer.displayName)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                    .lineLimit(2)
                Spacer()
                PriceLine(cost: offer.costVp, balance: balanceVp, currency: "VP")
            }
            .padding(12)
            .background(Color.black.opacity(0.28))
        }
        .glassEffect(.regular.tint(tier.top.opacity(0.55)), in: .rect(cornerRadius: 20))
    }
}

// MARK: - Kartu kaca generik

struct GlassCard<Content: View>: View {
    var tint: Color? = nil
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(14)
            .glassEffect(.regular.tint(tint), in: .rect(cornerRadius: 20))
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
