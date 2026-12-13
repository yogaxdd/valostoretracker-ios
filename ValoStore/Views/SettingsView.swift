import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: AppStore

    private var appVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0.1"
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Pengaturan")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundColor(Palette.text)

                if let error = store.errorMessage {
                    ErrorBanner(message: error)
                }

                statusCard
                optionsCard
                aboutCard
            }
            .padding(14)
        }
    }

    private var statusCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text("Status koneksi")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                HStack {
                    Circle()
                        .fill(store.isLive ? Palette.green : Color(hex: "facc15"))
                        .frame(width: 9, height: 9)
                    Text(store.isLive ? "Live (\(store.session?.region.uppercased() ?? "AP"))" : "Demo Mode")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(Palette.text)
                }
                if let wallet = store.wallet {
                    Text("Saldo: \(fmtNum(wallet.vp)) VP • \(fmtNum(wallet.rp)) RP • \(fmtNum(wallet.kc)) KC")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                }
                Button {
                    Task { await store.refresh() }
                } label: {
                    HStack {
                        Image(systemName: "arrow.clockwise")
                        Text(store.isLoading ? "Menyinkronkan..." : "Sinkronkan toko sekarang")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                }
                .buttonStyle(.glassProminent)
                .tint(Palette.accent)
                .disabled(store.isLoading)
            }
        }
    }

    private var optionsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                Toggle(isOn: Binding(
                    get: { store.forceDemo },
                    set: { value in Task { await store.setForceDemo(value) } }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Mode Demo")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Palette.text)
                        Text("Tampilkan toko contoh tanpa login Riot.")
                            .font(.system(size: 12))
                            .foregroundColor(Palette.muted)
                    }
                }
                .tint(Palette.accent)

                Divider().overlay(Palette.border)

                Toggle(isOn: Binding(
                    get: { store.reminderEnabled },
                    set: { value in Task { await store.setReminder(value) } }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Pengingat toko harian")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundColor(Palette.text)
                        Text("Notifikasi tiap 07:05 setelah toko reset, plus peringatan kalau skin wishlist muncul di toko.")
                            .font(.system(size: 12))
                            .foregroundColor(Palette.muted)
                    }
                }
                .tint(Palette.accent)
            }
        }
    }

    private var aboutCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 6) {
                Text("Tentang")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                Text("ValoStore Tracker \(appVersion) — penampil toko harian Valorant untuk akunmu sendiri.")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)
                Text("Data skin dari valorant-api.com. Aplikasi fan-made, tidak berafiliasi dengan Riot Games.")
                    .font(.system(size: 12))
                    .foregroundColor(Palette.muted)
            }
        }
    }
}
