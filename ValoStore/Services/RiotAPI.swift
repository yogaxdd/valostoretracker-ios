import Compression
import Foundation

// MARK: - Error

enum APIError: LocalizedError {
    case message(String)
    case http(Int, String)
    case sessionExpired

    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        case .sessionExpired:
            return "Sesi Riot sudah habis. Login ulang di tab Profil."
        case .http(let code, let body):
            if code == 401 || code == 403 {
                return "Sesi Riot kedaluwarsa atau ditolak (\(code)). Login ulang di tab Profil."
            }
            return "Riot API error (\(code))\(body.isEmpty ? "" : ": \(body)")"
        }
    }
}

// MARK: - Katalog (valorant-api.com)

struct SkinInfo: Equatable {
    var name: String
    var icon: String?
}

struct CardInfo: Equatable {
    var name: String
    var smallArt: String?
    var wideArt: String?
    var largeArt: String?
}

struct RankInfo: Equatable {
    var name: String
    var icon: String?
}

struct BPRewardDef: Equatable {
    var type: String
    var uuid: String
    var amount: Int
}

struct BPLevelDef: Equatable {
    var reward: BPRewardDef
    var xp: Int
}

struct BPChapterDef: Equatable {
    var isEpilogue: Bool
    var levels: [BPLevelDef]
    var freeRewards: [BPRewardDef]
}

struct BPContractDef: Equatable {
    var uuid: String
    var seasonId: String
    var chapters: [BPChapterDef]

    var flatLevels: [BPLevelDef] { chapters.flatMap { $0.levels } }
}

struct MissionDef: Equatable {
    var title: String
    var xp: Int
    var goal: Int
    var isWeekly: Bool
}

struct Catalogs {
    var skinLevels: [String: SkinInfo] = [:]
    var skinLevelOrder: [String] = []
    var levelWeapon: [String: String] = [:]
    var bundles: [String: SkinInfo] = [:]
    var sprays: [String: SkinInfo] = [:]
    var sprayArts: [String: [String]] = [:]
    var cards: [String: CardInfo] = [:]
    var buddies: [String: SkinInfo] = [:]
    var buddyLevels: [String: SkinInfo] = [:]
    var titles: [String: String] = [:]
    var titlesText: [String: String] = [:]
    var levelBorders: [String: String] = [:]
    var weaponsById: [String: String] = [:]
    var currencyIcons: [String: String] = [:]
    var currencyNames: [String: String] = [:]
    var clientVersion: String = "release-10.00-shipping-1-0"
    var catalog: [CatalogItem] = []
    var itemByLevelId: [String: CatalogItem] = [:]
    var rankTiers: [Int: RankInfo] = [:]
    var outOfRotationLevelIds: Set<String> = []
    var episodeByLevelId: [String: String] = [:]
    var bpContractsBySeason: [String: BPContractDef] = [:]
    var missionsById: [String: MissionDef] = [:]
    var seasonsById: [String: String] = [:]

    var vpIcon: String? { currencyIcons[RiotAPI.vpId] }
    var rpIcon: String? { currencyIcons[RiotAPI.rpId] }
    var kcIcon: String? { currencyIcons[RiotAPI.kcId] }

    /// Cari nama + ikon item apa pun (skin/spray/card/buddy/title).
    func resolve(_ itemId: String) -> (name: String, icon: String?, kind: String, skinUuid: String, skinLevelId: String)? {
        let id = itemId.lowercased()
        if let s = skinLevels[id] {
            return (s.name, s.icon, "Skin", itemByLevelId[id]?.uuid ?? "", id)
        }
        if let s = sprays[id] { return (prefixed(s.name, kind: "Spray"), s.icon, "Spray", "", "") }
        if let c = cards[id] { return (prefixed(c.name, kind: "Card"), c.largeArt ?? c.wideArt ?? c.smallArt, "Card", "", "") }
        if let b = buddies[id] { return (prefixed(b.name, kind: "Buddy"), b.icon, "Buddy", "", "") }
        if let b = buddyLevels[id] { return (prefixed(b.name, kind: "Buddy"), b.icon, "Buddy", "", "") }
        if let t = titles[id] { return (t, nil, "Title", "", "") }
        return nil
    }

    func kindLabel(_ kind: String) -> String {
        switch kind {
        case "Buddy": return "Gantungan Senjata"
        case "Card": return "Kartu Pemain"
        case "Title": return "Titel"
        default: return kind
        }
    }

    private func prefixed(_ name: String, kind: String) -> String {
        var n = name
        if n.hasSuffix(" \(kind)") { n = String(n.dropLast(kind.count + 1)) }
        return "\(kind) \(n)"
    }
}

actor CatalogCache {
    static let shared = CatalogCache()
    private var loaded: Catalogs?

    func get() async throws -> Catalogs {
        if let loaded { return loaded }
        let c = try await RiotAPI.loadCatalogs()
        loaded = c
        return c
    }
}

// MARK: - Riot API

enum RiotAPI {
    static let vpId = "85ad13f7-3d1b-5128-9eb2-7cd8ee0b5741"
    static let kcId = "85ca954a-41f2-ce94-9b45-8ca3dd39a00d"
    static let rpId = "e59aa87c-4cbf-517a-5983-6e81511be9b7"
    static let skinLevelTypeId = "e7c63390-eda7-46e0-bb7a-a6a7820c0a07"
    static let clientPlatform = "ew0KCSJwbGF0Zm9ybVR5cGUiOiAiUEMiLA0KCSJwbGF0Zm9ybU9TIjogIldpbmRvd3MiLA0KCSJwbGF0Zm9ybU9TVmVyc2lvbiI6ICIxMC4wLjE5MDQyLjEuMjU2LjY0Yml0IiwNCgkicGxhdGZvcm1DaGlwc2V0IjogIlVua25vd24iDQp9"
    static let loginURL = "https://auth.riotgames.com/authorize?redirect_uri=https%3A%2F%2Fplayvalorant.com%2Fopt_in&client_id=play-valorant-web-prod&response_type=token%20id_token&scope=account%20openid&nonce=1"
    /// Authorize kedua (client riot-client) agar cookie terikat ke client reauth — pola VST.
    static let secondAuthorizeURL = "https://auth.riotgames.com/authorize?redirect_uri=http%3A%2F%2Flocalhost%2Fredirect&client_id=riot-client&response_type=token%20id_token&scope=openid%20link%20ban%20lol_region%20account&nonce=1"

    // MARK: HTTP helper

