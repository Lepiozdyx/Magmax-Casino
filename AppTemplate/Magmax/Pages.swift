import SwiftUI

// MARK: - Quests

struct QuestsPage: View {
    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Quests", subtitle: "New trials every day at midnight")
            ScrollView {
                LazyVStack(spacing: 14) {
                    QuestChest()
                    ForEach(Quest.all) { q in QuestCard(q: q) }
                    QuestStats()
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
        }
    }
}

private struct QuestChest: View {
    @Environment(Store.self) private var store

    var body: some View {
        let done = store.s.claimed.count
        let ready = store.allClaimed && !store.s.chest
        HStack(spacing: 14) {
            ZStack {
                if ready { Rays(color: M.gold, count: 12).frame(width: 110, height: 110) }
                Image(systemName: store.s.chest ? "shippingbox.fill" : "shippingbox")
                    .font(.system(size: 40, weight: .black))
                    .foregroundStyle(LinearGradient(colors: [M.goldHi, M.goldDeep], startPoint: .top, endPoint: .bottom))
                    .shadow(color: M.lava, radius: ready ? 12 : 0)
            }
            .frame(width: 72, height: 72)
            VStack(alignment: .leading, spacing: 6) {
                Text("MAGMA CHEST").font(F.display(16)).molten()
                Text(store.s.chest ? "Opened today. Come back tomorrow!" : "Finish all 4 quests to open it")
                    .font(F.body(12)).foregroundStyle(M.ash)
                HStack(spacing: 5) {
                    ForEach(0..<Quest.all.count, id: \.self) { i in
                        Capsule().fill(i < done ? AnyShapeStyle(LinearGradient(colors: [M.ember, M.magma], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.black.opacity(0.5)))
                            .frame(height: 8)
                    }
                }
            }
            if ready {
                Button {
                    store.claimChest(from: CGPoint(x: UIScreen.main.bounds.midX, y: 200))
                } label: {
                    VStack(spacing: 0) { Text("OPEN"); Text(short(Store.chestReward)).font(F.display(11)) }
                }
                .buttonStyle(LavaButton())
            }
        }
        .slab(radius: 22, rim: ready ? M.gold : M.lava.opacity(0.5))
    }
}

private struct QuestStats: View {
    @Environment(Store.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("YOUR LEGEND").font(F.display(15)).molten()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                stat("gamecontroller.fill", "Games", fmt(store.s.games))
                stat("dollarsign.circle.fill", "Coins won", short(store.s.totalWon))
                stat("crown.fill", "Biggest win", short(store.s.biggestWin))
                stat("circle.hexagongrid.fill", "Casino spins", fmt(store.s.spins))
                stat("mountain.2.fill", "Eruptions", fmt(store.s.eruptions))
                stat("map.fill", "Realms", "\(store.s.built.count)/\(RealmDef.all.count)")
            }
        }
        .slab(radius: 22, rim: M.violet)
    }

    private func stat(_ icon: String, _ t: String, _ v: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundStyle(M.ember).frame(width: 22)
            VStack(alignment: .leading, spacing: 0) {
                Text(v).font(F.display(16)).foregroundStyle(.white)
                Text(t).font(F.body(11)).foregroundStyle(M.ash)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.black.opacity(0.3)))
    }
}

struct QuestCard: View {
    @Environment(Store.self) private var store
    let q: Quest

    var body: some View {
        let prog = store.progress(q)
        let done = store.s.claimed.contains(q.id)
        let can = store.canClaim(q)
        HStack(spacing: 12) {
            Image(systemName: q.icon)
                .font(.system(size: 20, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 46, height: 46)
                .background(RoundedRectangle(cornerRadius: 12).fill(LinearGradient(colors: done ? [M.rockHi, M.rock] : [M.lava, M.magma], startPoint: .top, endPoint: .bottom)))
            VStack(alignment: .leading, spacing: 6) {
                Text(q.title).font(F.heavy(15)).foregroundStyle(done ? M.ash : .white)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.5))
                        Capsule().fill(LinearGradient(colors: [M.ember, M.magma], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(6, g.size.width * Double(prog) / Double(q.goal)))
                    }
                }
                .frame(height: 8)
                Text("\(short(prog)) / \(short(q.goal))").font(F.body(11)).foregroundStyle(M.ash)
            }
            if done {
                Image(systemName: "checkmark.seal.fill").font(.system(size: 28)).foregroundStyle(M.emerald)
                    .frame(width: 80)
            } else {
                Button {
                    store.claim(q, from: CGPoint(x: UIScreen.main.bounds.width - 60, y: 300))
                } label: {
                    HStack(spacing: 3) {
                        CoinIcon(size: 14)
                        Text(q.reward % 1000 == 0 ? "\(q.reward / 1000)K" : String(format: "%.1fK", Double(q.reward) / 1000))
                            .font(F.display(13)).lineLimit(1).fixedSize()
                    }
                    .padding(.horizontal, -8)
                }
                .buttonStyle(can ? LavaButton() : LavaButton.stone)
                .disabled(!can)
                .frame(width: 86)
            }
        }
        .slab(radius: 18, rim: can ? M.gold : M.lava.opacity(0.35), padding: 12)
    }
}

// MARK: - Vault (shop)

