import SwiftUI

// MARK: - Model

enum GemPower: Equatable { case none, lineH, lineV, bomb, erupt }

struct GemTile: Identifiable, Equatable {
    let id: Int
    var kind: Int              // index into GemMatchView.kinds, -1 for an eruption stone
    var power: GemPower = .none
    var r: Int
    var c: Int
}

struct GemPop: Identifiable { let id = UUID(); let text: String; let p: CGPoint; let hot: Bool }
struct FireBeam: Identifiable { let id = UUID(); let row: Bool; let index: Int }
struct LavaBlast: Identifiable { let id = UUID(); let p: CGPoint }

/// Magma Match: a match-3 round of gems on a molten board.
/// A round costs an entry, gives a fixed number of moves, and the score turns into coins at the end.
struct GemMatchView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    static let n = 7
    static let movesPerRound = 20
    static let pointsPerBet = 1_700          // score that pays back one entry
    static let kinds: [Sym] = [.ruby, .emerald, .sapphire, .amethyst, .topaz, .seven]
    static let stars = [1_000, 2_000, 3_200]

    @State private var tiles: [GemTile] = []
    @State private var nextID = 0
    @State private var cell: CGFloat = 48
    @State private var betIndex = 0
    @State private var playing = false
    @State private var busy = false
    @State private var moves = GemMatchView.movesPerRound
    @State private var score = 0
    @State private var pops: [GemPop] = []
    @State private var beams: [FireBeam] = []
    @State private var blasts: [LavaBlast] = []
    @State private var clearing: Set<Int> = []
    @State private var banner: String?
    @State private var result: Int?
    @State private var boardFrame: CGRect = .zero
    @State private var hint: Set<Int> = []
    @State private var idle = 0
    @State private var swiped = false
    @State private var showInfo = false
    @State private var erupting = false

    var bet: Int { realm.bets[betIndex] }
    var coinsSoFar: Int { Int((Double(score * bet) / Double(GemMatchView.pointsPerBet) * store.payBoost(realm)).rounded()) }
    var lava: Color { store.lava(for: realm) }
    var hot: Color { store.s.skin == "classic" ? realm.lavaHot : store.skin.hot }

    var body: some View {
        ZStack {
            VStack(spacing: 10) {
                GameTopBar(realm: realm, busy: busy) {
                    if playing { endRound() } else { store.go(.hub) }
                }
                header
                Spacer(minLength: 0)
                stats.padding(.horizontal, 14)
                board
                Spacer(minLength: 0)
                controls.padding(.bottom, 8)
            }
            .padding(.top, 4)

            if let r = result {
                MatchResult(score: score, coins: r) { collect(r) }
                    .transition(.opacity.combined(with: .scale(scale: 1.1)))
                    .zIndex(3)
            }
        }
        .sheet(isPresented: $showInfo) { GemRules(realm: realm).presentationDetents([.large]) }
        .onAppear { if tiles.isEmpty { newBoard() } }
        .task(id: idle) {
            hint = []
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled, playing, !busy else { return }
            if let m = findMove() { withAnimation { hint = [m.0, m.1] } }
        }
    }

    // MARK: Header

    private var header: some View {
        let s = GemMatchView.stars
        return HStack(spacing: 12) {
            VolcanoArt(realm: realm, level: max(1, store.level(of: realm.id)), erupting: erupting, lava: lava, hot: hot)
                .equatable()
                .frame(width: 110, height: 96)
            VStack(alignment: .leading, spacing: 6) {
                Text(realm.game.uppercased()).font(F.display(22)).molten().lineLimit(1).minimumScaleFactor(0.6)
                Text("MAGMA METER · fill it for stars").font(F.caps(8.5)).foregroundStyle(M.ash)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.55))
                        Capsule().fill(LinearGradient(colors: [lava, hot], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, g.size.width * min(1, Double(score) / Double(s[2]))))
                            .animation(.spring, value: score)
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: "star.fill")
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(score >= s[i] ? M.gold : M.rockHi)
                                .shadow(color: score >= s[i] ? M.lava : .clear, radius: 4)
                                .position(x: g.size.width * Double(s[i]) / Double(s[2]) - (i == 2 ? 8 : 0), y: 5)
                        }
                    }
                    .overlay(Capsule().strokeBorder(M.gold.opacity(0.5), lineWidth: 1))
                }
                .frame(height: 10)
                Text(playing ? "Match 4 or 5 for fire powers" : "\(GemMatchView.movesPerRound) moves per round")
                    .font(F.body(11, .bold)).foregroundStyle(M.cream.opacity(0.7))
            }
        }
        .padding(.horizontal, 16)
    }

    private var stats: some View {
        HStack(spacing: 8) {
            stat("MOVES", "\(moves)", value: moves, warn: playing && moves <= 3)
            stat("SCORE", fmt(score), value: score)
            stat("COINS", fmt(coinsSoFar), value: coinsSoFar, gold: true)
        }
    }

    private func stat(_ k: String, _ v: String, value: Int, warn: Bool = false, gold: Bool = false) -> some View {
        VStack(spacing: 1) {
            Text(k).font(F.caps(9)).foregroundStyle(M.ash)
            HStack(spacing: 4) {
                if gold { CoinIcon(size: 16) }
                Text(v).font(F.display(19))
                    .foregroundStyle(warn ? M.magma : .white)
                    .contentTransition(.numericText(value: Double(value)))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .slab(radius: 14, rim: gold ? M.gold : (warn ? M.magma : M.lava.opacity(0.4)), padding: 4)
        .animation(.snappy, value: value)
    }

    // MARK: Board

    private var board: some View {
        let n = GemMatchView.n
        let side = cell * CGFloat(n)
        return ReelFrame(glow: lava, hot: busy) {
            ZStack(alignment: .topLeading) {
                GemSockets(columns: n)
                    .equatable()
                    .frame(width: side, height: side)
                ForEach(tiles) { t in
                    GemTileView(kind: t.kind, power: t.power, size: cell,
                                clearing: clearing.contains(t.id), hint: hint.contains(t.id))
                        .equatable()
                        .frame(width: cell, height: cell)
                        .position(x: CGFloat(t.c) * cell + cell / 2, y: CGFloat(t.r) * cell + cell / 2)
                }
                ForEach(beams) { b in
                    Capsule()
                        .fill(LinearGradient(colors: [hot.opacity(0), M.goldHi, hot, M.goldHi, hot.opacity(0)],
                                             startPoint: b.row ? .leading : .top, endPoint: b.row ? .trailing : .bottom))
                        .shadow(color: lava, radius: 10)
                        .frame(width: b.row ? side : cell * 0.55, height: b.row ? cell * 0.55 : side)
                        .position(x: b.row ? side / 2 : CGFloat(b.index) * cell + cell / 2,
                                  y: b.row ? CGFloat(b.index) * cell + cell / 2 : side / 2)
                        .transition(.opacity)
                        .allowsHitTesting(false)
                }
                ForEach(blasts) { b in
                    Circle()
                        .fill(RadialGradient(colors: [M.goldHi, hot, lava.opacity(0)], center: .center, startRadius: 0, endRadius: cell * 1.6))
                        .frame(width: cell * 3.2, height: cell * 3.2)
                        .position(b.p)
                        .transition(.scale(scale: 0.2).combined(with: .opacity))
                        .allowsHitTesting(false)
                }
                ForEach(pops) { p in
                    Text(p.text).font(F.display(22)).molten()
                        .shadow(color: p.hot ? M.magma : .black, radius: 4)
                        .position(p.p)
                        .transition(.asymmetric(insertion: .scale(scale: 0.3).combined(with: .opacity),
                                                removal: .move(edge: .top).combined(with: .opacity)))
                        .allowsHitTesting(false)
                }
                if let b = banner {
                    SlamBanner(text: b)
                        .scaleEffect(0.8)
                        .rotationEffect(.degrees(-5))
                        .position(x: side / 2, y: side / 2)
                        .allowsHitTesting(false)
                }
                if !playing && result == nil {
                    startCard.frame(width: side, height: side)
                }
            }
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
            .gesture(swipe)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { boardFrame = $0 }
        }
        .frame(maxWidth: .infinity)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
            cell = min(50, ((w - 28 - 16) / CGFloat(GemMatchView.n)).rounded(.down))
        }
        .padding(.horizontal, 14)
        .accessibilityLabel("Gem board")
    }

    private var startCard: some View {
        ZStack {
            Color.black.opacity(0.6)
            VStack(spacing: 12) {
                Text("\(GemMatchView.movesPerRound) MOVES").font(F.display(26)).molten()
                Text("Swipe a gem to swap it and match 3 or more. Your score melts into coins when the round ends.")
                    .font(F.body(13, .medium)).foregroundStyle(M.cream.opacity(0.9)).multilineTextAlignment(.center)
                    .padding(.horizontal, 22)
                if store.s.coins < realm.bets[0] {
                    BrokeCard(minBet: realm.bets[0])
                } else {
                    Button { startRound() } label: {
                        HStack(spacing: 6) { Text("PLAY"); CoinIcon(size: 22); Text(fmt(bet)) }
                    }
                    .buttonStyle(LavaButton(big: true))
                }
            }
        }
        .transition(.opacity)
    }

    private var controls: some View {
        HStack(spacing: 14) {
            RoundIcon(icon: "info", label: "How to play") { showInfo = true }
            BetStepper(bets: realm.bets, index: $betIndex, disabled: playing || busy)
            if playing {
                Button { endRound() } label: {
                    VStack(spacing: 0) {
                        Image(systemName: "flag.checkered").font(.system(size: 15, weight: .black))
                        Text("END").font(F.display(12))
                    }
                }
                .buttonStyle(LavaButton.cool)
                .fixedSize()
                .disabled(busy)
                .accessibilityLabel("End round and cash out")
            } else {
                Color.clear.frame(width: 50, height: 50)
            }
        }
    }

    // MARK: Input

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 6)
            .onChanged { v in
                guard !swiped, playing, !busy else { return }
                let dx = v.translation.width, dy = v.translation.height
                guard max(abs(dx), abs(dy)) > cell * 0.35 else { return }
                swiped = true
                let c = Int(v.startLocation.x / cell), r = Int(v.startLocation.y / cell)
                let (r2, c2) = abs(dx) > abs(dy) ? (r, c + (dx > 0 ? 1 : -1)) : (r + (dy > 0 ? 1 : -1), c)
                Task { @MainActor in await swap(r, c, r2, c2) }
            }
            .onEnded { _ in swiped = false }
    }

    // MARK: Board helpers

    private func inside(_ r: Int, _ c: Int) -> Bool { r >= 0 && c >= 0 && r < GemMatchView.n && c < GemMatchView.n }

    private func grid() -> [[Int?]] {
        var g = Array(repeating: Array(repeating: Int?.none, count: GemMatchView.n), count: GemMatchView.n)
        for (i, t) in tiles.enumerated() where inside(t.r, t.c) { g[t.r][t.c] = i }
        return g
    }

    private func make(_ kind: Int, _ r: Int, _ c: Int) -> GemTile {
        nextID += 1
        return GemTile(id: nextID, kind: kind, r: r, c: c)
    }

    private func newBoard() {
        let n = GemMatchView.n, k = GemMatchView.kinds.count
        var kinds = Array(repeating: Array(repeating: 0, count: n), count: n)
        repeat {
            for r in 0..<n {
                for c in 0..<n {
                    var v: Int
                    repeat { v = Int.random(in: 0..<k) } while
                        (c >= 2 && kinds[r][c - 1] == v && kinds[r][c - 2] == v) || (r >= 2 && kinds[r - 1][c] == v && kinds[r - 2][c] == v)
                    kinds[r][c] = v
                }
            }
        } while GemMatchView.findMove(kinds) == nil
        var t: [GemTile] = []
        for r in 0..<n { for c in 0..<n { t.append(make(kinds[r][c], r, c)) } }
        tiles = t
    }

    /// Runs of 3+ equal kinds, as tile indices plus direction.
    private func runs() -> [(cells: [Int], row: Bool)] {
        let g = grid(), n = GemMatchView.n
        var out: [(cells: [Int], row: Bool)] = []
        func kind(_ r: Int, _ c: Int) -> Int { g[r][c].map { tiles[$0].kind } ?? -2 }
        for r in 0..<n {
            var c = 0
            while c < n {
                let k = kind(r, c); var e = c
                while e + 1 < n && kind(r, e + 1) == k { e += 1 }
                if k >= 0 && e - c >= 2 { out.append(((c...e).compactMap { g[r][$0] }, true)) }
                c = e + 1
            }
        }
        for c in 0..<n {
            var r = 0
            while r < n {
                let k = kind(r, c); var e = r
                while e + 1 < n && kind(e + 1, c) == k { e += 1 }
                if k >= 0 && e - r >= 2 { out.append(((r...e).compactMap { g[$0][c] }, false)) }
                r = e + 1
            }
        }
        return out
    }

    static func findMove(_ k: [[Int]]) -> ((Int, Int), (Int, Int))? {
        let n = k.count
        var g = k
        func line(_ r: Int, _ c: Int) -> Bool {
            let v = g[r][c]
            guard v >= 0 else { return false }
            var h = 1, x = c - 1
            while x >= 0 && g[r][x] == v { h += 1; x -= 1 }
            x = c + 1
            while x < n && g[r][x] == v { h += 1; x += 1 }
            var vv = 1, y = r - 1
            while y >= 0 && g[y][c] == v { vv += 1; y -= 1 }
            y = r + 1
            while y < n && g[y][c] == v { vv += 1; y += 1 }
            return h >= 3 || vv >= 3
        }
        for r in 0..<n {
            for c in 0..<n {
                for (dr, dc) in [(0, 1), (1, 0)] {
                    let r2 = r + dr, c2 = c + dc
                    guard r2 < n, c2 < n else { continue }
                    if g[r][c] == -1 || g[r2][c2] == -1 { return ((r, c), (r2, c2)) }
                    g[r][c] = k[r2][c2]; g[r2][c2] = k[r][c]
                    let ok = line(r, c) || line(r2, c2)
                    g[r][c] = k[r][c]; g[r2][c2] = k[r2][c2]
                    if ok { return ((r, c), (r2, c2)) }
                }
            }
        }
        return nil
    }

    private func kindGrid() -> [[Int]] {
        var k = Array(repeating: Array(repeating: -3, count: GemMatchView.n), count: GemMatchView.n)
        for t in tiles where inside(t.r, t.c) { k[t.r][t.c] = t.kind }
        return k
    }

    private func findMove() -> (Int, Int)? {
        guard let m = GemMatchView.findMove(kindGrid()) else { return nil }
        let g = grid()
        guard let a = g[m.0.0][m.0.1], let b = g[m.1.0][m.1.1] else { return nil }
        return (tiles[a].id, tiles[b].id)
    }

    private func center(_ r: Int, _ c: Int) -> CGPoint { CGPoint(x: CGFloat(c) * cell + cell / 2, y: CGFloat(r) * cell + cell / 2) }

    // MARK: Round

    private func startRound() {
        guard !playing else { return }
        guard store.spend(bet) else {
            store.show(toast: "Not enough coins for this entry")
            return
        }
        store.trackPlay(bet: bet)
        Haptics.thud()
        withAnimation(.spring(duration: 0.4)) {
            score = 0
            moves = GemMatchView.movesPerRound
            playing = true
        }
        idle += 1
    }

    private func endRound() {
        guard playing, !busy else { return }
        playing = false
        hint = []
        Haptics.win()
        withAnimation(.spring(duration: 0.45, bounce: 0.4)) { result = coinsSoFar }
    }

    private func collect(_ coins: Int) {
        withAnimation(.spring(duration: 0.35)) { result = nil }
        if coins > 0 {
            store.add(coins: coins, from: CGPoint(x: boardFrame.midX, y: boardFrame.midY))
            store.trackWin(coins)
        }
        withAnimation(.snappy) { score = 0; moves = GemMatchView.movesPerRound }
    }

    // MARK: Swap and cascade

    @MainActor
    private func swap(_ r: Int, _ c: Int, _ r2: Int, _ c2: Int) async {
        guard inside(r, c), inside(r2, c2), !busy, playing else { return }
        let g = grid()
        guard let a = g[r][c], let b = g[r2][c2] else { return }
        busy = true
        idle += 1
        Haptics.soft()
        withAnimation(.spring(duration: 0.22)) {
            tiles[a].r = r2; tiles[a].c = c2
            tiles[b].r = r; tiles[b].c = c
        }
        try? await Task.sleep(for: .seconds(0.22))

        let ta = tiles[a], tb = tiles[b]
        var first: Set<Int> = []
        if ta.power == .erupt || tb.power == .erupt {
            let other = ta.power == .erupt ? tb : ta
            if other.power == .erupt {
                first = Set(tiles.map(\.id))
            } else {
                first = Set(tiles.filter { $0.kind == other.kind }.map(\.id)).union([ta.id, tb.id])
                if let i = tiles.firstIndex(where: { $0.id == (ta.power == .erupt ? ta.id : tb.id) }) { tiles[i].power = .none; tiles[i].kind = -2 }
            }
            await volcanoBurst()
        } else if ta.power != .none && tb.power != .none {
            first = [ta.id, tb.id]
        } else if runs().isEmpty {
            withAnimation(.spring(duration: 0.22)) {
                tiles[a].r = r; tiles[a].c = c
                tiles[b].r = r2; tiles[b].c = c2
            }
            try? await Task.sleep(for: .seconds(0.22))
            busy = false
            return
        }

        withAnimation(.snappy) { moves -= 1 }
        store.add(xp: max(2, bet / 50))
        await cascade(first: first, preferred: [ta.id, tb.id])
        busy = false
        if moves <= 0 { endRound() } else { idle += 1 }
    }

    @MainActor
    private func volcanoBurst() async {
        withAnimation { erupting = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.6))
            withAnimation { erupting = false }
        }
    }

    @MainActor
    private func cascade(first: Set<Int>, preferred: Set<Int>) async {
        var pending = first
        var prefer = preferred
        var combo = 0
        while true {
            let found = runs()
            if found.isEmpty && pending.isEmpty { break }

            // 1. which tiles become powers
            var created: [Int: GemPower] = [:]
            var count: [Int: Int] = [:]
            for run in found { for i in run.cells { count[tiles[i].id, default: 0] += 1 } }
            for (id, k) in count where k >= 2 {
                if let i = tiles.firstIndex(where: { $0.id == id }), tiles[i].power == .none { created[id] = .bomb }
            }
            for run in found where run.cells.count >= 4 {
                let ids = run.cells.map { tiles[$0].id }
                guard !ids.contains(where: { created[$0] != nil }) else { continue }
                let free = run.cells.filter { tiles[$0].power == .none }
                guard !free.isEmpty else { continue }
                let pick = free.first { prefer.contains(tiles[$0].id) } ?? free[free.count / 2]
                created[tiles[pick].id] = run.cells.count >= 5 ? .erupt : (run.row ? .lineH : .lineV)
            }

            // 2. tiles to clear, with powers chaining
            var clear = pending
            for run in found { for i in run.cells { clear.insert(tiles[i].id) } }
            for id in created.keys { clear.remove(id) }
            var queue = Array(clear)
            var fired: Set<Int> = []
            var newBeams: [FireBeam] = [], newBlasts: [LavaBlast] = []
            while let id = queue.popLast() {
                guard !fired.contains(id), let t = tiles.first(where: { $0.id == id }), t.power != .none else { continue }
                fired.insert(id)
                var hit: [GemTile] = []
                switch t.power {
                case .lineH: hit = tiles.filter { $0.r == t.r }; newBeams.append(FireBeam(row: true, index: t.r))
                case .lineV: hit = tiles.filter { $0.c == t.c }; newBeams.append(FireBeam(row: false, index: t.c))
                case .bomb: hit = tiles.filter { abs($0.r - t.r) <= 1 && abs($0.c - t.c) <= 1 }; newBlasts.append(LavaBlast(p: center(t.r, t.c)))
                case .erupt:
                    let common = Dictionary(grouping: tiles.filter { $0.kind >= 0 }, by: \.kind).max { $0.value.count < $1.value.count }?.key ?? 0
                    hit = tiles.filter { $0.kind == common }
                case .none: break
                }
                for h in hit where created[h.id] == nil && !clear.contains(h.id) {
                    clear.insert(h.id); queue.append(h.id)
                }
            }
            if clear.isEmpty && created.isEmpty { break }

            // 3. score
            let gained = clear.count * 10 * (combo + 1) + created.count * 30
            let pts = tiles.filter { clear.contains($0.id) }.map { center($0.r, $0.c) }
            let mid = pts.isEmpty ? CGPoint(x: cell * 3.5, y: cell * 3.5)
                : CGPoint(x: pts.map(\.x).reduce(0, +) / CGFloat(pts.count), y: pts.map(\.y).reduce(0, +) / CGFloat(pts.count))
            let pop = GemPop(text: "+\(gained)", p: mid, hot: combo > 0)
            withAnimation(.spring(duration: 0.3, bounce: 0.5)) {
                score += gained
                pops.append(pop)
                beams += newBeams
                blasts += newBlasts
            }
            store.addHeat(1)
            if !newBeams.isEmpty || !newBlasts.isEmpty { Haptics.thud() } else { Haptics.tap() }
            if combo >= 1 {
                let words = ["HOT!", "SIZZLING!", "MOLTEN!", "VOLCANIC!"]
                let word = words[min(combo - 1, words.count - 1)]
                withAnimation(.spring(duration: 0.35, bounce: 0.6)) { banner = word }
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.9))
                    if banner == word { withAnimation(.easeOut(duration: 0.25)) { banner = nil } }
                }
            }
            let popID = pop.id, beamIDs = Set(newBeams.map(\.id)), blastIDs = Set(newBlasts.map(\.id))
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.7))
                withAnimation(.easeOut(duration: 0.3)) { pops.removeAll { $0.id == popID } }
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(0.3))
                withAnimation(.easeOut(duration: 0.25)) {
                    beams.removeAll { beamIDs.contains($0.id) }
                    blasts.removeAll { blastIDs.contains($0.id) }
                }
            }

            // 4. melt the gems and light new powers
            withAnimation(.easeIn(duration: 0.18)) { clearing = clear }
            withAnimation(.spring(duration: 0.35, bounce: 0.6)) {
                for (id, p) in created {
                    if let i = tiles.firstIndex(where: { $0.id == id }) {
                        tiles[i].power = p
                        if p == .erupt { tiles[i].kind = -1 }
                    }
                }
            }
            try? await Task.sleep(for: .seconds(0.2))
            var tr = Transaction(); tr.disablesAnimations = true
            withTransaction(tr) {
                tiles.removeAll { clear.contains($0.id) }
                clearing = []
            }

            // 5. gravity and refill
            await refill()
            combo += 1
            pending = []
            prefer = []
        }
        if GemMatchView.findMove(kindGrid()) == nil { await shuffle() }
    }

    @MainActor
    private func refill() async {
        let n = GemMatchView.n
        var add: [GemTile] = []
        var target: [Int: Int] = [:]
        for c in 0..<n {
            let col = tiles.filter { $0.c == c }.sorted { $0.r > $1.r }
            var r = n - 1
            for t in col { target[t.id] = r; r -= 1 }
            let missing = r + 1
            for k in 0..<missing {
                let t = make(Int.random(in: 0..<GemMatchView.kinds.count), -1 - k, c)
                add.append(t)
                target[t.id] = missing - 1 - k
            }
        }
        var tr = Transaction(); tr.disablesAnimations = true
        withTransaction(tr) { tiles += add }
        try? await Task.sleep(for: .milliseconds(16))
        withAnimation(.spring(duration: 0.38, bounce: 0.25)) {
            for i in tiles.indices { if let r = target[tiles[i].id] { tiles[i].r = r } }
        }
        try? await Task.sleep(for: .seconds(0.36))
    }

    @MainActor
    private func shuffle() async {
        withAnimation(.spring(duration: 0.35, bounce: 0.6)) { banner = "SHUFFLE!" }
        try? await Task.sleep(for: .seconds(0.5))
        var tries = 0
        repeat {
            var pool = tiles.filter { $0.power == .none }.map(\.kind).shuffled()
            for i in tiles.indices where tiles[i].power == .none { tiles[i].kind = pool.removeLast() }
            tries += 1
        } while (!runs().isEmpty || GemMatchView.findMove(kindGrid()) == nil) && tries < 50
        if tries >= 50 { withAnimation { newBoard() } }
        withAnimation(.easeOut(duration: 0.25)) { banner = nil }
    }
}

