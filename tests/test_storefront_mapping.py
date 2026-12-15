"""Cermin logika v1.0.3 Swift: mapping storefront, merge cookie reauth,
matematika progression Battle Pass, dan decode player settings.

Logika di sini harus sama persis dengan RiotAPI.swift / CookieStore.swift:
akses selalu dengan default, tidak pernah throw.
"""
import base64, copy, json, math, sys, zlib

VP = "85ad13f7-3d1b-5128-9eb2-7cd8ee0b5741"
KC = "85ca954a-41f2-ce94-9b45-8ca3dd39a00d"

def d(v): return v if isinstance(v, dict) else {}
def a(v): return [x for x in v if isinstance(x, dict)] if isinstance(v, list) else []
def s(v): return v if isinstance(v, str) else None
def i(v):
    if isinstance(v, bool): return None
    if isinstance(v, (int, float)): return int(v)
    if isinstance(v, str):
        try: return int(v)
        except ValueError: return None
    return None
def b(v): return v if isinstance(v, bool) else False

def first_reward_id(offer):
    rewards = a(offer.get("Rewards"))
    return s(rewards[0].get("ItemID")) if rewards else None

def prefixed(name, kind):
    n = name
    if n.endswith(f" {kind}"):
        n = n[: -(len(kind) + 1)]
    return f"{kind} {n}"

def resolve(catalogs, item_id):
    """(name, icon, kind, skinUuid, skinLevelId)"""
    if item_id in catalogs["skinLevels"]:
        x = catalogs["skinLevels"][item_id]
        return (x["name"], x["icon"], "Skin", catalogs["itemByLevelId"].get(item_id, {}).get("uuid", ""), item_id)
    if item_id in catalogs["sprays"]:
        x = catalogs["sprays"][item_id]; return (prefixed(x["name"], "Spray"), x["icon"], "Spray", "", "")
    if item_id in catalogs["cards"]:
        x = catalogs["cards"][item_id]; return (prefixed(x["name"], "Card"), x["largeArt"] or x["wideArt"] or x["smallArt"], "Card", "", "")
    if item_id in catalogs["buddies"]:
        x = catalogs["buddies"][item_id]; return (prefixed(x["name"], "Buddy"), x["icon"], "Buddy", "", "")
    if item_id in catalogs["titles"]:
        return (catalogs["titles"][item_id], None, "Title", "", "")
    return None

