import Foundation
import WebKit
import UIKit

/// Reauth diam-diam pakai cookie sesi Riot (ssid dkk) yang tersimpan dari login
/// sebelumnya — mekanisme yang sama yang bikin app store-checker lain awet
/// berminggu-minggu tanpa login ulang.
///
/// Token akses Riot umurnya cuma 1 jam, tapi cookie sesinya stabil ±3 minggu
/// (valorant-api-docs: ssid saja ±1 minggu, semua cookie auth ±3 minggu).
/// Webview tersembunyi memuat halaman authorize Riot; kalau cookie masih
/// hidup, Riot langsung redirect ke playvalorant.com dengan token baru dan
/// URL itu tertangkap di sini. Kalau cookie sudah mati, Riot melempar ke
/// halaman login — kita menyerah diam-diam dan UI menampilkan login ulang.
@MainActor
final class RiotSilentReauth: NSObject, WKNavigationDelegate {
    private var webView: WKWebView?
    private var continuation: CheckedContinuation<String?, Never>?
    private var finished = false
    private var timeoutTask: Task<Void, Never>?

    static func attempt(timeoutSeconds: Double = 20) async -> String? {
        let reauth = RiotSilentReauth()
        return await reauth.run(timeoutSeconds: timeoutSeconds)
    }

    private func run(timeoutSeconds: Double) async -> String? {
        guard let url = URL(string: RiotAPI.loginURL) else { return nil }
        return await withCheckedContinuation { cont in
            continuation = cont
            let config = WKWebViewConfiguration()
            config.websiteDataStore = .default()
            let wv = WKWebView(frame: CGRect(x: 0, y: 0, width: 1, height: 1), configuration: config)
            wv.navigationDelegate = self
            wv.isHidden = true
            webView = wv
            // Tempel ke window agar webview benar-benar memuat halaman.
            if let window = Self.keyWindow() {
                window.addSubview(wv)
            }
            wv.load(URLRequest(url: url))
            timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: UInt64(timeoutSeconds * 1_000_000_000))
                self?.finish(nil)
            }
        }
    }

    private static func keyWindow() -> UIWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        return scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first
    }

    private func finish(_ result: String?) {
        guard !finished else { return }
        finished = true
        timeoutTask?.cancel()
        webView?.stopLoading()
        webView?.removeFromSuperview()
        webView = nil
        continuation?.resume(returning: result)
        continuation = nil
    }

    // MARK: WKNavigationDelegate

    func webView(
        _ webView: WKWebView,
        decidePolicyFor navigationAction: WKNavigationAction,
        decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
    ) {
        if let url = navigationAction.request.url {
            let s = url.absoluteString
            if s.contains("access_token=") {
                decisionHandler(.cancel)
                finish(s)
                return
            }
            // Cookie sudah mati -> Riot melempar ke halaman login.
            if url.host == "authenticate.riotgames.com" {
                decisionHandler(.cancel)
                finish(nil)
                return
            }
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let s = webView.url?.absoluteString, s.contains("access_token=") {
            finish(s)
        }
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        if (error as? URLError)?.code == .cancelled { return }
        finish(nil)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        if (error as? URLError)?.code == .cancelled { return }
        finish(nil)
    }
}