// MARK: - Tile

private struct GemSockets: View, Equatable {
    let columns: Int

    var body: some View {
        Canvas { context, size in
            let cell = size.width / CGFloat(columns)
            let socket = RoundedRectangle(cornerRadius: 8, style: .continuous)
            var light = Path()
            var dark = Path()
            for row in 0..<columns {
                for column in 0..<columns {
                    let frame = CGRect(x: CGFloat(column) * cell + 1.5, y: CGFloat(row) * cell + 1.5,
                                       width: cell - 3, height: cell - 3)
                    let path = socket.path(in: frame)
                    if (row + column).isMultiple(of: 2) {
                        light.addPath(path)
                    } else {
                        dark.addPath(path)
                    }
                }
            }
            context.fill(light, with: .color(Color(hex: 0x34124A)))
            context.fill(dark, with: .color(Color(hex: 0x280C3A)))
        }
        .allowsHitTesting(false)
    }
}

private struct GemTileView: View, Equatable {
    let kind: Int
    let power: GemPower
    let size: CGFloat
    var clearing = false
    var hint = false

    var body: some View {
        ZStack {
            if power != .none {
                Circle().fill(RadialGradient(colors: [M.lava.opacity(0.75), .clear], center: .center, startRadius: 0, endRadius: size * 0.55))
                    .phaseAnimator([0.8, 1.1]) { v, p in v.scaleEffect(p) } animation: { _ in .easeInOut(duration: 0.6) }
            }
            if power == .erupt || kind == -1 {
                SymbolView(sym: .wild)
                    .phaseAnimator([0, 1]) { v, p in v.rotationEffect(.degrees(p == 1 ? 6 : -6)) } animation: { _ in .easeInOut(duration: 0.5) }
            } else if kind >= 0 {
                SymbolView(sym: GemMatchView.kinds[kind], animated: power != .none)
                    .equatable()
            }
            switch power {
            case .lineH, .lineV:
                HStack(spacing: size * 0.36) {
                    Image(systemName: "flame.fill").rotationEffect(.degrees(-90))
                    Image(systemName: "flame.fill").rotationEffect(.degrees(90))
                }
                .font(.system(size: size * 0.26, weight: .black))
                .foregroundStyle(LinearGradient(colors: [M.goldHi, M.lava], startPoint: .top, endPoint: .bottom))
                .shadow(color: M.magma, radius: 3)
                .rotationEffect(.degrees(power == .lineV ? 90 : 0))
            case .bomb:
                Circle().strokeBorder(AngularGradient(colors: [M.magma, M.ember, M.goldHi, M.ember, M.magma], center: .center), lineWidth: size * 0.08)
                    .padding(size * 0.02)
                    .phaseAnimator([0, 1]) { v, p in v.rotationEffect(.degrees(p * 360)) } animation: { _ in .linear(duration: 2) }
            default: EmptyView()
            }
        }
        .padding(size * 0.06)
        .scaleEffect(clearing ? 1.35 : 1)
        .opacity(clearing ? 0 : 1)
        .phaseAnimator(hint ? [0, 1] : [0]) { v, p in v.scaleEffect(p == 1 ? 1.14 : 1) } animation: { _ in .easeInOut(duration: 0.45) }
    }
}