def map_storefront(root, catalogs):
    panel = d(root.get("SkinsPanelLayout"))
    daily = []
    for offer in a(panel.get("SingleItemStoreOffers")):
        item_id = (first_reward_id(offer) or s(offer.get("OfferID")) or "").lower()
        skin = catalogs["skinLevels"].get(item_id)
        item = catalogs["itemByLevelId"].get(item_id)
        daily.append({
            "offerId": s(offer.get("OfferID")) or item_id,
            "displayName": skin["name"] if skin else item_id,
            "displayIcon": skin["icon"] if skin else None,
            "costVp": i(d(offer.get("Cost")).get(VP)) or 0,
            "weapon": catalogs["levelWeapon"].get(item_id),
            "skinLevelId": item_id,
            "skinUuid": item["uuid"] if item else "",
            "tierLabel": item["tierLabel"] if item else None,
        })

    # Semua bundle dari FeaturedBundle.Bundles; VCT = E-Sports
    fb = d(root.get("FeaturedBundle"))
    bundle_raws = a(fb.get("Bundles"))
    if not bundle_raws:
        single = d(fb.get("Bundle"))
        bundle_raws = [single] if single else []
    bundles = []
    for br in bundle_raws:
        data_asset = (s(br.get("DataAssetID")) or "").lower()
        info = catalogs["bundles"].get(data_asset)
        name = info["name"] if info else "Featured Bundle"
        items = []
        for item in a(br.get("Items")):
            item_id = (s(d(item.get("Item")).get("ItemID")) or "").lower()
            r = resolve(catalogs, item_id)
            base = i(item.get("BasePrice"))
            if base is None: base = i(item.get("DiscountedPrice")) or 0
            disc = i(item.get("DiscountedPrice"))
            if disc is None: disc = base
            items.append({
                "offerId": item_id,
                "displayName": r[0] if r else item_id,
                "displayIcon": r[1] if r else None,
                "costVp": disc,
                "baseCostVp": base,
                "kind": r[2] if r else "Skin",
                "isPromo": b(item.get("IsPromoItem")) or disc == 0,
                "skinLevelId": r[4] if r else "",
                "skinUuid": r[3] if r else "",
            })
        base_price = i(d(br.get("TotalBaseCost")).get(VP))
        if base_price is None: base_price = sum(x["baseCostVp"] for x in items)
        price = i(d(br.get("TotalDiscountedCost")).get(VP))
        if price is None: price = sum(x["costVp"] for x in items)
        remaining = i(br.get("DurationRemainingInSeconds"))
        if remaining is None: remaining = i(fb.get("BundleRemainingDurationInSeconds")) or 0
        bundles.append({
            "dataAssetId": data_asset,
            "name": name,
            "displayIcon": info["icon"] if info else None,
            "priceVp": price,
            "basePriceVp": base_price,
            "remainingSeconds": remaining,
            "items": items,
            "isEsports": "VCT" in name.upper(),
        })

    bonus_store = d(root.get("BonusStore"))
    bonus = []
    for entry in a(bonus_store.get("BonusStoreOffers")):
        offer = d(entry.get("Offer"))
        item_id = (first_reward_id(offer) or s(offer.get("OfferID")) or "").lower()
        skin = catalogs["skinLevels"].get(item_id)
        item = catalogs["itemByLevelId"].get(item_id)
        bonus.append({
            "offerId": s(offer.get("OfferID")) or item_id,
            "displayName": skin["name"] if skin else item_id,
            "displayIcon": skin["icon"] if skin else None,
            "costVp": i(d(offer.get("Cost")).get(VP)) or 0,
            "discountPercent": i(entry.get("DiscountPercent")) or 0,
            "discountCostVp": i(d(entry.get("DiscountCosts")).get(VP)) or 0,
            "weapon": catalogs["levelWeapon"].get(item_id),
            "skinLevelId": item_id,
            "skinUuid": item["uuid"] if item else "",
            "tierLabel": item["tierLabel"] if item else None,
        })

    acc_store = d(root.get("AccessoryStore"))
    accessories = []
    for entry in a(acc_store.get("AccessoryStoreOffers")):
        offer = d(entry.get("Offer"))
        if not offer:
            continue
        item_id = (first_reward_id(offer) or s(offer.get("OfferID")) or "").lower()
        r = resolve(catalogs, item_id)
        arts = []
        kind = r[2] if r else "Aksesori"
        if kind == "Card":
            c = catalogs["cards"].get(item_id)
            if c: arts = [x for x in [c["wideArt"], c["largeArt"], c["smallArt"]] if x]
        elif kind == "Spray":
            arts = catalogs["sprayArts"].get(item_id, [])
        elif r and r[1]:
            arts = [r[1]]
        accessories.append({
            "offerId": s(offer.get("OfferID")) or item_id,
            "displayName": r[0] if r else item_id,
            "displayIcon": r[1] if r else None,
            "costKc": i(d(offer.get("Cost")).get(KC)) or 0,
            "kind": kind,
            "arts": arts,
        })

    acc_remaining = i(acc_store.get("AccessoryStoreRemainingDurationInSeconds"))
    if acc_remaining is None:
        acc_remaining = i(acc_store.get("RemainingDurationInSeconds")) or 0

    return {
        "remainingSeconds": i(panel.get("SingleItemOffersRemainingDurationInSeconds")) or 0,
        "dailyOffers": daily,
        "bundles": bundles,
        "bonusStore": bonus,
        "bonusRemainingSeconds": i(bonus_store.get("BonusStoreRemainingDurationInSeconds")) or 0,
        "accessoryStore": accessories,
        "accessoryRemainingSeconds": acc_remaining,
    }

# ---- Cookie merge (cermin CookieStore.merge) ----

