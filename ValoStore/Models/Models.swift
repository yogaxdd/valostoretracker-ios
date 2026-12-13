import Foundation
import SwiftUI

// MARK: - Session & profil

struct Session: Codable, Equatable {
    var region: String
    var puuid: String
    var accessToken: String
    var entitlementsToken: String
    var gameName: String?
    var tagLine: String?

    var riotId: String? {
        guard let gameName, let tagLine else { return nil }
        return "\(gameName)#\(tagLine)"
    }
}

struct PlayerProfile: Equatable {
    var cardSmallArt: String?
    var cardWideArt: String?
    var rankName: String?
    var rankIcon: String?
    var rankedRating: Int?
}

struct Wallet: Equatable {
    var vp: Int = 0
    var rp: Int = 0
    var kc: Int = 0
}

// MARK: - Toko

struct DailyOffer: Identifiable, Codable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costVp: Int
    var weapon: String?
    var id: String { offerId }
}

struct BonusOffer: Identifiable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costVp: Int
    var discountPercent: Int
    var discountCostVp: Int
    var weapon: String?
    var id: String { offerId }
}

struct BundleItem: Identifiable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costVp: Int
    var baseCostVp: Int
    var id: String { offerId + "|" + displayName }
}

struct FeaturedBundle: Equatable {
    var name: String
    var displayIcon: String?
    var priceVp: Int
    var remainingSeconds: Int
    var items: [BundleItem]
}

struct AccessoryOffer: Identifiable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costKc: Int
    var kind: String
    var id: String { offerId }
}

struct StorefrontResult: Equatable {
    var mode: String // "live" | "demo"
    var remainingSeconds: Int
    var dailyOffers: [DailyOffer]
    var featuredBundle: FeaturedBundle?
    var bonusStore: [BonusOffer]
    var bonusRemainingSeconds: Int = 0
    var accessoryStore: [AccessoryOffer]
    var accessoryRemainingSeconds: Int
    var fetchedAt: Date

    var dailyEnd: Date { fetchedAt.addingTimeInterval(TimeInterval(remainingSeconds)) }
    var accessoryEnd: Date { fetchedAt.addingTimeInterval(TimeInterval(accessoryRemainingSeconds)) }
    var bonusEnd: Date? {
        guard !bonusStore.isEmpty, bonusRemainingSeconds > 0 else { return nil }
        return fetchedAt.addingTimeInterval(TimeInterval(bonusRemainingSeconds))
    }
    var bundleEnd: Date? {
        guard let b = featuredBundle else { return nil }
        return fetchedAt.addingTimeInterval(TimeInterval(b.remainingSeconds))
    }
}

// MARK: - Catatan & katalog

struct HistoryEntry: Identifiable, Codable, Equatable {
    var capturedAt: Date
    var region: String
    var offers: [DailyOffer]
    var id: String { "\(capturedAt.timeIntervalSince1970)-\(region)" }
}

struct CatalogItem: Identifiable, Equatable {
    var uuid: String
    var displayName: String
    var displayIcon: String?
    var weapon: String?
    var tierLabel: String?
    var tierColorHex: String?
    var levelIds: [String]
    var id: String { uuid }
}

// MARK: - Warna & tier

extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var value: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&value)
        let r = Double((value >> 16) & 0xFF) / 255.0
        let g = Double((value >> 8) & 0xFF) / 255.0
        let b = Double(value & 0xFF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

enum Palette {
    static let bg = Color(hex: "11161f")
    static let headerBg = Color(hex: "161c26")
    static let card = Color(hex: "18202c")
    static let cardInner = Color(hex: "11161f")
    static let border = Color(hex: "283244")
    static let muted = Color(hex: "8b97a4")
    static let text = Color(hex: "ece8e1")
    static let accent = Color(hex: "ff4655")
    static let accentSoft = Color(hex: "ff6b77")
    static let green = Color(hex: "34d399")
    static let errorBg = Color(hex: "3a1b22")
    static let errorText = Color(hex: "ffb3b9")
}

struct TierStyle {
    var label: String
    var top: Color
    var badge: Color

    var gradient: LinearGradient {
        LinearGradient(
            colors: [top, Color(hex: "19222d")],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

/// Tier dari harga VP (sama seperti versi web).
func tierStyle(forCost costVp: Int) -> TierStyle {
    if costVp >= 2475 { return TierStyle(label: "Ultra", top: Color(hex: "3d3318"), badge: Color(hex: "facc15")) }
    if costVp >= 2175 { return TierStyle(label: "Exclusive", top: Color(hex: "43281d"), badge: Color(hex: "fb923c")) }
    if costVp >= 1775 { return TierStyle(label: "Premium", top: Color(hex: "3b1c32"), badge: Color(hex: "f472b6")) }
    if costVp >= 1275 { return TierStyle(label: "Deluxe", top: Color(hex: "17362e"), badge: Color(hex: "34d399")) }
    return TierStyle(label: "Select", top: Color(hex: "1c2f47"), badge: Color(hex: "60a5fa"))
}

/// Tier dari label content tier (untuk katalog pencarian).
func tierStyle(forLabel label: String?, colorHex: String?) -> TierStyle {
    let badge = colorHex.map { Color(hex: $0) } ?? Color(hex: "60a5fa")
    switch (label ?? "").lowercased() {
    case "ultra": return TierStyle(label: "Ultra", top: Color(hex: "3d3318"), badge: badge)
    case "exclusive": return TierStyle(label: "Exclusive", top: Color(hex: "43281d"), badge: badge)
    case "premium": return TierStyle(label: "Premium", top: Color(hex: "3b1c32"), badge: badge)
    case "deluxe": return TierStyle(label: "Deluxe", top: Color(hex: "17362e"), badge: badge)
    default: return TierStyle(label: label ?? "Select", top: Color(hex: "1c2f47"), badge: badge)
    }
}

// MARK: - Format angka (Indonesia: 2.375)

func fmtNum(_ n: Int) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.locale = Locale(identifier: "id_ID")
    return f.string(from: NSNumber(value: n)) ?? "\(n)"
}
