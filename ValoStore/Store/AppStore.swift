import Foundation
import UserNotifications

@MainActor
final class AppStore: ObservableObject {
    @Published var result: StorefrontResult?
    @Published var accounts: [Session] = []
    @Published var activePuuid: String?
    @Published var profile: PlayerProfile?
    @Published var wallet: Wallet?
    @Published var progression: ProgressionInfo?
    @Published var loadout: LoadoutInfo?
    @Published var playerSettings: PlayerSettingsInfo?
    @Published var playerSettingsError: String?
    @Published var wishlist: [String] = []
    @Published var history: [HistoryEntry] = []
    @Published var catalog: [CatalogItem] = []
    @Published var catalogs: Catalogs?
    @Published var ownedLevelIds: Set<String> = []
    @Published var isLoading = false
    @Published var isConnecting = false
    @Published var errorMessage: String?
    @Published var reminderEnabled: Bool = false
    @Published var notifMaster: Bool = true
    @Published var notifWishlist: Bool = true
    @Published var notifFailure: Bool = true
    @Published var notifNightMarket: Bool = true

    private var didBootstrap = false

    private enum Keys {
        static let sessionV1 = "valostore_session_v1"
        static let accountsV2 = "valostore_accounts_v2"
        static let wishlist = "valostore_wishlist_v1"
        static let history = "valostore_history_v1"
        static let reminder = "valostore_reminder"
        static let notifMaster = "valostore_notif_master"
        static let notifWishlist = "valostore_notif_wishlist"
        static let notifFailure = "valostore_notif_failure"
        static let notifNightMarket = "valostore_notif_nm"
        static let lastWishlistSig = "valostore_last_wishlist_sig"
        static let lastNMEnd = "valostore_last_nm_end"
        static let nmOpened = "valostore_nm_opened"
        static let nmRevealed = "valostore_nm_revealed"
    }

    var session: Session? {
        accounts.first(where: { $0.puuid == activePuuid }) ?? accounts.first
    }

    var isLive: Bool { result?.mode == "live" }

    var wishlistInShop: [String] {
        guard let result else { return [] }
        let shopNames = Set(result.dailyOffers.map { $0.displayName })
        return wishlist.filter { shopNames.contains($0) }
    }

    var catalogByName: [String: CatalogItem] {
        Dictionary(catalog.map { ($0.displayName, $0) }, uniquingKeysWith: { first, _ in first })
    }

    var accountHistory: [HistoryEntry] {
        guard let puuid = session?.puuid else { return history }
        let mine = history.filter { $0.puuid == puuid || $0.puuid.isEmpty }
        return mine
    }