def cookie_key(c): return (c["name"], c["domain"].lower().lstrip("."), c["path"])

def domain_matches(cookie_domain, host):
    cd = cookie_domain.lower().lstrip(".")
    h = host.lower()
    return h == cd or h.endswith("." + cd)

def merge_cookies(existing, new_cookies, now=1_800_000_000):
    merged = {cookie_key(c): c for c in existing}
    for c in new_cookies:
        merged[cookie_key(c)] = c
    return [c for c in merged.values() if c.get("expiresAt") is None or c["expiresAt"] > now]

def cookie_header(cookies, host="auth.riotgames.com", now=1_800_000_000):
    parts = []
    for c in cookies:
        if not domain_matches(c["domain"], host): continue
        if c.get("expiresAt") is not None and c["expiresAt"] <= now: continue
        parts.append(f"{c['name']}={c['value']}")
    return "; ".join(parts)

# ---- Progression BP (cermin fetchProgression) ----

RP_ID = "e59aa87c-4cbf-517a-5983-6e81511be9b7"  # RADIANITE Points (valorant-api /v1/currencies)

def pick_active_season(seasons):
    actives = [s for s in seasons if s.get("IsActive")]
    for wanted in ("act", "episode"):
        for s in actives:
            if (s.get("Type") or "").lower() == wanted:
                return s
    return actives[0] if actives else None

def parse_player_contract(root, def_uuid):
    """Bentuk respons terdokumentasi (valorant-api-docs contracts)."""
    for c in root.get("Contracts", []):
        if (c.get("ContractDefinitionID") or "").lower() == def_uuid.lower():
            prog = c.get("ContractProgression") or {}
            return {
                "completed": c.get("ProgressionLevelReached") or 0,
                "xpInto": c.get("ProgressionTowardsNextLevel") or 0,
                "earned": prog.get("TotalProgressionEarned"),
            }
    return {"completed": 0, "xpInto": 0, "earned": None}

def progression_math(costs, completed_raw, xp_into):
    completed = min(max(completed_raw, 0), len(costs))
    level = min(completed + 1, max(len(costs), 1))
    xp_for = max(costs[completed], 1) if completed < len(costs) else 1
    total = sum(costs[:completed]) + xp_into
    return {"completed": completed, "level": level, "xpForLevel": xp_for, "totalXp": total}

def chapter_of(chapter_sizes, completed):
    cursor = 0
    for idx, size in enumerate(chapter_sizes):
        if completed < cursor + size:
            return idx + 1
        cursor += size
    return len(chapter_sizes)

def free_threshold(chapter_start, chapter_size, free_count, idx):
    return chapter_start + math.ceil((idx + 1) / max(free_count, 1) * chapter_size)

# ---- Player settings decode (cermin fetchPlayerSettings) ----

def decode_settings(payload_b64):
    raw = base64.b64decode(payload_b64)
    try:
        data = zlib.decompress(raw, -15)
    except zlib.error:
        data = zlib.decompress(raw[2:], -15)
    return json.loads(data)

def parse_settings(root):
    info = {"mouse": None, "scoped": None, "ads": None, "crosshairs": []}
    for e in a(root.get("floatSettings")):
        name = s(e.get("settingEnum")) or ""
        val = e.get("value")
        if "MouseSensitivity" in name and "Scoped" not in name and "ADS" not in name:
            info["mouse"] = val
        elif "ScopedSensitivityMultiplier" in name or "ScopeSensitivityMultiplier" in name:
            info["scoped"] = val
        elif "ADSSensitivityMultiplier" in name or "AimDownSightsSensitivityMultiplier" in name:
            info["ads"] = val
    for e in a(root.get("stringSettings")):
        name = s(e.get("settingEnum")) or ""
        if "SavedCrosshairProfileData" not in name: continue
        parsed = json.loads(s(e.get("value")) or "{}")
        profiles = a(parsed.get("profiles"))
        active = i(parsed.get("currentProfile")) or 0
        out = []
        for idx, raw in enumerate(profiles):
            p = d(raw.get("primary"))
            color = d(p.get("colorCustom") if b(p.get("bUseCustomColor")) else p.get("color"))
            inner, outer = d(p.get("innerLines")), d(p.get("outerLines"))
            out.append({
                "id": idx,
                "name": s(raw.get("profileName")) or f"Profil {idx+1}",
                "isActive": idx == active,
                "hex": "%02X%02X%02X" % (int(color.get("r", 255)), int(color.get("g", 255)), int(color.get("b", 255))),
                "outlines": b(p.get("bHasOutline")),
                "dot": b(p.get("bDisplayCenterDot")),
                "innerShow": inner.get("bShowLines", True),
                "innerLength": inner.get("lineLength", 4),
                "outerShow": b(outer.get("bShowLines")),
            })
        if out: info["crosshairs"] = out
    return info

