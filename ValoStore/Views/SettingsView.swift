import SwiftUI
import UIKit

/// "Pengaturan dalam game" (gaya VST): profil, perlengkapan, mouse, crosshair.
/// Semua read-only — aplikasi tidak menulis apa pun ke akun Riot.
struct SettingsView: View {
    @EnvironmentObject private var store: AppStore
    @State private var subTab: Int = 0

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Picker("Bagian", selection: $subTab) {
                    Text("Profil").tag(0)
                    Text("Perlengkapan").tag(1)
                    Text("Mouse").tag(2)
                    Text("Crosshair").tag(3)
                }
                .pickerStyle(.segmented)

                if store.session == nil {
                    EmptyStateView(text: "Login Riot dulu untuk melihat pengaturan dalam game.")
                } else {
                    switch subTab {
                    case 0: profileSection
                    case 1: loadoutSection
                    case 2: mouseSection
                    default: crosshairSection
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
        .navigationTitle("Pengaturan dalam game")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refresh() }
    }

    // MARK: Profil

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Kartu Pemain")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Palette.text)
                    if let art = store.profile?.cardLargeArt, let url = URL(string: art) {
                        AsyncImage(url: url) { phase in
                            if case .success(let image) = phase {
                                image.resizable().scaledToFit().frame(height: 220)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    } else {
                        EmptyStateView(text: "Kartu pemain belum termuat.")
                    }
                    HStack(spacing: 10) {
                        if let small = store.profile?.cardSmallArt, let url = URL(string: small) {
                            AsyncImage(url: url) { phase in
                                if case .success(let image) = phase {
                                    image.resizable().scaledToFill()
                                }
                            }
                            .frame(width: 46, height: 46)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Ikon pemain")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(Palette.text)
                            if let level = store.profile?.accountLevel, level > 0 {
                                Text("Level akun \(level)")
                                    .font(.system(size: 11))
                                    .foregroundColor(Palette.muted)
                            }
                        }
                        Spacer()
                        if let border = store.profile?.levelBorderIcon, let url = URL(string: border) {
                            AsyncImage(url: url) { phase in
                                if case .success(let image) = phase {
                                    image.resizable().scaledToFit()
                                }
                            }
                            .frame(width: 54, height: 54)
                        }
                    }
                }
            }

            GlassCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Pratinjau dalam game")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Palette.text)
                    ZStack(alignment: .bottomLeading) {
                        if let art = store.profile?.cardWideArt, let url = URL(string: art) {
                            GeometryReader { geo in
                                AsyncImage(url: url) { phase in
                                    if case .success(let image) = phase {
                                        image.resizable().scaledToFill()
                                            .frame(width: geo.size.width, height: 120)
                                            .clipped()
                                    }
                                }
                            }
                            .frame(height: 120)
                        } else {
                            Color.black.opacity(0.3).frame(height: 120)
                        }
                        LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .center, endPoint: .bottom)
                        HStack(spacing: 10) {
                            if let small = store.profile?.cardSmallArt, let url = URL(string: small) {
                                AsyncImage(url: url) { phase in
                                    if case .success(let image) = phase {
                                        image.resizable().scaledToFill()
                                    }
                                }
                                .frame(width: 40, height: 40)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            VStack(alignment: .leading, spacing: 1) {
                                Text(store.session?.riotId ?? "")
                                    .font(.system(size: 13, weight: .bold))
                                    .foregroundColor(.white)
                                if let title = store.profile?.titleText, !title.isEmpty {
                                    Text(title)
                                        .font(.system(size: 11))
                                        .foregroundColor(.white.opacity(0.85))
                                }
                            }
                        }
                        .padding(10)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
        }
    }

    // MARK: Perlengkapan

    private var loadoutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let loadout = store.loadout {
                GlassCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Spray & FLEX")
                            .font(.system(size: 13, weight: .bold))
                            .foregroundColor(Palette.text)
                        HStack(spacing: 12) {
                            ForEach(Array(loadout.sprayIcons.enumerated()), id: \.offset) { _, icon in
                                ZStack {
                                    Circle().fill(Color.black.opacity(0.3))
                                    if let icon, let url = URL(string: icon) {
                                        AsyncImage(url: url) { phase in
                                            if case .success(let image) = phase {
                                                image.resizable().scaledToFit().padding(6)
                                            }
                                        }
                                    }
                                }
                                .frame(width: 62, height: 62)
                            }
                        }
                    }
                }

                ForEach(weaponGroups(loadout.guns), id: \.name) { group in
                    Text(group.name)
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Palette.text)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 10)], spacing: 10) {
                        ForEach(group.guns) { gun in
                            GunCard(gun: gun)
                        }
                    }
                }
            } else {
                EmptyStateView(text: "Perlengkapan belum termuat. Tarik untuk menyinkronkan ulang.")
            }
        }
    }

    private func weaponGroups(_ guns: [LoadoutGun]) -> [(name: String, guns: [LoadoutGun])] {
        let categories: [(String, [String])] = [
            ("Pistol", ["Classic", "Shorty", "Frenzy", "Ghost", "Sheriff"]),
            ("SMG", ["Stinger", "Spectre"]),
            ("Shotgun", ["Bucky", "Judge"]),
            ("Rifle", ["Bulldog", "Guardian", "Phantom", "Vandal"]),
            ("Sniper", ["Marshal", "Outlaw", "Operator"]),
            ("Heavy", ["Ares", "Odin"]),
            ("Melee", ["Melee"]),
        ]
        var groups: [(String, [LoadoutGun])] = []
        var used = Set<String>()
        for (name, weapons) in categories {
            let matched = guns.filter { weapons.contains($0.weaponName) }
            if !matched.isEmpty {
                groups.append((name, matched))
                matched.forEach { used.insert($0.id) }
            }
        }
        let rest = guns.filter { !used.contains($0.id) }
        if !rest.isEmpty { groups.append(("Lainnya", rest)) }
        return groups
    }

    // MARK: Mouse

    private var mouseSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let settings = store.playerSettings, settings.mouseSensitivity != nil {
                sensitivityCard(title: "Sensitivitas bidikan", value: settings.mouseSensitivity)
                sensitivityCard(title: "Pengali sensitivitas scope", value: settings.scopedMultiplier)
                sensitivityCard(title: "Pengali sensitivitas ADS", value: settings.adsMultiplier)
                Text("Nilai dibaca dari pengaturan akun Riot (read-only). Ubah di dalam game bila perlu.")
                    .font(.system(size: 11))
                    .foregroundColor(Palette.muted)
            } else {
                SettingsEmptyState(what: "mouse")
            }
        }
    }

    private func sensitivityCard(title: String, value: Double?) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(title)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(Palette.text)
                    Spacer()
                    Text(value.map { String(format: "%.3f", $0) } ?? "—")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Palette.text)
                        .monospacedDigit()
                }
                if let value {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.08))
                            Capsule()
                                .fill(Palette.accent)
                                .frame(width: geo.size.width * min(max(CGFloat(value) / 2.0, 0), 1))
                        }
                    }
                    .frame(height: 7)
                }
            }
        }
    }

    // MARK: Crosshair

    private var crosshairSection: some View {
        CrosshairSection()
    }
}

