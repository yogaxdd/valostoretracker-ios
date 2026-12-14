import Foundation
import SwiftUI

// MARK: - Cookie & sesi

struct StoredCookie: Codable, Equatable, Hashable {
    var name: String
    var value: String
    var domain: String
    var path: String
    var expiresAt: Date?

    var key: String { "\(name)|\(domain.lowercased())|\(path)" }
}

struct Session: Codable, Equatable, Identifiable {
    var region: String
    var puuid: String
    var accessToken: String
    var entitlementsToken: String
    var gameName: String?
    var tagLine: String?
    var idToken: String?
    var cookies: [StoredCookie] = []

    var id: String { puuid }

    var riotId: String? {
        guard let gameName, let tagLine else { return nil }
        return "\(gameName)#\(tagLine)"
    }

    private enum CodingKeys: String, CodingKey {
        case region, puuid, accessToken, entitlementsToken, gameName, tagLine, idToken, cookies
    }

    init(region: String, puuid: String, accessToken: String, entitlementsToken: String,
         gameName: String?, tagLine: String?, idToken: String? = nil, cookies: [StoredCookie] = []) {
        self.region = region
        self.puuid = puuid
        self.accessToken = accessToken
        self.entitlementsToken = entitlementsToken
        self.gameName = gameName
        self.tagLine = tagLine
        self.idToken = idToken
        self.cookies = cookies
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        region = try c.decode(String.self, forKey: .region)
        puuid = try c.decode(String.self, forKey: .puuid)
        accessToken = try c.decode(String.self, forKey: .accessToken)
        entitlementsToken = try c.decode(String.self, forKey: .entitlementsToken)
        gameName = try c.decodeIfPresent(String.self, forKey: .gameName)
        tagLine = try c.decodeIfPresent(String.self, forKey: .tagLine)
        idToken = try c.decodeIfPresent(String.self, forKey: .idToken)
        cookies = try c.decodeIfPresent([StoredCookie].self, forKey: .cookies) ?? []
    }
}

struct SessionStore: Codable {
    var accounts: [Session] = []
    var activePuuid: String?

    var active: Session? {
        accounts.first(where: { $0.puuid == activePuuid }) ?? accounts.first
    }
}

struct PlayerProfile: Equatable {
    var cardSmallArt: String?
    var cardWideArt: String?
    var cardLargeArt: String?
    var rankName: String?
    var rankIcon: String?
    var rankedRating: Int?
    var accountLevel: Int?
    var titleText: String?
    var levelBorderIcon: String?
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
    var skinLevelId: String = ""
    var skinUuid: String = ""
    var tierLabel: String?
    var tierColorHex: String?
    var id: String { offerId }

    private enum CodingKeys: String, CodingKey {
        case offerId, displayName, displayIcon, costVp, weapon, skinLevelId, skinUuid, tierLabel, tierColorHex
    }

    init(offerId: String, displayName: String, displayIcon: String?, costVp: Int, weapon: String?,
         skinLevelId: String = "", skinUuid: String = "", tierLabel: String? = nil, tierColorHex: String? = nil) {
        self.offerId = offerId
        self.displayName = displayName
        self.displayIcon = displayIcon
        self.costVp = costVp
        self.weapon = weapon
        self.skinLevelId = skinLevelId
        self.skinUuid = skinUuid
        self.tierLabel = tierLabel
        self.tierColorHex = tierColorHex
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        offerId = try c.decode(String.self, forKey: .offerId)
        displayName = try c.decode(String.self, forKey: .displayName)
        displayIcon = try c.decodeIfPresent(String.self, forKey: .displayIcon)
        costVp = try c.decode(Int.self, forKey: .costVp)
        weapon = try c.decodeIfPresent(String.self, forKey: .weapon)
        skinLevelId = try c.decodeIfPresent(String.self, forKey: .skinLevelId) ?? ""
        skinUuid = try c.decodeIfPresent(String.self, forKey: .skinUuid) ?? ""
        tierLabel = try c.decodeIfPresent(String.self, forKey: .tierLabel)
        tierColorHex = try c.decodeIfPresent(String.self, forKey: .tierColorHex)
    }
}