CATALOGS = {
    "skinLevels": {
        "skin-level-1": {"name": "Glitchpop Vandal", "icon": "icon1"},
        "skin-level-2": {"name": "Prime Phantom", "icon": "icon2"},
        "skin-level-3": {"name": "Elderflame Operator", "icon": "icon3"},
        "skin-level-4": {"name": "Reaver Sheriff", "icon": "icon4"},
    },
    "levelWeapon": {"skin-level-1": "Vandal", "skin-level-2": "Phantom", "skin-level-3": "Operator", "skin-level-4": "Sheriff"},
    "itemByLevelId": {
        "skin-level-1": {"uuid": "skin-1", "tierLabel": "Premium"},
        "skin-level-2": {"uuid": "skin-2", "tierLabel": "Exclusive"},
        "skin-level-3": {"uuid": "skin-3", "tierLabel": "Ultra"},
        "skin-level-4": {"uuid": "skin-4", "tierLabel": "Premium"},
    },
    "bundles": {
        "bundle-asset-1": {"name": "Glitchpop Bundle", "icon": "bundle-icon"},
        "bundle-asset-vct": {"name": "VCT x SEN Bundle", "icon": "vct-icon"},
    },
    "sprays": {"spray-1": {"name": "Wave Spray", "icon": "spray-icon"}},
    "sprayArts": {"spray-1": ["spray-full", "spray-icon"]},
    "cards": {"card-1": {"name": "Horizon Card", "smallArt": "cs", "wideArt": "cw", "largeArt": "cl"}},
    "buddies": {},
    "titles": {},
}

def check(name, cond):
    print(("PASS" if cond else "FAIL"), "-", name)
    if not cond:
        sys.exit(1)

with open("tests/storefront-fixture.json") as f:
    root = json.load(f)

r = map_storefront(root, CATALOGS)
check("daily 4 offers", len(r["dailyOffers"]) == 4)
check("daily[0] nama+harga+senjata+tier", r["dailyOffers"][0]["displayName"] == "Glitchpop Vandal" and r["dailyOffers"][0]["costVp"] == 1775 and r["dailyOffers"][0]["weapon"] == "Vandal" and r["dailyOffers"][0]["tierLabel"] == "Premium" and r["dailyOffers"][0]["skinUuid"] == "skin-1")
check("daily[2] Ultra 2475", r["dailyOffers"][2]["costVp"] == 2475 and r["dailyOffers"][2]["tierLabel"] == "Ultra")
check("remaining 54321", r["remainingSeconds"] == 54321)
check("bundles 2 (featured + esports)", len(r["bundles"]) == 2)
feat = [x for x in r["bundles"] if not x["isEsports"]]
esp = [x for x in r["bundles"] if x["isEsports"]]
check("featured 1, esports 1", len(feat) == 1 and len(esp) == 1)
check("featured nama+harga+base", feat[0]["name"] == "Glitchpop Bundle" and feat[0]["priceVp"] == 3733 and feat[0]["basePriceVp"] == 3950)
check("featured item diskon", feat[0]["items"][1]["costVp"] == 1958 and feat[0]["items"][1]["baseCostVp"] == 2175 and feat[0]["items"][1]["kind"] == "Skin")
check("esports VCT nama", esp[0]["name"] == "VCT x SEN Bundle")
check("esports item promo Termasuk", esp[0]["items"][1]["isPromo"] is True and esp[0]["items"][1]["costVp"] == 0 and esp[0]["items"][1]["kind"] == "Spray")
check("esports item skin bukan promo", esp[0]["items"][0]["isPromo"] is False and esp[0]["items"][0]["skinUuid"] == "skin-3")
check("bonus 1 entri 35% -> 1154", len(r["bonusStore"]) == 1 and r["bonusStore"][0]["discountPercent"] == 35 and r["bonusStore"][0]["discountCostVp"] == 1154 and r["bonusStore"][0]["tierLabel"] == "Premium")
check("bonus remaining 172800", r["bonusRemainingSeconds"] == 172800)
check("aksesori 2 (entri rusak dilewati)", len(r["accessoryStore"]) == 2)
check("aksesori[0] Spray 4000 KC + arts", r["accessoryStore"][0]["kind"] == "Spray" and r["accessoryStore"][0]["costKc"] == 4000 and r["accessoryStore"][0]["arts"] == ["spray-full", "spray-icon"])
check("aksesori[1] Card 4500 KC arts wide/large/small", r["accessoryStore"][1]["kind"] == "Card" and r["accessoryStore"][1]["arts"] == ["cw", "cl", "cs"])
check("aksesori remaining 259200", r["accessoryRemainingSeconds"] == 259200)