struct VaultPage: View {
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var st = store
        VStack(spacing: 12) {
            PageHeader(title: "Vault", subtitle: "Spend coins on lava and guardians")
            Picker("Section", selection: $st.vaultSection) {
                Text("Lava Colors").tag(0)
                Text("Guardians").tag(1)
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, 16)
            ScrollView {
                LazyVStack(spacing: 14) {
                    if store.vaultSection == 0 {
                        ForEach(LavaSkin.all) { SkinCard(skin: $0) }
                    } else {
                        ForEach(Guardian.all) { GuardianCard(g: $0) }
                    }
                    Text("All items are bought with virtual coins only.")
                        .font(F.body(12)).foregroundStyle(M.ash)
                }
                .padding(16)
            }
            .scrollIndicators(.hidden)
        }
    }
}

struct SkinCard: View {
    @Environment(Store.self) private var store
    let skin: LavaSkin

    var body: some View {
        let owned = store.s.skins.contains(skin.id)
        let on = store.s.skin == skin.id
        HStack(spacing: 14) {
            VolcanoArt(realm: RealmDef.all[0], level: 3, lava: skin.lava, hot: skin.hot, animated: false)
                .equatable()
                .frame(width: 110, height: 96)
                .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.35)))
            VStack(alignment: .leading, spacing: 6) {
                Text(skin.name).font(F.heavy(17)).foregroundStyle(.white)
                Text("Recolors every volcano and reel frame").font(F.body(12)).foregroundStyle(M.ash)
                Group {
                    if on {
                        Label("EQUIPPED", systemImage: "checkmark.circle.fill").font(F.caps(11)).foregroundStyle(M.emerald)
                            .padding(.vertical, 10)
                    } else if owned {
                        Button("EQUIP") { store.buy(skin: skin) }.buttonStyle(LavaButton.cool)
                    } else {
                        Button {
                            store.buy(skin: skin)
                        } label: {
                            HStack(spacing: 5) { CoinIcon(size: 16); Text(fmt(skin.price)) }
                        }
                        .buttonStyle(store.s.coins >= skin.price ? LavaButton() : LavaButton.stone)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .slab(radius: 20, rim: on ? M.emerald : skin.lava.opacity(0.7), padding: 12)
    }
}

struct GuardianCard: View {
    @Environment(Store.self) private var store
    let g: Guardian

    var body: some View {
        let owned = store.owns(g.id)
        HStack(spacing: 14) {
            GuardianBadge(kind: g.id, size: 74)
                .frame(width: 96, height: 90)
            VStack(alignment: .leading, spacing: 6) {
                Text(g.name).font(F.heavy(17)).foregroundStyle(.white)
                Text(g.perk).font(F.body(13)).foregroundStyle(M.ember)
                if owned {
                    Label("GUARDING", systemImage: "checkmark.shield.fill").font(F.caps(11)).foregroundStyle(M.emerald)
                        .padding(.vertical, 10)
                } else {
                    Button {
                        store.buy(guardian: g)
                    } label: {
                        HStack(spacing: 5) { CoinIcon(size: 16); Text(fmt(g.price)) }
                    }
                    .buttonStyle(store.s.coins >= g.price ? LavaButton() : LavaButton.stone)
                }
            }
            Spacer(minLength: 0)
        }
        .slab(radius: 20, rim: owned ? M.emerald : M.gold.opacity(0.6), padding: 12)
    }
}

// MARK: - Settings

struct SettingsPage: View {
    @Environment(Store.self) private var store
    @State private var confirmReset = false

    var body: some View {
        VStack(spacing: 0) {
            PageHeader(title: "Settings", subtitle: "Magmax Casino 1.0")
            ScrollView {
                VStack(spacing: 14) {
                    VStack(spacing: 4) {
                        Toggle(isOn: Binding(get: { store.s.haptics }, set: { store.s.haptics = $0; Haptics.on = $0 })) { row("iphone.radiowaves.left.and.right", "Vibration") }
                    }
                    .tint(M.lava)
                    .slab(radius: 20, rim: M.lava.opacity(0.5))

                    VStack(spacing: 10) {
                        Button {
                            store.go(.onboarding)
                        } label: { row("play.rectangle.fill", "Watch the intro again"); Spacer() }
                        .buttonStyle(.plain)
                        Divider().overlay(M.ash.opacity(0.2))
                        Button {
                            confirmReset = true
                        } label: { row("flame.circle.fill", "Start a new island", color: M.magma); Spacer() }
                        .buttonStyle(.plain)
                    }
                    .slab(radius: 20, rim: M.lava.opacity(0.5))

                    VStack(alignment: .leading, spacing: 8) {
                        Text("ABOUT").font(F.display(14)).molten()
                        Text("Magmax Casino is a free social casino game for entertainment. Coins are virtual: they can't be bought, cashed out or exchanged for anything of value. Playing here does not mean you would win at real-money gambling.")
                            .font(F.body(13)).foregroundStyle(M.cream.opacity(0.8))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .slab(radius: 20, rim: M.violet)
                }
                .padding(16)
            }
        }
        .confirmationDialog("Start a new island?", isPresented: $confirmReset, titleVisibility: .visible) {
            Button("Erase progress", role: .destructive) { store.reset() }
        } message: {
            Text("Your coins, realms, guardians and stats will be erased. This can't be undone.")
        }
    }

    func row(_ icon: String, _ t: String, color: Color = M.ember) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 17, weight: .bold)).foregroundStyle(color).frame(width: 26)
            Text(t).font(F.heavy(15)).foregroundStyle(.white)
        }
        .padding(.vertical, 6)
    }
}