    private static func request(
        _ urlString: String,
        method: String = "GET",
        headers: [String: String] = [:],
        body: Data? = nil
    ) async throws -> Data {
        guard let url = URL(string: urlString) else {
            throw APIError.message("URL tidak valid: \(urlString)")
        }
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.timeoutInterval = 30
        for (k, v) in headers { req.setValue(v, forHTTPHeaderField: k) }
        if let body {
            req.httpBody = body
            if req.value(forHTTPHeaderField: "Content-Type") == nil {
                req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.message("Respons tidak valid dari server.")
        }
        guard (200..<300).contains(http.statusCode) else {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw APIError.http(http.statusCode, String(text.prefix(200)))
        }
        return data
    }

    private static func riotHeaders(_ session: Session, clientVersion: String) -> [String: String] {
        [
            "Authorization": "Bearer \(session.accessToken)",
            "X-Riot-Entitlements-JWT": session.entitlementsToken,
            "X-Riot-ClientPlatform": clientPlatform,
            "X-Riot-ClientVersion": clientVersion,
            "Content-Type": "application/json",
        ]
    }

    private static func pdBase(_ region: String) -> String {
        "https://pd.\(region).a.pvp.net"
    }

    private static func sharedBase(_ region: String) -> String {
        let shard: String
        switch region.lowercased() {
        case "br", "latam", "na": shard = "na"
        case "eu": shard = "eu"
        case "kr": shard = "kr"
        default: shard = "ap"
        }
        return "https://shared.\(shard).a.pvp.net"
    }

    // MARK: Helper JSON toleran (API Riot tidak resmi, bentuk bisa bergeser)

    private static func jDict(_ v: Any?) -> [String: Any] {
        v as? [String: Any] ?? [:]
    }

    private static func jArr(_ v: Any?) -> [[String: Any]] {
        (v as? [Any])?.compactMap { $0 as? [String: Any] } ?? []
    }

    private static func jStr(_ v: Any?) -> String? {
        v as? String
    }

    private static func jInt(_ v: Any?) -> Int? {
        if let n = v as? NSNumber { return n.intValue }
        if let s = v as? String { return Int(s) }
        return nil
    }

    private static func jBool(_ v: Any?) -> Bool {
        (v as? NSNumber)?.boolValue ?? false
    }

    private static func jsonRoot(_ data: Data) -> [String: Any]? {
        (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }

    private static func firstRewardId(_ offer: [String: Any]) -> String? {
        jArr(offer["Rewards"]).first.flatMap { jStr($0["ItemID"]) }
    }

    // MARK: Auth (dari URL redirect)

    /// Baca klaim exp dari access token (JWT) tanpa verifikasi —
    /// cukup untuk tahu kapan token harus diperbarui via reauth.
    static func tokenExpiry(_ accessToken: String) -> Date? {
        let parts = accessToken.split(separator: ".")
        guard parts.count >= 2 else { return nil }
        var payload = String(parts[1])
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        while payload.count % 4 != 0 { payload += "=" }
        guard let data = Data(base64Encoded: payload),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any],
              let exp = (obj["exp"] as? NSNumber)?.doubleValue else { return nil }
        return Date(timeIntervalSince1970: exp)
    }

    static func authenticate(redirectUrl: String, cookies: [StoredCookie] = []) async throws -> Session {
        let (accessToken, idToken) = extractTokens(from: redirectUrl)
        guard let accessToken else {
            throw APIError.message("access_token tidak ditemukan di URL redirect. Pastikan URL lengkap sampai bagian #access_token=...")
        }
        return try await completeSession(accessToken: accessToken, idToken: idToken, cookies: cookies, existing: nil)
    }

    /// Lengkapi token menjadi sesi: entitlements + userinfo (+ geo bila perlu).
    static func completeSession(accessToken: String, idToken: String?, cookies: [StoredCookie], existing: Session?) async throws -> Session {
        let entData = try await request(
            "https://entitlements.auth.riotgames.com/api/token/v1",
            method: "POST",
            headers: ["Authorization": "Bearer \(accessToken)"],
            body: Data("{}".utf8)
        )
        let ent = try JSONDecoder().decode(EntitlementsResponse.self, from: entData)
        guard let entitlementsToken = ent.entitlements_token else {
            throw APIError.message("Gagal mendapatkan entitlements_token.")
        }

        let userData = try await request(
            "https://auth.riotgames.com/userinfo",
            headers: ["Authorization": "Bearer \(accessToken)"]
        )
        let user = try JSONDecoder().decode(UserInfoResponse.self, from: userData)
        guard let puuid = user.sub else {
            throw APIError.message("Gagal mendapatkan PUUID dari userinfo.")
        }

        var region = existing?.region ?? "ap"
        if existing == nil || existing?.puuid != puuid, let idToken {
            let geoBody = try JSONSerialization.data(withJSONObject: ["id_token": idToken])
            if let geoData = try? await request(
                "https://riot-geo.pas.si.riotgames.com/pas/v1/product/valorant",
                method: "PUT",
                headers: ["Authorization": "Bearer \(accessToken)"],
                body: geoBody
            ), let geo = try? JSONDecoder().decode(GeoResponse.self, from: geoData),
               let live = geo.affinities?.live {
                region = live
            }
        }

        return Session(
            region: region,
            puuid: puuid,
            accessToken: accessToken,
            entitlementsToken: entitlementsToken,
            gameName: user.acct?.game_name ?? existing?.gameName,
            tagLine: user.acct?.tag_line ?? existing?.tagLine,
            idToken: idToken ?? existing?.idToken,
            cookies: cookies
        )
    }

    /// Reauth API murni HTTP memakai cookie tersimpan (pola VST):
    /// POST /api/v1/authorization client riot-client, token baru dari
    /// response.parameters.uri, Set-Cookie digabungkan (rotasi cookie).
    static func reauth(session: Session) async throws -> Session {
        guard !session.cookies.isEmpty else { throw APIError.sessionExpired }
        let header = CookieStore.cookieHeader(from: session.cookies)
        guard !header.isEmpty else { throw APIError.sessionExpired }

        guard let url = URL(string: "https://auth.riotgames.com/api/v1/authorization") else {
            throw APIError.message("URL reauth tidak valid.")
        }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 30
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(header, forHTTPHeaderField: "Cookie")
        req.httpBody = try JSONSerialization.data(withJSONObject: [
            "client_id": "riot-client",
            "nonce": "1",
            "redirect_uri": "http://localhost/redirect",
            "response_type": "token id_token",
            "scope": "openid link ban lol_region account",
        ])

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.message("Respons reauth tidak valid.")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw APIError.http(http.statusCode, String((String(data: data, encoding: .utf8) ?? "").prefix(200)))
        }
        guard let root = jsonRoot(data) else {
            throw APIError.message("Respons reauth tidak terbaca.")
        }
        // type "auth" = cookie sudah mati, Riot minta login interaktif.
        guard jStr(root["type"]) == "response",
              let uri = jStr(jDict(jDict(root["response"])["parameters"])["uri"]) else {
            throw APIError.sessionExpired
        }
        let (accessToken, idToken) = extractTokens(from: uri)
        guard let accessToken else { throw APIError.sessionExpired }

        let merged = CookieStore.merge(existing: session.cookies, response: http, url: url)
        return try await completeSession(accessToken: accessToken, idToken: idToken, cookies: merged, existing: session)
    }

