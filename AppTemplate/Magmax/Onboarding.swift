import SwiftUI

/// Story-style intro: segmented progress on top, a big animated scene,
/// left-aligned copy and one button at the bottom.
struct OnboardingView: View {
    @Environment(Store.self) private var store
    @State private var page = 0
    @State private var start = Date()

    let titles = ["WAKE THE\nVOLCANO", "20 FREE\nSPINS DAILY", "AWAKEN\nSIX REALMS", "YOUR\nSTARTER GOLD"]
    let texts = [
        "Every game heats the island. When the heat meter is full, the volcano erupts and showers you with coins.",
        "Every day the Magmax Casino gives you 20 free spins. Land 6 lava coins to start respins and chase the jackpots.",
        "Awaken volcano realms, each with its own game: match 3, memory, rune songs and more. Climb the level ranks.",
        "Take 10,000 free coins to start. Everything here is virtual and just for fun.",
    ]

    var body: some View {
        ZStack {
            NightBackdrop(glow: page == 3 ? M.gold : M.magma)
            VStack(alignment: .leading, spacing: 0) {
                segments
                    .padding(.horizontal, 18).padding(.top, 8)
                HStack {
                    Text("MAGMAX").font(F.display(15)).molten()
                    Spacer()
                    if page < 3 {
                        Button("Skip") { withAnimation(.spring) { page = 3 } }
                            .font(F.heavy(14)).foregroundStyle(M.ash)
                    }
                }
                .padding(.horizontal, 18).padding(.top, 12)

                scene
                    .frame(maxWidth: .infinity)
                    .frame(maxHeight: .infinity)
                    .id(page)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity), removal: .move(edge: .leading).combined(with: .opacity)))

                VStack(alignment: .leading, spacing: 12) {
                    Text(titles[page])
                        .font(F.display(36)).molten()
                        .lineLimit(2).minimumScaleFactor(0.7)
                        .lineSpacing(-4)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(texts[page])
                        .font(F.body(16, .medium)).foregroundStyle(M.cream.opacity(0.85))
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 22)
                .id("t\(page)")
                .transition(.opacity)

                Button {
                    next()
                } label: {
                    HStack(spacing: 10) {
                        if page == 3 { CoinIcon(size: 24) }
                        Text(page == 3 ? "TAKE 10,000 & PLAY" : "NEXT")
                        if page < 3 { Image(systemName: "arrow.right") }
                    }
                }
                .buttonStyle(LavaButton(wide: true, big: true))
                .padding(.horizontal, 22)
                .padding(.top, 22)
                .padding(.bottom, 12)
            }
            if page == 3 { Sparks(start: start).ignoresSafeArea().id(start) }
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { v in
            if v.translation.width < -40 { next() }
            if v.translation.width > 40, page > 0 { withAnimation(.spring(duration: 0.5)) { page -= 1 } }
        })
    }

    var segments: some View {
        HStack(spacing: 6) {
            ForEach(0..<4, id: \.self) { i in
                Capsule()
                    .fill(i <= page ? AnyShapeStyle(LinearGradient(colors: [M.ember, M.magma], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Color.white.opacity(0.15)))
                    .frame(height: 5)
            }
        }
        .animation(.spring, value: page)
    }

    func next() {
        Haptics.tap()
        if page < 3 {
            withAnimation(.spring(duration: 0.5)) { page += 1 }
            if page == 3 { start = Date(); Haptics.win() }
        } else {
            let first = !store.s.onboarded
            store.s.onboarded = true
            store.tab = .island
            store.go(.hub)
            if first {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    store.add(coins: Store.startCoins, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.height * 0.6))
                }
            }
        }
    }

    @ViewBuilder var scene: some View {
        switch page {
        case 0:
            VolcanoArt(realm: RealmDef.all[0], level: 5, erupting: true)
                .padding(.horizontal, 10)
        case 1:
            CoinDemo().padding(.horizontal, 30)
        case 2:
            RealmFan()
        default:
            ZStack {
                VStack(spacing: 8) {
                    CoinIcon(size: 130)
                        .phaseAnimator([0.0, 1.0]) { v, p in v.offset(y: -10 * p).rotation3DEffect(.degrees(p * 20), axis: (0, 1, 0)) }
                    animation: { _ in .easeInOut(duration: 1.2) }
                    Text("10,000").font(F.display(44)).molten()
                }
            }
            .background { Rays(color: M.gold).frame(width: 380, height: 380) }
        }
    }
}

/// Little 5×3 board where coins drop in and lock, looping.
struct CoinDemo: View {
    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.6)) { tl in
            let step = Int(tl.date.timeIntervalSinceReferenceDate / 0.6) % 14
            let order = [7, 1, 12, 4, 10, 13, 2, 8, 5]
            let shown = Set(order.prefix(min(step, order.count)))
            ReelFrame(glow: M.lava, hot: step >= 6) {
                Grid(horizontalSpacing: 5, verticalSpacing: 5) {
                    ForEach(0..<3, id: \.self) { r in
                        GridRow {
                            ForEach(0..<5, id: \.self) { c in
                                let i = r * 5 + c
                                ZStack {
                                    Socket(lit: shown.contains(i))
                                    if shown.contains(i) {
                                        if i == 13 {
                                            SymbolView(sym: .orb).padding(3)
                                        } else {
                                            SymbolView(sym: .coin, value: i == 4 ? .jackpot(.mini) : .mult([1, 2, 0.5, 5, 3][i % 5]), bet: 100).padding(3)
                                        }
                                    }
                                }
                                .aspectRatio(1, contentMode: .fit)
                                .animation(.spring(duration: 0.4, bounce: 0.5), value: shown)
                            }
                        }
                    }
                }
            }
            .overlay(alignment: .bottom) {
                if step >= 6 && step < 14 {
                    Text("LAVA RESPINS!").font(F.display(18)).molten()
                        .padding(.horizontal, 14).padding(.vertical, 6)
                        .background(Capsule().fill(M.crust.opacity(0.9)))
                        .overlay(Capsule().strokeBorder(M.gold, lineWidth: 2))
                        .offset(y: 22)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .animation(.spring, value: step >= 6)
        }
    }
}

/// Three realm cards fanned out like a hand of cards.
struct RealmFan: View {
    var body: some View {
        ZStack {
            ForEach([1, 3, 4], id: \.self) { id in
                let k = [1: -1.0, 3: 0.0, 4: 1.0][id]!
                let r = RealmDef.all[id]
                VStack(spacing: 4) {
                    VolcanoArt(realm: r, level: 3).frame(height: 150)
                    Text(r.name.uppercased()).font(F.display(13)).molten().lineLimit(1).minimumScaleFactor(0.6)
                    Text(r.game).font(F.body(11)).foregroundStyle(M.ash)
                }
                .frame(width: 170)
                .slab(radius: 22, rim: r.lava, padding: 10)
                .rotationEffect(.degrees(k * 12), anchor: .bottom)
                .offset(x: k * 97, y: k == 0 ? -42 : 28)
                .zIndex(k == 0 ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity)
        .visualEffect { fan, geometry in
            fan.scaleEffect(min(1, geometry.size.width / 472))
        }
        .phaseAnimator([0.0, 1.0]) { v, p in v.offset(y: -6 * p) } animation: { _ in .easeInOut(duration: 1.6) }
    }
}
