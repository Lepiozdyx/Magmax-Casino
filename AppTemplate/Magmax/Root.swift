import SwiftUI

struct MagmaxApp: View {
    @State private var store = Store()
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
        RootView()
            .environment(store)
            .preferredColorScheme(.dark)
            .onChange(of: scenePhase) { _, phase in
                if phase == .background { store.flushSave() }
            }
    }
}

struct RootView: View {
    @Environment(Store.self) private var store

    private let screenTransition = AnyTransition.asymmetric(insertion: .opacity, removal: .identity)

    var body: some View {
        ZStack { screenContent }
            .animation(.easeOut(duration: 0.16), value: store.screen)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background { ScreenBackdrop() }
            .overlay { CoinFlightLayer() }
            .overlay(alignment: .top) { ToastView() }
            .overlay { LevelUpView() }
            .overlay { EruptionView() }
    }

    @ViewBuilder private var screenContent: some View {
        switch store.screen {
        case .onboarding:
            OnboardingView().transition(screenTransition)
        case .hub:
            HubShell().transition(screenTransition)
        case .game(let id):
            let r = RealmDef.all[id]
            Group {
                switch r.kind {
                case .gemMatch: GemMatchView(realm: r)
                case .memory: RubyMemoryView(realm: r)
                case .echo: TempleEchoView(realm: r)
                case .whack: DragonEggsView(realm: r)
                case .merge: CrystalMergeView(realm: r)
                case .strike: ForgeStrikeView(realm: r)
                case .lavaCoins: LavaCoinsView(realm: r)
                }
            }
            .id(id)
            .transition(screenTransition)
        case .casino:
            LavaCoinsView(realm: .casino, daily: true)
                .transition(screenTransition)
        }
    }
}

/// Keep the full-screen particle layer mounted when switching between the hub and games.
private struct ScreenBackdrop: View {
    @Environment(Store.self) private var store

    var body: some View {
        if store.screen == .onboarding {
            M.night.ignoresSafeArea()
        } else {
            NightBackdrop(glow: glow)
        }
    }

    private var glow: Color {
        switch store.screen {
        case .onboarding: M.magma
        case .hub: hubGlow
        case .game(let id): store.lava(for: RealmDef.all[id])
        case .casino: store.lava(for: .casino)
        }
    }

    private var hubGlow: Color {
        switch store.tab {
        case .island: store.lava(for: RealmDef.all[store.realm])
        case .quests: M.violet
        case .ranks: M.magma
        case .vault: M.gold
        case .settings: M.plum
        }
    }
}

// MARK: - Hub shell: page + dock

struct HubShell: View {
    @Environment(Store.self) private var store