    private static func extractTokens(from redirectUrl: String) -> (String?, String?) {
        let trimmed = redirectUrl.trimmingCharacters(in: .whitespacesAndNewlines)
        let query: String
        if let hashIndex = trimmed.firstIndex(of: "#") {
            query = String(trimmed[trimmed.index(after: hashIndex)...])
        } else {
            query = trimmed
        }
        var access: String?
        var id: String?
        for pair in query.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = String(parts[0])
            let value = String(parts[1]).removingPercentEncoding ?? String(parts[1])
            if key == "access_token" { access = value }
            if key == "id_token" { id = value }
        }
        return (access, id)
    }

    // MARK: Storefront

    static func fetchStorefront(session: Session) async throws -> StorefrontResult {
        let catalogs = try await CatalogCache.shared.get()
        let data = try await request(
            "\(pdBase(session.region))/store/v3/storefront/\(session.puuid)",
            method: "POST",
            headers: riotHeaders(session, clientVersion: catalogs.clientVersion),
            body: Data("{}".utf8)
        )
        guard let root = jsonRoot(data) else {
            let snippet = String(data: data, encoding: .utf8) ?? ""
            throw APIError.message("Respons toko Riot tidak terbaca. Cuplikan: \(String(snippet.prefix(200)))")
        }
        return mapStorefront(root, catalogs: catalogs, mode: "live")
    }

    static func fetchDemo() async throws -> StorefrontResult {
        let catalogs = try await CatalogCache.shared.get()
        let prices = [1775, 2175, 2475, 1775]

        // Sampel demo: skin pertama dari 4 senjata berbeda biar variatif.
        var picked: [CatalogItem] = []
        var seenWeapons = Set<String>()
        for item in catalogs.catalog {
            guard let weapon = item.weapon, !seenWeapons.contains(weapon) else { continue }
            seenWeapons.insert(weapon)
            picked.append(item)
            if picked.count == 4 { break }
        }
        if picked.count < 4 {
            for item in catalogs.catalog where !picked.contains(where: { $0.uuid == item.uuid }) {
                picked.append(item)
                if picked.count == 4 { break }
            }
        }

        let offers: [DailyOffer] = picked.enumerated().map { idx, item in
            DailyOffer(
                offerId: item.levelIds.first ?? item.uuid,
                displayName: item.displayName,
                displayIcon: item.displayIcon,
                costVp: prices[idx % prices.count],
                weapon: item.weapon,
                skinLevelId: item.levelIds.first ?? "",
                skinUuid: item.uuid,
                tierLabel: item.tierLabel,
                tierColorHex: item.tierColorHex
            )
        }

        func demoBundle(name: String, esports: Bool, remaining: Int) -> FeaturedBundle {
            FeaturedBundle(
                dataAssetId: "demo-\(name)",
                name: name,
                displayIcon: nil,
                priceVp: 7100,
                basePriceVp: 12625,
                remainingSeconds: remaining,
                items: offers.prefix(3).enumerated().map { idx, offer in
                    BundleItem(
                        offerId: offer.offerId,
                        displayName: offer.displayName,
                        displayIcon: offer.displayIcon,
                        costVp: idx == 0 ? 0 : offer.costVp,
                        baseCostVp: offer.costVp,
                        kind: "Skin",
                        isPromo: idx == 0,
                        skinLevelId: offer.skinLevelId,
                        skinUuid: offer.skinUuid
                    )
                },
                isEsports: esports
            )
        }

        var bonus: [BonusOffer] = []
        if offers.count >= 2 {
            bonus = [
                BonusOffer(offerId: "nm-1", displayName: offers[0].displayName, displayIcon: offers[0].displayIcon, costVp: 1775, discountPercent: 35, discountCostVp: 1154, weapon: offers[0].weapon, skinLevelId: offers[0].skinLevelId, skinUuid: offers[0].skinUuid, tierLabel: offers[0].tierLabel, tierColorHex: offers[0].tierColorHex),
                BonusOffer(offerId: "nm-2", displayName: offers[1].displayName, displayIcon: offers[1].displayIcon, costVp: 2175, discountPercent: 20, discountCostVp: 1740, weapon: offers[1].weapon, skinLevelId: offers[1].skinLevelId, skinUuid: offers[1].skinUuid, tierLabel: offers[1].tierLabel, tierColorHex: offers[1].tierColorHex),
            ]
        }

        var accessories: [AccessoryOffer] = []
        if let (sprayId, spray) = catalogs.sprays.first {
            accessories.append(AccessoryOffer(offerId: "demo-acc-spray", displayName: spray.name, displayIcon: spray.icon, costKc: 4000, kind: "Spray", arts: catalogs.sprayArts[sprayId] ?? []))
        }
        if let card = catalogs.cards.values.first {
            let arts = [card.wideArt, card.largeArt, card.smallArt].compactMap { $0 }
            accessories.append(AccessoryOffer(offerId: "demo-acc-card", displayName: card.name, displayIcon: card.largeArt ?? card.wideArt ?? card.smallArt, costKc: 4500, kind: "Card", arts: arts))
        }

        return StorefrontResult(
            mode: "demo",
            remainingSeconds: 54321,
            dailyOffers: offers,
            bundles: [
                demoBundle(name: "Featured Bundle (Demo)", esports: false, remaining: 432000),
                demoBundle(name: "VCT x Demo", esports: true, remaining: 864000),
            ],
            bonusStore: bonus,
            bonusRemainingSeconds: 2 * 86400 + 3600,
            accessoryStore: accessories,
            accessoryRemainingSeconds: 3 * 86400 + 54321,
            fetchedAt: Date()
        )
    }

    /// Mapping storefront v3 yang toleran: semua akses pakai default,
    /// satu field aneh tidak menjatuhkan seluruh toko.
    /// Catatan bentuk asli (valorant-api-docs): entri AccessoryStoreOffers
    /// TIDAK punya OfferID di level atas — Offer bersarang + ContractID.
    private static func mapStorefront(_ root: [String: Any], catalogs: Catalogs, mode: String) -> StorefrontResult {
        // Toko harian
        let panel = jDict(root["SkinsPanelLayout"])
        let daily: [DailyOffer] = jArr(panel["SingleItemStoreOffers"]).map { offer in
            let itemId = (firstRewardId(offer) ?? jStr(offer["OfferID"]) ?? "").lowercased()
            let skin = catalogs.skinLevels[itemId]
            let item = catalogs.itemByLevelId[itemId]
            return DailyOffer(
                offerId: jStr(offer["OfferID"]) ?? itemId,
                displayName: skin?.name ?? itemId,
                displayIcon: skin?.icon,
                costVp: jInt(jDict(offer["Cost"])[vpId]) ?? 0,
                weapon: catalogs.levelWeapon[itemId],
                skinLevelId: itemId,
                skinUuid: item?.uuid ?? "",
                tierLabel: item?.tierLabel,
                tierColorHex: item?.tierColorHex
            )
        }

        // Semua bundle (FeaturedBundle.Bundles); VCT = E-Sports.
        let featured = jDict(root["FeaturedBundle"])
        var bundleRaws = jArr(featured["Bundles"])
        if bundleRaws.isEmpty {
            let single = jDict(featured["Bundle"])
            if !single.isEmpty { bundleRaws = [single] }
        }
        let bundles: [FeaturedBundle] = bundleRaws.map { bundleRaw in
            let dataAssetId = (jStr(bundleRaw["DataAssetID"]) ?? "").lowercased()
            let info = catalogs.bundles[dataAssetId]
            let name = info?.name ?? "Featured Bundle"
            let items: [BundleItem] = jArr(bundleRaw["Items"]).map { item in
                let itemId = (jStr(jDict(item["Item"])["ItemID"]) ?? "").lowercased()
                let resolved = catalogs.resolve(itemId)
                let base = jInt(item["BasePrice"]) ?? jInt(item["DiscountedPrice"]) ?? 0
                let disc = jInt(item["DiscountedPrice"]) ?? base
                return BundleItem(
                    offerId: itemId,
                    displayName: resolved?.name ?? itemId,
                    displayIcon: resolved?.icon,
                    costVp: disc,
                    baseCostVp: base,
                    kind: resolved?.kind ?? "Skin",
                    isPromo: jBool(item["IsPromoItem"]) || disc == 0,
                    skinLevelId: resolved?.skinLevelId ?? "",
                    skinUuid: resolved?.skinUuid ?? ""
                )
            }
            let basePrice = jInt(jDict(bundleRaw["TotalBaseCost"])[vpId]) ?? items.reduce(0) { $0 + $1.baseCostVp }
            let price = jInt(jDict(bundleRaw["TotalDiscountedCost"])[vpId])
                ?? items.reduce(0) { $0 + $1.costVp }
            let remaining = jInt(bundleRaw["DurationRemainingInSeconds"])
                ?? jInt(featured["BundleRemainingDurationInSeconds"])
                ?? 0
            return FeaturedBundle(
                dataAssetId: dataAssetId,
                name: name,
                displayIcon: info?.icon,
                priceVp: price,
                basePriceVp: basePrice,
                remainingSeconds: remaining,
                items: items,
                isEsports: name.uppercased().contains("VCT")
            )
        }

        // Night Market
        let bonusStore = jDict(root["BonusStore"])
        let bonus: [BonusOffer] = jArr(bonusStore["BonusStoreOffers"]).map { entry in
            let offer = jDict(entry["Offer"])
            let itemId = (firstRewardId(offer) ?? jStr(offer["OfferID"]) ?? "").lowercased()
            let skin = catalogs.skinLevels[itemId]
            let item = catalogs.itemByLevelId[itemId]
            return BonusOffer(
                offerId: jStr(offer["OfferID"]) ?? itemId,
                displayName: skin?.name ?? itemId,
                displayIcon: skin?.icon,
                costVp: jInt(jDict(offer["Cost"])[vpId]) ?? 0,
                discountPercent: jInt(entry["DiscountPercent"]) ?? 0,
                discountCostVp: jInt(jDict(entry["DiscountCosts"])[vpId]) ?? 0,
                weapon: catalogs.levelWeapon[itemId],
                skinLevelId: itemId,
                skinUuid: item?.uuid ?? "",
                tierLabel: item?.tierLabel,
                tierColorHex: item?.tierColorHex
            )
        }

        // Aksesori (Offer bersarang; entri tanpa Offer dilewati)
        let accessoryStore = jDict(root["AccessoryStore"])
        let accessories: [AccessoryOffer] = jArr(accessoryStore["AccessoryStoreOffers"]).compactMap { entry in
            let offer = jDict(entry["Offer"])
            guard !offer.isEmpty else { return nil }
            let itemId = (firstRewardId(offer) ?? jStr(offer["OfferID"]) ?? "").lowercased()
            let resolved = catalogs.resolve(itemId)
            var arts: [String] = []
            switch resolved?.kind {
            case "Card":
                if let c = catalogs.cards[itemId] {
                    arts = [c.wideArt, c.largeArt, c.smallArt].compactMap { $0 }
                }
            case "Spray":
                arts = catalogs.sprayArts[itemId] ?? []
            default:
                if let icon = resolved?.icon { arts = [icon] }
            }
            return AccessoryOffer(
                offerId: jStr(offer["OfferID"]) ?? itemId,
                displayName: resolved?.name ?? itemId,
                displayIcon: resolved?.icon,
                costKc: jInt(jDict(offer["Cost"])[kcId]) ?? 0,
                kind: resolved?.kind ?? "Aksesori",
                arts: arts
            )
        }
        let accessoryRemaining = jInt(accessoryStore["AccessoryStoreRemainingDurationInSeconds"])
            ?? jInt(accessoryStore["RemainingDurationInSeconds"])
            ?? 0

        return StorefrontResult(
            mode: mode,
            remainingSeconds: jInt(panel["SingleItemOffersRemainingDurationInSeconds"]) ?? 0,
            dailyOffers: daily,
            bundles: bundles,
            bonusStore: bonus,
            bonusRemainingSeconds: jInt(bonusStore["BonusStoreRemainingDurationInSeconds"]) ?? 0,
            accessoryStore: accessories,
            accessoryRemainingSeconds: accessoryRemaining,
            fetchedAt: Date()
        )
    }

    // MARK: Wallet, profil, entitlements

    static func fetchWallet(session: Session) async throws -> Wallet {
        let catalogs = try await CatalogCache.shared.get()
        let data = try await request(
            "\(pdBase(session.region))/store/v1/wallet/\(session.puuid)",
            headers: riotHeaders(session, clientVersion: catalogs.clientVersion)
        )
        let balances = jDict(jsonRoot(data)?["Balances"])
        return Wallet(
            vp: jInt(balances[vpId]) ?? 0,
            rp: jInt(balances[rpId]) ?? 0,
            kc: jInt(balances[kcId]) ?? 0
        )
    }

    static func fetchProfile(session: Session) async -> PlayerProfile {
        var profile = PlayerProfile()
        guard let catalogs = try? await CatalogCache.shared.get() else { return profile }
        let headers = riotHeaders(session, clientVersion: catalogs.clientVersion)

        if let loadout = try? await fetchLoadout(session: session) {
            if let cardId = loadout.cardId?.lowercased(), let card = catalogs.cards[cardId] {
                profile.cardSmallArt = card.smallArt
                profile.cardWideArt = card.wideArt
                profile.cardLargeArt = card.largeArt
            }
            profile.accountLevel = loadout.accountLevel
            profile.titleText = loadout.titleText
            profile.levelBorderIcon = loadout.levelBorderIcon
        }

        if let data = try? await request(
            "\(pdBase(session.region))/mmr/v1/players/\(session.puuid)",
            headers: headers
        ), let mmr = try? JSONDecoder().decode(MMRResponse.self, from: data),
           let tier = mmr.LatestCompetitiveUpdate?.TierAfterUpdate,
           let rank = catalogs.rankTiers[tier] {
            profile.rankName = rank.name
            profile.rankIcon = rank.icon
            profile.rankedRating = mmr.LatestCompetitiveUpdate?.RankedRatingAfterUpdate
        }
        return profile
    }

    static func fetchOwnedLevelIds(session: Session) async throws -> Set<String> {
        let catalogs = try await CatalogCache.shared.get()
        let data = try await request(
            "\(pdBase(session.region))/store/v1/entitlements/\(session.puuid)/\(skinLevelTypeId)",
            headers: riotHeaders(session, clientVersion: catalogs.clientVersion)
        )
        let entries = jArr(jsonRoot(data)?["Entitlements"])
        return Set(entries.compactMap { jStr($0["ItemID"])?.lowercased() })
    }

    // MARK: Loadout (pratinjau dalam game, read-only)

    static func fetchLoadout(session: Session) async throws -> LoadoutInfo {
        let catalogs = try await CatalogCache.shared.get()
        let data = try await request(
            "\(pdBase(session.region))/personalization/v3/players/\(session.puuid)/playerloadout",
            headers: riotHeaders(session, clientVersion: catalogs.clientVersion)
        )
        guard let root = jsonRoot(data) else {
            throw APIError.message("Loadout tidak terbaca.")
        }
        var loadout = LoadoutInfo()
        let identity = jDict(root["Identity"])
        loadout.cardId = jStr(identity["PlayerCardID"])
        if let titleId = jStr(identity["PlayerTitleID"])?.lowercased() {
            loadout.titleText = catalogs.titlesText[titleId] ?? catalogs.titles[titleId]
        }
        loadout.accountLevel = jInt(identity["AccountLevel"]) ?? 0
        loadout.hideAccountLevel = jBool(identity["HideAccountLevel"])
        if let borderId = jStr(identity["PreferredLevelBorderID"])?.lowercased() {
            loadout.levelBorderIcon = catalogs.levelBorders[borderId]
        }

        var sprayIcons: [String?] = []
        for spray in jArr(root["Sprays"]) {
            let sprayId = (jStr(spray["SprayID"]) ?? "").lowercased()
            sprayIcons.append(catalogs.sprays[sprayId]?.icon)
        }
        while sprayIcons.count < 4 { sprayIcons.append(nil) }
        loadout.sprayIcons = Array(sprayIcons.prefix(4))

        loadout.guns = jArr(root["Guns"]).map { gun in
            let weaponId = (jStr(gun["ID"]) ?? "").lowercased()
            let levelId = (jStr(gun["SkinLevelID"]) ?? "").lowercased()
            let skinId = (jStr(gun["SkinID"]) ?? "").lowercased()
            let charmId = (jStr(gun["CharmID"]) ?? "").lowercased()
            let skinName = catalogs.skinLevels[levelId]?.name
                ?? catalogs.catalog.first(where: { $0.uuid.lowercased() == skinId })?.displayName
                ?? "Standar"
            let skinIcon = catalogs.skinLevels[levelId]?.icon
                ?? catalogs.catalog.first(where: { $0.uuid.lowercased() == skinId })?.displayIcon
            return LoadoutGun(
                id: weaponId,
                weaponName: catalogs.weaponsById[weaponId] ?? "Senjata",
                skinName: skinName,
                skinIconUrl: skinIcon,
                buddyIconUrl: charmId.isEmpty ? nil : catalogs.buddies[charmId]?.icon
            )
        }
        return loadout
    }

    // MARK: Progression (Battle Pass + misi)

    static func fetchProgression(session: Session) async throws -> ProgressionInfo {
        let catalogs = try await CatalogCache.shared.get()
        let headers = riotHeaders(session, clientVersion: catalogs.clientVersion)

        // Season aktif dari content-service (Type: "act" / "episode").
        var activeSeasonId: String?
        var activeSeasonName = ""
        if let data = try? await request(
            "\(sharedBase(session.region))/content-service/v3/content",
            headers: headers
        ), let root = jsonRoot(data) {
            let actives = jArr(root["Seasons"]).filter { jBool($0["IsActive"]) }
            let preferred = actives.first { (jStr($0["Type"]) ?? "").lowercased() == "act" }
                ?? actives.first { (jStr($0["Type"]) ?? "").lowercased() == "episode" }
                ?? actives.first
            if let preferred {
                activeSeasonId = jStr(preferred["ID"])?.lowercased()
                activeSeasonName = jStr(preferred["Name"]) ?? ""
            }
        }
        if activeSeasonName.isEmpty, let activeSeasonId {
            activeSeasonName = catalogs.seasonsById[activeSeasonId] ?? ""
        }

        let data = try await request(
            "\(pdBase(session.region))/contracts/v1/contracts/\(session.puuid)",
            headers: headers
        )
        guard let root = jsonRoot(data) else {
            throw APIError.message("Data progression tidak terbaca.")
        }

        var info = ProgressionInfo()
        info.seasonName = activeSeasonName

        // Battle Pass musim aktif. Bentuk respons (valorant-api-docs):
        // Contracts[].ContractDefinitionID, ProgressionLevelReached,
        // ProgressionTowardsNextLevel, ContractProgression.TotalProgressionEarned.
        let playerContracts = jArr(root["Contracts"])
        var bpDef: BPContractDef? = activeSeasonId.flatMap { catalogs.bpContractsBySeason[$0] }
        if bpDef == nil {
            // Cadangan: cocokkan kontrak pemain dengan definisi BP mana pun.
            let allDefs = Array(catalogs.bpContractsBySeason.values)
            bpDef = allDefs.first { def in
                playerContracts.contains { (jStr($0["ContractDefinitionID"]) ?? "").lowercased() == def.uuid }
            }
            if let bpDef, info.seasonName.isEmpty {
                info.seasonName = catalogs.seasonsById[bpDef.seasonId] ?? ""
            }
        }
        if let def = bpDef {
            let playerContract = playerContracts.first { (jStr($0["ContractDefinitionID"]) ?? "").lowercased() == def.uuid }
            let costs = def.flatLevels.map { $0.xp }
            let completed = min(max(jInt(playerContract?["ProgressionLevelReached"]) ?? 0, 0), costs.count)
            let xpInto = jInt(playerContract?["ProgressionTowardsNextLevel"]) ?? 0
            let earned = jInt(jDict(playerContract?["ContractProgression"])["TotalProgressionEarned"])
            info.totalLevels = costs.count
            info.level = min(completed + 1, max(costs.count, 1))
            info.xpIntoLevel = xpInto
            info.xpForLevel = completed < costs.count ? max(costs[completed], 1) : 1
            info.totalXp = earned ?? (costs.prefix(completed).reduce(0, +) + xpInto)

            // Semua bab + reward-nya (bab saat ini ditandai info.chapter).
            var levelCursor = 0
            info.chapter = def.chapters.count
            var chapterFound = false
            for (chapterIndex, chapter) in def.chapters.enumerated() {
                let chapterStart = levelCursor
                let chapterEnd = levelCursor + chapter.levels.count
                if !chapterFound, completed < chapterEnd {
                    info.chapter = chapterIndex + 1
                    chapterFound = true
                }
                let premium: [BPReward] = chapter.levels.enumerated().map { idx, level in
                    let globalIndex = chapterStart + idx
                    return BPReward(
                        id: "prem-\(globalIndex)",
                        level: globalIndex + 1,
                        name: rewardName(level.reward, catalogs: catalogs),
                        iconUrl: rewardIcon(level.reward, catalogs: catalogs),
                        isPremium: true,
                        unlocked: globalIndex < completed
                    )
                }
                let freeCount = max(chapter.freeRewards.count, 1)
                let free: [BPReward] = chapter.freeRewards.enumerated().map { idx, reward in
                    // Reward gratis terbuka bertahap di dalam bab (perkiraan proporsional).
                    let threshold = chapterStart + Int(ceil(Double(idx + 1) / Double(freeCount) * Double(chapter.levels.count)))
                    return BPReward(
                        id: "free-\(chapterIndex)-\(idx)",
                        level: threshold,
                        name: rewardName(reward, catalogs: catalogs),
                        iconUrl: rewardIcon(reward, catalogs: catalogs),
                        isPremium: false,
                        unlocked: completed >= threshold
                    )
                }
                info.chapters.append(BPChapterRewards(index: chapterIndex + 1, isEpilogue: chapter.isEpilogue, premium: premium, free: free))
                levelCursor = chapterEnd
            }
        }

        // Misi aktif.
        info.missions = jArr(root["Missions"]).compactMap { mission in
            let id = (jStr(mission["ID"]) ?? "").lowercased()
            guard let def = catalogs.missionsById[id] else { return nil }
            let objectives = jDict(mission["Objectives"])
            let progress = objectives.values.compactMap { jInt($0) }.reduce(0, +)
            return MissionInfo(
                id: id,
                title: def.title,
                xp: def.xp,
                progress: min(progress, def.goal),
                goal: def.goal,
                isWeekly: def.isWeekly,
                complete: jBool(mission["Complete"])
            )
        }
        .sorted { a, b in
            if a.complete != b.complete { return !a.complete }
            if a.isWeekly != b.isWeekly { return !a.isWeekly }
            return a.title < b.title
        }
        return info
    }

    private static func rewardName(_ reward: BPRewardDef, catalogs: Catalogs) -> String {
        let id = reward.uuid.lowercased()
        switch reward.type {
        case "EquippableSkinLevel": return catalogs.skinLevels[id]?.name ?? "Skin"
        case "EquippableCharmLevel": return catalogs.buddyLevels[id]?.name ?? "Buddy"
        case "PlayerCard": return catalogs.cards[id]?.name ?? "Kartu Pemain"
        case "Spray": return catalogs.sprays[id]?.name ?? "Spray"
        case "Title": return catalogs.titlesText[id] ?? catalogs.titles[id] ?? "Titel"
        case "Currency":
            let name = catalogs.currencyNames[id] ?? "Mata uang"
            return reward.amount > 1 ? "\(name) ×\(reward.amount)" : name
        default: return reward.type
        }
    }

    private static func rewardIcon(_ reward: BPRewardDef, catalogs: Catalogs) -> String? {
        let id = reward.uuid.lowercased()
        switch reward.type {
        case "EquippableSkinLevel": return catalogs.skinLevels[id]?.icon
        case "EquippableCharmLevel": return catalogs.buddyLevels[id]?.icon
        case "PlayerCard": return catalogs.cards[id]?.smallArt ?? catalogs.cards[id]?.wideArt
        case "Spray": return catalogs.sprays[id]?.icon
        case "Currency": return catalogs.currencyIcons[id]
        default: return nil
        }
    }

    // MARK: Pengaturan pemain (mouse & crosshair, read-only)

    static func fetchPlayerSettings(session: Session) async throws -> PlayerSettingsInfo {
        let catalogs = try await CatalogCache.shared.get()
        // Endpoint terverifikasi (ValLib/valdocs): respons {"data": "<base64>"}
        // berisi JSON yang dikompresi raw deflate (zlib wbits -15).
        let data = try await request(
            "https://playerpreferences.riotgames.com/playerPref/v3/getPreference/Ares.PlayerSettings",
            headers: riotHeaders(session, clientVersion: catalogs.clientVersion)
        )
        guard let root = jsonRoot(data), let encoded = jStr(root["data"]),
              let compressed = Data(base64Encoded: encoded),
              let decompressed = Self.inflateRawDeflate(compressed),
              let settingsRoot = (try? JSONSerialization.jsonObject(with: decompressed)) as? [String: Any] else {
            throw APIError.message("Pengaturan pemain tidak terbaca.")
        }
        return parsePlayerSettings(settingsRoot)
    }

    /// Dekompresi raw DEFLATE (RFC 1951) memakai Compression framework.
    /// COMPRESSION_ZLIB di Apple bekerja pada stream deflate mentah;
    /// bila data ternyata berheader zlib (0x78), header 2 byte dibuang dulu.
    private static func inflateRawDeflate(_ data: Data) -> Data? {
        func attempt(_ input: Data) -> Data? {
            guard !input.isEmpty else { return nil }
            var capacity = max(input.count * 4, 64 * 1024)
            for _ in 0..<8 {
                var dst = [UInt8](repeating: 0, count: capacity)
                let written = dst.withUnsafeMutableBufferPointer { dstPtr -> Int in
                    input.withUnsafeBytes { (raw: UnsafeRawBufferPointer) -> Int in
                        guard let base = raw.baseAddress, let dstBase = dstPtr.baseAddress else { return 0 }
                        return compression_decode_buffer(
                            dstBase, capacity,
                            base.assumingMemoryBound(to: UInt8.self), input.count,
                            nil, COMPRESSION_ZLIB
                        )
                    }
                }
                if written > 0 && written < capacity {
                    return Data(dst.prefix(written))
                }
                if written == capacity {
                    capacity *= 2
                    continue
                }
                return nil
            }
            return nil
        }
        if let out = attempt(data) { return out }
        if data.count > 2, data[0] == 0x78 {
            return attempt(data.dropFirst(2))
        }
        return nil
    }

    private static func parsePlayerSettings(_ root: [String: Any]) -> PlayerSettingsInfo {
        var info = PlayerSettingsInfo()

        // floatSettings: [{settingEnum: "EAresFloatSettingName::MouseSensitivity", value: 0.496}]
        for entry in jArr(root["floatSettings"]) {
            let name = jStr(entry["settingEnum"]) ?? ""
            let value = (entry["value"] as? NSNumber)?.doubleValue
            if name.contains("MouseSensitivity"), !name.contains("Scoped"), !name.contains("ADS") {
                info.mouseSensitivity = value
            } else if name.contains("ScopedSensitivityMultiplier") || name.contains("ScopeSensitivityMultiplier") {
                info.scopedMultiplier = value
            } else if name.contains("ADSSensitivityMultiplier") || name.contains("AimDownSightsSensitivityMultiplier") {
                info.adsMultiplier = value
            }
        }

        // stringSettings: profil crosshair di "SavedCrosshairProfileData"
        // sebagai JSON string {"currentProfile":N,"profiles":[...]}.
        for entry in jArr(root["stringSettings"]) {
            let name = jStr(entry["settingEnum"]) ?? ""
            guard name.contains("SavedCrosshairProfileData") else { continue }
            guard let raw = jStr(entry["value"]),
                  let parsed = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) else { continue }
            let profiles = parseCrosshairProfiles(parsed)
            if !profiles.isEmpty { info.crosshairs = profiles }
        }
        return info
    }

    private static func parseCrosshairProfiles(_ parsed: Any) -> [CrosshairProfile] {
        var profilesRaw: [[String: Any]] = []
        var activeIndex = 0
        if let arr = parsed as? [Any] {
            profilesRaw = arr.compactMap { $0 as? [String: Any] }
        } else if let dict = parsed as? [String: Any] {
            profilesRaw = jArr(dict["profiles"])
            activeIndex = jInt(dict["currentProfile"]) ?? jInt(dict["activeProfileIndex"]) ?? 0
        }

        return profilesRaw.enumerated().map { idx, raw in
            let primary = jDict(raw["primary"])
            let useCustom = (primary["bUseCustomColor"] as? NSNumber)?.boolValue ?? false
            let color = jDict(useCustom ? primary["colorCustom"] : primary["color"])
            let inner = jDict(primary["innerLines"])
            let outer = jDict(primary["outerLines"])

            func num(_ dict: [String: Any], _ keys: [String], _ fallback: Double) -> Double {
                for k in keys {
                    if let v = (dict[k] as? NSNumber)?.doubleValue { return v }
                }
                return fallback
            }
            func flag(_ dict: [String: Any], _ keys: [String], _ fallback: Bool) -> Bool {
                for k in keys {
                    if let v = dict[k] as? NSNumber { return v.boolValue }
                }
                return fallback
            }

            let r = num(color, ["r", "red"], 255)
            let g = num(color, ["g", "green"], 255)
            let b = num(color, ["b", "blue"], 255)
            let hex = String(format: "%02X%02X%02X", Int(r), Int(g), Int(b))

            var profile = CrosshairProfile(
                id: idx,
                name: jStr(raw["profileName"]) ?? "Profil \(idx + 1)",
                isActive: idx == activeIndex,
                colorHex: hex,
                outlines: flag(primary, ["bHasOutline"], false),
                outlineOpacity: num(primary, ["outlineOpacity"], 1),
                outlineThickness: num(primary, ["outlineThickness"], 1),
                centerDot: flag(primary, ["bDisplayCenterDot"], false),
                centerDotOpacity: num(primary, ["centerDotOpacity"], 1),
                centerDotThickness: num(primary, ["centerDotSize"], 1),
                innerShow: flag(inner, ["bShowLines"], true),
                innerOpacity: num(inner, ["opacity"], 1),
                innerLength: num(inner, ["lineLength"], 4),
                innerThickness: num(inner, ["lineThickness"], 2),
                innerOffset: num(inner, ["lineOffset"], 0),
                outerShow: flag(outer, ["bShowLines"], false),
                outerOpacity: num(outer, ["opacity"], 0),
                outerLength: num(outer, ["lineLength"], 0),
                outerThickness: num(outer, ["lineThickness"], 0),
                outerOffset: num(outer, ["lineOffset"], 0),
                code: ""
            )
            profile.code = crosshairCode(profile)
            return profile
        }
    }

    /// Bangun kode crosshair Valorant (format import in-game) dari profil.
    private static func crosshairCode(_ p: CrosshairProfile) -> String {
        let colorIndex: [String: Int] = [
            "FFFFFF": 0, "00FF00": 1, "7FFF00": 2, "ADFF2F": 3,
            "FFFF00": 4, "00FFFF": 5, "FF00FF": 6, "FF0000": 7,
        ]
        var parts = ["0", "P"]
        if let idx = colorIndex[p.colorHex.uppercased()] {
            parts += ["c", "\(idx)"]
        } else {
            parts += ["c", "8", "u", p.colorHex.uppercased()]
        }
        parts += ["o", p.outlines ? "1" : "0"]
        if p.outlines {
            parts += ["d", "1", "z", fmtCodeNum(p.outlineThickness)]
        }
        parts += ["f", "0"]
        if p.centerDot {
            parts += ["d", "1", "z", fmtCodeNum(p.centerDotThickness), "a", fmtCodeNum(p.centerDotOpacity)]
        } else {
            parts += ["d", "0"]
        }
        if p.innerShow {
            parts += ["0b", "1", "0t", fmtCodeNum(p.innerThickness), "0l", fmtCodeNum(p.innerLength), "0o", fmtCodeNum(p.innerOffset), "0a", fmtCodeNum(p.innerOpacity), "0f", "0"]
        } else {
            parts += ["0b", "0"]
        }
        if p.outerShow {
            parts += ["1b", "1", "1t", fmtCodeNum(p.outerThickness), "1l", fmtCodeNum(p.outerLength), "1o", fmtCodeNum(p.outerOffset), "1a", fmtCodeNum(p.outerOpacity), "1f", "0"]
        } else {
            parts += ["1b", "0"]
        }
        return parts.joined(separator: ";")
    }

    private static func fmtCodeNum(_ v: Double) -> String {
        if v == v.rounded() { return "\(Int(v))" }
        return String(format: "%.3f", v).replacingOccurrences(of: "0+$", with: "", options: .regularExpression)
    }

    // MARK: Katalog loader

    static func loadCatalogs() async throws -> Catalogs {
        var catalogs = Catalogs()

        async let skinLevelsData = request("https://valorant-api.com/v1/weapons/skinlevels")
        async let weaponsData = try? request("https://valorant-api.com/v1/weapons")
        async let bundlesData = try? request("https://valorant-api.com/v1/bundles")
        async let spraysData = try? request("https://valorant-api.com/v1/sprays")
        async let cardsData = try? request("https://valorant-api.com/v1/playercards")
        async let buddiesData = try? request("https://valorant-api.com/v1/buddies")
        async let titlesData = try? request("https://valorant-api.com/v1/playertitles")
        async let versionData = try? request("https://valorant-api.com/v1/version")
        async let tiersData = try? request("https://valorant-api.com/v1/contenttiers")
        async let compData = try? request("https://valorant-api.com/v1/competitivetiers")
        async let currenciesData = try? request("https://valorant-api.com/v1/currencies")
        async let bordersData = try? request("https://valorant-api.com/v1/levelborders")
        async let contractsData = try? request("https://valorant-api.com/v1/contracts")
        async let missionsData = try? request("https://valorant-api.com/v1/missions?language=id-ID")
        async let seasonsData = try? request("https://valorant-api.com/v1/seasons")

        let decoder = JSONDecoder()

        // Skin levels (wajib, tapi per-entri toleran)
        let levels = try decoder.decode(VA<[Lossy<VASkinLevel>]>.self, from: try await skinLevelsData)
        for item in levels.data.compactMap({ $0.value }) {
            let id = item.uuid.lowercased()
            catalogs.skinLevels[id] = SkinInfo(name: item.displayName ?? "Skin", icon: item.displayIcon)
            catalogs.skinLevelOrder.append(id)
        }

        // Content tiers (label katalog)
        var tierByUuid: [String: (label: String, color: String)] = [:]
        if let data = await tiersData,
           let tiers = try? decoder.decode(VA<[VAContentTier]>.self, from: data) {
            for t in tiers.data {
                let color = String((t.highlightColor ?? "60a5fa").prefix(6))
                tierByUuid[t.uuid.lowercased()] = (t.devName ?? t.displayName ?? "Select", color)
            }
        }

        // Seasons (nama episode untuk chip + BP)
        if let data = await seasonsData,
           let seasons = try? decoder.decode(VA<[VASeason]>.self, from: data) {
            for s in seasons.data {
                catalogs.seasonsById[s.uuid.lowercased()] = s.displayName ?? ""
            }
        }

        // Contracts: definisi Battle Pass + set di luar rotasi + episode per skin.
        if let data = await contractsData,
           let contracts = try? decoder.decode(VA<[VAContract]>.self, from: data) {
            for contract in contracts.data {
                guard let content = contract.content else { continue }
                let isSeason = content.relationType == "Season"
                let seasonId = content.relationUuid?.lowercased() ?? ""
                let seasonName = isSeason ? catalogs.seasonsById[seasonId] : nil
                var chapters: [BPChapterDef] = []
                for chapter in content.chapters ?? [] {
                    var levelDefs: [BPLevelDef] = []
                    for level in chapter.levels ?? [] {
                        guard let reward = level.reward else { continue }
                        let def = BPRewardDef(type: reward.type, uuid: reward.uuid, amount: reward.amount ?? 1)
                        levelDefs.append(BPLevelDef(reward: def, xp: level.xp ?? 0))
                        if reward.type == "EquippableSkinLevel" {
                            catalogs.outOfRotationLevelIds.insert(reward.uuid.lowercased())
                            if let seasonName { catalogs.episodeByLevelId[reward.uuid.lowercased()] = seasonName }
                        }
                    }
                    let free = (chapter.freeRewards ?? []).map {
                        BPRewardDef(type: $0.type, uuid: $0.uuid, amount: $0.amount ?? 1)
                    }
                    for reward in free where reward.type == "EquippableSkinLevel" {
                        catalogs.outOfRotationLevelIds.insert(reward.uuid.lowercased())
                        if let seasonName { catalogs.episodeByLevelId[reward.uuid.lowercased()] = seasonName }
                    }
                    chapters.append(BPChapterDef(isEpilogue: chapter.isEpilogue ?? false, levels: levelDefs, freeRewards: free))
                }
                if isSeason, !seasonId.isEmpty {
                    catalogs.bpContractsBySeason[seasonId] = BPContractDef(uuid: contract.uuid.lowercased(), seasonId: seasonId, chapters: chapters)
                }
            }
        }

        // Misi
        if let data = await missionsData,
           let missions = try? decoder.decode(VA<[VAMission]>.self, from: data) {
            for m in missions.data {
                let title = m.title ?? m.displayName ?? "Misi"
                catalogs.missionsById[m.uuid.lowercased()] = MissionDef(
                    title: title,
                    xp: m.xpGrant ?? 0,
                    goal: max(m.progressToComplete ?? 1, 1),
                    isWeekly: (m.type ?? "").contains("Weekly")
                )
            }
        }

        // Weapons → peta level→senjata + katalog pencarian (level, chroma, video)
        if let data = await weaponsData,
           let weapons = try? decoder.decode(VA<[VAWeapon]>.self, from: data) {
            for weapon in weapons.data {
                let weaponName = weapon.displayName ?? "Senjata"
                catalogs.weaponsById[weapon.uuid.lowercased()] = weaponName
                for skin in weapon.skins ?? [] {
                    let levelInfos: [SkinLevelInfo] = (skin.levels ?? []).map {
                        SkinLevelInfo(uuid: $0.uuid, displayName: $0.displayName ?? skin.displayName ?? "Skin", displayIcon: $0.displayIcon, streamedVideo: $0.streamedVideo, levelItem: $0.levelItem)
                    }
                    let levelIds = levelInfos.map { $0.uuid.lowercased() }
                    for lid in levelIds { catalogs.levelWeapon[lid] = weaponName }
                    guard let icon = skin.displayIcon else { continue }
                    let tier = skin.contentTierUuid.flatMap { tierByUuid[$0.lowercased()] }
                    let firstLevel = levelIds.first ?? ""
                    let item = CatalogItem(
                        uuid: skin.uuid,
                        displayName: skin.displayName ?? "Skin",
                        displayIcon: icon,
                        weapon: weaponName,
                        tierLabel: tier?.label,
                        tierColorHex: tier?.color,
                        levelIds: levelIds,
                        levels: levelInfos,
                        chromas: (skin.chromas ?? []).map {
                            SkinChromaInfo(uuid: $0.uuid, displayName: $0.displayName ?? "", displayIcon: $0.displayIcon, fullRender: $0.fullRender, swatch: $0.swatch, streamedVideo: $0.streamedVideo)
                        },
                        episodeName: catalogs.episodeByLevelId[firstLevel],
                        inRotation: !catalogs.outOfRotationLevelIds.contains(firstLevel) && tier != nil,
                        estimatedPriceVp: estimatedPrice(forTierLabel: tier?.label, weapon: weaponName)
                    )
                    catalogs.catalog.append(item)
                    for lid in levelIds { catalogs.itemByLevelId[lid] = item }
                }
            }
            catalogs.catalog.sort { $0.displayName < $1.displayName }
        }

        if let data = await bundlesData,
           let bundles = try? decoder.decode(VA<[VABundle]>.self, from: data) {
            for b in bundles.data {
                catalogs.bundles[b.uuid.lowercased()] = SkinInfo(name: b.displayName, icon: b.displayIcon)
            }
        }

        if let data = await spraysData,
           let sprays = try? decoder.decode(VA<[VASpray]>.self, from: data) {
            for s in sprays.data {
                let id = s.uuid.lowercased()
                catalogs.sprays[id] = SkinInfo(name: s.displayName, icon: s.fullTransparentIcon ?? s.displayIcon)
                catalogs.sprayArts[id] = [s.fullTransparentIcon, s.displayIcon, s.fullIcon].compactMap { $0 }
            }
        }

        if let data = await cardsData,
           let cards = try? decoder.decode(VA<[VACard]>.self, from: data) {
            for c in cards.data {
                catalogs.cards[c.uuid.lowercased()] = CardInfo(name: c.displayName, smallArt: c.smallArt, wideArt: c.wideArt, largeArt: c.largeArt)
            }
        }

        if let data = await buddiesData,
           let buddies = try? decoder.decode(VA<[VABuddy]>.self, from: data) {
            for b in buddies.data {
                let info = SkinInfo(name: b.displayName, icon: b.displayIcon)
                catalogs.buddies[b.uuid.lowercased()] = info
                for level in b.levels ?? [] {
                    catalogs.buddyLevels[level.uuid.lowercased()] = SkinInfo(name: level.displayName ?? b.displayName, icon: level.displayIcon ?? b.displayIcon)
                }
            }
        }

        if let data = await titlesData,
           let titles = try? decoder.decode(VA<[VATitle]>.self, from: data) {
            for t in titles.data {
                if let name = t.displayName {
                    catalogs.titles[t.uuid.lowercased()] = name
                }
                if let text = t.titleText {
                    catalogs.titlesText[t.uuid.lowercased()] = text
                }
            }
        }

        if let data = await currenciesData,
           let currencies = try? decoder.decode(VA<[VACurrency]>.self, from: data) {
            for c in currencies.data {
                if let icon = c.displayIcon {
                    catalogs.currencyIcons[c.uuid.lowercased()] = icon
                }
                catalogs.currencyNames[c.uuid.lowercased()] = c.displayName ?? "Mata uang"
            }
        }

        if let data = await bordersData,
           let borders = try? decoder.decode(VA<[VALevelBorder]>.self, from: data) {
            for b in borders.data {
                if let icon = b.smallPlayerCardAppearance {
                    catalogs.levelBorders[b.uuid.lowercased()] = icon
                }
            }
        }

        if let data = await versionData,
           let version = try? decoder.decode(VA<VAVersion>.self, from: data),
           let v = version.data.riotClientVersion {
            catalogs.clientVersion = v
        }

        if let data = await compData,
           let episodes = try? decoder.decode(VA<[VACompetitiveEpisode]>.self, from: data),
           let last = episodes.data.last {
            for t in last.tiers ?? [] {
                if let name = t.tierName, !name.hasPrefix("Unused") {
                    catalogs.rankTiers[t.tier] = RankInfo(name: name, icon: t.smallIcon)
                }
            }
        }

        return catalogs
    }
}