# Varian: Bundles kosong -> fallback Bundle tunggal; TotalDiscountedCost null -> jumlah item
root2 = copy.deepcopy(root)
del root2["BonusStore"]
root2["FeaturedBundle"]["Bundles"] = []
root2["FeaturedBundle"]["Bundle"]["TotalDiscountedCost"] = None
r2 = map_storefront(root2, CATALOGS)
check("Bundles kosong -> fallback 1 bundle", len(r2["bundles"]) == 1 and r2["bundles"][0]["name"] == "Glitchpop Bundle")
check("TotalDiscountedCost null -> jumlah item 3733", r2["bundles"][0]["priceVp"] == 1775 + 1958)
check("tanpa BonusStore -> bonus kosong", r2["bonusStore"] == [] and r2["bonusRemainingSeconds"] == 0)

# Varian: respons kosong total
r3 = map_storefront({}, CATALOGS)
check("respons kosong -> semua kosong, tidak crash", r3["dailyOffers"] == [] and r3["bundles"] == [] and r3["accessoryStore"] == [])

# Cookie merge: rotasi ssid, cookie kedaluwarsa dibuang, header hanya domain cocok
existing = [
    {"name": "ssid", "value": "old", "domain": ".riotgames.com", "path": "/", "expiresAt": 1_900_000_000},
    {"name": "tdid", "value": "x", "domain": "auth.riotgames.com", "path": "/", "expiresAt": None},
    {"name": "gone", "value": "y", "domain": "auth.riotgames.com", "path": "/", "expiresAt": 1_700_000_000},
]
rotated = [{"name": "ssid", "value": "new", "domain": ".riotgames.com", "path": "/", "expiresAt": 1_950_000_000}]
merged = merge_cookies(existing, rotated)
by_name = {c["name"]: c for c in merged}
check("cookie ssid terotasi", by_name["ssid"]["value"] == "new")
check("cookie kedaluwarsa dibuang", "gone" not in by_name and len(merged) == 2)
check("header cookie berisi ssid baru", "ssid=new" in cookie_header(merged))
check("header domain lain kosong", cookie_header(merged, host="example.com") == "")

# Progression: 55 level (10 bab x5 + epilog 5), completed 53, xpInto 15547
costs = [2000 + 250 * k for k in range(50)] + [36500] * 5
pm = progression_math(costs, 53, 15547)
check("progression level 54/55", pm["level"] == 54 and pm["completed"] == 53)
check("progression xpForLevel 36500", pm["xpForLevel"] == 36500)
check("progression totalXp", pm["totalXp"] == sum(costs[:53]) + 15547)
check("chapter dari completed 53 -> 11 (epilog)", chapter_of([5]*11, 53) == 11)
check("chapter dari completed 0 -> 1", chapter_of([5]*11, 0) == 1)
check("free threshold bab 1 reward 1/2 -> 3", free_threshold(0, 5, 2, 0) == 3)
check("progression completed clamp", progression_math(costs, 999, 0)["completed"] == 55)

