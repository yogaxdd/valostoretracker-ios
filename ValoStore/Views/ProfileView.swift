import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject private var store: AppStore
    @State private var redirectUrl = ""
    @State private var showLogin = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Profil")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Palette.text)

                if let error = store.errorMessage {
                    ErrorBanner(message: error)
                }

                accountCard
                loginCard
            }
            .padding(14)
        }
        .sheet(isPresented: $showLogin) {
            RiotLoginView { capturedUrl in
                Task { await store.connect(redirectUrl: capturedUrl) }
            }
        }
    }

    private var accountCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if let art = store.profile?.cardSmallArt, let url = URL(string: art) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image):
                                image.resizable().scaledToFill()
                            default:
                                Color.black.opacity(0.3)
                            }
                        }
                        .frame(width: 58, height: 58)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.system(size: 46))
                            .foregroundColor(Palette.muted)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(store.session?.riotId ?? (store.session.map { "PUUID: \($0.puuid.prefix(8))..." } ?? "Belum Login Riot"))
                            .font(.system(size: 17, weight: .bold))
                            .foregroundColor(Palette.text)
                        Text("Wilayah: \((store.session?.region ?? "ap").uppercased())")
                            .font(.system(size: 12))
                            .foregroundColor(Palette.muted)
                    }
                    Spacer()
                    if store.session != nil {
                        Button {
                            Task {
                                await store.logout()
                                RiotWebData.clear()
                            }
                        } label: {
                            Image(systemName: "rectangle.portrait.and.arrow.right")
                                .frame(width: 36, height: 36)
                        }
                        .buttonStyle(.glass)
                    }
                }

                if let profile = store.profile, let rank = profile.rankName {
                    HStack(spacing: 8) {
                        if let icon = profile.rankIcon, let url = URL(string: icon) {
                            AsyncImage(url: url) { phase in
                                switch phase {
                                case .success(let image):
                                    image.resizable().scaledToFit()
                                default:
                                    Color.clear
                                }
                            }
                            .frame(width: 30, height: 30)
                        }
                        Text(rank)
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                        if let rr = profile.rankedRating {
                            Text("\(rr) RR")
                                .font(.system(size: 13))
                                .foregroundColor(Palette.muted)
                        }
                    }
                }

                if let wallet = store.wallet {
                    HStack(spacing: 24) {
                        balanceItem(label: "VP", value: wallet.vp)
                        balanceItem(label: "RP", value: wallet.rp)
                        balanceItem(label: "KC", value: wallet.kc)
                    }
                }
            }
        }
    }

    private func balanceItem(label: String, value: Int) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Palette.muted)
            Text(fmtNum(value))
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Palette.text)
        }
    }

    private var loginCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(store.session == nil ? "Login Riot" : "Login ulang / ganti akun")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)

                Button {
                    showLogin = true
                } label: {
                    HStack {
                        Image(systemName: "person.badge.key.fill")
                        Text(store.isConnecting ? "Menghubungkan..." : "Login dengan Riot")
                            .font(.system(size: 15, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.glassProminent)
                .tint(Palette.accent)
                .disabled(store.isConnecting)

                Text("Halaman login resmi Riot akan terbuka di dalam aplikasi. Setelah login berhasil, kamu langsung kembali ke sini dan toko tersinkron otomatis.")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)

                Divider().overlay(Palette.border)

                Text("Atau tempel URL redirect manual:")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Palette.muted)

                HStack(spacing: 8) {
                    TextField("https://playvalorant.com/opt_in#access_token=...", text: $redirectUrl)
                        .font(.system(size: 12))
                        .foregroundColor(Palette.text)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .glassEffect(.regular, in: .rect(cornerRadius: 12))

                    Button("Tempel") {
                        if let s = UIPasteboard.general.string {
                            redirectUrl = s
                        }
                    }
                    .buttonStyle(.glass)
                    .font(.system(size: 12, weight: .semibold))
                }

                Button {
                    Task { await store.connect(redirectUrl: redirectUrl) }
                } label: {
                    Text(store.isConnecting ? "Menghubungkan..." : "Ambil Token & Sinkron Toko")
                        .font(.system(size: 14, weight: .bold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 5)
                }
                .buttonStyle(.glass)
                .disabled(store.isConnecting || redirectUrl.trimmingCharacters(in: .whitespaces).isEmpty)

                Text("Token akses Riot umurnya 1 jam, tapi aplikasi memperbaruinya otomatis pakai cookie sesi Riot (awet ±3 minggu). Login ulang hanya perlu kalau sesi Riot benar-benar habis.")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.muted)
            }
        }
    }
}