// MARK: - Respons Riot (auth & profil; storefront/wallet diparsing toleran di atas)

private struct EntitlementsResponse: Decodable {
    let entitlements_token: String?
}

private struct UserInfoResponse: Decodable {
    struct Acct: Decodable {
        let game_name: String?
        let tag_line: String?
    }
    let sub: String?
    let acct: Acct?
}

private struct GeoResponse: Decodable {
    struct Affinities: Decodable { let live: String? }
    let affinities: Affinities?
}

private struct MMRResponse: Decodable {
    struct Update: Decodable {
        let TierAfterUpdate: Int?
        let RankedRatingAfterUpdate: Int?
    }
    let LatestCompetitiveUpdate: Update?
}

// MARK: - Respons valorant-api.com

private struct VA<T: Decodable>: Decodable {
    let data: T
}

/// Dekode per-entri yang toleran: entri rusak jadi nil, bukan menjatuhkan array.
private struct Lossy<T: Decodable>: Decodable {
    let value: T?
    init(from decoder: Decoder) throws {
        value = try? T(from: decoder)
    }
}

private struct VASkinLevel: Decodable {
    let uuid: String
    let displayName: String?
    let displayIcon: String?
    let streamedVideo: String?
    let levelItem: String?
}

private struct VAWeapon: Decodable {
    let uuid: String
    let displayName: String?
    let skins: [VAWeaponSkin]?
}

