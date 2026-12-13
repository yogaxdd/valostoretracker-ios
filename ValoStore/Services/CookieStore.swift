import Foundation
import WebKit

/// Pengelolaan cookie sesi Riot — pola yang sama dengan VST:
/// cookie diekstrak dari WebView sesudah login, disimpan bersama sesi,
/// lalu dipakai untuk reauth API murni HTTP (tanpa WebView).
enum CookieStore {

    /// Ambil cookie Riot dari cookie store WebView (sesudah login berhasil).
    @MainActor
    static func harvestFromWebView() async -> [StoredCookie] {
        let cookies = await WKWebsiteDataStore.default().httpCookieStore.allCookies()
        return cookies
            .filter { isRiotDomain($0.domain) }
            .map { StoredCookie(name: $0.name, value: $0.value, domain: $0.domain, path: $0.path, expiresAt: $0.expiresDate) }
    }

    static func isRiotDomain(_ domain: String) -> Bool {
        let d = domain.lowercased()
        return d.contains("riotgames.com") || d.contains("playvalorant.com")
    }

    /// Header Cookie untuk host auth.riotgames.com dari cookie tersimpan.
    static func cookieHeader(from cookies: [StoredCookie], host: String = "auth.riotgames.com") -> String {
        cookies
            .filter { domainMatches(cookieDomain: $0.domain, host: host) }
            .filter { cookie in
                guard let exp = cookie.expiresAt else { return true }
                return exp > Date()
            }
            .map { "\($0.name)=\($0.value)" }
            .joined(separator: "; ")
    }

    static func domainMatches(cookieDomain: String, host: String) -> Bool {
        let d = cookieDomain.lowercased()
        let h = host.lowercased()
        if d == h { return true }
        let suffix = d.hasPrefix(".") ? d : "." + d
        return h.hasSuffix(suffix)
    }

    /// Gabungkan Set-Cookie dari respons reauth ke cookie tersimpan (rotasi):
    /// cookie dengan nama+domain+path sama diganti, yang baru ditambahkan,
    /// yang dihapus server (kedaluwarsa) dibuang.
    static func merge(existing: [StoredCookie], response: HTTPURLResponse, url: URL) -> [StoredCookie] {
        var headers: [String: String] = [:]
        for (key, value) in response.allHeaderFields {
            if let k = key as? String, let v = value as? String {
                headers[k] = v
            }
        }
        let fresh = HTTPCookie.cookies(withResponseHeaderFields: headers, for: url)
        guard !fresh.isEmpty else { return existing }

        var byKey: [String: StoredCookie] = [:]
        for c in existing { byKey[c.key] = c }
        for c in fresh {
            let stored = StoredCookie(name: c.name, value: c.value, domain: c.domain, path: c.path, expiresAt: c.expiresDate)
            if let exp = c.expiresDate, exp <= Date() {
                byKey.removeValue(forKey: stored.key)
            } else {
                byKey[stored.key] = stored
            }
        }
        return Array(byKey.values)
    }
}