// MARK: - Result and rules

struct MatchResult: View {
    let score: Int
    let coins: Int
    var stars: [Int] = GemMatchView.stars
    let collect: () -> Void
    @State private var start = Date()

    var body: some View {
        let stars = self.stars.filter { score >= $0 }.count
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            if stars >= 2 { Sparks(start: start).ignoresSafeArea().allowsHitTesting(false) }
            VStack(spacing: 14) {
                Text(stars == 3 ? "VOLCANIC!" : stars == 2 ? "RED HOT!" : stars == 1 ? "NICE HEAT!" : "ROUND OVER")
                    .font(F.display(34)).molten().lineLimit(1).minimumScaleFactor(0.6)
                HStack(spacing: 10) {
                    ForEach(0..<3, id: \.self) { i in
                        Image(systemName: "star.fill")
                            .font(.system(size: i == 1 ? 58 : 44, weight: .black))
                            .foregroundStyle(i < stars ? AnyShapeStyle(LinearGradient(colors: [M.goldHi, M.gold, M.goldDeep], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(M.rock))
                            .shadow(color: i < stars ? M.lava : .clear, radius: 10)
                            .offset(y: i == 1 ? -8 : 0)
                            .phaseAnimator(i < stars ? [0, 1] : [1]) { v, p in v.scaleEffect(p == 0 ? 0.3 : 1) } animation: { _ in .spring(duration: 0.5, bounce: 0.6).delay(Double(i) * 0.2) }
                    }
                }
                Text("Score \(fmt(score))").font(F.heavy(16)).foregroundStyle(M.ash)
                HStack(spacing: 8) {
                    CoinIcon(size: 36)
                    Text("+\(fmt(coins))").font(F.display(36)).molten()
                }
                Button("COLLECT", action: collect)
                    .buttonStyle(LavaButton(big: true))
            }
            .padding(26)
            .slab(radius: 30, rim: M.gold, padding: 10)
            .padding(.horizontal, 28)
        }
        .onAppear { start = Date() }
    }
}

struct GemRules: View {
    let realm: RealmDef
    private let iconSize: CGFloat = 56

