"""Cermin logika mapping storefront Swift (JSONSerialization toleran).

Logika di sini harus sama persis dengan mapStorefront di RiotAPI.swift:
akses dict/array/string/int selalu dengan default, tidak pernah throw.
"""
import json, copy, sys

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

def first_reward_id(offer):
    rewards = a(offer.get("Rewards"))
    if rewards:
        return s(rewards[0].get("ItemID"))
    return None

def map_storefront(root, catalogs):
    # Harian
    panel = d(root.get("SkinsPanelLayout"))
    daily = []
    for offer in a(panel.get("SingleItemStoreOffers")):
        item_id = (first_reward_id(offer) or s(offer.get("OfferID")) or "").lower()
        skin = catalogs["skinLevels"].get(item_id)
        daily.append({
            "offerId": s(offer.get("OfferID")) or item_id,
            "displayName": skin["name"] if skin else item_id,
            "displayIcon": skin["icon"] if skin else None,
            "costVp": i(d(offer.get("Cost")).get(VP)) or 0,
            "weapon": catalogs["levelWeapon"].get(item_id),
        })

    # Bundle
    bundle = None
    fb = d(root.get("FeaturedBundle"))
    b = d(fb.get("Bundle"))
    if not b:
        bundles = a(fb.get("Bundles"))
        b = bundles[0] if bundles else {}
    if b:
        info = catalogs["bundles"].get((s(b.get("DataAssetID")) or "").lower())
        items = []
        for item in a(b.get("Items")):
            item_id = (s(d(item.get("Item")).get("ItemID")) or "").lower()
            resolved = resolve(catalogs, item_id)
            base = i(item.get("BasePrice")) or i(item.get("DiscountedPrice")) or 0
            disc = i(item.get("DiscountedPrice")) or base
            items.append({
                "offerId": item_id,
                "displayName": resolved[0] if resolved else item_id,
                "displayIcon": resolved[1] if resolved else None,
                "costVp": disc,
                "baseCostVp": base,
            })
        price = i(d(b.get("TotalDiscountedCost")).get(VP))
        if price is None:
            price = i(d(b.get("TotalBaseCost")).get(VP)) or sum(x["costVp"] for x in items)
        remaining = i(b.get("DurationRemainingInSeconds"))
        if remaining is None:
            remaining = i(fb.get("BundleRemainingDurationInSeconds")) or 0
        bundle = {
            "name": info["name"] if info else "Featured Bundle",
            "displayIcon": info["icon"] if info else None,
            "priceVp": price,
            "remainingSeconds": remaining,
            "items": items,
        }

    # Night Market
    bonus_store = d(root.get("BonusStore"))
    bonus = []
    for entry in a(bonus_store.get("BonusStoreOffers")):
        offer = d(entry.get("Offer"))
        item_id = (first_reward_id(offer) or s(offer.get("OfferID")) or "").lower()
        skin = catalogs["skinLevels"].get(item_id)
        bonus.append({
            "offerId": s(offer.get("OfferID")) or item_id,
            "displayName": skin["name"] if skin else item_id,
            "displayIcon": skin["icon"] if skin else None,
            "costVp": i(d(offer.get("Cost")).get(VP)) or 0,
            "discountPercent": i(entry.get("DiscountPercent")) or 0,
            "discountCostVp": i(d(entry.get("DiscountCosts")).get(VP)) or 0,
            "weapon": catalogs["levelWeapon"].get(item_id),
        })

    # Aksesori: Offer bersarang, TIDAK ada OfferID di level atas
    acc_store = d(root.get("AccessoryStore"))
    accessories = []
    for entry in a(acc_store.get("AccessoryStoreOffers")):
        offer = d(entry.get("Offer"))
        if not offer:
            continue  # entri rusak dilewati, bukan crash
        item_id = (first_reward_id(offer) or s(offer.get("OfferID")) or "").lower()
        resolved = resolve(catalogs, item_id)
        accessories.append({
            "offerId": s(offer.get("OfferID")) or item_id,
            "displayName": resolved[0] if resolved else item_id,
            "displayIcon": resolved[1] if resolved else None,
            "costKc": i(d(offer.get("Cost")).get(KC)) or 0,
            "kind": resolved[2] if resolved else "Aksesori",
        })

    acc_remaining = i(acc_store.get("AccessoryStoreRemainingDurationInSeconds"))
    if acc_remaining is None:
        acc_remaining = i(acc_store.get("RemainingDurationInSeconds")) or 0

    return {
        "remainingSeconds": i(panel.get("SingleItemOffersRemainingDurationInSeconds")) or 0,
        "dailyOffers": daily,
        "featuredBundle": bundle,
        "bonusStore": bonus,
        "bonusRemainingSeconds": i(bonus_store.get("BonusStoreRemainingDurationInSeconds")) or 0,
        "accessoryStore": accessories,
        "accessoryRemainingSeconds": acc_remaining,
    }