struct BonusOffer: Identifiable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costVp: Int
    var discountPercent: Int
    var discountCostVp: Int
    var weapon: String?
    var skinLevelId: String = ""
    var skinUuid: String = ""
    var tierLabel: String?
    var tierColorHex: String?
    var id: String { offerId }
}

struct BundleItem: Identifiable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costVp: Int
    var baseCostVp: Int
    var kind: String = "Skin"
    var isPromo: Bool = false
    var skinLevelId: String = ""
    var skinUuid: String = ""
    var id: String { offerId + "|" + displayName }
}

struct FeaturedBundle: Identifiable, Equatable {
    var dataAssetId: String = ""
    var name: String
    var displayIcon: String?
    var priceVp: Int
    var basePriceVp: Int = 0
    var remainingSeconds: Int
    var items: [BundleItem]
    var isEsports: Bool = false
    var id: String { dataAssetId.isEmpty ? name : dataAssetId }

    var discountPercent: Int {
        guard basePriceVp > 0, priceVp < basePriceVp else { return 0 }
        return Int((Double(basePriceVp - priceVp) / Double(basePriceVp) * 100).rounded())
    }
}

struct AccessoryOffer: Identifiable, Equatable {
    var offerId: String
    var displayName: String
    var displayIcon: String?
    var costKc: Int
    var kind: String
    var arts: [String] = []
    var id: String { offerId }
}

struct StorefrontResult: Equatable {
    var mode: String // "live" | "demo"
    var remainingSeconds: Int
    var dailyOffers: [DailyOffer]
    var bundles: [FeaturedBundle] = []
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
    var featuredBundles: [FeaturedBundle] { bundles.filter { !$0.isEsports } }
    var esportsBundles: [FeaturedBundle] { bundles.filter { $0.isEsports } }

    func bundleEnd(_ bundle: FeaturedBundle) -> Date {
        fetchedAt.addingTimeInterval(TimeInterval(bundle.remainingSeconds))
    }
}

// MARK: - Catatan & katalog

struct HistoryEntry: Identifiable, Codable, Equatable {
    var capturedAt: Date
    var region: String
    var offers: [DailyOffer]
    var puuid: String = ""
    var source: String = "manual" // "manual" | "otomatis"
    var id: String { "\(capturedAt.timeIntervalSince1970)-\(region)-\(puuid)" }

    private enum CodingKeys: String, CodingKey {
        case capturedAt, region, offers, puuid, source
    }

    init(capturedAt: Date, region: String, offers: [DailyOffer], puuid: String = "", source: String = "manual") {
        self.capturedAt = capturedAt
        self.region = region
        self.offers = offers
        self.puuid = puuid
        self.source = source
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        capturedAt = try c.decode(Date.self, forKey: .capturedAt)
        region = try c.decode(String.self, forKey: .region)
        offers = try c.decode([DailyOffer].self, forKey: .offers)
        puuid = try c.decodeIfPresent(String.self, forKey: .puuid) ?? ""
        source = try c.decodeIfPresent(String.self, forKey: .source) ?? "manual"
    }
}

struct SkinLevelInfo: Equatable {
    var uuid: String
    var displayName: String
    var displayIcon: String?
    var streamedVideo: String?
    var levelItem: String?

