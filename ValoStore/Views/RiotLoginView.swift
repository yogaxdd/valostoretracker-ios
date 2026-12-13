import SwiftUI
import WebKit

/// Login Riot asli di dalam aplikasi: halaman login resmi Riot dibuka di
/// webview, dan begitu Riot redirect ke playvalorant.com dengan token di URL,
/// URL itu langsung ditangkap dan diteruskan ke aplikasi (tanpa copy-paste).
struct RiotLoginView: View {
    var onCapture: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var isLoading = true

    var body: some View {
        ZStack(alignment: .top) {
            RiotWebView(isLoading: $isLoading) { urlString in
                onCapture(urlString)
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
                Text("Login Riot")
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
    var onCapture: (String) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isLoading: $isLoading, onCapture: onCapture)
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.allowsBackForwardNavigationGestures = true
        if let url = URL(string: RiotAPI.loginURL) {
            webView.load(URLRequest(url: url))
        }
        return webView
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}

    final class Coordinator: NSObject, WKNavigationDelegate {
        @Binding var isLoading: Bool
        var onCapture: (String) -> Void
        private var captured = false

        init(isLoading: Binding<Bool>, onCapture: @escaping (String) -> Void) {
            _isLoading = isLoading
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
                    if !captured {
                        captured = true
                        onCapture(s)
                    }
                    decisionHandler(.cancel)
                    return
                }
            }
            decisionHandler(.allow)
        }

        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            isLoading = true
            // Jaga-jaga: token kadang muncul di URL final setelah redirect.
            if let s = webView.url?.absoluteString, s.contains("access_token="), !captured {
                captured = true
                onCapture(s)
            }
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoading = false
            if let s = webView.url?.absoluteString, s.contains("access_token="), !captured {
                captured = true
                onCapture(s)
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            isLoading = false
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            isLoading = false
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