    var body: some View {
        // Leave room for the raised casino button above the dock.
        VStack(spacing: 26) {
            Group {
                switch store.tab {
                case .island: IslandView()
                case .quests: QuestsPage()
                case .ranks: RanksPage()
                case .vault: VaultPage()
                case .settings: SettingsPage()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .transition(.identity)
            Dock().fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Floating stone dock with a raised molten PLAY button in the middle.
struct Dock: View {
    @Environment(Store.self) private var store

    var body: some View {
        HStack(spacing: 0) {
            item(.island, "mountain.2.fill", "Island")
            item(.quests, "scroll.fill", "Quests", badge: store.questBadge)
            playButton.frame(width: 92)
            item(.ranks, "trophy.fill", "Ranks")
            item(.vault, "diamond.fill", "Vault")
        }
        .padding(.horizontal, 8)
        .frame(height: 66)
        .background(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x3A1450), Color(hex: 0x1C0828)], startPoint: .top, endPoint: .bottom))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(LinearGradient(colors: [M.gold, M.lava.opacity(0.3)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
        )
        .shadow(color: .black.opacity(0.6), radius: 14, y: 6)
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    func item(_ t: Tab, _ icon: String, _ title: String, badge: Int = 0) -> some View {
        let on = store.tab == t
        return Button {
            Haptics.tap()
            store.tab = t
        } label: {
            VStack(spacing: 3) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: .bold))
                    .foregroundStyle(on ? AnyShapeStyle(LinearGradient(colors: [M.goldHi, M.lava], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(M.ash.opacity(0.7)))
                    .shadow(color: on ? M.lava.opacity(0.8) : .clear, radius: 6)
                    .overlay(alignment: .topTrailing) {
                        if badge > 0 {
                            Text("\(badge)").font(.system(size: 10, weight: .black)).foregroundStyle(.white)
                                .frame(width: 16, height: 16).background(Circle().fill(M.magma))
                                .overlay(Circle().strokeBorder(.white, lineWidth: 1.2))
                                .offset(x: 9, y: -6)
                        }
                    }
                Text(title.uppercased()).font(F.caps(8.5)).foregroundStyle(on ? M.gold : M.ash.opacity(0.7))
            }
            .animation(.easeOut(duration: 0.16), value: on)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(title)
    }

    var playButton: some View {
        // Keep the badge current at midnight without tying it to the glow animation.
        TimelineView(.everyMinute) { timeline in
            casinoButton(spins: store.freeSpinsLeft(at: timeline.date))
        }
    }

    private func casinoButton(spins: Int) -> some View {
        Button {
            Haptics.thud()
            store.go(.casino)
        } label: {
            ZStack {
                Circle().fill(RadialGradient(colors: [M.lava.opacity(0.7), .clear], center: .center, startRadius: 20, endRadius: 50))
                    .phaseAnimator([0.92, 1.08]) { glow, scale in
                        glow.scaleEffect(scale)
                    } animation: { _ in .easeInOut(duration: 1) }
                Circle().fill(LinearGradient(colors: [M.ember, M.lava, M.magma], startPoint: .top, endPoint: .bottom))
                    .frame(width: 70, height: 70)
                Circle().strokeBorder(LinearGradient(colors: [M.goldHi, M.goldDeep], startPoint: .top, endPoint: .bottom), lineWidth: 3.5)
                    .frame(width: 70, height: 70)
                Ellipse().fill(.white.opacity(0.35)).frame(width: 42, height: 16).offset(y: -20)
                VStack(spacing: -1) {
                    Image(systemName: "circle.hexagongrid.fill").font(.system(size: 18, weight: .black))
                    Text("CASINO").font(F.display(10))
                }
                .foregroundStyle(.white)
                .shadow(color: M.crust, radius: 0, y: 1.5)
                if spins > 0 {
                    Text("\(spins)").font(.system(size: 11, weight: .black)).foregroundStyle(.white)
                        .frame(minWidth: 22, minHeight: 22)
                        .background(Circle().fill(M.emerald))
                        .overlay(Circle().strokeBorder(.white, lineWidth: 1.5))
                        .offset(x: 26, y: -26)
                }
            }
            .frame(width: 92, height: 92)
            .offset(y: -18)
        }
        .buttonStyle(PressScale())
        .accessibilityLabel("Casino, \(spins) free spins left today")
    }
}

// MARK: - HUD pieces

struct CoinIcon: View {
    var size: CGFloat = 26
    var body: some View {
        ZStack {
            Circle().fill(LinearGradient(colors: [M.goldHi, M.gold, M.goldDeep], startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(M.goldDeep, lineWidth: size * 0.08)
            Image(systemName: "flame.fill").font(.system(size: size * 0.48, weight: .black))
                .foregroundStyle(LinearGradient(colors: [M.magma, M.crust], startPoint: .top, endPoint: .bottom))
            Ellipse().fill(.white.opacity(0.4)).frame(width: size * 0.5, height: size * 0.18).offset(y: -size * 0.26)
        }
        .frame(width: size, height: size)
    }
}

struct CoinPill: View {
    @Environment(Store.self) private var store
    var body: some View {
        HStack(spacing: 7) {
            CoinIcon(size: 30)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { store.coinTarget = CGPoint(x: $0.midX, y: $0.midY) }
            Text(fmt(store.displayCoins))
                .font(F.display(17)).monospacedDigit()
                .molten()
                .contentTransition(.numericText(value: Double(store.displayCoins)))
                .lineLimit(1).minimumScaleFactor(0.6)
                .padding(.trailing, 12)
        }
        .padding(3)
        .background(Capsule().fill(Color.black.opacity(0.55)))
        .overlay(Capsule().strokeBorder(LinearGradient(colors: [M.gold, M.goldDeep], startPoint: .top, endPoint: .bottom), lineWidth: 1.5))
    }
}

/// Level shown as a gem inside a ring that fills with XP.
struct LevelRing: View {
    @Environment(Store.self) private var store
    var body: some View {
        let p = Double(store.s.xp) / Double(store.need(store.s.level))
        ZStack {
            Circle().fill(Color.black.opacity(0.55))
            Circle().stroke(M.ash.opacity(0.25), lineWidth: 4).padding(3)
            Circle().trim(from: 0, to: p)
                .stroke(LinearGradient(colors: [M.ember, M.magma], startPoint: .top, endPoint: .bottom), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90)).padding(3)
                .animation(.spring, value: p)
            Text("\(store.s.level)").font(F.display(16)).molten()
        }
        .frame(width: 46, height: 46)
        .overlay(Circle().strokeBorder(M.gold.opacity(0.8), lineWidth: 1.2))
        .accessibilityElement().accessibilityLabel("Level \(store.s.level)")
    }
}

// MARK: - Coins in flight

struct CoinFlightLayer: View {
    @Environment(Store.self) private var store
    var body: some View {
        let flights = store.flights
        if !flights.isEmpty {
            let to = store.coinTarget
            TimelineView(.animation) { tl in
                Canvas { ctx, _ in
                    guard let coin = ctx.resolveSymbol(id: 0) else { return }
                    for f in flights {
                        let t = tl.date.timeIntervalSince(f.born) - f.delay
                        guard t > 0, t < CoinFlight.duration else { continue }
                        let k = t / CoinFlight.duration
                        let e = k * k * (3 - 2 * k)
                        let startWeight = (1 - e) * (1 - e)
                        let controlWeight = 2 * (1 - e) * e
                        let endWeight = e * e
                        let ctrl = CGPoint(x: (f.from.x + to.x) / 2 - 70, y: min(f.from.y, to.y) - 60)
                        let x = startWeight * f.from.x + controlWeight * ctrl.x + endWeight * to.x
                        let y = startWeight * f.from.y + controlWeight * ctrl.y + endWeight * to.y
                        let scale = 1.15 - 0.45 * e
                        var c = ctx
                        c.translateBy(x: x, y: y)
                        c.scaleBy(x: scale, y: scale)
                        c.draw(coin, at: .zero)
                    }
                } symbols: {
                    CoinIcon(size: 26).tag(0)
                }
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}

// MARK: - Toast, level up, eruption

struct ToastView: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let t = store.toast {
            HStack(spacing: 8) {
                Image(systemName: "flame.fill").foregroundStyle(M.ember)
                Text(t).font(F.heavy(15)).foregroundStyle(.white)
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(Color(hex: 0x24082F).opacity(0.95)))
            .overlay(Capsule().strokeBorder(M.lava, lineWidth: 1.5))
            .shadow(color: M.magma.opacity(0.5), radius: 12)
            .padding(.top, 60)
            .transition(.move(edge: .top).combined(with: .opacity))
            .allowsHitTesting(false)
        }
    }
}

struct RewardCard<Top: View>: View {
    var title: String
    var subtitle: String
    var amount: Int
    var button: String
    var action: () -> Void
    @ViewBuilder var top: Top
    @State private var start = Date()

    var body: some View {
        ZStack {
            Color.black.opacity(0.65).ignoresSafeArea()
            Sparks(start: start).ignoresSafeArea()
            VStack(spacing: 14) {
                ZStack {
                    Rays(color: M.lava).frame(width: 300, height: 300)
                    top
                }
                .frame(height: 170)
                Text(title).font(F.display(34)).molten().multilineTextAlignment(.center)
                Text(subtitle).font(F.body(15)).foregroundStyle(M.cream.opacity(0.8)).multilineTextAlignment(.center)
                HStack(spacing: 10) {
                    CoinIcon(size: 34)
                    Text("+\(fmt(amount))").font(F.display(30)).molten()
                }
                .padding(.vertical, 4)
                Button(button, action: action).buttonStyle(LavaButton(wide: true, big: true))
            }
            .padding(24)
            .slab(radius: 30, rim: M.gold, padding: 0)
            .padding(.horizontal, 28)
            .transition(.scale(scale: 0.6).combined(with: .opacity))
        }
        .onAppear { start = Date() }
    }
}

struct LevelUpView: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let lvl = store.levelUp {
            let opened = RealmDef.all.filter { $0.level == lvl }.map(\.name)
            RewardCard(title: "LEVEL \(lvl)!", subtitle: opened.isEmpty ? "The island grows hotter." : "New realm to awaken: \(opened.joined(separator: ", "))",
                       amount: store.levelReward(lvl), button: "COLLECT") {
                let r = store.levelReward(lvl)
                withAnimation(.spring(duration: 0.35)) { store.levelUp = nil }
                store.add(coins: r, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            } top: {
                ZStack {
                    GemView(sym: .ruby, size: 120)
                    Text("\(lvl)").font(F.display(40)).moltenWhite()
                }
            }
        }
    }
}

struct EruptionView: View {
    @Environment(Store.self) private var store
    var body: some View {
        if let r = store.eruption {
            RewardCard(title: "ERUPTION!", subtitle: "The volcano blew its top and showered the island with gold.",
                       amount: r, button: "COLLECT") {
                store.collectEruption()
            } top: {
                VolcanoArt(realm: RealmDef.all[0], level: 5, erupting: true, lava: store.skin.lava, hot: store.skin.hot)
                    .frame(width: 220, height: 200)
            }
        }
    }
}

// MARK: - Shared page chrome

struct PageHeader: View {
    var title: String
    var subtitle: String
    var body: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(F.display(28)).molten().lineLimit(1).minimumScaleFactor(0.75)
                Text(subtitle).font(F.body(13)).foregroundStyle(M.ash)
            }
            Spacer()
            CoinPill()
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }
}
