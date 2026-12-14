import SwiftUI

/// Home: a horizontal carousel of volcano realms with the heat meter on top
/// and the realm's actions underneath.
struct IslandView: View {
    @Environment(Store.self) private var store

    var body: some View {
        @Bindable var st = store
        let r = RealmDef.all[store.realm]
        VStack(spacing: 10) {
            topBar
            HeatMeter()
                .padding(.horizontal, 16)
            TabView(selection: $st.realm) {
                ForEach(RealmDef.all) { realm in
                    RealmPage(realm: realm).tag(realm.id)
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never))
            .onChange(of: store.realm) { Haptics.soft() }
            RealmDots()
            RealmActions(realm: r)
                .padding(.horizontal, 16)
                .padding(.bottom, 22)
        }
    }

    var topBar: some View {
        HStack(spacing: 6) {
            LevelRing()
            VStack(alignment: .leading, spacing: 0) {
                Text("MAGMAX").font(F.display(18)).molten().lineLimit(1).minimumScaleFactor(0.7)
                Text("CASINO").font(F.caps(9)).tracking(5).foregroundStyle(M.ember)
            }
            .frame(minWidth: 80)
            Spacer(minLength: 0)
            CoinPill()
                .layoutPriority(1)
            Button {
                Haptics.tap()
                store.tab = .settings
            } label: {
                Image(systemName: "gearshape.fill").font(.system(size: 17, weight: .bold)).foregroundStyle(M.gold)
                    .frame(width: 38, height: 38)
                    .background(Circle().fill(Color.black.opacity(0.5)))
                    .overlay(Circle().strokeBorder(M.gold.opacity(0.6), lineWidth: 1.2))
            }
            .buttonStyle(PressScale())
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 16)
        .padding(.top, 4)
    }
}

// MARK: - Heat meter

struct HeatMeter: View {
    @Environment(Store.self) private var store

    var body: some View {
        let full = store.s.heat >= Store.heatMax
        let p = Double(store.s.heat) / Double(Store.heatMax)
        HStack(spacing: 10) {
            Image(systemName: "thermometer.high")
                .font(.system(size: 18, weight: .black))
                .foregroundStyle(LinearGradient(colors: [M.ember, M.magma], startPoint: .top, endPoint: .bottom))
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("VOLCANO HEAT").font(F.caps(10)).foregroundStyle(M.ash)
                    Spacer()
                    Text(full ? "READY!" : "\(store.s.heat)%").font(F.caps(10)).foregroundStyle(full ? M.gold : M.ash)
                }
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.5))
                        Capsule()
                            .fill(LinearGradient(colors: [M.magma, M.lava, M.ember], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(10, g.size.width * p))
                            .overlay(alignment: .trailing) {
                                Circle().fill(.white.opacity(0.8)).frame(width: 6, height: 6).padding(.trailing, 3).blur(radius: 1)
                            }
                            .shadow(color: M.lava.opacity(full ? 0.8 : 0.4), radius: 6)
                            .animation(.spring, value: p)
                    }
                }
                .frame(height: 10)
            }
            if full {
                Button("ERUPT") {
                    store.erupt(from: .zero)
                }
                .buttonStyle(LavaButton())
                .transition(.scale.combined(with: .opacity))
            } else {
                VentButton()
            }
        }
        .slab(radius: 18, rim: full ? M.gold : M.lava.opacity(0.6), padding: 10)
        .animation(.spring(duration: 0.4), value: full)
    }
}