    /// Label pendek gaya VST ("Warna dasar", "Efek visual", "Finisher", ...).
    var shortLabel: String {
        switch levelItem {
        case nil: return "Warna dasar"
        case "EEquippableSkinLevelItem::VFX": return "Efek visual"
        case "EEquippableSkinLevelItem::Finisher": return "Finisher"
        case "EEquippableSkinLevelItem::Animation": return "Animasi"
        case "EEquippableSkinLevelItem::SoundEffects": return "Efek suara"
        case "EEquippableSkinLevelItem::KillEffect": return "Efek kill"
        case "EEquippableSkinLevelItem::KillCounter": return "Penghitung kill"
        case "EEquippableSkinLevelItem::KillBanner": return "Banner kill"
        case "EEquippableSkinLevelItem::Transformation": return "Transformasi"
        case "EEquippableSkinLevelItem::HeartbeatAndMapSensor": return "Sensor jantung"
        case "EEquippableSkinLevelItem::FishAnimation": return "Animasi ikan"
        case "EEquippableSkinLevelItem::InspectAndKill": return "Inspect & kill"
        case "EEquippableSkinLevelItem::TopFrag": return "Top frag"
        case "EEquippableSkinLevelItem::SongShuffle": return "Acak lagu"
        case "EEquippableSkinLevelItem::AttackerDefenderSwap": return "Ganti sisi"
        case "EEquippableSkinLevelItem::Randomizer": return "Acak varian"
        case "EEquippableSkinLevelItem::Voiceover": return "Suara"
        default: return "Upgrade"
        }
    }
}

struct SkinChromaInfo: Equatable {
    var uuid: String
    var displayName: String
    var displayIcon: String?
    var fullRender: String?
    var swatch: String?
    var streamedVideo: String?
}

struct CatalogItem: Identifiable, Equatable {
    var uuid: String
    var displayName: String
    var displayIcon: String?
    var weapon: String?
    var tierLabel: String?
    var tierColorHex: String?
    var levelIds: [String]
    var levels: [SkinLevelInfo] = []
    var chromas: [SkinChromaInfo] = []
    var episodeName: String?
    var inRotation: Bool = true
    var estimatedPriceVp: Int = 0
    var id: String { uuid }

    var hasVideo: Bool {
        levels.contains { $0.streamedVideo != nil } || chromas.contains { $0.streamedVideo != nil }
    }
}

// MARK: - Progression (Battle Pass)

struct BPReward: Identifiable, Equatable {
    var id: String
    var level: Int
    var name: String
    var iconUrl: String?
    var isPremium: Bool
    var unlocked: Bool
}

struct MissionInfo: Identifiable, Equatable {
    var id: String
    var title: String
    var xp: Int
    var progress: Int
    var goal: Int
    var isWeekly: Bool
    var complete: Bool
}

struct BPChapterRewards: Identifiable, Equatable {
    var id: Int { index }
    var index: Int
    var isEpilogue: Bool
    var premium: [BPReward]
    var free: [BPReward]
}

struct ProgressionInfo: Equatable {
    var seasonName: String = ""
    var level: Int = 1
    var totalLevels: Int = 0
    var chapter: Int = 1
    var xpIntoLevel: Int = 0
    var xpForLevel: Int = 1
    var totalXp: Int = 0
    var hasPremium: Bool = false
    var chapters: [BPChapterRewards] = []
    var missions: [MissionInfo] = []

    var currentChapterRewards: BPChapterRewards? {
        chapters.first(where: { $0.index == chapter }) ?? chapters.first
    }
}

// MARK: - Loadout & pengaturan pemain

struct LoadoutGun: Identifiable, Equatable {
    var id: String
    var weaponName: String
    var skinName: String
    var skinIconUrl: String?
    var buddyIconUrl: String?
}

struct LoadoutInfo: Equatable {
    var cardId: String?
    var titleText: String?
    var accountLevel: Int = 0
    var hideAccountLevel: Bool = false
    var levelBorderIcon: String?
    var sprayIcons: [String?] = []
    var guns: [LoadoutGun] = []
}

struct CrosshairProfile: Identifiable, Equatable {
    var id: Int
    var name: String
    var isActive: Bool
    var colorHex: String
    var outlines: Bool
    var outlineOpacity: Double
    var outlineThickness: Double
    var centerDot: Bool
    var centerDotOpacity: Double
    var centerDotThickness: Double
    var innerShow: Bool
    var innerOpacity: Double
    var innerLength: Double
    var innerThickness: Double
    var innerOffset: Double
    var outerShow: Bool
    var outerOpacity: Double
    var outerLength: Double
    var outerThickness: Double
    var outerOffset: Double
    var code: String
}

