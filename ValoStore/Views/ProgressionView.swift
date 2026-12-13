import SwiftUI

struct ProgressionView: View {
    @EnvironmentObject private var store: AppStore
    @State private var selectedChapter: Int?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let progression = store.progression {
                    header(progression)
                    chaptersSection(progression)
                    missionsSection(progression)
                } else if store.session == nil {
                    EmptyStateView(text: "Login Riot dulu untuk melihat Battle Pass dan misi.")
                } else {
                    EmptyStateView(text: "Data progression belum tersedia. Tarik untuk menyinkronkan ulang.")
                }
            }
            .padding(14)
        }
        .navigationTitle("Progres")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await store.refresh() }
    }

    private func header(_ p: ProgressionInfo) -> some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(p.seasonName.isEmpty ? "Battle Pass" : p.seasonName)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundColor(Palette.text)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Level \(p.level)")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundColor(Palette.text)
                    if p.totalLevels > 0 {
                        Text("/ \(p.totalLevels)")
                            .font(.system(size: 14))
                            .foregroundColor(Palette.muted)
                    }
                    Spacer()
                    Text("Bab \(p.chapter)")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Palette.muted)
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.08))
                        Capsule()
                            .fill(Color(hex: "facc15"))
                            .frame(width: geo.size.width * progressFraction(p))
                    }
                }
                .frame(height: 10)
                HStack {
                    Text("XP ke level berikutnya \(fmtNum(p.xpIntoLevel)) / \(fmtNum(p.xpForLevel))")
                        .font(.system(size: 12))
                        .foregroundColor(Palette.muted)
                    Spacer()
                    Text("Total XP \(fmtNum(p.totalXp))")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(Palette.text)
                }
            }
        }
    }

    private func progressFraction(_ p: ProgressionInfo) -> CGFloat {
        guard p.xpForLevel > 0 else { return 0 }
        return min(max(CGFloat(p.xpIntoLevel) / CGFloat(p.xpForLevel), 0), 1)
    }

    private func chaptersSection(_ p: ProgressionInfo) -> some View {
        let activeChapter = selectedChapter ?? p.chapter
        let chapter = p.chapters.first(where: { $0.index == activeChapter }) ?? p.currentChapterRewards
        return VStack(alignment: .leading, spacing: 12) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(p.chapters) { ch in
                        Button(ch.isEpilogue ? "Epilog" : "\(ch.index)") {
                            selectedChapter = ch.index
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(activeChapter == ch.index ? .black : Palette.text)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 7)
                        .background(activeChapter == ch.index ? Color(hex: "facc15") : Color.white.opacity(0.06))
                        .clipShape(Capsule())
                    }
                }
            }

            if let chapter {
                if !chapter.premium.isEmpty {
                    Text("Hadiah Premium")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Palette.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(chapter.premium) { reward in
                                RewardCard(reward: reward)
                            }
                        }
                    }
                }
                if !chapter.free.isEmpty {
                    Text("Hadiah Gratis")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Palette.text)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(chapter.free) { reward in
                                RewardCard(reward: reward)
                            }
                        }
                    }
                }
            }
        }
    }

    private func missionsSection(_ p: ProgressionInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Misi")
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(Palette.text)
            if p.missions.isEmpty {
                EmptyStateView(text: "Tidak ada misi aktif.")
            } else {
                ForEach(p.missions) { mission in
                    GlassCard {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(mission.title)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(Palette.text)
                                    .lineLimit(2)
                                Spacer()
                                if mission.complete {
                                    Image(systemName: "checkmark.circle.fill")
                                        .foregroundColor(Palette.green)
                                }
                            }
                            Text("\(mission.isWeekly ? "Misi mingguan" : "Misi harian") • XP +\(fmtNum(mission.xp))")
                                .font(.system(size: 11))
                                .foregroundColor(Palette.muted)
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.white.opacity(0.08))
                                    Capsule()
                                        .fill(Palette.accent)
                                        .frame(width: geo.size.width * missionFraction(mission))
                                }
                            }
                            .frame(height: 7)
                            Text("Kemajuan: \(fmtNum(mission.progress)) / \(fmtNum(mission.goal))")
                                .font(.system(size: 11))
                                .foregroundColor(Palette.muted)
                        }
                    }
                }
            }
        }
    }

    private func missionFraction(_ m: MissionInfo) -> CGFloat {
        guard m.goal > 0 else { return 0 }
        return min(max(CGFloat(m.progress) / CGFloat(m.goal), 0), 1)
    }
}

private struct RewardCard: View {
    let reward: BPReward

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.black.opacity(0.3))
                if let icon = reward.iconUrl, let url = URL(string: icon) {
                    AsyncImage(url: url) { phase in
                        if case .success(let image) = phase {
                            image.resizable().scaledToFit().padding(8)
                        }
                    }
                }
                if !reward.unlocked {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 16))
                        .foregroundColor(Palette.muted)
                        .padding(6)
                        .background(Color.black.opacity(0.55))
                        .clipShape(Circle())
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(4)
                }
            }
            .frame(width: 104, height: 76)

            Text(reward.isPremium ? "Premium Lv.\(reward.level)" : "Gratis")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(reward.isPremium ? Color(hex: "facc15") : Palette.green)
            Text(reward.name)
                .font(.system(size: 10))
                .foregroundColor(Palette.text)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: 104)
        }
        .opacity(reward.unlocked ? 1 : 0.65)
    }
}