private struct VAWeaponSkin: Decodable {
    let uuid: String
    let displayName: String?
    let displayIcon: String?
    let contentTierUuid: String?
    let levels: [VASkinLevel]?
    let chromas: [VAChroma]?
}

private struct VAChroma: Decodable {
    let uuid: String
    let displayName: String?
    let displayIcon: String?
    let fullRender: String?
    let swatch: String?
    let streamedVideo: String?
}

private struct VABundle: Decodable {
    let uuid: String
    let displayName: String
    let displayIcon: String?
}

private struct VASpray: Decodable {
    let uuid: String
    let displayName: String
    let displayIcon: String?
    let fullIcon: String?
    let fullTransparentIcon: String?
}

private struct VACard: Decodable {
    let uuid: String
    let displayName: String
    let displayIcon: String?
    let wideArt: String?
    let largeArt: String?
    let smallArt: String?
}

private struct VABuddy: Decodable {
    let uuid: String
    let displayName: String
    let displayIcon: String?
    let levels: [VABuddyLevel]?
}

private struct VABuddyLevel: Decodable {
    let uuid: String
    let displayName: String?
    let displayIcon: String?
}

private struct VATitle: Decodable {
    let uuid: String
    let displayName: String?
    let titleText: String?
}

private struct VAVersion: Decodable {
    let riotClientVersion: String?
}