/// Bedakan gagal ambil dari server vs data memang tidak ada,
/// supaya penyebabnya jelas dan bisa dicoba lagi.
private struct SettingsEmptyState: View {
    @EnvironmentObject private var store: AppStore
    let what: String

    var body: some View {
        VStack(spacing: 12) {
            if store.playerSettings == nil {
                EmptyStateView(text: store.playerSettingsError.map {
                    "Gagal membaca pengaturan \(what) dari server Riot: \($0)"
                } ?? "Pengaturan \(what) belum termuat.")
            } else {
                EmptyStateView(text: "Data \(what) tidak ditemukan di pengaturan akun ini.")
            }
            Button {
                Task { await store.refresh() }
            } label: {
                Label("Coba lagi", systemImage: "arrow.clockwise")
                    .font(.system(size: 13, weight: .semibold))
            }
            .buttonStyle(.glass)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct GunCard: View {
    let gun: LoadoutGun

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(gun.weaponName)
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(Palette.text)
            ZStack {
                RoundedRectangle(cornerRadius: 10).fill(Color.black.opacity(0.3))
                if let icon = gun.skinIconUrl, let url = URL(string: icon) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFit().padding(8)
                        }
                    }
                }
            }
            .frame(height: 64)
            Text(gun.skinName)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Palette.text)
                .lineLimit(1)
            HStack(spacing: 6) {
                if let buddy = gun.buddyIconUrl, let url = URL(string: buddy) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFit()
                        }
                    }
                    .frame(width: 20, height: 20)
                    Text("Gantungan terpasang")
                        .font(.system(size: 10))
                        .foregroundColor(Palette.muted)
                } else {
                    Text("Tanpa gantungan senjata")
                        .font(.system(size: 10))
                        .foregroundColor(Palette.muted)
                }
            }
        }
        .padding(10)
        .glassEffect(.regular.tint(Palette.card.opacity(0.55)), in: .rect(cornerRadius: 14))
    }
}

// MARK: - Crosshair

private struct CrosshairSection: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedId: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let settings = store.playerSettings, !settings.crosshairs.isEmpty {
                let selected = settings.crosshairs.first(where: { $0.id == selectedId })
                    ?? settings.crosshairs.first(where: { $0.isActive })
                    ?? settings.crosshairs[0]

                CrosshairPreview(profile: selected)
                    .frame(height: 190)
                    .clipShape(RoundedRectangle(cornerRadius: 16))