struct PlayerSettingsInfo: Equatable {
    var mouseSensitivity: Double?
    var scopedMultiplier: Double?
    var adsMultiplier: Double?
    var crosshairs: [CrosshairProfile] = []
}

// MARK: - Warna & tier (palet VST dari konstanta kode hasil bedah REA)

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
    static let bg = Color(hex: "0f1923")
    static let bgDeep = Color(hex: "0e1622")
    static let headerBg = Color(hex: "1b2733")
    static let card = Color(hex: "1b2733")
    static let cardInner = Color(hex: "141e28")
    static let border = Color(hex: "2c3a48")
    static let muted = Color(hex: "8a949d")
    static let text = Color(hex: "edeff1")
    static let accent = Color(hex: "ff4655")
    static let accentSoft = Color(hex: "ff7a84")
    static let green = Color(hex: "47f5a1")
    static let errorBg = Color(hex: "3a1b22")
    static let errorText = Color(hex: "ffb3b9")
    static let maroon = Color(hex: "2a141c")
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

/// Warna tier persis VST (dari konstanta kode): Ultra/Exclusive/Premium/Deluxe/Select.
func tierBadgeColor(forLabel label: String) -> Color {
    switch label.lowercased() {
    case "ultra": return Color(hex: "fad663")
    case "exclusive": return Color(hex: "f5955b")
    case "premium": return Color(hex: "d1548d")
    case "deluxe": return Color(hex: "2fd17a")
    default: return Color(hex: "5a9fe2")
    }
}

func tierTopColor(forLabel label: String) -> Color {
    switch label.lowercased() {
    case "ultra": return Color(hex: "4a3d1c")
    case "exclusive": return Color(hex: "4a2c1e")
    case "premium": return Color(hex: "46203a")
    case "deluxe": return Color(hex: "17362e")
    default: return Color(hex: "21344d")
    }
}

/// Tier dari harga VP (fallback bila label katalog tidak ada).
func tierStyle(forCost costVp: Int) -> TierStyle {
    if costVp >= 2475 { return TierStyle(label: "Ultra", top: tierTopColor(forLabel: "Ultra"), badge: tierBadgeColor(forLabel: "Ultra")) }
    if costVp >= 2175 { return TierStyle(label: "Exclusive", top: tierTopColor(forLabel: "Exclusive"), badge: tierBadgeColor(forLabel: "Exclusive")) }
    if costVp >= 1775 { return TierStyle(label: "Premium", top: tierTopColor(forLabel: "Premium"), badge: tierBadgeColor(forLabel: "Premium")) }
    if costVp >= 1275 { return TierStyle(label: "Deluxe", top: tierTopColor(forLabel: "Deluxe"), badge: tierBadgeColor(forLabel: "Deluxe")) }
    return TierStyle(label: "Select", top: tierTopColor(forLabel: "Select"), badge: tierBadgeColor(forLabel: "Select"))
}

/// Tier dari label content tier katalog (warna badge pakai palet VST).
func tierStyle(forLabel label: String?, colorHex: String?) -> TierStyle {
    let name = label ?? "Select"
    return TierStyle(label: name, top: tierTopColor(forLabel: name), badge: tierBadgeColor(forLabel: name))
}

/// Harga katalog perkiraan dari tier (untuk detail skin di luar toko).
func estimatedPrice(forTierLabel label: String?, weapon: String?) -> Int {
    let isMelee = (weapon ?? "").lowercased() == "melee"
    switch (label ?? "").lowercased() {
    case "ultra": return isMelee ? 4950 : 2475
    case "exclusive": return isMelee ? 4350 : 2175
    case "premium": return isMelee ? 3550 : 1775
    case "deluxe": return isMelee ? 2550 : 1275
    case "select": return isMelee ? 1750 : 875
    default: return 0
    }
}

// MARK: - Format angka (Indonesia: 2.375)

func fmtNum(_ n: Int) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.locale = Locale(identifier: "id_ID")
    return f.string(from: NSNumber(value: n)) ?? "\(n)"
}
