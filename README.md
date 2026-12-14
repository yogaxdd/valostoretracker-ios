# ValoStore Tracker (iOS)

Aplikasi iOS native (SwiftUI + Liquid Glass, iOS 26) untuk melihat toko harian
Valorant akunmu sendiri: toko hari ini, bundle, Night Market, aksesori,
wishlist, catatan toko harian, dan pencarian skin.

Port dari versi web `valostore-web` (Next.js) — semua panggilan API Riot
sekarang dilakukan langsung dari aplikasi, tanpa server perantara.

## Fitur

- **Shop** — toko hari ini (badge tier + senjata, countdown live, info
  "Kurang VP" / "Saldo setelah pembelian"), bundle, Night Market
  (ketuk kartu untuk membuka), aksesori (spray/card/buddy + harga KC)
- **Wishlist** — tandai skin incaran, ada penanda kalau muncul di toko hari ini
- **Catatan** — riwayat toko harian (maks 30 catatan)
- **Cari** — katalog semua skin (valorant-api.com) + filter Semua / Dimiliki /
  Wishlist / Di toko hari ini
- **Profil** — login Riot asli di dalam aplikasi (webview resmi Riot, token
  tertangkap otomatis saat redirect), kartu pemain, rank, saldo,
  Progres & Battle Pass, pengaturan dalam game (loadout/mouse/crosshair),
  notifikasi

## Login

Tekan **Login dengan Riot** di tab Profil. Halaman login resmi Riot terbuka
di dalam aplikasi; setelah login berhasil, aplikasi langsung menangkap token
dari redirect dan menyinkronkan toko. Token akses Riot berlaku 1 jam, tapi
aplikasi memperbaruinya otomatis memakai cookie sesi Riot (reauth diam-diam,
awet ±3 minggu) — login ulang hanya perlu kalau sesi Riot benar-benar habis.
Sesi disimpan di Keychain perangkat. Tanpa login, tab Cari tetap bisa
dipakai untuk melihat katalog skin.

## Build

Build unsigned IPA via GitHub Actions (macOS runner + Xcode 26):

```sh
xcodebuild -project ValoStore.xcodeproj -scheme ValoStore \
  -sdk iphoneos -configuration Release \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY=""
```

IPA hasil build ada di tab **Actions → Artifacts → ValoStore-unsigned-ipa**.
Install via SideStore/AltStore (akun gratis: refresh 7 hari, maks 3 app).

## Catatan

Data skin & ikon dari [valorant-api.com](https://valorant-api.com).
Aplikasi fan-made untuk penggunaan pribadi, tidak berafiliasi dengan Riot Games.
