import SwiftUI
import UIKit

struct ProfileView: View {
    @EnvironmentObject private var store: AppStore
    @State private var redirectUrl = ""
    @State private var showLogin = false
    @State private var loginForNewAccount = false

    private var appVersion: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Profil")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(Palette.text)

                    if let error = store.errorMessage {
                        ErrorBanner(message: error)
                    }

                    accountCard
                    if store.session != nil {
                        progressionCard
                    }
                    settingsCard
                    notificationCard
                    if store.session == nil || store.accounts.isEmpty {
                        loginCard
                    } else {
                        accountsCard
                    }
                    appCard
                }
                .padding(14)
            }
            .refreshable { await store.refresh() }
        }
        .sheet(isPresented: $showLogin) {
            RiotLoginView(clearWebDataFirst: loginForNewAccount) { capturedUrl, cookies in
                Task { await store.connect(redirectUrl: capturedUrl, cookies: cookies) }
            }
        }
    }

    // MARK: Kartu akun (gaya VST)

    private var accountCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    if let art = store.profile?.cardSmallArt, let url = URL(string: art) {
                        AsyncImage(url: url) { phase in
                            switch phase {
                            case .success(let image): image.resizable().scaledToFill()
                            default: Color.black.opacity(0.3)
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
                        HStack(spacing: 4) {
                            Text(store.session?.riotId ?? "Belum Login Riot")
                                .font(.system(size: 17, weight: .bold))
                                .foregroundColor(Palette.text)
                            if store.accounts.count > 1 {
                                Menu {
                                    ForEach(store.accounts) { account in
                                        Button {
                                            Task { await store.switchAccount(puuid: account.puuid) }
                                        } label: {
                                            Label(account.riotId ?? account.puuid, systemImage: account.puuid == store.session?.puuid ? "checkmark" : "person")
                                        }
                                    }
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundColor(Palette.muted)
                                }
                            }
                        }
                        Text("Wilayah: \((store.session?.region ?? "ap").uppercased())")
                            .font(.system(size: 12))
                            .foregroundColor(Palette.muted)
                    }
                    Spacer()
                    if store.session != nil {
                        Button {
                            Task { await store.logout() }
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
                                if case .success(let image) = phase {
                                    image.resizable().scaledToFit()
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
                        if let level = profile.accountLevel, level > 0 {
                            Text("Level \(level)")
                                .font(.system(size: 12))
                                .foregroundColor(Palette.muted)
                        }
                    }
                }

                if let wallet = store.wallet {
                    HStack(spacing: 20) {
                        balanceItem(label: "VP", value: wallet.vp, icon: store.catalogs?.vpIcon)
                        balanceItem(label: "RP", value: wallet.rp, icon: store.catalogs?.rpIcon)
                        balanceItem(label: "KC", value: wallet.kc, icon: store.catalogs?.kcIcon)
                    }
                }
            }
        }
    }

    private func balanceItem(label: String, value: Int, icon: String?) -> some View {
        HStack(spacing: 6) {
            CurrencyIconView(iconUrl: icon, currency: label, size: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(fmtNum(value))
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(Palette.text)
                Text(label)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(Palette.muted)
            }
        }
    }

    // MARK: Progres

    private var progressionCard: some View {
        NavigationLink {
            ProgressionView()
        } label: {
            GlassCard {
                HStack(spacing: 12) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.system(size: 20))
                        .foregroundColor(Color(hex: "facc15"))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Progres & Battle Pass")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                        if let p = store.progression {
                            Text("Level \(p.level)\(p.totalLevels > 0 ? " / \(p.totalLevels)" : "") • \(p.missions.filter { !$0.complete }.count) misi aktif")
                                .font(.system(size: 12))
                                .foregroundColor(Palette.muted)
                        } else {
                            Text("Battle Pass dan misi harian/mingguan")
                                .font(.system(size: 12))
                                .foregroundColor(Palette.muted)
                        }
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Palette.muted)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Pengaturan dalam game

    private var settingsCard: some View {
        NavigationLink {
            SettingsView()
        } label: {
            GlassCard {
                HStack(spacing: 12) {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 20))
                        .foregroundColor(Palette.accentSoft)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Pengaturan dalam game")
                            .font(.system(size: 15, weight: .bold))
                            .foregroundColor(Palette.text)
                        Text("Kartu pemain, perlengkapan, mouse, crosshair")
                            .font(.system(size: 12))
                            .foregroundColor(Palette.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(Palette.muted)
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: Notifikasi

    private var notificationCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Notifikasi")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)

                Toggle(isOn: Binding(
                    get: { store.notifMaster },
                    set: { value in Task { await store.setNotifMaster(value) } }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Semua notifikasi")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(Palette.text)
                        Text("Kalau pengecekan toko otomatis gagal, kamu dapat notifikasi \"🚨 Periksa toko di aplikasi\"")
                            .font(.system(size: 11))
                            .foregroundColor(Palette.muted)
                    }
                }
                .tint(Palette.accent)

                if store.notifMaster {
                    Toggle("Pengingat toko harian (07:05)", isOn: Binding(
                        get: { store.reminderEnabled },
                        set: { value in Task { await store.setReminder(value) } }
                    ))
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text)
                    .tint(Palette.accent)

                    Toggle("Skin wishlist muncul di toko", isOn: Binding(
                        get: { store.notifWishlist },
                        set: { store.setNotifWishlist($0) }
                    ))
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text)
                    .tint(Palette.accent)

                    Toggle("Night Market dibuka", isOn: Binding(
                        get: { store.notifNightMarket },
                        set: { store.setNotifNightMarket($0) }
                    ))
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text)
                    .tint(Palette.accent)

                    Toggle("Pengecekan toko gagal", isOn: Binding(
                        get: { store.notifFailure },
                        set: { store.setNotifFailure($0) }
                    ))
                    .font(.system(size: 13))
                    .foregroundColor(Palette.text)
                    .tint(Palette.accent)
                }
            }
        }
    }

    // MARK: Akun

    private var accountsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Akun Riot")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)

                ForEach(store.accounts) { account in
                    HStack(spacing: 10) {
                        Image(systemName: account.puuid == store.session?.puuid ? "checkmark.circle.fill" : "circle")
                            .foregroundColor(account.puuid == store.session?.puuid ? Palette.accent : Palette.muted)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(account.riotId ?? "Akun Riot")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundColor(Palette.text)
                            Text("Wilayah \(account.region.uppercased())")
                                .font(.system(size: 11))
                                .foregroundColor(Palette.muted)
                        }
                        Spacer()
                        if account.puuid != store.session?.puuid {
                            Button("Pakai") {
                                Task { await store.switchAccount(puuid: account.puuid) }
                            }
                            .buttonStyle(.glass)
                            .font(.system(size: 11, weight: .semibold))
                        }
                        Button(role: .destructive) {
                            Task { await store.removeAccount(puuid: account.puuid) }
                        } label: {
                            Image(systemName: "trash")
                        }
                        .buttonStyle(.glass)
                    }
                }

                Button {
                    loginForNewAccount = true
                    showLogin = true
                } label: {
                    HStack {
                        Image(systemName: "person.badge.plus")
                        Text("Tambah akun Riot")
                            .font(.system(size: 14, weight: .bold))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 5)
                }
                .buttonStyle(.glass)

                Text("Sesi diperbarui otomatis pakai cookie Riot (awet berminggu-minggu). Login ulang hanya perlu kalau sesi Riot benar-benar habis.")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.muted)
            }
        }
    }

    private var loginCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Login Riot")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)

                Button {
                    loginForNewAccount = false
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
            }
        }
    }

    // MARK: Aplikasi

    private var appCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Aplikasi")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)

                Toggle("Mode demo (data contoh)", isOn: Binding(
                    get: { store.forceDemo },
                    set: { value in Task { await store.setForceDemo(value) } }
                ))
                .font(.system(size: 13))
                .foregroundColor(Palette.text)
                .tint(Palette.accent)

                HStack {
                    Text("Versi")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                    Spacer()
                    Text(appVersion)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Palette.text)
                }

                Text("ValoStore Tracker tidak berafiliasi dengan Riot Games. Token & cookie hanya disimpan di perangkat ini (Keychain) dan hanya dikirim ke server Riot.")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.muted)
            }
        }
    }
}