def resolve(catalogs, item_id):
    if item_id in catalogs["skinLevels"]:
        x = catalogs["skinLevels"][item_id]; return (x["name"], x["icon"], "Skin")
    if item_id in catalogs["sprays"]:
        x = catalogs["sprays"][item_id]; return (prefixed(x["name"], "Spray"), x["icon"], "Spray")
    if item_id in catalogs["cards"]:
        x = catalogs["cards"][item_id]; return (prefixed(x["name"], "Card"), x["largeArt"] or x["wideArt"] or x["smallArt"], "Card")
    if item_id in catalogs["buddies"]:
        x = catalogs["buddies"][item_id]; return (prefixed(x["name"], "Buddy"), x["icon"], "Buddy")
    if item_id in catalogs["titles"]:
        return (catalogs["titles"][item_id], None, "Title")
    return None

def prefixed(name, kind):
    n = name
    if n.endswith(f" {kind}"):
        n = n[: -(len(kind) + 1)]
    return f"{kind} {n}"

CATALOGS = {
    "skinLevels": {
        "skin-level-1": {"name": "Glitchpop Vandal", "icon": "icon1"},
        "skin-level-2": {"name": "Prime Phantom", "icon": "icon2"},
        "skin-level-3": {"name": "Elderflame Operator", "icon": "icon3"},
        "skin-level-4": {"name": "Reaver Sheriff", "icon": "icon4"},
    },
    "levelWeapon": {"skin-level-1": "Vandal", "skin-level-2": "Phantom", "skin-level-3": "Operator", "skin-level-4": "Sheriff"},
    "bundles": {"bundle-asset-1": {"name": "Glitchpop Bundle", "icon": "bundle-icon"}},
    "sprays": {"spray-1": {"name": "Wave Spray", "icon": "spray-icon"}},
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
check("daily[0] nama+harga+senjata", r["dailyOffers"][0]["displayName"] == "Glitchpop Vandal" and r["dailyOffers"][0]["costVp"] == 1775 and r["dailyOffers"][0]["weapon"] == "Vandal")
check("daily[2] Ultra 2475", r["dailyOffers"][2]["costVp"] == 2475)
check("remaining 54321", r["remainingSeconds"] == 54321)
check("bundle nama dari katalog", r["featuredBundle"]["name"] == "Glitchpop Bundle")
check("bundle harga total diskon 3733", r["featuredBundle"]["priceVp"] == 3733)
check("bundle item diskon", r["featuredBundle"]["items"][1]["costVp"] == 1958 and r["featuredBundle"]["items"][1]["baseCostVp"] == 2175)
check("bonus 1 entri 35% -> 1154", len(r["bonusStore"]) == 1 and r["bonusStore"][0]["discountPercent"] == 35 and r["bonusStore"][0]["discountCostVp"] == 1154)
check("bonus remaining 172800", r["bonusRemainingSeconds"] == 172800)
check("aksesori 2 (entri rusak dilewati)", len(r["accessoryStore"]) == 2)
check("aksesori[0] Spray 4000 KC", r["accessoryStore"][0]["kind"] == "Spray" and r["accessoryStore"][0]["costKc"] == 4000 and r["accessoryStore"][0]["displayName"] == "Spray Wave")
check("aksesori[1] Card 4500 KC ikon large", r["accessoryStore"][1]["kind"] == "Card" and r["accessoryStore"][1]["costKc"] == 4500 and r["accessoryStore"][1]["displayIcon"] == "cl")
check("aksesori remaining 259200", r["accessoryRemainingSeconds"] == 259200)

# Varian: Night Market tidak aktif (BonusStore absen), TotalDiscountedCost null
root2 = copy.deepcopy(root)
del root2["BonusStore"]
root2["FeaturedBundle"]["Bundle"]["TotalDiscountedCost"] = None
r2 = map_storefront(root2, CATALOGS)
check("tanpa BonusStore -> bonus kosong, tidak crash", r2["bonusStore"] == [] and r2["bonusRemainingSeconds"] == 0)
check("TotalDiscountedCost null -> fallback TotalBaseCost 3950", r2["featuredBundle"]["priceVp"] == 3950)
check("daily tetap 4 di varian", len(r2["dailyOffers"]) == 4)

# Varian: respons kosong total
r3 = map_storefront({}, CATALOGS)
check("respons kosong -> semua kosong, tidak crash", r3["dailyOffers"] == [] and r3["featuredBundle"] is None and r3["accessoryStore"] == [])

print("\nSemua tes lolos.")