/// Free coins every two hours.
struct VentButton: View {
    @Environment(Store.self) private var store
    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { tl in
            let left = store.ventLeft(at: tl.date)
            Button {
                store.collectVent(from: CGPoint(x: UIScreen.main.bounds.width - 60, y: 130))
            } label: {
                VStack(spacing: 1) {
                    Image(systemName: left == 0 ? "gift.fill" : "hourglass")
                        .font(.system(size: 16, weight: .black))
                    Text(left == 0 ? "FREE" : clock(left)).font(F.caps(8.5)).monospacedDigit()
                }
                .foregroundStyle(left == 0 ? .white : M.ash)
                .frame(width: 56, height: 42)
                .background(RoundedRectangle(cornerRadius: 12).fill(left == 0 ? AnyShapeStyle(LinearGradient(colors: [M.lava, M.magma], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.black.opacity(0.4))))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(left == 0 ? M.gold : M.ash.opacity(0.3), lineWidth: 1.2))
            }
            .buttonStyle(PressScale())
            .disabled(left > 0)
            .accessibilityLabel(left == 0 ? "Collect free coins" : "Free coins in \(clock(left))")
        }
    }

    func clock(_ s: TimeInterval) -> String {
        let t = Int(s)
        return t >= 3600 ? String(format: "%d:%02d:%02d", t / 3600, t / 60 % 60, t % 60) : String(format: "%d:%02d", t / 60, t % 60)
    }
}

// MARK: - Realm page

struct RealmPage: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    var body: some View {
        let lvl = store.level(of: realm.id)
        let locked = store.s.level < realm.level
        let classic = store.s.skin == "classic"
        VStack(spacing: 6) {
            Text(realm.name.uppercased())
                .font(F.display(26)).molten()
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 6) {
                Text(realm.game).font(F.heavy(13)).foregroundStyle(.white)
                Text("·").foregroundStyle(M.ash)
                Text(realm.tagline).font(F.body(12)).foregroundStyle(M.ash)
            }
            ZStack {
                VolcanoArt(realm: realm, level: max(1, lvl), locked: lvl == 0,
                           lava: classic ? nil : store.skin.lava, hot: classic ? nil : store.skin.hot,
                           animated: store.realm == realm.id)
                    .equatable()
                    .mask(LinearGradient(stops: [.init(color: .clear, location: 0), .init(color: .black, location: 0.1),
                                                 .init(color: .black, location: 0.9), .init(color: .clear, location: 1)],
                                         startPoint: .leading, endPoint: .trailing))
                if lvl == 0 {
                    VStack(spacing: 6) {
                        Image(systemName: locked ? "lock.fill" : "hammer.fill")
                            .font(.system(size: 26, weight: .black))
                            .foregroundStyle(.white)
                            .frame(width: 64, height: 64)
                            .background(Circle().fill(locked ? AnyShapeStyle(Color.black.opacity(0.6)) : AnyShapeStyle(LinearGradient(colors: [M.lava, M.magma], startPoint: .top, endPoint: .bottom))))
                            .overlay(Circle().strokeBorder(M.gold, lineWidth: 2))
                        Text(locked ? "REACH LEVEL \(realm.level)" : "READY TO AWAKEN")
                            .font(F.caps(11)).foregroundStyle(M.gold)
                            .padding(.horizontal, 12).padding(.vertical, 5)
                            .background(Capsule().fill(Color.black.opacity(0.6)))
                    }
                    .offset(y: -10)
                }
                GuardianRow()
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 2)
            }
            if lvl > 0 { FlameStars(level: lvl) }
        }
        .padding(.top, 4)
        .contentShape(Rectangle())
        .onTapGesture {
            if lvl > 0 { Haptics.thud(); store.go(.game(realm.id)) }
        }
    }
}

struct FlameStars: View {
    let level: Int
    var body: some View {
        HStack(spacing: 4) {
            ForEach(1...5, id: \.self) { i in
                Image(systemName: "flame.fill")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(i <= level ? AnyShapeStyle(LinearGradient(colors: [M.ember, M.magma], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(M.ash.opacity(0.25)))
            }
        }
        .accessibilityElement().accessibilityLabel("Level \(level) of 5")
    }
}

struct GuardianRow: View {
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Guardian.all.filter { store.owns($0.id) }) { g in
                GuardianBadge(kind: g.id, size: 34)
            }
        }
    }
}

