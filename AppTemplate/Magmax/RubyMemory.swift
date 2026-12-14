import SwiftUI

/// Ruby Memory: 16 hot stone tiles hide 8 pairs. Find them all before the timer runs out.
struct RubyMemoryView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    struct Card: Identifiable { let id: Int; let sym: Sym; var up = false; var done = false }

    static let syms: [Sym] = [.ruby, .emerald, .sapphire, .amethyst, .topaz, .seven, .wild, .orb]
    static let seconds = 45.0
    static let stars = [600, 1_000, 1_400]
    static let math = RoundMath(pointsPerBet: 900)

    @State private var cards: [Card] = []
    @State private var betIndex = 0
    @State private var playing = false
    @State private var busy = false
    @State private var score = 0
    @State private var streak = 0
    @State private var misses = 0
    @State private var timeLeft = RubyMemoryView.seconds
    @State private var open: [Int] = []
    @State private var result: Int?
    @State private var round = 0
    @State private var shake: Int?
    @State private var pop: (String, Int)?

    var bet: Int { realm.bets[betIndex] }
    var pairsLeft: Int { cards.filter { !$0.done }.count / 2 }

    var body: some View {
        MiniGameShell(
            realm: realm,
            stats: [GameStat(title: "TIME", value: "\(Int(timeLeft.rounded(.up)))s", raw: Int(timeLeft), warn: playing && timeLeft < 10),
                    GameStat(title: "SCORE", value: fmt(score), raw: score),
                    GameStat(title: "COINS", value: fmt(coins), raw: coins, gold: true)],
            score: score, stars: RubyMemoryView.stars,
            hint: playing ? (streak > 1 ? "Streak ×\(streak)! Keep it going" : "\(pairsLeft) pairs left") : "8 pairs · \(Int(RubyMemoryView.seconds)) seconds",
            startTitle: "FIND THE PAIRS",
            startText: "Tap two tiles to flip them. Matching gems stay open. Streaks and spare seconds give bonus points.",
            rules: [
                GameRule(icon: AnyView(MemoryTile(sym: .ruby, up: false)), title: "Flip two tiles", text: "Each tile hides a gem. Flip two at a time to find a matching pair."),
                GameRule(icon: AnyView(SymbolView(sym: .ruby)), title: "Pairs and streaks", text: "A pair scores 100. Every pair in a row without a miss adds 50 more."),
                GameRule(icon: AnyView(RuneBadge(icon: "timer", color: M.lava)), title: "Beat the clock", text: "Clear the board in \(Int(RubyMemoryView.seconds)) seconds. Each second left is worth 15 points."),
            ],
            pointsPerBet: RubyMemoryView.math.pointsPerBet,
            betIndex: $betIndex, playing: playing, busy: busy, result: result,
            onStart: start, onEnd: finish, onCollect: collect
        ) { side in
            board(side)
        }
        .onAppear { if cards.isEmpty { deal(faceUp: false) } }
        .task(id: round) { await clock() }
    }

    var coins: Int { RubyMemoryView.math.coins(score: score, bet: bet, boost: store.payBoost(realm)) }

    func board(_ side: CGFloat) -> some View {
        let gap: CGFloat = 8
        let cell = (side - gap * 3) / 4
        return ZStack {
            Color(hex: 0x1A0624)
            VStack(spacing: gap) {
                ForEach(0..<4, id: \.self) { r in
                    HStack(spacing: gap) {
                        ForEach(0..<4, id: \.self) { c in
                            let i = r * 4 + c
                            if i < cards.count {
                                let card = cards[i]
                                MemoryTile(sym: card.sym, up: card.up || card.done, done: card.done)
                                    .frame(width: cell, height: cell)
                                    .offset(x: shake == i ? -4 : 0)
                                    .animation(.default.repeatCount(3, autoreverses: true).speed(4), value: shake)
                                    .onTapGesture { Task { await flip(i) } }
                                    .accessibilityLabel(card.up || card.done ? card.sym.name : "Hidden tile")
                                    .accessibilityAddTraits(.isButton)
                            }
                        }
                    }
                }
            }
            if let p = pop {
                Text(p.0).font(F.display(30)).molten()
                    .shadow(color: M.magma, radius: 6)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                    .id(p.1)
                    .allowsHitTesting(false)
            }
        }
    }

    // MARK: Round

    func deal(faceUp: Bool) {
        let pairs = (RubyMemoryView.syms + RubyMemoryView.syms).shuffled()
        cards = pairs.enumerated().map { Card(id: $0.offset, sym: $0.element, up: faceUp) }
    }

    func start() {
        guard !playing else { return }
        guard store.spend(bet) else { store.show(toast: "Not enough coins for this entry"); return }
        store.trackPlay(bet: bet)
        Haptics.thud()
        score = 0; streak = 0; misses = 0; open = []
        timeLeft = RubyMemoryView.seconds
        busy = true
        withAnimation(.spring(duration: 0.4)) { deal(faceUp: true); playing = true }
        Task { @MainActor in
            // a short peek at the whole board
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation(.spring(duration: 0.35)) { for i in cards.indices { cards[i].up = false } }
            try? await Task.sleep(for: .seconds(0.35))
            busy = false
            round += 1
        }
    }

    @MainActor
    func clock() async {
        guard playing else { return }
        while playing && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
            guard playing else { return }
            timeLeft = max(0, timeLeft - 0.1)
            if timeLeft <= 0 { finish(); return }
        }
    }

    @MainActor
    func flip(_ i: Int) async {
        guard playing, !busy, i < cards.count, !cards[i].up, !cards[i].done, open.count < 2 else { return }
        Haptics.tap()
        withAnimation(.spring(duration: 0.3)) { cards[i].up = true }
        open.append(i)
        guard open.count == 2 else { return }
        let a = open[0], b = open[1]
        busy = true
        try? await Task.sleep(for: .milliseconds(320))
        if cards[a].sym == cards[b].sym {
            streak += 1
            let gained = 100 + 50 * (streak - 1)
            withAnimation(.spring(duration: 0.35, bounce: 0.5)) {
                cards[a].done = true; cards[b].done = true
                score += gained
                pop = ("+\(gained)", score)
            }
            store.addHeat(1)
            Haptics.win()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(650))
                withAnimation { pop = nil }
            }
        } else {
            streak = 0; misses += 1
            Haptics.soft()
            shake = a
            try? await Task.sleep(for: .milliseconds(450))
            shake = nil
            withAnimation(.spring(duration: 0.3)) { cards[a].up = false; cards[b].up = false }
        }
        open = []
        busy = false
        if cards.allSatisfy(\.done) {
            let bonus = Int(timeLeft) * 15
            withAnimation(.spring(duration: 0.4)) { score += bonus; pop = ("TIME +\(bonus)", -1) }
            try? await Task.sleep(for: .milliseconds(700))
            finish()
        }
    }

    func finish() {
        guard playing else { return }
        playing = false
        busy = false
        pop = nil
        Haptics.win()
        withAnimation(.spring(duration: 0.45, bounce: 0.4)) { result = coins }
    }

    func collect(_ c: Int) {
        withAnimation(.spring(duration: 0.35)) { result = nil }
        if c > 0 {
            store.add(coins: c, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            store.trackWin(c)
        }
        withAnimation(.snappy) { score = 0; timeLeft = RubyMemoryView.seconds; deal(faceUp: false) }
    }
}

