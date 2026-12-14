import SwiftUI

/// Forge Strike: a spark swings across the heat bar. Strike when it is inside the golden zone.
struct ForgeStrikeView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    static let strikes = 10
    static let stars = [400, 650, 850]
    static let math = RoundMath(pointsPerBet: 550)

    @State private var betIndex = 0
    @State private var playing = false
    @State private var score = 0
    @State private var left = ForgeStrikeView.strikes
    @State private var result: Int?
    @State private var swingStart = Date()
    @State private var speed = 0.7            // full sweeps per second
    @State private var zone = 0.5             // zone centre, 0…1
    @State private var width = 0.22           // zone width, 0…1
    @State private var frozen: Double?        // spark position held after a strike
    @State private var verdict: (String, Color, Int)?
    @State private var hammer = false
    @State private var glow = 0.0
    @State private var streak = 0

    var bet: Int { realm.bets[betIndex] }
    var coins: Int { ForgeStrikeView.math.coins(score: score, bet: bet, boost: store.payBoost(realm)) }

    var body: some View {
        MiniGameShell(
            realm: realm,
            stats: [GameStat(title: "STRIKES", value: "\(left)", raw: left, warn: playing && left <= 2),
                    GameStat(title: "SCORE", value: fmt(score), raw: score),
                    GameStat(title: "COINS", value: fmt(coins), raw: coins, gold: true)],
            score: score, stars: ForgeStrikeView.stars,
            hint: playing ? (streak >= 2 ? "Perfect streak ×\(streak)!" : "Tap STRIKE inside the gold") : "\(ForgeStrikeView.strikes) strikes · timing",
            startTitle: "FORGE THE CROWN",
            startText: "A spark swings across the heat bar. Tap STRIKE while it is inside the golden zone. The zone shrinks and the spark speeds up.",
            rules: [
                GameRule(icon: AnyView(RuneBadge(icon: "hammer.fill", color: M.gold, lit: true)), title: "Perfect", text: "Hit the very centre of the zone: 100 points, plus 20 for each perfect in a row."),
                GameRule(icon: AnyView(RuneBadge(icon: "checkmark", color: M.emerald)), title: "Good", text: "Anywhere inside the golden zone: 60 points."),
                GameRule(icon: AnyView(RuneBadge(icon: "xmark", color: M.rock)), title: "Miss", text: "Outside the zone the ingot cools: no points."),
            ],
            pointsPerBet: ForgeStrikeView.math.pointsPerBet,
            betIndex: $betIndex, playing: playing, busy: frozen != nil, result: result,
            canEndEarly: false,
            onStart: start, onEnd: finish, onCollect: collect
        ) { side in
            board(side)
        }
    }

    func position(at d: Date) -> Double {
        let t = d.timeIntervalSince(swingStart) * speed
        let k = t.truncatingRemainder(dividingBy: 2)
        return k < 1 ? k : 2 - k
    }

    func board(_ side: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [Color(hex: 0x2E1A0C), Color(hex: 0x120804)], startPoint: .top, endPoint: .bottom)
            VStack(spacing: side * 0.05) {
                anvil(side)
                    .frame(height: side * 0.48)
                bar(side)
                    .frame(height: 34)
                    .padding(.horizontal, 18)
                Button(action: strike) {
                    HStack(spacing: 8) { Image(systemName: "hammer.fill"); Text("STRIKE") }
                }
                .buttonStyle(LavaButton(big: true))
                .disabled(!playing || frozen != nil)
                .opacity(playing ? 1 : 0.4)
            }
            if let v = verdict {
                Text(v.0).font(F.display(30)).foregroundStyle(v.1)
                    .shadow(color: .black, radius: 3)
                    .offset(y: -side * 0.32)
                    .transition(.scale(scale: 0.4).combined(with: .opacity))
                    .id(v.2)
                    .allowsHitTesting(false)
            }
        }
    }

    func anvil(_ side: CGFloat) -> some View {
        ZStack {
            // ingot glow
            Ellipse().fill(RadialGradient(colors: [M.gold.opacity(0.35 + 0.5 * glow), .clear], center: .center, startRadius: 4, endRadius: side * 0.3))
                .frame(width: side * 0.7, height: side * 0.3)
                .offset(y: -side * 0.02)
            // anvil body
            Path { p in
                let w = side * 0.5, x0 = side * 0.25
                p.move(to: CGPoint(x: x0, y: side * 0.2)); p.addLine(to: CGPoint(x: x0 + w, y: side * 0.2))
                p.addQuadCurve(to: CGPoint(x: x0 + w + side * 0.1, y: side * 0.14), control: CGPoint(x: x0 + w + side * 0.09, y: side * 0.2))
                p.addLine(to: CGPoint(x: x0 + w - side * 0.04, y: side * 0.14))
                p.addLine(to: CGPoint(x: x0 + w * 0.7, y: side * 0.3)); p.addLine(to: CGPoint(x: x0 + w * 0.82, y: side * 0.4))
                p.addLine(to: CGPoint(x: x0 + w * 0.18, y: side * 0.4)); p.addLine(to: CGPoint(x: x0 + w * 0.3, y: side * 0.3))
                p.addLine(to: CGPoint(x: x0 + side * 0.04, y: side * 0.2)); p.closeSubpath()
            }
            .fill(LinearGradient(colors: [Color(hex: 0x8A8FA8), Color(hex: 0x2E3244)], startPoint: .top, endPoint: .bottom))
            .frame(width: side, height: side * 0.48)
            // ingot
            RoundedRectangle(cornerRadius: 4)
                .fill(LinearGradient(colors: [M.goldHi, M.gold.mix(M.magma, 1 - glow), M.goldDeep], startPoint: .top, endPoint: .bottom))
                .frame(width: side * 0.26, height: side * 0.06)
                .shadow(color: M.lava.opacity(glow), radius: 10)
                .offset(y: -side * 0.075)
            // hammer
            ZStack(alignment: .top) {
                RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0x6A4026)).frame(width: 7, height: side * 0.2).offset(y: 12)
                RoundedRectangle(cornerRadius: 4).fill(LinearGradient(colors: [Color(hex: 0xC8CCDA), Color(hex: 0x5A5E72)], startPoint: .top, endPoint: .bottom))
                    .frame(width: side * 0.14, height: side * 0.07)
            }
            .rotationEffect(.degrees(hammer ? 85 : 20), anchor: .bottom)
            .offset(x: side * 0.16, y: -side * 0.2)
            .animation(.spring(duration: 0.18, bounce: 0.2), value: hammer)
        }
    }

    func bar(_ side: CGFloat) -> some View {
        GeometryReader { g in
            let w = g.size.width
            TimelineView(.animation(paused: !playing || frozen != nil)) { tl in
                let x = frozen ?? (playing ? position(at: tl.date) : 0.5)
                ZStack(alignment: .leading) {
                    Capsule().fill(LinearGradient(colors: [M.crust, M.magma, M.crust], startPoint: .leading, endPoint: .trailing))
                    Capsule().fill(LinearGradient(colors: [M.goldDeep, M.goldHi, M.goldDeep], startPoint: .leading, endPoint: .trailing))
                        .frame(width: w * width)
                        .offset(x: w * (zone - width / 2))
                    Rectangle().fill(.white.opacity(0.9)).frame(width: 2)
                        .offset(x: w * zone - 1)
                        .padding(.vertical, 6)
                    Circle().fill(RadialGradient(colors: [.white, M.ember, M.lava.opacity(0)], center: .center, startRadius: 1, endRadius: 16))
                        .frame(width: 32, height: 32)
                        .offset(x: w * x - 16)
                }
                .overlay(Capsule().strokeBorder(M.gold.opacity(0.7), lineWidth: 1.5))
            }
        }
    }

    // MARK: Round

    func newZone() {
        let done = ForgeStrikeView.strikes - left
        width = max(0.08, 0.24 - Double(done) * 0.016)
        speed = 0.65 + Double(done) * 0.09
        zone = Double.random(in: (width / 2 + 0.05)...(1 - width / 2 - 0.05))
        swingStart = Date().addingTimeInterval(-Double.random(in: 0..<1) / speed)
    }

    func start() {
        guard !playing else { return }
        guard store.spend(bet) else { store.show(toast: "Not enough coins for this entry"); return }
        store.trackPlay(bet: bet)
        Haptics.thud()
        score = 0; left = ForgeStrikeView.strikes; streak = 0; frozen = nil; glow = 0
        newZone()
        withAnimation(.spring(duration: 0.4)) { playing = true }
    }

    func strike() {
        guard playing, frozen == nil else { return }
        let x = position(at: Date())
        frozen = x
        hammer = true
        let off = abs(x - zone)
        let gained: Int
        let v: (String, Color)
        if off <= width * 0.14 {
            streak += 1
            gained = 100 + 20 * (streak - 1)
            v = (streak > 1 ? "PERFECT ×\(streak)" : "PERFECT!", M.gold)
            Haptics.win()
        } else if off <= width / 2 {
            streak = 0
            gained = 60
            v = ("GOOD", M.emerald)
            Haptics.tap()
        } else {
            streak = 0
            gained = 0
            v = ("MISS", M.ash)
            Haptics.soft()
        }
        withAnimation(.spring(duration: 0.3, bounce: 0.5)) {
            score += gained
            left -= 1
            verdict = (v.0, v.1, left)
            glow = min(1, glow + Double(gained) / 1000)
        }
        if gained > 0 { store.addHeat(1) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            hammer = false
            try? await Task.sleep(for: .milliseconds(520))
            withAnimation { verdict = nil }
            if left <= 0 { finish(); return }
            newZone()
            frozen = nil
        }
    }

    func finish() {
        guard playing else { return }
        playing = false
        frozen = nil
        Haptics.win()
        withAnimation(.spring(duration: 0.45, bounce: 0.4)) { result = coins }
    }

    func collect(_ c: Int) {
        withAnimation(.spring(duration: 0.35)) { result = nil }
        if c > 0 {
            store.add(coins: c, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            store.trackWin(c)
        }
        withAnimation(.snappy) { score = 0; left = ForgeStrikeView.strikes; glow = 0; streak = 0 }
    }
}
