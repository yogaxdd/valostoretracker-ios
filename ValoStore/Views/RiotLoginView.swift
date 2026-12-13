import SwiftUI
import WebKit

/// Login Riot asli di dalam aplikasi — pola yang sama dengan VST:
/// 1. Halaman login resmi Riot dibuka di webview; JS mencentang "remember me"
///    otomatis agar cookie sesi berumur panjang.
/// 2. Begitu redirect pertama (playvalorant.com) tertangkap, webview dimuat ke
///    authorize kedua (client riot-client) agar cookie terikat ke client reauth.
/// 3. Cookie diekstrak dan diserahkan ke aplikasi bersama URL token, sehingga
///    reauth berikutnya bisa murni HTTP tanpa webview.
struct RiotLoginView: View {
    var clearWebDataFirst: Bool = false
    var onCapture: (String, [StoredCookie]) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isLoading = true
    @State private var statusText = "Login Riot"

    var body: some View {
        ZStack(alignment: .top) {
            RiotWebView(isLoading: $isLoading, statusText: $statusText, clearWebDataFirst: clearWebDataFirst) { urlString, cookies in
                onCapture(urlString, cookies)
                dismiss()
            }
            .ignoresSafeArea(edges: .bottom)

            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 13, weight: .bold))
                        .frame(width: 34, height: 34)
                }
                .buttonStyle(.glass)
                Spacer()
                Text(statusText)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 7)
                    .glassEffect(.regular, in: .capsule)
                Spacer()
                if isLoading {
                    ProgressView()
                        .tint(Palette.accent)
                        .frame(width: 34, height: 34)
                } else {
                    Color.clear.frame(width: 34, height: 34)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 10)
        }
        .background(Palette.bg)
    }
}

private struct RiotWebView: UIViewRepresentable {
    @Binding var isLoading: Bool
    @Binding var statusText: String
    var clearWebDataFirst: Bool
    var onCapture: (String, [StoredCookie]) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoading: $isLoading, statusText: $statusText, onCapture: onCapture)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        // Centang "remember me" otomatis (cookie sesi berumur panjang).
        let rememberScript = WKUserScript(
            source: """
            (function() {
              var tries = 0;
              var timer = setInterval(function() {
                tries++;
                var box = document.querySelector('#rememberme') || document.querySelector('input[name="remember"]');
                if (box) {
                  if (!box.checked) { box.click(); }
                  clearInterval(timer);
                } else if (tries > 40) {
                  clearInterval(timer);
                }
              }, 250);
            })();
            """,
            injectionTime: .atDocumentEnd,
            forMainFrameOnly: true
        )
        config.userContentController.addUserScript(rememberScript)

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true

        let load = {
            if let url = URL(string: RiotAPI.loginURL) {
                webView.load(URLRequest(url: url))
            }
        }
        if clearWebDataFirst {
            WKWebsiteDataStore.default().removeData(
                ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
                modifiedSince: .distantPast
            ) { load() }
        } else {
            load()
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        @Binding var isLoading: Bool
        @Binding var statusText: String
        var onCapture: (String, [StoredCookie]) -> Void
        private var firstTokenUrl: String?
        private var finished = false

        init(isLoading: Binding<Bool>, statusText: Binding<String>, onCapture: @escaping (String, [StoredCookie]) -> Void) {
            _isLoading = isLoading
            _statusText = statusText
            self.onCapture = onCapture
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping (WKNavigationActionPolicy) -> Void
        ) {
            if let url = navigationAction.request.url {
                let s = url.absoluteString
                if s.contains("access_token=") {
                    decisionHandler(.cancel)
                    handleTokenUrl(s, webView: webView)
                    return
                }
                // Redirect authorize kedua selesai (localhost) — panen cookie.
                if firstTokenUrl != nil, url.host == "localhost" {
                    decisionHandler(.cancel)
                    finish(webView: webView)
                    return
                }
            }
            decisionHandler(.allow)
        }

        private func handleTokenUrl(_ urlString: String, webView: WKWebView) {
            if firstTokenUrl == nil {
                // Token pertama: lanjut authorize kedua agar cookie terikat
                // ke client riot-client (untuk reauth API).
                firstTokenUrl = urlString
                statusText = "Menyiapkan sesi..."
                isLoading = true
                if let url = URL(string: RiotAPI.secondAuthorizeURL) {
                    webView.load(URLRequest(url: url))
                } else {
                    finish(webView: webView)
                }
            } else {
                // Token dari authorize kedua — selesai.
                finish(webView: webView)
            }
        }

        private func finish(webView: WKWebView) {
            guard !finished, let tokenUrl = firstTokenUrl else { return }
            finished = true
            Task { @MainActor in
                // Beri jeda singkat agar Set-Cookie terakhir tertulis.
                try? await Task.sleep(nanoseconds: 300_000_000)
                let cookies = await CookieStore.harvestFromWebView()
                onCapture(tokenUrl, cookies)
            }
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
            if let s = webView.url?.absoluteString, s.contains("access_token=") {
                handleTokenUrl(s, webView: webView)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoading = false
            if let s = webView.url?.absoluteString, s.contains("access_token=") {
                handleTokenUrl(s, webView: webView)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            // Navigasi localhost memang gagal dimuat (tidak ada server) —
            // itu tanda authorize kedua selesai.
            if firstTokenUrl != nil, (error as? URLError)?.code != .cancelled {
                finish(webView: webView)
            }
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading = false
            if firstTokenUrl != nil, (error as? URLError)?.code != .cancelled {
                finish(webView: webView)
            }
        }
    }
}

enum RiotWebData {
    /// Hapus cookie/sesi web Riot agar login berikutnya menampilkan form login lagi
    /// (dipakai saat logout / ganti akun).
    static func clear() {
        let store = WKWebsiteDataStore.default()
        store.removeData(
            ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(),
            modifiedSince: .distantPast
        ) {}
    }
}