/// A stone tile that flips over to show its gem.
struct MemoryTile: View {
    let sym: Sym
    let up: Bool
    var done = false

    var body: some View {
        TileFlip(angle: up ? 180 : 0, back: back, face: face)
            .animation(.easeInOut(duration: 0.3), value: up)
    }

    var back: some View {
        GeometryReader { g in
            let s = g.size.width
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.18, style: .continuous)
                    .fill(LinearGradient(colors: [Color(hex: 0x5A2A3E), Color(hex: 0x2A0E1C)], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: s * 0.18, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [M.lava.opacity(0.9), M.crust], startPoint: .top, endPoint: .bottom), lineWidth: 2)
                // glowing crack pattern
                Path { p in
                    p.move(to: CGPoint(x: s * 0.2, y: s * 0.3)); p.addLine(to: CGPoint(x: s * 0.45, y: s * 0.42))
                    p.addLine(to: CGPoint(x: s * 0.38, y: s * 0.6)); p.addLine(to: CGPoint(x: s * 0.62, y: s * 0.78))
                    p.move(to: CGPoint(x: s * 0.45, y: s * 0.42)); p.addLine(to: CGPoint(x: s * 0.75, y: s * 0.32))
                }
                .stroke(M.lava.opacity(0.75), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .shadow(color: M.magma, radius: 3)
                Image(systemName: "flame.fill").font(.system(size: s * 0.22, weight: .black))
                    .foregroundStyle(M.ember.opacity(0.6))
                    .offset(x: s * 0.24, y: -s * 0.24)
            }
        }
    }

    var face: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x3A1450), Color(hex: 0x220A30)], startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(done ? M.gold : M.ash.opacity(0.4), lineWidth: done ? 2.5 : 1.5)
                .shadow(color: done ? M.lava : .clear, radius: 6)
            SymbolView(sym: sym, value: .mult(1)).padding(6)
        }
    }
}

/// Turns a two-faced tile; the face behind is hidden until the turn passes 90°, so nothing shows mirrored.
private struct TileFlip<Back: View, Face: View>: View, Animatable {
    var angle: Double
    let back: Back
    let face: Face
    var animatableData: Double { get { angle } set { angle = newValue } }
    var body: some View {
        ZStack {
            back.opacity(angle <= 90 ? 1 : 0)
            face.opacity(angle > 90 ? 1 : 0).rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
    }
}