struct GuardianBadge: View {
    let kind: GuardianKind
    var size: CGFloat = 40

    var icon: String {
        switch kind {
        case .salamander: "lizard.fill"
        case .phoenix: "bird.fill"
        case .golem: "shield.lefthalf.filled"
        case .dragon: "flame.circle.fill"
        }
    }

    var colors: [Color] {
        switch kind {
        case .salamander: [Color(hex: 0xFFB347), M.magma]
        case .phoenix: [M.ember, Color(hex: 0xE0218A)]
        case .golem: [Color(hex: 0x9FA3B8), Color(hex: 0x3E4258)]
        case .dragon: [M.ruby, Color(hex: 0x5A0A1A)]
        }
    }

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(M.gold, lineWidth: size * 0.05)
            Image(systemName: icon).font(.system(size: size * 0.46, weight: .black)).foregroundStyle(.white)
                .shadow(color: .black.opacity(0.4), radius: 0, y: 1.5)
        }
        .frame(width: size, height: size)
        .shadow(color: colors[0].opacity(0.6), radius: 6)
    }
}

struct RealmDots: View {
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 8) {
            ForEach(RealmDef.all) { r in
                let on = r.id == store.realm
                let open = store.level(of: r.id) > 0
                Button {
                    withAnimation(.snappy) { store.realm = r.id }
                } label: {
                    Capsule()
                        .fill(on ? AnyShapeStyle(LinearGradient(colors: [M.ember, M.magma], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(open ? M.ash.opacity(0.6) : M.ash.opacity(0.2)))
                        .frame(width: on ? 26 : 9, height: 9)
                        .frame(height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(r.name)
            }
        }
    }
}

// MARK: - Actions under the carousel

struct RealmActions: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    var body: some View {
        let lvl = store.level(of: realm.id)
        let locked = store.s.level < realm.level
        HStack(spacing: 10) {
            if lvl > 0 {
                Button {
                    Haptics.thud()
                    store.go(.game(realm.id))
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "play.fill")
                        Text("PLAY")
                    }
                }
                .buttonStyle(LavaButton(wide: true, big: true))
                if lvl < 5 {
                    let c = realm.upgradeCost(to: lvl + 1)
                    Button {
                        store.upgrade(realm)
                    } label: {
                        VStack(spacing: 2) {
                            Image(systemName: "arrow.up.circle.fill").font(.system(size: 16, weight: .black))
                            HStack(spacing: 3) { CoinIcon(size: 13); Text(short(c)).font(F.display(12)) }
                        }
                    }
                    .buttonStyle(store.s.coins >= c ? LavaButton.cool : LavaButton.stone)
                    .accessibilityLabel("Upgrade for \(fmt(c)) coins")
                } else {
                    Text("MAX").font(F.display(14)).foregroundStyle(M.gold)
                        .frame(width: 80, height: 54)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.black.opacity(0.4)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(M.gold.opacity(0.6)))
                }
            } else if locked {
                HStack(spacing: 8) {
                    Image(systemName: "lock.fill")
                    Text("UNLOCKS AT LEVEL \(realm.level)")
                }
                .font(F.display(15)).foregroundStyle(M.ash)
                .frame(maxWidth: .infinity).frame(height: 58)
                .background(RoundedRectangle(cornerRadius: 18).fill(Color.black.opacity(0.45)))
                .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(M.ash.opacity(0.3)))
            } else {
                Button {
                    store.build(realm)
                } label: {
                    HStack(spacing: 8) {
                        Text("AWAKEN")
                        CoinIcon(size: 22)
                        Text(fmt(realm.cost))
                    }
                }
                .buttonStyle(store.s.coins >= realm.cost ? LavaButton(wide: true, big: true) : LavaButton(colors: [M.rockHi, M.rock, Color(hex: 0x24121D)], lip: .black, wide: true, big: true))
            }
        }
        .frame(height: 64)
    }
}
