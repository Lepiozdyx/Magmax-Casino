import SwiftUI

/// Dragon Eggs: eggs pop out of nine vents. Tap them before they sink back; never tap a lava bomb.
struct DragonEggsView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    enum Kind { case egg, gold, bomb }
    struct Pop: Identifiable { let id: Int; let vent: Int; let kind: Kind; let born: Date; let life: Double }
    struct Burst: Identifiable { let id = UUID(); let vent: Int; let text: String; let good: Bool }

    static let seconds = 30.0
    static let stars = [250, 450, 700]
    static let math = RoundMath(pointsPerBet: 380)

    @State private var pops: [Pop] = []
    @State private var bursts: [Burst] = []
    @State private var nextID = 0
    @State private var betIndex = 0
    @State private var playing = false
    @State private var score = 0
    @State private var caught = 0
    @State private var timeLeft = DragonEggsView.seconds
    @State private var result: Int?
    @State private var round = 0
    @State private var shakeBoard = false

    var bet: Int { realm.bets[betIndex] }
    var coins: Int { DragonEggsView.math.coins(score: score, bet: bet, boost: store.payBoost(realm)) }

    var body: some View {
        MiniGameShell(
            realm: realm,
            stats: [GameStat(title: "TIME", value: "\(Int(timeLeft.rounded(.up)))s", raw: Int(timeLeft), warn: playing && timeLeft < 8),
                    GameStat(title: "EGGS", value: "\(caught)", raw: caught),
                    GameStat(title: "COINS", value: fmt(coins), raw: coins, gold: true)],
            score: score, stars: DragonEggsView.stars,
            hint: playing ? "Score \(fmt(score)) · avoid the bombs!" : "Tap fast · \(Int(DragonEggsView.seconds)) seconds",
            startTitle: "CATCH THE EGGS",
            startText: "Eggs pop out of the vents for a moment. Tap them fast. Golden eggs are worth more. Never tap a lava bomb!",
            rules: [
                GameRule(icon: AnyView(DragonEgg(kind: .egg)), title: "Dragon egg", text: "Tap it before it sinks back: +10."),
                GameRule(icon: AnyView(DragonEgg(kind: .gold)), title: "Golden egg", text: "Rare and quick: +40."),
                GameRule(icon: AnyView(DragonEgg(kind: .bomb)), title: "Lava bomb", text: "Leave it alone. Tapping one costs 30 points."),
            ],
            pointsPerBet: DragonEggsView.math.pointsPerBet,
            betIndex: $betIndex, playing: playing, busy: false, result: result,
            canEndEarly: false,
            onStart: start, onEnd: finish, onCollect: collect
        ) { side in
            board(side)
        }
        .task(id: round) { await loop() }
    }

    func board(_ side: CGFloat) -> some View {
        let cell = side / 3
        return ZStack {
            LinearGradient(colors: [Color(hex: 0x2A0E1A), Color(hex: 0x12050C)], startPoint: .top, endPoint: .bottom)
            ForEach(0..<9, id: \.self) { v in
                Vent(size: cell * 0.78)
                    .position(x: CGFloat(v % 3) * cell + cell / 2, y: CGFloat(v / 3) * cell + cell * 0.62)
            }
            TimelineView(.animation(paused: !playing)) { tl in
                ZStack {
                    ForEach(pops) { p in
                        let age = tl.date.timeIntervalSince(p.born)
                        let k = age / p.life
                        // rise quickly, hover, then sink
                        let up = k < 0.18 ? k / 0.18 : (k > 0.8 ? max(0, (1 - k) / 0.2) : 1)
                        DragonEgg(kind: p.kind)
                            .frame(width: cell * 0.62, height: cell * 0.62)
                            .contentShape(Circle())
                            .onTapGesture { tap(p) }
                            .position(x: CGFloat(p.vent % 3) * cell + cell / 2,
                                      y: CGFloat(p.vent / 3) * cell + cell * 0.62 - cell * 0.32 * up)
                            .mask(alignment: .top) {
                                Rectangle().frame(height: CGFloat(p.vent / 3) * cell + cell * 0.66)
                            }
                            .accessibilityLabel(p.kind == .bomb ? "Lava bomb" : p.kind == .gold ? "Golden egg" : "Dragon egg")
                    }
                }
                .frame(width: side, height: side)
            }
            ForEach(bursts) { b in
                Text(b.text).font(F.display(22))
                    .foregroundStyle(b.good ? M.gold : M.magma)
                    .shadow(color: .black, radius: 2)
                    .position(x: CGFloat(b.vent % 3) * cell + cell / 2, y: CGFloat(b.vent / 3) * cell + cell * 0.2)
                    .transition(.asymmetric(insertion: .scale(scale: 0.4).combined(with: .opacity), removal: .move(edge: .top).combined(with: .opacity)))
                    .allowsHitTesting(false)
            }
        }
        .offset(x: shakeBoard ? 6 : 0)
        .animation(.default.repeatCount(3, autoreverses: true).speed(5), value: shakeBoard)
    }

    // MARK: Round

    func start() {
        guard !playing else { return }
        guard store.spend(bet) else { store.show(toast: "Not enough coins for this entry"); return }
        store.trackPlay(bet: bet)
        Haptics.thud()
        score = 0; caught = 0; pops = []; bursts = []
        timeLeft = DragonEggsView.seconds
        withAnimation(.spring(duration: 0.4)) { playing = true }
        round += 1
    }

    @MainActor
    func loop() async {
        guard playing else { return }
        var nextSpawn = Date().addingTimeInterval(0.6)
        while playing && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(50))
            guard playing else { return }
            timeLeft = max(0, timeLeft - 0.05)
            let now = Date()
            pops.removeAll { now.timeIntervalSince($0.born) > $0.life }
            if timeLeft <= 0 { finish(); return }
            if now >= nextSpawn {
                let progress = 1 - timeLeft / DragonEggsView.seconds          // 0 → 1 over the round
                let free = Set(0..<9).subtracting(pops.map(\.vent))
                if let v = free.randomElement() {
                    let kind = pick([(Kind.egg, 66.0), (.gold, 10), (.bomb, 24)])
                    let life = (kind == .gold ? 0.75 : 1.25) - 0.4 * progress
                    nextID += 1
                    pops.append(Pop(id: nextID, vent: v, kind: kind, born: now, life: life))
                    // sometimes two at once late in the round
                    if progress > 0.4, Double.random(in: 0..<1) < 0.35, let w = free.subtracting([v]).randomElement() {
                        nextID += 1
                        pops.append(Pop(id: nextID, vent: w, kind: pick([(Kind.egg, 70.0), (.bomb, 30)]), born: now, life: life))
                    }
                }
                nextSpawn = now.addingTimeInterval(Double.random(in: 0.45...0.8) - 0.2 * progress)
            }
        }
    }

    func tap(_ p: Pop) {
        guard playing, let i = pops.firstIndex(where: { $0.id == p.id }) else { return }
        pops.remove(at: i)
        let b: Burst
        switch p.kind {
        case .egg:
            score += 10; caught += 1; Haptics.tap()
            b = Burst(vent: p.vent, text: "+10", good: true)
        case .gold:
            score += 40; caught += 1; Haptics.win()
            b = Burst(vent: p.vent, text: "+40", good: true)
        case .bomb:
            score = max(0, score - 30); Haptics.thud()
            shakeBoard.toggle()
            b = Burst(vent: p.vent, text: "−30", good: false)
        }
        if p.kind != .bomb { store.addHeat(caught % 5 == 0 ? 1 : 0) }
        withAnimation(.spring(duration: 0.3, bounce: 0.5)) { bursts.append(b) }
        let id = b.id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(550))
            withAnimation(.easeOut(duration: 0.25)) { bursts.removeAll { $0.id == id } }
        }
    }

    func finish() {
        guard playing else { return }
        playing = false
        pops = []
        Haptics.win()
        withAnimation(.spring(duration: 0.45, bounce: 0.4)) { result = coins }
    }

    func collect(_ c: Int) {
        withAnimation(.spring(duration: 0.35)) { result = nil }
        if c > 0 {
            store.add(coins: c, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            store.trackWin(c)
        }
        withAnimation(.snappy) { score = 0; caught = 0; timeLeft = DragonEggsView.seconds }
    }
}