    var body: some View {
        ZStack {
            NightBackdrop(embers: false)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(realm.game.uppercased()).font(F.display(26)).molten()
                    rule(AnyView(SymbolView(sym: .ruby)), "Match 3", "Swipe a gem into its neighbour to make a line of 3 or more of the same gem.")
                    rule(AnyView(GemTileView(kind: 1, power: .lineH, size: iconSize)), "Fire Gem",
                         "Match 4 in a line. It burns through a whole row or column.")
                    rule(AnyView(GemTileView(kind: 2, power: .bomb, size: iconSize)), "Lava Bomb",
                         "Match in an L or T shape. It melts a 3×3 area.")
                    rule(AnyView(SymbolView(sym: .wild)), "Eruption Stone",
                         "Match 5 in a line. Swap it with any gem to melt every gem of that colour.")
                    Text("Each round costs its entry and gives \(GemMatchView.movesPerRound) moves. Cascades multiply your points. Every \(fmt(GemMatchView.pointsPerBet)) points pays back one full entry in virtual coins. Tap END to cash out a round early.")
                        .font(F.body(14)).foregroundStyle(M.cream.opacity(0.85))
                        .slab(radius: 16, padding: 14)
                    Text("Coins are virtual and have no cash value.").font(F.body(12)).foregroundStyle(M.ash)
                }
                .padding(22)
            }
        }
    }

    func rule(_ art: AnyView, _ name: String, _ text: String) -> some View {
        HStack(spacing: 14) {
            art.frame(width: iconSize, height: iconSize)
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(F.heavy(16)).foregroundStyle(.white)
                Text(text).font(F.body(13)).foregroundStyle(M.cream.opacity(0.8))
            }
        }
    }
}