private struct VAContentTier: Decodable {
    let uuid: String
    let displayName: String?
    let devName: String?
    let highlightColor: String?
}

private struct VACompetitiveEpisode: Decodable {
    let tiers: [VACompTier]?
}

private struct VACompTier: Decodable {
    let tier: Int
    let tierName: String?
    let smallIcon: String?
}

private struct VACurrency: Decodable {
    let uuid: String
    let displayName: String?
    let displayIcon: String?
}

private struct VALevelBorder: Decodable {
    let uuid: String
    let smallPlayerCardAppearance: String?
}

private struct VASeason: Decodable {
    let uuid: String
    let displayName: String?
}

private struct VAContract: Decodable {
    let uuid: String
    let content: VAContractContent?
}

private struct VAContractContent: Decodable {
    let relationType: String?
    let relationUuid: String?
    let chapters: [VAContractChapter]?
}

private struct VAContractChapter: Decodable {
    let isEpilogue: Bool?
    let levels: [VAContractLevel]?
    let freeRewards: [VAContractReward]?
}

private struct VAContractLevel: Decodable {
    let reward: VAContractReward?
    let xp: Int?
}

private struct VAContractReward: Decodable {
    let type: String
    let uuid: String
    let amount: Int?
}

private struct VAMission: Decodable {
    let uuid: String
    let displayName: String?
    let title: String?
    let type: String?
    let xpGrant: Int?
    let progressToComplete: Int?
}
