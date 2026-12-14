import SwiftUI

/// Level rating: the player among island rivals, ranked by level then XP.
/// Rivals are local and offline; they climb slowly day by day.
struct Rival: Identifiable {
    let id: Int
    let name: String
    let level: Int
    let xp: Int
    let icon: String
    let color: Color
    var isYou = false
}

enum Rivals {
    static let names = ["LavaLord", "EmberQueen", "Pyroclast", "AshWalker", "MagmaMia", "Obsidian", "VentRider",
                        "Cinderella", "RubyRex", "Fumarole", "BasaltBob", "SulfurSam", "CraterKid", "HotRockHal",
                        "Scoria", "Tephra", "FlareFox", "BlazeBee", "IgnisIvy", "Smoulder", "KilnKing", "Caldera",
                        "GeyserGus", "PumicePip", "FireFern", "Lapilli", "Inferna", "HeatWave", "MoltenMo", "Spark"]
    static let icons = ["flame.fill", "bolt.fill", "crown.fill", "star.fill", "leaf.fill", "drop.fill", "moon.fill", "sun.max.fill"]
    static let colors: [Color] = [M.ruby, M.emerald, M.sapphire, M.amethyst, M.topaz, M.lava, M.ice, M.magma]

    /// Rivals for today. Levels spread from 1 to about 30 and creep up over the days.
    static func today(_ date: Date = Date()) -> [Rival] {
        let ref = Date(timeIntervalSince1970: 1_796_000_000)   // a fixed start in December 2026
        let days = max(0, Int(date.timeIntervalSince(ref) / 86_400))
        return names.enumerated().map { i, name in
            let h = abs(name.hashValue2)
            let base = 1 + (h % 26)
            let pace = 2 + (h / 7) % 5                          // levels every few days
            let lvl = min(60, base + days / pace)
            let xp = (h / 13) % (80 + (lvl - 1) * 110)
            return Rival(id: i, name: name, level: lvl, xp: xp, icon: icons[h % icons.count], color: colors[(h / 3) % colors.count])
        }
    }
}

private extension String {
    /// Stable across launches, unlike `hashValue`.
    var hashValue2: Int { unicodeScalars.reduce(5381) { ($0 &* 33 &+ Int($1.value)) & 0x7FFFFFFF } }
}

struct RanksPage: View {
    @Environment(Store.self) private var store

    var board: [Rival] {
        var all = Rivals.today()
        all.append(Rival(id: -1, name: "You", level: store.s.level, xp: store.s.xp, icon: "person.fill", color: M.gold, isYou: true))
        return all.sorted { ($0.level, $0.xp) > ($1.level, $1.xp) }
    }

    var body: some View {
        let list = board
        let me = (list.firstIndex { $0.isYou } ?? 0) + 1
        VStack(spacing: 12) {
            PageHeader(title: "Ranks", subtitle: "Level rating of the island")
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 8) {
                        yourCard(rank: me, total: list.count, ahead: me > 1 ? list[me - 2] : nil)
                            .onTapGesture { withAnimation { proxy.scrollTo(-1, anchor: .center) } }
                            .padding(.bottom, 6)
                        podium(Array(list.prefix(3)))
                            .padding(.bottom, 6)
                        ForEach(Array(list.enumerated().dropFirst(3)), id: \.element.id) { i, r in
                            row(r, rank: i + 1).id(r.id)
                        }
                        Text("Level up by playing island games and casino spins. Rivals climb a little every day.")
                            .font(F.body(12)).foregroundStyle(M.ash).multilineTextAlignment(.center)
                            .padding(.horizontal, 20)
                            .padding(.top, 6)
                    }
                    .padding(.horizontal, 16)
                }
            }
        }
    }

    func yourCard(rank: Int, total: Int, ahead: Rival?) -> some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(LinearGradient(colors: [M.goldHi, M.gold, M.goldDeep], startPoint: .top, endPoint: .bottom))
                Text("#\(rank)").font(F.display(22)).foregroundStyle(M.crust)
            }
            .frame(width: 66, height: 66)
            .shadow(color: M.lava.opacity(0.6), radius: 10)
            VStack(alignment: .leading, spacing: 4) {
                Text("YOUR RANK").font(F.caps(10)).foregroundStyle(M.ash)
                Text("Level \(store.s.level) · #\(rank) of \(total)").font(F.heavy(17)).foregroundStyle(.white)
                if let a = ahead {
                    Text(a.level == store.s.level ? "\(a.xp - store.s.xp + 1) XP more to pass \(a.name)" : "Reach level \(a.level) to catch \(a.name)")
                        .font(F.body(12)).foregroundStyle(M.ember)
                } else {
                    Text("You rule the island!").font(F.body(12)).foregroundStyle(M.gold)
                }
            }
            Spacer(minLength: 0)
        }
        .slab(radius: 20, rim: M.gold, padding: 14)
    }

    func podium(_ top: [Rival]) -> some View {
        HStack(alignment: .bottom, spacing: 10) {
            ForEach([1, 0, 2], id: \.self) { i in
                if i < top.count {
                    let r = top[i]
                    VStack(spacing: 6) {
                        if i == 0 {
                            Image(systemName: "crown.fill").font(.system(size: 22, weight: .black))
                                .foregroundStyle(LinearGradient(colors: [M.goldHi, M.gold], startPoint: .top, endPoint: .bottom))
                                .shadow(color: M.lava, radius: 6)
                        }
                        avatar(r, size: i == 0 ? 64 : 52)
                        Text(r.name).font(F.heavy(12)).foregroundStyle(r.isYou ? M.gold : .white).lineLimit(1).minimumScaleFactor(0.7)
                        Text("LVL \(r.level)").font(F.caps(10)).foregroundStyle(M.ember)
                        ZStack {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(LinearGradient(colors: [[M.gold, M.ash, M.lava][i].opacity(0.85), Color(hex: 0x2A0C3A)], startPoint: .top, endPoint: .bottom))
                            Text("\(i + 1)").font(F.display(26)).moltenWhite()
                        }
                        .frame(height: [92, 66, 50][i])
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .padding(.top, 6)
    }

    func row(_ r: Rival, rank: Int) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)").font(F.display(16)).foregroundStyle(r.isYou ? M.gold : M.ash).frame(width: 32)
            avatar(r, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                Text(r.isYou ? "You" : r.name).font(F.heavy(15)).foregroundStyle(r.isYou ? M.gold : .white)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.5))
                        Capsule().fill(LinearGradient(colors: [M.ember, M.magma], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(4, g.size.width * Double(r.xp) / Double(80 + (r.level - 1) * 110)))
                    }
                }
                .frame(height: 5)
            }
            Spacer(minLength: 0)
            VStack(spacing: 0) {
                Text("LVL").font(F.caps(8)).foregroundStyle(M.ash)
                Text("\(r.level)").font(F.display(18)).molten()
            }
            .frame(width: 44)
        }
        .slab(radius: 16, rim: r.isYou ? M.gold : M.lava.opacity(0.3), padding: 10)
        .scaleEffect(r.isYou ? 1.02 : 1)
    }

    func avatar(_ r: Rival, size: CGFloat) -> some View {
        RuneBadge(icon: r.icon, color: r.color, lit: r.isYou)
            .frame(width: size, height: size)
    }
}
