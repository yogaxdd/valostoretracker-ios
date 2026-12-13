import Foundation

// MARK: - Error

enum APIError: LocalizedError {
    case message(String)
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .message(let m): return m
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

struct Catalogs {
    var skinLevels: [String: SkinInfo] = [:]
    var skinLevelOrder: [String] = []
    var levelWeapon: [String: String] = [:]
    var bundles: [String: SkinInfo] = [:]
    var sprays: [String: SkinInfo] = [:]
    var cards: [String: CardInfo] = [:]
    var buddies: [String: SkinInfo] = [:]
    var titles: [String: String] = [:]
    var clientVersion: String = "release-10.00-shipping-1-0"
    var catalog: [CatalogItem] = []
    var rankTiers: [Int: RankInfo] = [:]

    /// Cari nama + ikon item apa pun (skin/spray/card/buddy/title).
    func resolve(_ itemId: String) -> (name: String, icon: String?, kind: String)? {
        let id = itemId.lowercased()
        if let s = skinLevels[id] { return (s.name, s.icon, "Skin") }
        if let s = sprays[id] { return (prefixed(s.name, kind: "Spray"), s.icon, "Spray") }
        if let c = cards[id] { return (prefixed(c.name, kind: "Card"), c.largeArt ?? c.wideArt ?? c.smallArt, "Card") }
        if let b = buddies[id] { return (prefixed(b.name, kind: "Buddy"), b.icon, "Buddy") }
        if let t = titles[id] { return (t, nil, "Title") }
        return nil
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
    static let rpId = "e079854a-933c-3164-629c-259e58c95455"
    static let skinLevelTypeId = "e7c63390-eda7-46e0-bb7a-a6a7820c0a07"
    static let clientPlatform = "ew0KCSJwbGF0Zm9ybVR5cGUiOiAiUEMiLA0KCSJwbGF0Zm9ybU9TIjogIldpbmRvd3MiLA0KCSJwbGF0Zm9ybU9TVmVyc2lvbiI6ICIxMC4wLjE5MDQyLjEuMjU2LjY0Yml0IiwNCgkicGxhdGZvcm1DaGlwc2V0IjogIlVua25vd24iDQp9"
    static let loginURL = "https://auth.riotgames.com/authorize?redirect_uri=https%3A%2F%2Fplayvalorant.com%2Fopt_in&client_id=play-valorant-web-prod&response_type=token%20id_token&scope=account%20openid&nonce=1"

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

    // MARK: Auth (dari URL redirect)

    static func authenticate(redirectUrl: String) async throws -> Session {
        let (accessToken, idToken) = extractTokens(from: redirectUrl)
        guard let accessToken else {
            throw APIError.message("access_token tidak ditemukan di URL redirect. Pastikan URL lengkap sampai bagian #access_token=...")
        }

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

        var region = "ap"
        if let idToken {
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
            gameName: user.acct?.game_name,
            tagLine: user.acct?.tag_line
        )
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
        let raw = try JSONDecoder().decode(RiotStorefront.self, from: data)
        return mapStorefront(raw, catalogs: catalogs, mode: "live")
    }

    static func fetchDemo() async throws -> StorefrontResult {
        let catalogs = try await CatalogCache.shared.get()
        let prices = [1775, 2175, 2475, 1775]
        let sampleIds = Array(catalogs.skinLevelOrder.prefix(4))
        let offers: [DailyOffer] = sampleIds.enumerated().map { idx, id in
            let skin = catalogs.skinLevels[id]
            return DailyOffer(
                offerId: id,
                displayName: skin?.name ?? "Skin #\(idx + 1)",
                displayIcon: skin?.icon,
                costVp: prices[idx % prices.count],
                weapon: catalogs.levelWeapon[id]
            )
        }
        let bundle = FeaturedBundle(
            name: "Featured Bundle (Demo)",
            displayIcon: nil,
            priceVp: 7100,
            remainingSeconds: 432000,
            items: offers.prefix(3).map {
                BundleItem(offerId: $0.offerId, displayName: $0.displayName, displayIcon: $0.displayIcon, costVp: $0.costVp, baseCostVp: $0.costVp)
            }
        )
        var bonus: [BonusOffer] = []
        if offers.count >= 2 {
            bonus = [
                BonusOffer(offerId: "nm-1", displayName: offers[0].displayName, displayIcon: offers[0].displayIcon, costVp: 1775, discountPercent: 35, discountCostVp: 1154, weapon: offers[0].weapon),
                BonusOffer(offerId: "nm-2", displayName: offers[1].displayName, displayIcon: offers[1].displayIcon, costVp: 2175, discountPercent: 20, discountCostVp: 1740, weapon: offers[1].weapon),
            ]
        }
        let accessories: [AccessoryOffer] = Array(catalogs.sprays.values.prefix(2)).enumerated().map { idx, s in
            AccessoryOffer(offerId: "demo-acc-\(idx)", displayName: s.name, displayIcon: s.icon, costKc: idx == 0 ? 4000 : 4500, kind: "Spray")
        }
        return StorefrontResult(
            mode: "demo",
            remainingSeconds: 54321,
            dailyOffers: offers,
            featuredBundle: bundle,
            bonusStore: bonus,
            accessoryStore: accessories,
            accessoryRemainingSeconds: 3 * 86400 + 54321,
            fetchedAt: Date()
        )
    }

    private static func mapStorefront(_ raw: RiotStorefront, catalogs: Catalogs, mode: String) -> StorefrontResult {
        let daily: [DailyOffer] = (raw.SkinsPanelLayout?.SingleItemStoreOffers ?? []).map { offer in
            let itemId = (offer.Rewards?.first?.ItemID ?? offer.OfferID).lowercased()
            let skin = catalogs.skinLevels[itemId]
            return DailyOffer(
                offerId: offer.OfferID,
                displayName: skin?.name ?? offer.OfferID,
                displayIcon: skin?.icon,
                costVp: offer.Cost?[vpId] ?? 0,
                weapon: catalogs.levelWeapon[itemId]
            )
        }

        var bundle: FeaturedBundle?
        if let b = raw.FeaturedBundle?.Bundle {
            let info = b.DataAssetID.flatMap { catalogs.bundles[$0.lowercased()] }
            let items: [BundleItem] = (b.Items ?? []).map { item in
                let itemId = (item.Item?.ItemID ?? "").lowercased()
                let resolved = catalogs.resolve(itemId)
                return BundleItem(
                    offerId: itemId,
                    displayName: resolved?.name ?? itemId,
                    displayIcon: resolved?.icon,
                    costVp: item.DiscountedPrice ?? item.BasePrice ?? 0,
                    baseCostVp: item.BasePrice ?? item.DiscountedPrice ?? 0
                )
            }
            bundle = FeaturedBundle(
                name: info?.name ?? "Featured Bundle",
                displayIcon: info?.icon,
                priceVp: b.TotalDiscountedCost?[vpId] ?? 0,
                remainingSeconds: b.DurationRemainingInSeconds ?? 0,
                items: items
            )
        }

        let bonus: [BonusOffer] = (raw.BonusStore?.BonusStoreOffers ?? []).map { b in
            let itemId = (b.Offer?.Rewards?.first?.ItemID ?? b.Offer?.OfferID ?? "").lowercased()
            let skin = catalogs.skinLevels[itemId]
            return BonusOffer(
                offerId: b.Offer?.OfferID ?? itemId,
                displayName: skin?.name ?? itemId,
                displayIcon: skin?.icon,
                costVp: b.Offer?.Cost?[vpId] ?? 0,
                discountPercent: b.DiscountPercent ?? 0,
                discountCostVp: b.DiscountCosts?[vpId] ?? 0,
                weapon: catalogs.levelWeapon[itemId]
            )
        }

        let accessories: [AccessoryOffer] = (raw.AccessoryStore?.AccessoryStoreOffers ?? []).map { offer in
            let itemId = (offer.Rewards?.first?.ItemID ?? offer.OfferID).lowercased()
            let resolved = catalogs.resolve(itemId)
            return AccessoryOffer(
                offerId: offer.OfferID,
                displayName: resolved?.name ?? itemId,
                displayIcon: resolved?.icon,
                costKc: offer.Cost?[kcId] ?? 0,
                kind: resolved?.kind ?? "Aksesori"
            )
        }

        return StorefrontResult(
            mode: mode,
            remainingSeconds: raw.SkinsPanelLayout?.SingleItemOffersRemainingDurationInSeconds ?? 0,
            dailyOffers: daily,
            featuredBundle: bundle,
            bonusStore: bonus,
            accessoryStore: accessories,
            accessoryRemainingSeconds: raw.AccessoryStore?.RemainingDurationInSeconds ?? 0,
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
        let raw = try JSONDecoder().decode(WalletResponse.self, from: data)
        let b = raw.Balances ?? [:]
        return Wallet(vp: b[vpId] ?? 0, rp: b[rpId] ?? 0, kc: b[kcId] ?? 0)
    }

    static func fetchProfile(session: Session) async -> PlayerProfile {
        var profile = PlayerProfile()
        guard let catalogs = try? await CatalogCache.shared.get() else { return profile }
        let headers = riotHeaders(session, clientVersion: catalogs.clientVersion)

        if let data = try? await request(
            "\(pdBase(session.region))/personalization/v2/players/\(session.puuid)/playerloadout",
            headers: headers
        ), let loadout = try? JSONDecoder().decode(LoadoutResponse.self, from: data),
           let cardId = loadout.Identity?.PlayerCardID?.lowercased(),
           let card = catalogs.cards[cardId] {
            profile.cardSmallArt = card.smallArt
            profile.cardWideArt = card.wideArt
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
        let raw = try JSONDecoder().decode(EntitlementsListResponse.self, from: data)
        return Set((raw.Entitlements ?? []).compactMap { $0.ItemID?.lowercased() })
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

        let decoder = JSONDecoder()

        // Skin levels (wajib)
        let levels = try decoder.decode(VA<[VASkinLevel]>.self, from: try await skinLevelsData)
        for item in levels.data {
            let id = item.uuid.lowercased()
            catalogs.skinLevels[id] = SkinInfo(name: item.displayName, icon: item.displayIcon)
            catalogs.skinLevelOrder.append(id)
        }

        // Content tiers (label + warna badge katalog)
        var tierByUuid: [String: (label: String, color: String)] = [:]
        if let data = await tiersData,
           let tiers = try? decoder.decode(VA<[VAContentTier]>.self, from: data) {
            for t in tiers.data {
                let color = String((t.highlightColor ?? "60a5fa").prefix(6))
                tierByUuid[t.uuid.lowercased()] = (t.devName ?? t.displayName ?? "Select", color)
            }
        }

        // Weapons → peta level→senjata + katalog pencarian
        if let data = await weaponsData,
           let weapons = try? decoder.decode(VA<[VAWeapon]>.self, from: data) {
            for weapon in weapons.data {
                for skin in weapon.skins ?? [] {
                    let levelIds = (skin.levels ?? []).map { $0.uuid.lowercased() }
                    for lid in levelIds { catalogs.levelWeapon[lid] = weapon.displayName }
                    if let icon = skin.displayIcon {
                        let tier = skin.contentTierUuid.flatMap { tierByUuid[$0.lowercased()] }
                        catalogs.catalog.append(CatalogItem(
                            uuid: skin.uuid,
                            displayName: skin.displayName,
                            displayIcon: icon,
                            weapon: weapon.displayName,
                            tierLabel: tier?.label,
                            tierColorHex: tier?.color,
                            levelIds: levelIds
                        ))
                    }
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
                catalogs.sprays[s.uuid.lowercased()] = SkinInfo(name: s.displayName, icon: s.fullTransparentIcon ?? s.displayIcon)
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
                catalogs.buddies[b.uuid.lowercased()] = SkinInfo(name: b.displayName, icon: b.displayIcon)
            }
        }

        if let data = await titlesData,
           let titles = try? decoder.decode(VA<[VATitle]>.self, from: data) {
            for t in titles.data {
                if let name = t.displayName {
                    catalogs.titles[t.uuid.lowercased()] = name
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

// MARK: - Respons Riot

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

private struct WalletResponse: Decodable {
    let Balances: [String: Int]?
}

private struct LoadoutResponse: Decodable {
    struct Identity: Decodable { let PlayerCardID: String? }
    let Identity: Identity?
}

private struct MMRResponse: Decodable {
    struct Update: Decodable {
        let TierAfterUpdate: Int?
        let RankedRatingAfterUpdate: Int?
    }
    let LatestCompetitiveUpdate: Update?
}

private struct EntitlementsListResponse: Decodable {
    struct Entry: Decodable { let ItemID: String? }
    let Entitlements: [Entry]?
}

private struct RiotStorefront: Decodable {
    struct SkinsPanel: Decodable {
        let SingleItemStoreOffers: [RiotOffer]?
        let SingleItemOffersRemainingDurationInSeconds: Int?
    }
    struct FeaturedBundleRaw: Decodable {
        let Bundle: RiotBundle?
    }
    struct BonusStoreRaw: Decodable {
        let BonusStoreOffers: [RiotBonusOffer]?
    }
    struct AccessoryStoreRaw: Decodable {
        let AccessoryStoreOffers: [RiotOffer]?
        let RemainingDurationInSeconds: Int?
    }
    let SkinsPanelLayout: SkinsPanel?
    let FeaturedBundle: FeaturedBundleRaw?
    let BonusStore: BonusStoreRaw?
    let AccessoryStore: AccessoryStoreRaw?
}

private struct RiotOffer: Decodable {
    let OfferID: String
    let Cost: [String: Int]?
    let Rewards: [RiotReward]?
}

private struct RiotReward: Decodable {
    let ItemTypeID: String?
    let ItemID: String?
    let Quantity: Int?
}

private struct RiotBundle: Decodable {
    let ID: String?
    let DataAssetID: String?
    let Items: [RiotBundleItem]?
    let TotalDiscountedCost: [String: Int]?
    let DurationRemainingInSeconds: Int?
}

private struct RiotBundleItem: Decodable {
    let Item: RiotReward?
    let DiscountedPrice: Int?
    let BasePrice: Int?
}

private struct RiotBonusOffer: Decodable {
    let Offer: RiotOffer?
    let DiscountPercent: Int?
    let DiscountCosts: [String: Int]?
}

// MARK: - Respons valorant-api.com

private struct VA<T: Decodable>: Decodable {
    let data: T
}

private struct VASkinLevel: Decodable {
    let uuid: String
    let displayName: String
    let displayIcon: String?
}

private struct VAWeapon: Decodable {
    let displayName: String
    let skins: [VAWeaponSkin]?
}

private struct VAWeaponSkin: Decodable {
    let uuid: String
    let displayName: String
    let displayIcon: String?
    let contentTierUuid: String?
    let levels: [VASkinLevelRef]?
}

private struct VASkinLevelRef: Decodable {
    let uuid: String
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
}

private struct VATitle: Decodable {
    let uuid: String
    let displayName: String?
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
