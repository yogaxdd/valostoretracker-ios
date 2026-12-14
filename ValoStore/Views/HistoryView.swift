import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: AppStore
    @State private var displayedMonth: Date = Calendar.jakarta.startOfMonth(for: Date())
    @State private var selectedDay: Date = Calendar.jakarta.startOfDay(for: Date())

    private var calendar: Calendar { Calendar.jakarta }

    private var entriesByDay: [Date: HistoryEntry] {
        var map: [Date: HistoryEntry] = [:]
        for entry in store.accountHistory {
            let day = calendar.startOfDay(for: entry.capturedAt)
            if map[day] == nil { map[day] = entry }
        }
        return map
    }

    private var selectedEntry: HistoryEntry? { entriesByDay[selectedDay] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Catatan Toko Harian")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundColor(Palette.text)

                if let session = store.session {
                    Text(session.riotId ?? "Akun Riot")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Palette.muted)
                }

                GlassCard {
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundColor(Palette.green)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Pencatatan Toko Harian Otomatis")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(Palette.text)
                            Text(store.session == nil ? "Aktif setelah login Riot" : "Aktif — toko dicatat setiap sinkron & refresh background")
                                .font(.system(size: 11))
                                .foregroundColor(Palette.muted)
                        }
                        Spacer()
                        Text(store.session == nil ? "Nonaktif" : "Aktif")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(store.session == nil ? Palette.muted : Palette.green)
                    }
                }

                calendarCard
                statsCard

                VStack(alignment: .leading, spacing: 10) {
                    Text("Toko Harian tanggal \(dayLabel(selectedDay))")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Palette.text)
                    if let entry = selectedEntry {
                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                            ForEach(entry.offers) { offer in
                                HistoryMiniCard(offer: offer, currencyIcon: store.catalogs?.vpIcon)
                            }
                        }
                        Text("Dicatat \(entry.source == "otomatis" ? "otomatis" : "manual") • \(timeLabel(entry.capturedAt)) WIB")
                            .font(.system(size: 11))
                            .foregroundColor(Palette.muted)
                    } else {
                        EmptyStateView(text: "Tidak ada catatan toko untuk tanggal ini.")
                    }
                }

                if !store.accountHistory.isEmpty {
                    Button("Hapus semua catatan akun ini", role: .destructive) {
                        store.clearHistory()
                    }
                    .buttonStyle(.glass)
                    .font(.system(size: 12, weight: .semibold))
                }
            }
            .padding(14)
        }
    }

    // MARK: Kalender

    private var calendarCard: some View {
        GlassCard {
            VStack(spacing: 10) {
                HStack {
                    Button {
                        displayedMonth = calendar.date(byAdding: .month, value: -1, to: displayedMonth) ?? displayedMonth
                    } label: {
                        Image(systemName: "chevron.left")
                    }
                    .buttonStyle(.glass)
                    Spacer()
                    Text(monthLabel(displayedMonth))
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Palette.text)
                    Spacer()
                    Button {
                        displayedMonth = calendar.date(byAdding: .month, value: 1, to: displayedMonth) ?? displayedMonth
                    } label: {
                        Image(systemName: "chevron.right")
                    }
                    .buttonStyle(.glass)
                    Button("\(calendar.component(.day, from: Date()))") {
                        let today = calendar.startOfDay(for: Date())
                        selectedDay = today
                        displayedMonth = calendar.startOfMonth(for: today)
                    }
                    .buttonStyle(.glass)
                    .font(.system(size: 12, weight: .bold))
                }

                HStack {
                    ForEach(["Sen", "Sel", "Rab", "Kam", "Jum", "Sab", "Min"], id: \.self) { day in
                        Text(day)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundColor(Palette.muted)
                            .frame(maxWidth: .infinity)
                    }
                }

                let days = monthDays()
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 7), spacing: 6) {
                    ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                        if let day {
                            let hasData = entriesByDay[day] != nil
                            let isSelected = calendar.isDate(day, inSameDayAs: selectedDay)
                            Button {
                                selectedDay = day
                            } label: {
                                VStack(spacing: 3) {
                                    Text("\(calendar.component(.day, from: day))")
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundColor(Palette.text)
                                    Circle()
                                        .fill(hasData ? Palette.accent : Color.clear)
                                        .frame(width: 5, height: 5)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 9)
                                        .stroke(isSelected ? Palette.accent : Color.clear, lineWidth: 1.5)
                                )
                            }
                            .buttonStyle(.plain)
                        } else {
                            Color.clear.frame(height: 34)
                        }
                    }
                }

                Text("Acuan tanggal: Asia/Jakarta")
                    .font(.system(size: 10))
                    .foregroundColor(Palette.muted)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func monthDays() -> [Date?] {
        guard let range = calendar.range(of: .day, in: .month, for: displayedMonth),
              let first = calendar.date(from: calendar.dateComponents([.year, .month], from: displayedMonth)) else {
            return []
        }
        // Senin = kolom 0
        let weekday = calendar.component(.weekday, from: first) // 1=Min ... 7=Sab
        let leading = (weekday + 5) % 7
        var days: [Date?] = Array(repeating: nil, count: leading)
        for day in range {
            days.append(calendar.date(byAdding: .day, value: day - 1, to: first))
        }
        return days
    }

    private func monthLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "M / yyyy"
        return f.string(from: date)
    }

    private func dayLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.locale = Locale(identifier: "id_ID")
        f.dateFormat = "d MMM yyyy"
        return f.string(from: date)
    }

    private func timeLabel(_ date: Date) -> String {
        let f = DateFormatter()
        f.calendar = calendar
        f.timeZone = calendar.timeZone
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }

    // MARK: Statistik

    private var statsCard: some View {
        let entries = store.accountHistory
        let allOffers = entries.flatMap { $0.offers }
        let uniqueSkins = Set(allOffers.map { $0.displayName }).count
        let wishlistHits = allOffers.filter { store.wishlist.contains($0.displayName) }.count
        var tierCounts: [String: Int] = [:]
        var weaponCounts: [String: Int] = [:]
        for offer in allOffers {
            tierCounts[tierStyle(forLabel: offer.tierLabel, colorHex: offer.tierColorHex).label, default: 0] += 1
            if let weapon = offer.weapon { weaponCounts[weapon, default: 0] += 1 }
        }
        let mostFrequent = Dictionary(grouping: allOffers, by: { $0.displayName })
            .max(by: { $0.value.count < $1.value.count })

        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text("Statistik Catatan")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(Palette.text)
                HStack(spacing: 18) {
                    statItem(label: "Hari tercatat", value: "\(entries.count)")
                    statItem(label: "Skin unik", value: "\(uniqueSkins)")
                    statItem(label: "Wishlist muncul", value: "\(wishlistHits)×")
                }
                if let mostFrequent, mostFrequent.value.count > 1 {
                    Text("Paling sering muncul: \(mostFrequent.key) (\(mostFrequent.value.count)×)")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                }
                if !tierCounts.isEmpty {
                    distribution(title: "Tier", counts: tierCounts, order: ["Ultra", "Exclusive", "Premium", "Deluxe", "Select"])
                }
                if !weaponCounts.isEmpty {
                    distribution(title: "Senjata", counts: weaponCounts, order: weaponCounts.keys.sorted())
                }
            }
        }
    }

    private func statItem(label: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 17, weight: .bold))
                .foregroundColor(Palette.text)
            Text(label)
                .font(.system(size: 10))
                .foregroundColor(Palette.muted)
        }
    }

    private func distribution(title: String, counts: [String: Int], order: [String]) -> some View {
        let maxCount = max(counts.values.max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Palette.muted)
            ForEach(order.filter { counts[$0] != nil }, id: \.self) { key in
                HStack(spacing: 8) {
                    Text(key)
                        .font(.system(size: 11))
                        .foregroundColor(Palette.text)
                        .frame(width: 84, alignment: .leading)
                    GeometryReader { geo in
                        Capsule()
                            .fill(Palette.accent.opacity(0.8))
                            .frame(width: geo.size.width * CGFloat(counts[key] ?? 0) / CGFloat(maxCount), height: 7)
                    }
                    .frame(height: 7)
                    Text("\(counts[key] ?? 0)")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Palette.muted)
                }
            }
        }
    }
}

private struct HistoryMiniCard: View {
    let offer: DailyOffer
    var currencyIcon: String?

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                LinearGradient(
                    colors: [tierStyle(forLabel: offer.tierLabel, colorHex: offer.tierColorHex).top, Color(hex: "141e28")],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                RemoteImage(urlString: offer.displayIcon, height: 64)
                    .padding(8)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(offer.displayName)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundColor(Palette.text)
                    .lineLimit(1)
                HStack(spacing: 4) {
                    CurrencyIconView(iconUrl: currencyIcon, currency: "VP", size: 12)
                    Text("\(fmtNum(offer.costVp)) VP")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(Palette.muted)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background(Color.black.opacity(0.3))
        }
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .glassEffect(.regular.tint(Palette.card.opacity(0.5)), in: .rect(cornerRadius: 12))
    }
}

extension Calendar {
    static var jakarta: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Asia/Jakarta") ?? .current
        cal.locale = Locale(identifier: "id_ID")
        cal.firstWeekday = 2
        return cal
    }

    func startOfMonth(for date: Date) -> Date {
        self.date(from: dateComponents([.year, .month], from: date)) ?? date
    }
}