    // MARK: - Bootstrap

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        loadPersisted()
        // Sesi lama (v1.0.2) belum punya cookie tersimpan: panen dari WebView
        // store agar reauth API bisa jalan tanpa login ulang.
        if var active = session, active.cookies.isEmpty {
            let harvested = await CookieStore.harvestFromWebView()
            if !harvested.isEmpty {
                active.cookies = harvested
                upsertAccount(active, makeActive: false)
            }
        }
        if let session {
            await refreshLive(session: session)
        } else {
            await loadCatalogIfNeeded()
        }
        scheduleBackgroundRefresh()
    }

    private func loadPersisted() {
        let defaults = UserDefaults.standard
        if let data = defaults.data(forKey: Keys.wishlist),
           let list = try? JSONDecoder().decode([String].self, from: data) {
            wishlist = list
        }
        if let data = defaults.data(forKey: Keys.history),
           let entries = try? JSONDecoder().decode([HistoryEntry].self, from: data) {
            history = entries
        }
        reminderEnabled = defaults.bool(forKey: Keys.reminder)
        notifMaster = defaults.object(forKey: Keys.notifMaster) as? Bool ?? true
        notifWishlist = defaults.object(forKey: Keys.notifWishlist) as? Bool ?? true
        notifFailure = defaults.object(forKey: Keys.notifFailure) as? Bool ?? true
        notifNightMarket = defaults.object(forKey: Keys.notifNightMarket) as? Bool ?? true

        if let data = KeychainStore.load(key: Keys.accountsV2),
           let store = try? JSONDecoder().decode(SessionStore.self, from: data) {
            accounts = store.accounts
            activePuuid = store.activePuuid
        } else if let data = KeychainStore.load(key: Keys.sessionV1),
                  let legacy = try? JSONDecoder().decode(Session.self, from: data) {
            // Migrasi sesi v1.0.x (satu akun, tanpa cookie).
            accounts = [legacy]
            activePuuid = legacy.puuid
            persistAccounts()
        }
    }

    private func persistAccounts() {
        let store = SessionStore(accounts: accounts, activePuuid: activePuuid)
        if let data = try? JSONEncoder().encode(store) {
            KeychainStore.save(data, key: Keys.accountsV2)
        }
    }

    private func upsertAccount(_ s: Session, makeActive: Bool = true) {
        if let idx = accounts.firstIndex(where: { $0.puuid == s.puuid }) {
            accounts[idx] = s
        } else {
            accounts.append(s)
        }
        if makeActive { activePuuid = s.puuid }
        persistAccounts()
    }

    // MARK: - Fetch

    func refresh() async {
        if let session {
            await refreshLive(session: session)
        } else {
            await loadCatalogIfNeeded()
        }
    }

    private func refreshLive(session initial: Session) async {
        isLoading = true
        defer { isLoading = false }

        var session = await freshSession(initial)

        var storeError: Error?
        do {
            let fetched = try await fetchStoreWithReauth(session: session)
            session = fetched.session
            result = fetched.result
            errorMessage = nil
            recordHistory(store: fetched.result, session: session, source: "manual")
            notifyWishlistIfNeeded()
            notifyNightMarketIfNeeded()
        } catch {
            storeError = error
        }

        wallet = try? await RiotAPI.fetchWallet(session: session)
        profile = await RiotAPI.fetchProfile(session: session)
        ownedLevelIds = (try? await RiotAPI.fetchOwnedLevelIds(session: session)) ?? ownedLevelIds
        progression = try? await RiotAPI.fetchProgression(session: session)
        loadout = try? await RiotAPI.fetchLoadout(session: session)
        do {
            playerSettings = try await RiotAPI.fetchPlayerSettings(session: session)
            playerSettingsError = nil
        } catch {
            if !Self.isCancellation(error) {
                playerSettingsError = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            }
        }
        if catalogs == nil { await loadCatalogIfNeeded() }

        if let storeError {
            if Self.isCancellation(storeError) { return }
            errorMessage = (storeError as? LocalizedError)?.errorDescription ?? storeError.localizedDescription
        }
        scheduleBackgroundRefresh()
    }

    /// Ambil toko; kalau server menolak token (401/403), reauth sekali lalu ulangi.
    private func fetchStoreWithReauth(session: Session) async throws -> (result: StorefrontResult, session: Session) {
        do {
            let result = try await RiotAPI.fetchStorefront(session: session)
            return (result, session)
        } catch {
            guard case APIError.http(let code, _) = error, code == 401 || code == 403,
                  let renewed = await renewSession(session) else {
                throw error
            }
            let result = try await RiotAPI.fetchStorefront(session: renewed)
            return (result, renewed)
        }
    }

    /// Kalau token sudah/mau kedaluwarsa (<5 menit), perbarui diam-diam.
    private func freshSession(_ current: Session) async -> Session {
        guard let expiry = RiotAPI.tokenExpiry(current.accessToken),
              expiry.timeIntervalSinceNow < 300 else {
            return current
        }
        return await renewSession(current) ?? current
    }

    /// Perbarui sesi: utamakan reauth API cookie (pola VST, bisa background),
    /// fallback reauth WebView tersembunyi bila cookie belum ada/mati.
    private func renewSession(_ current: Session) async -> Session? {
        if !current.cookies.isEmpty, let renewed = try? await RiotAPI.reauth(session: current) {
            upsertAccount(renewed, makeActive: false)
            return renewed
        }
        if let captured = await RiotSilentReauth.attempt(),
           let renewed = try? await RiotAPI.authenticate(redirectUrl: captured) {
            var withCookies = renewed
            let harvested = await CookieStore.harvestFromWebView()
            if !harvested.isEmpty { withCookies.cookies = harvested }
            upsertAccount(withCookies, makeActive: false)
            return withCookies
        }
        return nil
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        return false
    }

    func loadCatalogIfNeeded() async {
        if let catalogs = try? await CatalogCache.shared.get() {
            self.catalogs = catalogs
            catalog = catalogs.catalog
        }
    }

    // MARK: - Auth & akun

    func connect(redirectUrl: String, cookies: [StoredCookie] = []) async {
        isConnecting = true
        defer { isConnecting = false }
        do {
            var s = try await RiotAPI.authenticate(redirectUrl: redirectUrl, cookies: cookies)
            if s.cookies.isEmpty {
                let harvested = await CookieStore.harvestFromWebView()
                if !harvested.isEmpty { s.cookies = harvested }
            }
            upsertAccount(s)
            errorMessage = nil
            await refreshLive(session: s)
        } catch {
            if Self.isCancellation(error) { return }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func switchAccount(puuid: String) async {
        guard accounts.contains(where: { $0.puuid == puuid }) else { return }
        activePuuid = puuid
        persistAccounts()
        profile = nil
        wallet = nil
        progression = nil
        loadout = nil
        playerSettings = nil
        await refresh()
    }

    func removeAccount(puuid: String) async {
        let wasActive = session?.puuid == puuid
        accounts.removeAll { $0.puuid == puuid }
        if wasActive {
            activePuuid = accounts.first?.puuid
            RiotWebData.clear()
        }
        persistAccounts()
        profile = nil
        wallet = nil
        progression = nil
        loadout = nil
        playerSettings = nil
        errorMessage = nil
        await refresh()
    }

    func logout() async {
        guard let puuid = session?.puuid else { return }
        await removeAccount(puuid: puuid)
    }

    // MARK: - Wishlist & riwayat

    func toggleWishlist(_ name: String) {
        if wishlist.contains(name) {
            wishlist.removeAll { $0 == name }
        } else {
            wishlist.append(name)
        }
        if let data = try? JSONEncoder().encode(wishlist) {
            UserDefaults.standard.set(data, forKey: Keys.wishlist)
        }
    }

    func isWishlisted(_ name: String) -> Bool { wishlist.contains(name) }

    private func recordHistory(store: StorefrontResult, session: Session, source: String) {
        guard store.mode == "live", !store.dailyOffers.isEmpty else { return }
        let newIds = store.dailyOffers.map { $0.offerId }.sorted()
        if let first = history.first(where: { $0.puuid == session.puuid }),
           first.offers.map({ $0.offerId }).sorted() == newIds {
            return // toko yang sama untuk akun ini, jangan dobel
        }
        let entry = HistoryEntry(capturedAt: Date(), region: session.region, offers: store.dailyOffers, puuid: session.puuid, source: source)
        history = Array(([entry] + history).prefix(120))
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Keys.history)
        }
    }

    func clearHistory() {
        guard let puuid = session?.puuid else {
            history = []
            UserDefaults.standard.removeObject(forKey: Keys.history)
            return
        }
        history.removeAll { $0.puuid == puuid }
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Keys.history)
        }
    }

    // MARK: - Night Market pack

    func isNMOpened(end: Date) -> Bool {
        let opened = UserDefaults.standard.stringArray(forKey: Keys.nmOpened) ?? []
        return opened.contains(nmKey(end))
    }

    func markNMOpened(end: Date) {
        var opened = UserDefaults.standard.stringArray(forKey: Keys.nmOpened) ?? []
        let key = nmKey(end)
        if !opened.contains(key) {
            opened.append(key)
            UserDefaults.standard.set(Array(opened.suffix(12)), forKey: Keys.nmOpened)
        }
    }

    private func nmKey(_ end: Date) -> String {
        "\(Int(end.timeIntervalSince1970 / 3600))"
    }

    /// Kartu NM yang sudah dibuka (flip) per periode — bertahan antar sesi
    /// supaya kartu yang sudah dilihat tidak tertutup lagi.
    func nmRevealedIds(end: Date) -> Set<String> {
        let dict = UserDefaults.standard.dictionary(forKey: Keys.nmRevealed) as? [String: [String]] ?? [:]
        return Set(dict[nmKey(end)] ?? [])
    }

    func setNMRevealed(_ ids: Set<String>, end: Date) {
        var dict = UserDefaults.standard.dictionary(forKey: Keys.nmRevealed) as? [String: [String]] ?? [:]
        dict[nmKey(end)] = Array(ids)
        if dict.count > 12 {
            for key in dict.keys.sorted().prefix(dict.count - 12) { dict.removeValue(forKey: key) }
        }
        UserDefaults.standard.set(dict, forKey: Keys.nmRevealed)
    }

    // MARK: - Share

    var shareText: String {
        guard let result else { return "Toko Valorant hari ini" }
        var lines: [String] = []
        let who = session?.riotId ?? "ValoStore"
        lines.append("Toko Valorant hari ini (\(who)):")
        for offer in result.dailyOffers {
            lines.append("• \(offer.displayName) — \(fmtNum(offer.costVp)) VP")
        }
        if !result.bonusStore.isEmpty {
            lines.append("")
            lines.append("Night Market:")
            for offer in result.bonusStore {
                lines.append("• \(offer.displayName) — \(fmtNum(offer.discountCostVp)) VP (-\(offer.discountPercent)%)")
            }
        }
        lines.append("")
        lines.append("Dibagikan dari ValoStore Tracker")
        return lines.joined(separator: "\n")
    }

    // MARK: - Pengaturan & notifikasi

    func setReminder(_ value: Bool) async {
        reminderEnabled = value
        UserDefaults.standard.set(value, forKey: Keys.reminder)
        if value {
            await scheduleDailyReminder()
        } else {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["daily-shop-reminder"])
        }
    }

    func setNotifMaster(_ value: Bool) async {
        notifMaster = value
        UserDefaults.standard.set(value, forKey: Keys.notifMaster)
        if value { await requestNotificationAuthorization() }
    }

    func setNotifWishlist(_ value: Bool) {
        notifWishlist = value
        UserDefaults.standard.set(value, forKey: Keys.notifWishlist)
    }

    func setNotifFailure(_ value: Bool) {
        notifFailure = value
        UserDefaults.standard.set(value, forKey: Keys.notifFailure)
    }

    func setNotifNightMarket(_ value: Bool) {
        notifNightMarket = value
        UserDefaults.standard.set(value, forKey: Keys.notifNightMarket)
    }

    private func requestNotificationAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])
    }

    private func scheduleDailyReminder() async {
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        guard granted else { return }
        let content = UNMutableNotificationContent()
        content.title = "Toko Valorant hari ini"
        content.body = "Toko harian udah reset. Cek skin incaranmu!"
        content.sound = .default
        var comps = DateComponents()
        comps.hour = 7
        comps.minute = 5
        let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: true)
        let request = UNNotificationRequest(identifier: "daily-shop-reminder", content: content, trigger: trigger)
        try? await center.add(request)
    }

    private func notifyWishlistIfNeeded() {
        guard notifMaster, notifWishlist else { return }
        let hits = wishlistInShop
        let sig = hits.sorted().joined(separator: "|")
        let defaults = UserDefaults.standard
        if sig == defaults.string(forKey: Keys.lastWishlistSig) { return }
        defaults.set(sig, forKey: Keys.lastWishlistSig)
        guard !hits.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = "Skin wishlist muncul di toko!"
        content.body = hits.joined(separator: ", ")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "wishlist-hit-\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func notifyNightMarketIfNeeded() {
        guard notifMaster, notifNightMarket, let end = result?.bonusEnd else { return }
        let defaults = UserDefaults.standard
        let stored = defaults.double(forKey: Keys.lastNMEnd)
        defaults.set(end.timeIntervalSince1970, forKey: Keys.lastNMEnd)
        guard stored > 0, end.timeIntervalSince1970 > stored + 3600 else { return }
        let content = UNMutableNotificationContent()
        content.title = "🌙 Night Market sudah buka!"
        content.body = "Ada \(result?.bonusStore.count ?? 0) skin diskon menunggumu. Buka paketnya di ValoStore."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "nm-open-\(Int(end.timeIntervalSince1970))", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    private func notifyCheckFailed() {
        guard notifMaster, notifFailure else { return }
        let content = UNMutableNotificationContent()
        content.title = "🚨 Periksa toko di aplikasi"
        content.body = "Pengecekan toko otomatis gagal (sesi mungkin habis). Buka ValoStore untuk memeriksa tokomu secara langsung."
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "check-failed-\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - Background refresh (BGAppRefreshTask)

    func scheduleBackgroundRefresh() {
        BackgroundRefresh.schedule()
    }

    /// Dijalankan BGTask: reauth cookie → ambil toko → catat riwayat →
    /// notifikasi wishlist/Night Market, atau notifikasi gagal bila sesi mati.
    func backgroundRefresh() async -> Bool {
        if !didBootstrap {
            didBootstrap = true
            loadPersisted()
        }
        guard let initial = session else { return true }
        let session = await freshSession(initial)
        do {
            let fetched = try await fetchStoreWithReauth(session: session)
            result = fetched.result
            recordHistory(store: fetched.result, session: fetched.session, source: "otomatis")
            notifyWishlistIfNeeded()
            notifyNightMarketIfNeeded()
            scheduleBackgroundRefresh()
            return true
        } catch {
            notifyCheckFailed()
            scheduleBackgroundRefresh()
            return false
        }
    }
}
