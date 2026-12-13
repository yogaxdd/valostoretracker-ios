import Foundation
import UserNotifications

@MainActor
final class AppStore: ObservableObject {
    @Published var result: StorefrontResult?
    @Published var session: Session?
    @Published var profile: PlayerProfile?
    @Published var wallet: Wallet?
    @Published var wishlist: [String] = []
    @Published var history: [HistoryEntry] = []
    @Published var catalog: [CatalogItem] = []
    @Published var ownedLevelIds: Set<String> = []
    @Published var isLoading = false
    @Published var isConnecting = false
    @Published var errorMessage: String?
    @Published var forceDemo: Bool = false
    @Published var reminderEnabled: Bool = false

    private var didBootstrap = false

    private enum Keys {
        static let session = "valostore_session_v1"
        static let wishlist = "valostore_wishlist_v1"
        static let history = "valostore_history_v1"
        static let forceDemo = "valostore_force_demo"
        static let reminder = "valostore_reminder"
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

    // MARK: - Bootstrap

    func bootstrap() async {
        guard !didBootstrap else { return }
        didBootstrap = true
        loadPersisted()
        if let session, !forceDemo {
            await refreshLive(session: session, fallbackToDemo: true)
        } else {
            await loadDemo()
        }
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
        forceDemo = defaults.bool(forKey: Keys.forceDemo)
        reminderEnabled = defaults.bool(forKey: Keys.reminder)
        if let data = KeychainStore.load(key: Keys.session),
           let s = try? JSONDecoder().decode(Session.self, from: data) {
            session = s
        }
    }

    // MARK: - Fetch

    func refresh() async {
        if let session, !forceDemo {
            await refreshLive(session: session, fallbackToDemo: false)
        } else {
            await loadDemo()
        }
    }

    private func refreshLive(session initial: Session, fallbackToDemo: Bool) async {
        isLoading = true
        defer { isLoading = false }

        // Token mau/sudah kedaluwarsa? Perbarui diam-diam pakai cookie sesi Riot.
        var session = await freshSession(initial)

        // Toko diambil duluan, tapi kegagalannya tidak menghalangi saldo/profil.
        var storeError: Error?
        do {
            let fetched = try await fetchStoreWithReauth(session: session)
            session = fetched.session
            result = fetched.result
            errorMessage = nil
            recordHistory(store: fetched.result, region: session.region)
            notifyWishlistIfNeeded()
        } catch {
            storeError = error
        }

        // Saldo, profil, dan koleksi jalan mandiri.
        wallet = try? await RiotAPI.fetchWallet(session: session)
        profile = await RiotAPI.fetchProfile(session: session)
        ownedLevelIds = (try? await RiotAPI.fetchOwnedLevelIds(session: session)) ?? ownedLevelIds

        if let storeError {
            if Self.isCancellation(storeError) { return }
            errorMessage = (storeError as? LocalizedError)?.errorDescription ?? storeError.localizedDescription
            if fallbackToDemo {
                await loadDemo(keepError: true)
            }
        }
    }

    /// Ambil toko; kalau server menolak token (401/403), reauth sekali lalu ulangi.
    private func fetchStoreWithReauth(session: Session) async throws -> (result: StorefrontResult, session: Session) {
        do {
            let result = try await RiotAPI.fetchStorefront(session: session)
            return (result, session)
        } catch {
            guard case APIError.http(let code, _) = error, code == 401 || code == 403,
                  let captured = await RiotSilentReauth.attempt(),
                  let renewed = try? await RiotAPI.authenticate(redirectUrl: captured) else {
                throw error
            }
            saveSession(renewed)
            let result = try await RiotAPI.fetchStorefront(session: renewed)
            return (result, renewed)
        }
    }

    /// Kalau token sudah/mau kedaluwarsa (<5 menit), coba reauth diam-diam
    /// pakai cookie sesi Riot. Gagal -> pakai sesi lama (jalur 401 di atas
    /// masih jadi jaring pengaman).
    private func freshSession(_ current: Session) async -> Session {
        guard let expiry = RiotAPI.tokenExpiry(current.accessToken),
              expiry.timeIntervalSinceNow < 300 else {
            return current
        }
        if let captured = await RiotSilentReauth.attempt(),
           let renewed = try? await RiotAPI.authenticate(redirectUrl: captured) {
            saveSession(renewed)
            return renewed
        }
        return current
    }

    private func saveSession(_ s: Session) {
        session = s
        if let data = try? JSONEncoder().encode(s) {
            KeychainStore.save(data, key: Keys.session)
        }
    }

    private static func isCancellation(_ error: Error) -> Bool {
        if error is CancellationError { return true }
        if let urlError = error as? URLError, urlError.code == .cancelled { return true }
        return false
    }

    private func loadDemo(keepError: Bool = false) async {
        isLoading = true
        defer { isLoading = false }
        do {
            result = try await RiotAPI.fetchDemo()
            if !keepError { errorMessage = nil }
        } catch {
            if Self.isCancellation(error) { return }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func loadCatalogIfNeeded() async {
        guard catalog.isEmpty else { return }
        if let catalogs = try? await CatalogCache.shared.get() {
            catalog = catalogs.catalog
        }
    }

    // MARK: - Auth

    func connect(redirectUrl: String) async {
        isConnecting = true
        defer { isConnecting = false }
        do {
            let s = try await RiotAPI.authenticate(redirectUrl: redirectUrl)
            saveSession(s)
            forceDemo = false
            UserDefaults.standard.set(false, forKey: Keys.forceDemo)
            errorMessage = nil
            await refreshLive(session: s, fallbackToDemo: false)
        } catch {
            if Self.isCancellation(error) { return }
            errorMessage = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        }
    }

    func logout() async {
        session = nil
        profile = nil
        wallet = nil
        ownedLevelIds = []
        KeychainStore.delete(key: Keys.session)
        errorMessage = nil
        await loadDemo()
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

    private func recordHistory(store: StorefrontResult, region: String) {
        guard store.mode == "live", !store.dailyOffers.isEmpty else { return }
        let newIds = store.dailyOffers.map { $0.offerId }.sorted()
        if let first = history.first, first.offers.map({ $0.offerId }).sorted() == newIds {
            return // toko yang sama, jangan dobel
        }
        let entry = HistoryEntry(capturedAt: Date(), region: region, offers: store.dailyOffers)
        history = Array(([entry] + history).prefix(30))
        if let data = try? JSONEncoder().encode(history) {
            UserDefaults.standard.set(data, forKey: Keys.history)
        }
    }

    func clearHistory() {
        history = []
        UserDefaults.standard.removeObject(forKey: Keys.history)
    }

    // MARK: - Pengaturan

    func setForceDemo(_ value: Bool) async {
        forceDemo = value
        UserDefaults.standard.set(value, forKey: Keys.forceDemo)
        await refresh()
    }

    func setReminder(_ value: Bool) async {
        reminderEnabled = value
        UserDefaults.standard.set(value, forKey: Keys.reminder)
        if value {
            await scheduleDailyReminder()
        } else {
            UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["daily-shop-reminder"])
        }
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
        guard reminderEnabled else { return }
        let hits = wishlistInShop
        guard !hits.isEmpty else { return }
        let content = UNMutableNotificationContent()
        content.title = "Skin wishlist muncul di toko!"
        content.body = hits.joined(separator: ", ")
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: 1, repeats: false)
        let request = UNNotificationRequest(identifier: "wishlist-hit-\(Int(Date().timeIntervalSince1970))", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request)
    }
}