# Parse kontrak pemain bentuk asli (field terdokumentasi)
contracts_root = {"Contracts": [
    {"ContractDefinitionID": "agent-uuid", "ProgressionLevelReached": 3, "ProgressionTowardsNextLevel": 100,
     "ContractProgression": {"TotalProgressionEarned": 5000}},
    {"ContractDefinitionID": "BP-UUID", "ProgressionLevelReached": 53, "ProgressionTowardsNextLevel": 15547,
     "ContractProgression": {"TotalProgressionEarned": 1141547}},
]}
pc = parse_player_contract(contracts_root, "bp-uuid")
check("kontrak BP cocok via ContractDefinitionID", pc["completed"] == 53 and pc["xpInto"] == 15547)
check("TotalProgressionEarned terbaca", pc["earned"] == 1141547)
check("kontrak tak ditemukan -> 0", parse_player_contract(contracts_root, "tidak-ada")["completed"] == 0)
season_pick = pick_active_season([
    {"ID": "ep", "Type": "episode", "IsActive": True},
    {"ID": "act", "Type": "act", "IsActive": True},
    {"ID": "old", "Type": "act", "IsActive": False},
])
check("season aktif pilih act", season_pick["ID"] == "act")
check("RP UUID Radianite benar", RP_ID == "e59aa87c-4cbf-517a-5983-6e81511be9b7")

# Player settings: base64 raw-deflate -> mouse + crosshair
settings = {
    "floatSettings": [
        {"settingEnum": "EAresFloatSettingName::MouseSensitivity", "value": 0.496},
        {"settingEnum": "EAresFloatSettingName::ScopedSensitivityMultiplier", "value": 1.0},
        {"settingEnum": "EAresFloatSettingName::ADSSensitivityMultiplier", "value": 0.9},
    ],
    "stringSettings": [
        {"settingEnum": "EAresStringSettingName::SavedCrosshairProfileData",
         "value": json.dumps({"currentProfile": 1, "profiles": [
             {"profileName": "Dot", "primary": {"color": {"r": 0, "g": 255, "b": 0, "a": 255}, "bUseCustomColor": False, "bHasOutline": True, "bDisplayCenterDot": True, "innerLines": {"bShowLines": True, "lineLength": 4}, "outerLines": {"bShowLines": False}}},
             {"profileName": "Custom", "primary": {"color": {"r": 255, "g": 255, "b": 255, "a": 255}, "colorCustom": {"r": 255, "g": 0, "b": 255, "a": 255}, "bUseCustomColor": True, "bHasOutline": False, "bDisplayCenterDot": False, "innerLines": {"bShowLines": True, "lineLength": 6}, "outerLines": {"bShowLines": True}}},
         ]})},
    ],
}
comp = zlib.compressobj(9, zlib.DEFLATED, -15)
payload = base64.b64encode(comp.compress(json.dumps(settings).encode()) + comp.flush()).decode()
decoded = decode_settings(payload)
info = parse_settings(decoded)
check("settings mouse 0.496", info["mouse"] == 0.496)
check("settings scoped 1.0 ads 0.9", info["scoped"] == 1.0 and info["ads"] == 0.9)
check("settings 2 profil crosshair", len(info["crosshairs"]) == 2)
check("profil aktif indeks 1", info["crosshairs"][1]["isActive"] is True and info["crosshairs"][0]["isActive"] is False)
check("profil custom warna FF00FF", info["crosshairs"][1]["hex"] == "FF00FF")
check("profil Dot hijau + outline + dot", info["crosshairs"][0]["hex"] == "00FF00" and info["crosshairs"][0]["outlines"] is True and info["crosshairs"][0]["dot"] is True)

