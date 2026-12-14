import SwiftUI

/// One cell on the reels. `sym == nil` is an empty socket during respins.
struct Cell: Equatable {
    var sym: Sym?
    var value: CoinValue? = nil
    var isCoin: Bool { sym == .coin || sym == .orb }
}

/// Hold & Respin slot: ways pays in the base game, and 6+ lava coins
/// start respins where coins stick and every new one resets the counter to 3.
struct LavaCoinsView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef
    /// Daily casino mode: free spins at a fixed bet instead of paid spins.
    var daily = false

    enum Phase { case idle, spinning, respins, collecting }

    @State private var grid: [[Cell]] = []
    @State private var spinning: [Bool] = []
    @State private var drop: [CGFloat] = []
    @State private var betIndex = 0
    @State private var phase: Phase = .idle
    @State private var respinsLeft = 3
    @State private var spinningCells: Set<Int> = []
    @State private var highlight: Set<Int> = []
    @State private var fresh: Set<Int> = []
    @State private var tease: Int?
    @State private var win = 0
    @State private var message = ""
    @State private var gauge = 0
    @State private var banner: String?
    @State private var bigWin: (Int, String, String)?
    @State private var auto = false
    @State private var showInfo = false
    @State private var erupting = false

    var cols: Int { realm.cols }
    var rows: Int { realm.rows }
    var bet: Int { daily ? store.casinoBet : realm.bets[betIndex] }
    var active: Bool { daily ? store.screen == .casino : store.screen == .game(realm.id) }
    var trigger: Int { cols * rows >= 20 ? 8 : 6 }
    var gaugeMax: Int { daily ? 60 : (cols * rows >= 20 ? 200 : 125) }
    var lava: Color { store.lava(for: realm) }
    var hot: Color { store.s.skin == "classic" ? realm.lavaHot : store.skin.hot }
    var inFeature: Bool { phase == .respins || phase == .collecting }

    var body: some View {
        ZStack {
            VStack(spacing: 10) {
                GameTopBar(realm: realm, busy: phase != .idle) { auto = false; store.go(.hub) }
                header
                JackpotBoard(bet: bet)
                    .padding(.horizontal, 14)
                Spacer(minLength: 0)
                reels
                    .padding(.horizontal, 14)
                Spacer(minLength: 0)
                if inFeature {
                    RespinPips(left: respinsLeft, active: phase == .respins)
                } else {
                    WinPlate(win: win, message: message)
                        .padding(.horizontal, 14)
                }
                Spacer(minLength: 0)
                controls
                    .padding(.bottom, 8)
            }
            .padding(.top, 4)

            if let b = banner {
                SlamBanner(text: b).zIndex(2)
            }
            if let bw = bigWin {
                BigWinView(amount: bw.0, title: bw.1, subtitle: bw.2) { finishBigWin() }.zIndex(3)
            }
        }
        .sheet(isPresented: $showInfo) { LavaRules(realm: realm, bet: bet).presentationDetents([.large]) }
        .onAppear(perform: setup)
        .onDisappear { auto = false }
        .onChange(of: gauge) { if daily { store.s.casinoGauge = gauge } }
    }

    // MARK: Header with volcano and gauge

    var header: some View {
        HStack(spacing: 12) {
            VolcanoArt(realm: realm, level: max(1, store.level(of: realm.id)), erupting: erupting, lava: lava, hot: hot)
                .equatable()
                .frame(width: 120, height: 104)
            VStack(alignment: .leading, spacing: 5) {
                Text(realm.game.uppercased()).font(F.display(20)).molten().lineLimit(1).minimumScaleFactor(0.6)
                Text("LAVA GAUGE · fills with every coin").font(F.caps(8.5)).foregroundStyle(M.ash)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.55))
                        Capsule().fill(LinearGradient(colors: [lava, hot], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, g.size.width * Double(min(gauge, gaugeMax)) / Double(gaugeMax)))
                            .animation(.spring, value: gauge)
                    }
                    .overlay(Capsule().strokeBorder(M.gold.opacity(0.5), lineWidth: 1))
                }
                .frame(height: 10)
                Text(gauge >= gaugeMax ? "FULL: next spin starts respins!" : "\(trigger)+ coins start Lava Respins")
                    .font(F.body(11, .bold)).foregroundStyle(gauge >= gaugeMax ? M.gold : M.cream.opacity(0.7))
            }
        }
        .padding(.horizontal, 16)
    }

    // MARK: Reels

    var reels: some View {
        GeometryReader { g in
            let gap: CGFloat = 5
            let w = (g.size.width - 16 - gap * CGFloat(cols - 1)) / CGFloat(cols)
            let h = min(w, (g.size.height - 16 - gap * CGFloat(rows - 1)) / CGFloat(rows))
            ReelFrame(glow: lava, hot: inFeature || tease != nil) {
                HStack(spacing: gap) {
                    ForEach(0..<cols, id: \.self) { c in
                        column(c, size: CGSize(width: w, height: h), gap: gap)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(CGFloat(cols) / CGFloat(rows) * 1.02, contentMode: .fit)
    }

    func column(_ c: Int, size: CGSize, gap: CGFloat) -> some View {
        ZStack(alignment: .top) {
            VStack(spacing: gap) {
                ForEach(0..<rows, id: \.self) { r in
                    let i = c * rows + r
                    ZStack {
                        Socket(lit: highlight.contains(i) || (inFeature && cell(c, r).isCoin), hot: hot)
                        if !grid.isEmpty, !(spinning[safe: c] ?? false) {
                            cellView(c, r, size: size)
                        }
                    }
                    .frame(width: size.width, height: size.height)
                }
            }
            if spinning[safe: c] ?? false {
                ReelBlur(pool: Sym.allCases, rows: rows, cell: CGSize(width: size.width, height: size.height + gap), seed: c)
                    .frame(height: size.height * CGFloat(rows) + gap * CGFloat(rows - 1))
            }
        }
        .offset(y: drop[safe: c] ?? 0)
        .overlay {
            if tease == c {
                RoundedRectangle(cornerRadius: 12).strokeBorder(M.gold, lineWidth: 3)
                    .shadow(color: M.lava, radius: 12)
                    .phaseAnimator([0.4, 1]) { v, p in v.opacity(p) } animation: { _ in .easeInOut(duration: 0.25) }
            }
        }
    }

    @ViewBuilder func cellView(_ c: Int, _ r: Int, size: CGSize) -> some View {
        let i = c * rows + r
        let cl = cell(c, r)
        if spinningCells.contains(i) {
            ReelBlur(pool: [.coin, .orb, .coin], rows: 1, cell: size, seed: i)
                .opacity(0.45)
        } else if let s = cl.sym {
            let dim = (!highlight.isEmpty && !highlight.contains(i) && phase == .idle) || (inFeature && !cl.isCoin)
            SymbolView(sym: s, value: cl.value, bet: bet, dim: dim, animated: fresh.contains(i) || highlight.contains(i))
                .equatable()
                .padding(3)
                .scaleEffect(fresh.contains(i) ? 1.18 : (highlight.contains(i) && phase == .idle ? 1.06 : 1))
                .animation(.spring(duration: 0.35, bounce: 0.5), value: fresh)
                .transition(.scale(scale: 0.3).combined(with: .opacity))
        }
    }

    func cell(_ c: Int, _ r: Int) -> Cell { grid[safe: c]?[safe: r] ?? Cell(sym: .ruby) }

    // MARK: Controls

    var controls: some View {
        VStack(spacing: 10) {
            if !daily && store.s.coins < realm.bets[0] && phase == .idle {
                BrokeCard(minBet: realm.bets[0])
            }
            HStack(alignment: .center, spacing: 12) {
                RoundIcon(icon: "info", label: "Rules") { showInfo = true }
                if daily {
                    FreeSpinsPlate(left: store.freeSpinsLeft, bet: bet)
                } else {
                    BetStepper(bets: realm.bets, index: $betIndex, disabled: phase != .idle || auto)
                }
                SpinButton(busy: phase != .idle || (daily && store.freeSpinsLeft == 0), auto: auto,
                           label: daily ? "FREE" : "SPIN", action: { Task { await spin() } }, toggleAuto: toggleAuto)
            }
        }
        .padding(.horizontal, 12)
    }

    func toggleAuto() {
        auto.toggle()
        if auto && phase == .idle { Task { await spin() } }
    }

    // MARK: Setup

    func setup() {
        message = daily && store.freeSpinsLeft == 0 ? "That's all for today. 20 new free spins tomorrow!" : "Land \(trigger) lava coins to start respins"
        grid = (0..<cols).map { c in (0..<rows).map { _ in randomCell(col: c) } }
        spinning = Array(repeating: false, count: cols)
        drop = Array(repeating: 0, count: cols)
        betIndex = 0
        if daily { gauge = min(store.s.casinoGauge, gaugeMax) }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-forceRespins") { gauge = gaugeMax }
        #endif
    }

    // MARK: Random

    func randomCell(col: Int) -> Cell {
        var items: [(Sym, Double)] = [(.ruby, 15), (.emerald, 15), (.sapphire, 13), (.amethyst, 12), (.topaz, 11), (.seven, 6), (.coin, 7), (.orb, 1.6)]
        if col > 0 { items.append((.wild, 4)) }
        let s = pick(items)
        return Cell(sym: s, value: s == .coin ? coinValue(respin: false) : nil)
    }

    func coinValue(respin: Bool) -> CoinValue {
        var items: [(CoinValue, Double)] = [(.mult(0.5), 28), (.mult(1), 30), (.mult(2), 20), (.mult(3), 10), (.mult(5), 6), (.mult(10), 2),
                                            (.jackpot(.mini), 2), (.jackpot(.minor), 0.7)]
        if respin { items.append((.jackpot(.major), 0.15)) }
        return pick(items)
    }

    func orbValue() -> CoinValue {
        pick([(.mult(2), 26), (.mult(3), 22), (.mult(5), 18), (.mult(10), 10), (.mult(20), 3),
              (.jackpot(.mini), 10), (.jackpot(.minor), 6), (.jackpot(.major), 1.2)])
    }

    // MARK: Base spin

    @MainActor
    func spin() async {
        guard phase == .idle, grid.count == cols else { return }
        if daily {
            guard store.useFreeSpin() else {
                auto = false
                store.show(toast: "No free spins left. Come back tomorrow!")
                return
            }
        } else {
            guard store.spend(bet) else {
                auto = false
                store.show(toast: "Not enough coins for this bet")
                return
            }
        }
        Haptics.tap()
        store.trackSpin(bet: bet)
        phase = .spinning
        withAnimation(.snappy) { win = 0; highlight = [] }

        var result = (0..<cols).map { c in (0..<rows).map { _ in randomCell(col: c) } }
        if gauge >= gaugeMax {
            // the full gauge guarantees the feature
            var spots = Array(0..<(cols * rows)).shuffled()
            var have = result.joined().filter(\.isCoin).count
            while have < trigger, let i = spots.popLast() {
                if !result[i / rows][i % rows].isCoin {
                    result[i / rows][i % rows] = Cell(sym: .coin, value: coinValue(respin: false)); have += 1
                }
            }
            gauge = 0
        }

        for c in 0..<cols { spinning[c] = true }
        try? await Task.sleep(for: .milliseconds(480))

        var coinsSoFar = 0
        for c in 0..<cols {
            let needLeft = trigger - coinsSoFar
            if needLeft > 0 && needLeft <= (cols - c) * rows && coinsSoFar >= trigger - 2 {
                tease = c
                Haptics.soft()
                try? await Task.sleep(for: .milliseconds(750))
            }
            grid[c] = result[c]
            drop[c] = -14
            spinning[c] = false
            withAnimation(.spring(duration: 0.3, bounce: 0.55)) { drop[c] = 0 }
            Haptics.soft()
            coinsSoFar += result[c].filter(\.isCoin).count
            try? await Task.sleep(for: .milliseconds(140))
        }
        tease = nil

        let coins = result.joined().filter(\.isCoin).count
        store.addHeat(coins)
        if coins >= trigger {
            await runRespins()
            return
        }
        gauge = min(gaugeMax, gauge + coins)

        let (mult, cells) = evaluateWays(result)
        let pay = Int((Double(bet) * mult * store.payBoost(realm)).rounded())
        if pay > 0 {
            store.trackWin(pay)
            withAnimation(.spring(duration: 0.35)) { highlight = cells; win = pay }
            Haptics.win()
            if pay >= bet * 10 {
                try? await Task.sleep(for: .milliseconds(500))
                withAnimation { bigWin = (pay, title(for: pay), "") }
                return
            }
            store.add(coins: pay, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.height * 0.55))
        } else {
            message = coins > 0 ? "\(coins) coin\(coins == 1 ? "" : "s") added to the lava gauge" : "Land \(trigger) lava coins to start respins"
        }
        if daily && store.freeSpinsLeft == 0 && win == 0 { message = "That's all for today. 20 new free spins tomorrow!" }
        phase = .idle
        await continueAuto()
    }

    @MainActor
    func continueAuto() async {
        guard auto else { return }
        try? await Task.sleep(for: .milliseconds(win > 0 ? 900 : 450))
        if auto && phase == .idle && active { await spin() }
    }

    func title(for pay: Int) -> String {
        pay >= bet * 50 ? "EPIC WIN!" : pay >= bet * 25 ? "MEGA WIN!" : "BIG WIN!"
    }

    /// Ways pays: matching symbols on adjacent reels from the left, wilds substitute.
    func evaluateWays(_ g: [[Cell]]) -> (Double, Set<Int>) {
        let table: [Sym: [Double]] = [
            .ruby: [0.08, 0.2, 0.6, 1.2], .emerald: [0.08, 0.2, 0.6, 1.2],
            .sapphire: [0.1, 0.3, 0.8, 1.6], .amethyst: [0.12, 0.4, 1, 2],
            .topaz: [0.15, 0.5, 1.25, 2.5], .seven: [0.3, 1, 3, 6],
        ]
        var total = 0.0
        var cells = Set<Int>()
        for (sym, pays) in table {
            var counts: [Int] = []
            for c in 0..<cols {
                let n = g[c].filter { $0.sym == sym || $0.sym == .wild }.count
                if n == 0 { break }
                counts.append(n)
            }
            guard counts.count >= 3 else { continue }
            let ways = counts.reduce(1, *)
            total += pays[min(counts.count, 6) - 3] * Double(ways)
            for c in 0..<counts.count {
                for r in 0..<rows where g[c][r].sym == sym || g[c][r].sym == .wild { cells.insert(c * rows + r) }
            }
        }
        return (total, cells)
    }

    // MARK: Respins

    @MainActor
    func runRespins() async {
        auto = false
        phase = .respins
        store.trackRespins()
        Haptics.thud()
        withAnimation(.spring(duration: 0.4)) { erupting = true; banner = "LAVA RESPINS!" }
        try? await Task.sleep(for: .milliseconds(1400))
        withAnimation(.easeOut(duration: 0.3)) { banner = nil }

        // clear everything that isn't a coin
        withAnimation(.easeInOut(duration: 0.35)) {
            for c in 0..<cols { for r in 0..<rows where !grid[c][r].isCoin { grid[c][r] = Cell(sym: nil) } }
        }
        respinsLeft = 3
        let p = cols * rows >= 20 ? 0.05 : 0.07

        while respinsLeft > 0 && !isFull {
            try? await Task.sleep(for: .milliseconds(450))
            respinsLeft -= 1
            let empties = (0..<(cols * rows)).filter { grid[$0 / rows][$0 % rows].sym == nil }
            withAnimation(.easeIn(duration: 0.15)) { spinningCells = Set(empties) }
            try? await Task.sleep(for: .milliseconds(650))
            var landed = false
            for c in 0..<cols {
                for r in 0..<rows {
                    let i = c * rows + r
                    guard spinningCells.contains(i) else { continue }
                    if Double.random(in: 0..<1) < p {
                        let orb = Double.random(in: 0..<1) < 0.15
                        withAnimation(.spring(duration: 0.4, bounce: 0.5)) {
                            grid[c][r] = Cell(sym: orb ? .orb : .coin, value: orb ? nil : coinValue(respin: true))
                            fresh.insert(i)
                        }
                        landed = true
                        Haptics.thud()
                    }
                    spinningCells.remove(i)
                }
                try? await Task.sleep(for: .milliseconds(70))
            }
            if landed {
                withAnimation(.spring(duration: 0.3, bounce: 0.6)) { respinsLeft = 3 }
                store.addHeat(1)
                try? await Task.sleep(for: .milliseconds(350))
                withAnimation { fresh = [] }
            }
        }
        spinningCells = []

        // reveal mystery orbs one by one
        for c in 0..<cols {
            for r in 0..<rows where grid[c][r].sym == .orb {
                try? await Task.sleep(for: .milliseconds(380))
                withAnimation(.spring(duration: 0.45, bounce: 0.5)) {
                    grid[c][r] = Cell(sym: .coin, value: orbValue())
                    fresh = [c * rows + r]
                }
                Haptics.thud()
            }
        }
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation { fresh = [] }

        // tally
        phase = .collecting
        var total = 0
        for c in 0..<cols {
            for r in 0..<rows {
                guard let v = grid[c][r].value else { continue }
                total += v.coins(bet: bet)
                withAnimation(.snappy(duration: 0.15)) { highlight = [c * rows + r]; win = total }
                Haptics.soft()
                try? await Task.sleep(for: .milliseconds(110))
            }
        }
        var subtitle = "\(grid.joined().filter(\.isCoin).count) LAVA COINS"
        if isFull {
            total += Jackpot.grand.mult * bet
            subtitle = "GRAND JACKPOT · FULL SCREEN"
            withAnimation(.spring) { banner = "GRAND JACKPOT!" }
            Haptics.win()
            try? await Task.sleep(for: .milliseconds(1500))
            withAnimation { banner = nil }
        }
        total = Int((Double(total) * store.payBoost(realm)).rounded())
        win = total
        withAnimation { erupting = false; highlight = [] }
        try? await Task.sleep(for: .milliseconds(300))
        withAnimation { bigWin = (total, total >= bet * 25 ? title(for: total) : "RESPINS WIN", subtitle) }
    }

    var isFull: Bool { grid.joined().allSatisfy(\.isCoin) }

    func finishBigWin() {
        guard let bw = bigWin else { return }
        let wasFeature = inFeature
        withAnimation(.easeOut(duration: 0.3)) { bigWin = nil }
        if wasFeature { store.trackWin(bw.0) }
        store.add(coins: bw.0, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
        if wasFeature {
            withAnimation(.easeInOut(duration: 0.4)) {
                grid = (0..<cols).map { c in (0..<rows).map { _ in randomCell(col: c) } }
                respinsLeft = 3
            }
            message = "Respins paid \(fmt(bw.0)) coins"
        }
        win = bw.0
        phase = .idle
        Task { await continueAuto() }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: - Jackpot plaques

struct JackpotBoard: View {
    let bet: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(Jackpot.allCases.reversed(), id: \.rawValue) { j in
                VStack(spacing: 1) {
                    Text(j.title).font(F.caps(9.5)).foregroundStyle(.white)
                    Text(short(j.mult * bet)).font(F.display(13)).molten().lineLimit(1).minimumScaleFactor(0.6)
                        .contentTransition(.numericText(value: Double(j.mult * bet)))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(LinearGradient(colors: [j.rim.opacity(0.85), j.rim.opacity(0.35), Color.black.opacity(0.6)], startPoint: .top, endPoint: .bottom))
                )
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(LinearGradient(colors: [M.goldHi, M.goldDeep], startPoint: .top, endPoint: .bottom), lineWidth: 1.2))
            }
        }
        .animation(.snappy, value: bet)
    }
}

struct RespinPips: View {
    let left: Int
    var active: Bool
    var body: some View {
        HStack(spacing: 12) {
            Text("RESPINS").font(F.caps(12)).foregroundStyle(M.ember)
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: "flame.fill")
                    .font(.system(size: 22, weight: .black))
                    .foregroundStyle(i < left ? AnyShapeStyle(LinearGradient(colors: [M.ember, M.magma], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(M.ash.opacity(0.25)))
                    .scaleEffect(i < left ? 1 : 0.8)
            }
            Text(active ? "\(left) LEFT" : "COUNTING").font(F.display(16)).molten()
        }
        .frame(maxWidth: .infinity).frame(height: 50)
        .slab(radius: 14, rim: M.gold, padding: 6)
        .padding(.horizontal, 14)
        .animation(.spring(duration: 0.3, bounce: 0.5), value: left)
    }
}

// MARK: - Rules

struct LavaRules: View {
    let realm: RealmDef
    let bet: Int
    var body: some View {
        ZStack {
            NightBackdrop(embers: false)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(realm.game.uppercased()).font(F.display(26)).molten()
                    Text("Matching symbols on neighbouring reels from the left pay \"ways\": every combination counts. The Volcano Wild stands in for any gem or 7.")
                        .font(F.body(14)).foregroundStyle(M.cream.opacity(0.85))
                    rule(.coin, "Lava Coin", "Shows a coin prize or a jackpot. Land \(realm.cols * realm.rows >= 20 ? 8 : 6) or more to start Lava Respins.")
                    rule(.orb, "Mystery Orb", "Counts as a coin and reveals a bigger prize when the respins end.")
                    rule(.wild, "Volcano Wild", "Substitutes for gems and Fire 7. Never on the first reel.")
                    VStack(alignment: .leading, spacing: 8) {
                        Text("LAVA RESPINS").font(F.display(16)).molten()
                        Text("Coins lock in place and you get 3 respins. Every new coin resets them to 3. Fill the whole grid for the GRAND jackpot.")
                            .font(F.body(14)).foregroundStyle(M.cream.opacity(0.85))
                        Text("Each coin you land in the base game also fills the lava gauge. A full gauge guarantees respins on the next spin.")
                            .font(F.body(14)).foregroundStyle(M.cream.opacity(0.85))
                    }
                    .slab(radius: 16, padding: 14)
                    HStack {
                        ForEach(Jackpot.allCases, id: \.rawValue) { j in
                            VStack(spacing: 2) {
                                LavaCoin(value: .jackpot(j), bet: bet, size: 58)
                                Text("×\(j.mult) bet").font(F.caps(9)).foregroundStyle(M.ash)
                            }
                            .frame(maxWidth: .infinity)
                        }
                    }
                    Text("Coins are virtual and have no cash value.").font(F.body(12)).foregroundStyle(M.ash)
                }
                .padding(22)
            }
        }
    }

    func rule(_ s: Sym, _ name: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            SymbolView(sym: s, value: .mult(2), bet: bet).frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(F.heavy(16)).foregroundStyle(.white)
                Text(text).font(F.body(13)).foregroundStyle(M.cream.opacity(0.8))
            }
        }
    }
}

/// Shows today's free spins in place of the bet stepper.
struct FreeSpinsPlate: View {
    let left: Int
    let bet: Int
    var body: some View {
        VStack(spacing: 2) {
            Text("FREE SPINS TODAY").font(F.caps(9)).foregroundStyle(M.ash)
            HStack(spacing: 4) {
                Text("\(left)").font(F.display(20)).molten()
                    .contentTransition(.numericText(value: Double(left)))
                Text("/ \(Store.dailySpins)").font(F.heavy(13)).foregroundStyle(M.ash)
            }
            HStack(spacing: 3) {
                Text("BET").font(F.caps(8)).foregroundStyle(M.ash)
                CoinIcon(size: 12)
                Text(fmt(bet)).font(F.heavy(11)).foregroundStyle(M.cream)
            }
        }
        .frame(minWidth: 150, minHeight: 52)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(M.gold.opacity(0.6), lineWidth: 1.2))
        .animation(.snappy, value: left)
    }
}
