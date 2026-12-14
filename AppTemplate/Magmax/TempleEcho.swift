import SwiftUI

/// Temple Echo: four runes glow in a sequence that grows by one every round. Repeat it back.
struct TempleEchoView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    static let runes: [(icon: String, color: Color, name: String)] = [
        ("flame.fill", M.ruby, "Fire rune"),
        ("leaf.fill", M.emerald, "Life rune"),
        ("drop.fill", M.sapphire, "Water rune"),
        ("bolt.fill", M.topaz, "Storm rune"),
    ]
    static let stars = [300, 700, 1_300]
    static let maxLength = 14
    static let math = RoundMath(pointsPerBet: 600)

    @State private var seq: [Int] = []
    @State private var pos = 0
    @State private var lit: Int?
    @State private var showing = false
    @State private var lives = 2
    @State private var betIndex = 0
    @State private var playing = false
    @State private var score = 0
    @State private var result: Int?
    @State private var note = ""
    @State private var wrong: Int?

    var bet: Int { realm.bets[betIndex] }
    var coins: Int { TempleEchoView.math.coins(score: score, bet: bet, boost: store.payBoost(realm)) }

    var body: some View {
        MiniGameShell(
            realm: realm,
            stats: [GameStat(title: "SONG", value: "\(seq.count)", raw: seq.count),
                    GameStat(title: "LIVES", value: String(repeating: "♥︎", count: max(0, lives)), raw: lives, warn: playing && lives <= 1),
                    GameStat(title: "COINS", value: fmt(coins), raw: coins, gold: true)],
            score: score, stars: TempleEchoView.stars,
            hint: playing ? note : "Repeat the rune song · 2 lives",
            startTitle: "LISTEN, THEN REPEAT",
            startText: "Watch the runes light up, then tap them in the same order. The song grows by one rune each round.",
            rules: [
                GameRule(icon: AnyView(RuneBadge(icon: "flame.fill", color: M.ruby, lit: true)), title: "Watch", text: "The temple plays a song by lighting runes one after another."),
                GameRule(icon: AnyView(RuneBadge(icon: "hand.tap.fill", color: M.sapphire)), title: "Repeat", text: "Tap the runes in the same order. A full song scores 25 points for every rune in it."),
                GameRule(icon: AnyView(RuneBadge(icon: "heart.fill", color: M.magma)), title: "Two lives", text: "A wrong rune costs a life and the song plays again. Lose both and the round ends."),
            ],
            pointsPerBet: TempleEchoView.math.pointsPerBet,
            betIndex: $betIndex, playing: playing, busy: showing, result: result,
            onStart: start, onEnd: finish, onCollect: collect
        ) { side in
            board(side)
        }
    }

    func board(_ side: CGFloat) -> some View {
        let gap: CGFloat = 16
        let cell = (side - gap * 3) / 2
        return ZStack {
            RadialGradient(colors: [Color(hex: 0x3A1A2A), Color(hex: 0x14060E)], center: .center, startRadius: 10, endRadius: side * 0.7)
            // temple floor ring
            Circle().strokeBorder(M.gold.opacity(0.25), lineWidth: 2).padding(side * 0.08)
            Circle().strokeBorder(M.gold.opacity(0.15), lineWidth: 1).padding(side * 0.18)
            VStack(spacing: gap) {
                ForEach(0..<2, id: \.self) { r in
                    HStack(spacing: gap) {
                        ForEach(0..<2, id: \.self) { c in
                            let i = r * 2 + c
                            let rune = TempleEchoView.runes[i]
                            RuneBadge(icon: rune.icon, color: wrong == i ? M.rock : rune.color, lit: lit == i)
                                .frame(width: cell, height: cell)
                                .scaleEffect(lit == i ? 1.08 : 1)
                                .animation(.spring(duration: 0.2, bounce: 0.5), value: lit)
                                .onTapGesture { Task { await tap(i) } }
                                .accessibilityLabel(rune.name)
                                .accessibilityAddTraits(.isButton)
                        }
                    }
                }
            }
            .padding(gap)
            // center gem shows the round
            ZStack {
                Circle().fill(Color(hex: 0x1A0810)).frame(width: side * 0.2, height: side * 0.2)
                Circle().strokeBorder(M.gold, lineWidth: 2).frame(width: side * 0.2, height: side * 0.2)
                Text(playing ? "\(seq.count)" : "?").font(F.display(22)).molten()
            }
            .allowsHitTesting(false)
        }
    }

    // MARK: Round

    func start() {
        guard !playing else { return }
        guard store.spend(bet) else { store.show(toast: "Not enough coins for this entry"); return }
        store.trackPlay(bet: bet)
        Haptics.thud()
        score = 0; lives = 2; seq = []
        withAnimation(.spring(duration: 0.4)) { playing = true }
        Task { await nextRound() }
    }

    @MainActor
    func nextRound() async {
        seq.append(Int.random(in: 0..<4))
        await play()
    }

    @MainActor
    func play() async {
        showing = true
        note = "Watch the runes…"
        pos = 0
        try? await Task.sleep(for: .milliseconds(650))
        let on = max(260, 520 - seq.count * 22)
        for i in seq {
            guard playing else { return }
            lit = i
            Haptics.soft()
            try? await Task.sleep(for: .milliseconds(on))
            lit = nil
            try? await Task.sleep(for: .milliseconds(160))
        }
        showing = false
        note = "Your turn: repeat \(seq.count) rune\(seq.count == 1 ? "" : "s")"
    }

    @MainActor
    func tap(_ i: Int) async {
        guard playing, !showing, pos < seq.count else { return }
        lit = i
        Haptics.tap()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            if lit == i { lit = nil }
        }
        if seq[pos] == i {
            pos += 1
            if pos == seq.count {
                withAnimation(.spring) { score += 25 * seq.count }
                store.addHeat(1)
                Haptics.win()
                if seq.count >= TempleEchoView.maxLength {
                    note = "The temple sings! Perfect song."
                    try? await Task.sleep(for: .milliseconds(600))
                    finish()
                    return
                }
                showing = true
                note = "Song complete! +\(25 * seq.count)"
                try? await Task.sleep(for: .milliseconds(500))
                await nextRound()
            }
        } else {
            lives -= 1
            wrong = i
            Haptics.thud()
            showing = true
            try? await Task.sleep(for: .milliseconds(500))
            wrong = nil
            if lives <= 0 {
                note = "The runes go dark."
                finish()
            } else {
                note = "Wrong rune! Listen again."
                await play()
            }
        }
    }

    func finish() {
        guard playing else { return }
        playing = false
        showing = false
        lit = nil
        Haptics.win()
        withAnimation(.spring(duration: 0.45, bounce: 0.4)) { result = coins }
    }

    func collect(_ c: Int) {
        withAnimation(.spring(duration: 0.35)) { result = nil }
        if c > 0 {
            store.add(coins: c, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            store.trackWin(c)
        }
        withAnimation(.snappy) { score = 0; seq = []; lives = 2 }
    }
}
