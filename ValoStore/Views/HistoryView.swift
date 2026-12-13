import SwiftUI

struct HistoryView: View {
    @EnvironmentObject private var store: AppStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Catatan Toko Harian")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundColor(Palette.text)
                    Spacer()
                    if !store.history.isEmpty {
                        Button("Hapus semua") {
                            store.clearHistory()
                        }
                        .buttonStyle(.glass)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Palette.accentSoft)
                    }
                }

                if store.history.isEmpty {
                    EmptyStateView(text: "Belum ada catatan live shop. Login di tab Profil untuk mulai mencatat.")
                } else {
                    ForEach(store.history) { entry in
                        HistoryCard(entry: entry)
                    }
                }
            }
            .padding(14)
        }
    }
}

private struct HistoryCard: View {
    let entry: HistoryEntry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(formattedDate(entry.capturedAt)) • \(entry.region.uppercased())")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(Palette.muted)
            ForEach(entry.offers) { offer in
                HStack {
                    Text(offer.displayName)
                        .font(.system(size: 13))
                        .foregroundColor(Palette.text)
                        .lineLimit(1)
                    Spacer()
                    Text("\(fmtNum(offer.costVp)) VP")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Palette.accentSoft)
                }
            }
        }
        .padding(12)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    private func formattedDate(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "id_ID")
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: date)
    }
}