/// A glowing vent in the rock.
struct Vent: View {
    let size: CGFloat
    var body: some View {
        ZStack {
            Ellipse().fill(Color(hex: 0x3A1E2C)).frame(width: size * 1.1, height: size * 0.5).offset(y: 3)
            Ellipse().fill(RadialGradient(colors: [M.lava.opacity(0.9), M.magma.opacity(0.6), Color(hex: 0x1A0508)],
                                          center: .center, startRadius: 1, endRadius: size * 0.5))
                .frame(width: size, height: size * 0.38)
            Ellipse().strokeBorder(Color(hex: 0x10050B), lineWidth: 2).frame(width: size, height: size * 0.38)
        }
        .shadow(color: M.magma.opacity(0.5), radius: 8)
    }
}

/// Egg, golden egg or lava bomb drawn with shapes.
struct DragonEgg: View {
    let kind: DragonEggsView.Kind
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                switch kind {
                case .egg, .gold:
                    let base: [Color] = kind == .gold ? [M.goldHi, M.gold, M.goldDeep] : [Color(hex: 0xFFB59A), Color(hex: 0xE2553A), Color(hex: 0x7A1A1A)]
                    Ellipse().fill(RadialGradient(colors: base, center: .init(x: 0.35, y: 0.3), startRadius: 0, endRadius: s * 0.6))
                        .frame(width: s * 0.74, height: s * 0.92)
                    // scales
                    ForEach(0..<5, id: \.self) { i in
                        Circle().strokeBorder(.black.opacity(0.18), lineWidth: 1.5)
                            .frame(width: s * 0.18, height: s * 0.18)
                            .offset(x: CGFloat([-0.15, 0.1, -0.02, 0.18, -0.2][i]) * s, y: CGFloat([0.05, -0.1, 0.22, 0.2, -0.18][i]) * s)
                    }
                    Ellipse().fill(.white.opacity(0.45)).frame(width: s * 0.2, height: s * 0.3).offset(x: -s * 0.14, y: -s * 0.18)
                    if kind == .gold {
                        Image(systemName: "sparkle").font(.system(size: s * 0.22, weight: .black)).foregroundStyle(.white)
                            .offset(x: s * 0.24, y: -s * 0.3)
                    }
                case .bomb:
                    Circle().fill(RadialGradient(colors: [Color(hex: 0x5A4050), Color(hex: 0x1A0E14)], center: .init(x: 0.35, y: 0.3), startRadius: 0, endRadius: s * 0.5))
                        .frame(width: s * 0.82, height: s * 0.82)
                    Path { p in
                        p.move(to: CGPoint(x: s * 0.3, y: s * 0.4)); p.addLine(to: CGPoint(x: s * 0.48, y: s * 0.52))
                        p.addLine(to: CGPoint(x: s * 0.42, y: s * 0.7)); p.move(to: CGPoint(x: s * 0.48, y: s * 0.52))
                        p.addLine(to: CGPoint(x: s * 0.7, y: s * 0.46))
                    }
                    .stroke(M.lava, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .shadow(color: M.magma, radius: 3)
                    .frame(width: s, height: s)
                    Image(systemName: "exclamationmark").font(.system(size: s * 0.2, weight: .black)).foregroundStyle(M.ember)
                        .offset(y: -s * 0.22)
                }
            }
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