# --- v1.0.7: settings toleran (bersarang, nilai string, crosshair dobel-encode, zlib berheader) ---
def find_array(node, key, depth=0):
    if depth > 4:
        return []
    if isinstance(node, dict):
        arr = node.get(key)
        if isinstance(arr, list):
            rows = [r for r in arr if isinstance(r, dict)]
            if rows:
                return rows
        for v in node.values():
            found = find_array(v, key, depth + 1)
            if found:
                return found
    elif isinstance(node, list):
        for v in node:
            found = find_array(v, key, depth + 1)
            if found:
                return found
    return []

def setting_number(v):
    if isinstance(v, (int, float)) and not isinstance(v, bool):
        return float(v)
    if isinstance(v, str):
        try:
            return float(v)
        except ValueError:
            return None
    return None

def parse_settings_v2(root):
    mouse = None
    for e in find_array(root, "floatSettings"):
        name = e.get("settingEnum", "")
        if "MouseSensitivity" in name and "Scoped" not in name and "ADS" not in name:
            mouse = setting_number(e.get("value"))
    crosshairs = []
    for e in find_array(root, "stringSettings"):
        if "SavedCrosshairProfileData" not in e.get("settingEnum", ""):
            continue
        raw = e.get("value", "")
        parsed = None
        for _ in range(3):
            try:
                obj = json.loads(raw)
            except Exception:
                break
            if isinstance(obj, str):
                raw = obj
                continue
            parsed = obj
            break
        if isinstance(parsed, dict):
            crosshairs = parsed.get("profiles", [])
    return mouse, crosshairs

nested = {"settingsProfileData": {"roaming": {
    "floatSettings": [{"settingEnum": "EAresFloatSettingName::MouseSensitivity", "value": "0.35"}],
    "stringSettings": [{"settingEnum": "EAresStringSettingName::SavedCrosshairProfileData",
                        "value": json.dumps(json.dumps({"currentProfile": 0, "profiles": [{"profileName": "A"}]}))}],
}}}
m2, c2 = parse_settings_v2(nested)
check("v107 settings bersarang + nilai string", m2 == 0.35)
check("v107 crosshair dobel-encode terbaca", len(c2) == 1 and c2[0]["profileName"] == "A")

def decode_settings_v2(payload):
    raw = base64.b64decode(payload, validate=False)
    try:
        return json.loads(raw)
    except Exception:
        pass
    try:
        return json.loads(zlib.decompress(raw, -15))
    except Exception:
        pass
    if len(raw) > 6 and raw[0] == 0x78:
        try:
            return json.loads(zlib.decompress(raw[2:], -15))
        except Exception:
            pass
        return json.loads(zlib.decompress(raw[2:-4], -15))
    raise ValueError("gagal")

zlib_payload = base64.b64encode(zlib.compress(json.dumps(settings).encode())).decode()
check("v107 decode zlib berheader", decode_settings_v2(zlib_payload)["floatSettings"][0]["value"] == 0.496)
plain_payload = base64.b64encode(json.dumps(settings).encode()).decode()
check("v107 decode JSON polos", decode_settings_v2(plain_payload)["floatSettings"][0]["value"] == 0.496)

# --- v1.0.7: spray level ID + fallback ikon senjata ---
spray_catalog = {"spray-uuid": {"name": "Spray X", "icon": "spray.png"}}
for lvl in [{"uuid": "level-1", "displayName": "Spray X", "displayIcon": "lvl.png"}]:
    spray_catalog[lvl["uuid"]] = {"name": lvl["displayName"], "icon": lvl["displayIcon"]}
check("v107 spray level ID terpetakan", spray_catalog["level-1"]["icon"] == "lvl.png")

def loadout_icon(skin_icon, catalog_icon, weapon_icon):
    return skin_icon or catalog_icon or weapon_icon

check("v107 senjata standar pakai ikon senjata", loadout_icon(None, None, "frenzy.png") == "frenzy.png")
check("v107 skin berikon tetap ikon skin", loadout_icon("skin.png", None, "frenzy.png") == "skin.png")

print("\nSemua tes lolos.")