                Text("Profil crosshair \(selected.id + 1) / \(settings.crosshairs.count)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Palette.muted)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(settings.crosshairs) { profile in
                            Button {
                                selectedId = profile.id
                            } label: {
                                VStack(spacing: 4) {
                                    CrosshairPreview(profile: profile, mini: true)
                                        .frame(width: 74, height: 54)
                                        .clipShape(RoundedRectangle(cornerRadius: 9))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 9)
                                                .stroke(selected.id == profile.id ? Palette.accent : Palette.border, lineWidth: 1.5)
                                        )
                                    Text(profile.name)
                                        .font(.system(size: 9))
                                        .foregroundColor(Palette.muted)
                                        .lineLimit(1)
                                        .frame(width: 74)
                                    if profile.isActive {
                                        Text("Sedang digunakan")
                                            .font(.system(size: 8, weight: .bold))
                                            .foregroundColor(Palette.green)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }

                GlassCard {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(selected.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(Palette.text)
                            Spacer()
                            Circle()
                                .fill(Color(hex: selected.colorHex))
                                .frame(width: 16, height: 16)
                                .overlay(Circle().stroke(Palette.border, lineWidth: 1))
                        }
                        Text("Garis dalam: panjang \(num(selected.innerLength)), tebal \(num(selected.innerThickness)), offset \(num(selected.innerOffset)), opasitas \(num(selected.innerOpacity))")
                            .font(.system(size: 11))
                            .foregroundColor(Palette.muted)
                        Text("Titik tengah: \(selected.centerDot ? "nyala" : "mati") • Garis luar: \(selected.outerShow ? "nyala" : "mati") • Outline: \(selected.outlines ? "nyala" : "mati")")
                            .font(.system(size: 11))
                            .foregroundColor(Palette.muted)
                        Divider().overlay(Palette.border.opacity(0.5))
                        Text("Kode crosshair")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Palette.muted)
                        Text(selected.code)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(Palette.text)
                            .textSelection(.enabled)
                        Button {
                            UIPasteboard.general.string = selected.code
                        } label: {
                            HStack {
                                Image(systemName: "doc.on.doc")
                                Text("Salin kode")
                                    .font(.system(size: 13, weight: .bold))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.glass)
                    }
                }
            } else {
                SettingsEmptyState(what: "crosshair")
            }
        }
    }

    private func num(_ v: Double) -> String {
        v == v.rounded() ? "\(Int(v))" : String(format: "%.2f", v)
    }
}

private struct CrosshairPreview: View {
    let profile: CrosshairProfile
    var mini: Bool = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [Color(hex: "3a3f3a"), Color(hex: "23261f")],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let scale: CGFloat = mini ? 1.1 : 2.2
                let color = Color(hex: profile.colorHex)

                func drawLine(_ rect: CGRect, _ c: Color) {
                    context.fill(Path(rect), with: .color(c))
                }
                func drawSet(length: Double, thickness: Double, offset: Double, opacity: Double) {
                    let len = CGFloat(length) * scale
                    let th = max(CGFloat(thickness) * scale, 1)
                    let off = CGFloat(offset) * scale
                    let c = color.opacity(opacity)
                    if profile.outlines {
                        let oTh = th + CGFloat(profile.outlineThickness) * scale
                        let oc = Color.black.opacity(profile.outlineOpacity)
                        drawLine(CGRect(x: center.x - oTh / 2, y: center.y - off - len - 1, width: oTh, height: len + 2), oc)
                        drawLine(CGRect(x: center.x - oTh / 2, y: center.y + off - 1, width: oTh, height: len + 2), oc)
                        drawLine(CGRect(x: center.x - off - len - 1, y: center.y - oTh / 2, width: len + 2, height: oTh), oc)
                        drawLine(CGRect(x: center.x + off - 1, y: center.y - oTh / 2, width: len + 2, height: oTh), oc)
                    }
                    drawLine(CGRect(x: center.x - th / 2, y: center.y - off - len, width: th, height: len), c)
                    drawLine(CGRect(x: center.x - th / 2, y: center.y + off, width: th, height: len), c)
                    drawLine(CGRect(x: center.x - off - len, y: center.y - th / 2, width: len, height: th), c)
                    drawLine(CGRect(x: center.x + off, y: center.y - th / 2, width: len, height: th), c)
                }

                if profile.outerShow {
                    drawSet(length: profile.outerLength, thickness: profile.outerThickness, offset: profile.outerOffset, opacity: profile.outerOpacity)
                }
                if profile.innerShow {
                    drawSet(length: profile.innerLength, thickness: profile.innerThickness, offset: profile.innerOffset, opacity: profile.innerOpacity)
                }
                if profile.centerDot {
                    let d = max(CGFloat(profile.centerDotThickness) * scale, 1.5)
                    context.fill(
                        Path(CGRect(x: center.x - d / 2, y: center.y - d / 2, width: d, height: d)),
                        with: .color(color.opacity(profile.centerDotOpacity))
                    )
                }
            }
        }
    }
}
