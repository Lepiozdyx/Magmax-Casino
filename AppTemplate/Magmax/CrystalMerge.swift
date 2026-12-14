import SwiftUI

/// Crystal Merge: slide all crystals on a 4×4 board. Two of the same tier fuse into the next one.
struct CrystalMergeView: View {
    @Environment(Store.self) private var store
    let realm: RealmDef

    struct Tile: Identifiable, Equatable { let id: Int; var tier: Int; var r: Int; var c: Int; var fused = false }

    static let n = 4
    static let moves = 40
    static let stars = [200, 400, 700]
    static let math = RoundMath(pointsPerBet: 320)
    static let ladder: [Sym] = [.emerald, .sapphire, .amethyst, .ruby, .topaz, .seven, .orb, .wild]

    @State private var tiles: [Tile] = []
    @State private var nextID = 0
    @State private var betIndex = 0
    @State private var playing = false
    @State private var busy = false
    @State private var movesLeft = CrystalMergeView.moves
    @State private var score = 0
    @State private var best = 1
    @State private var result: Int?
    @State private var swiped = false

    var bet: Int { realm.bets[betIndex] }
    var coins: Int { CrystalMergeView.math.coins(score: score, bet: bet, boost: store.payBoost(realm)) }

    var body: some View {
        MiniGameShell(
            realm: realm,
            stats: [GameStat(title: "MOVES", value: "\(movesLeft)", raw: movesLeft, warn: playing && movesLeft <= 5),
                    GameStat(title: "SCORE", value: fmt(score), raw: score),
                    GameStat(title: "COINS", value: fmt(coins), raw: coins, gold: true)],
            score: score, stars: CrystalMergeView.stars,
            hint: playing ? "Best crystal: \(1 << best)" : "Swipe to slide · \(CrystalMergeView.moves) moves",
            startTitle: "FUSE THE CRYSTALS",
            startText: "Swipe to slide every crystal. Two of the same kind fuse into a bigger one and score its value.",
            rules: [
                GameRule(icon: AnyView(MergeTileView(tier: 1)), title: "Slide", text: "Swipe up, down, left or right. All crystals slide as far as they can."),
                GameRule(icon: AnyView(MergeTileView(tier: 2)), title: "Fuse", text: "Two equal crystals that meet fuse into the next tier and score its number."),
                GameRule(icon: AnyView(MergeTileView(tier: 6)), title: "Climb the ladder", text: "Emerald, sapphire, amethyst, ruby, topaz, fire 7, orb and the volcano at the top."),
            ],
            pointsPerBet: CrystalMergeView.math.pointsPerBet,
            betIndex: $betIndex, playing: playing, busy: busy, result: result,
            onStart: start, onEnd: finish, onCollect: collect
        ) { side in
            board(side)
        }
        .onAppear { if tiles.isEmpty { reset() } }
    }

    func board(_ side: CGFloat) -> some View {
        let n = CrystalMergeView.n
        let cell = side / CGFloat(n)
        return ZStack(alignment: .topLeading) {
            Color(hex: 0x0E1230)
            ForEach(0..<(n * n), id: \.self) { i in
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(hex: 0x1C2350))
                    .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(M.ice.opacity(0.12), lineWidth: 1))
                    .frame(width: cell - 8, height: cell - 8)
                    .position(x: CGFloat(i % n) * cell + cell / 2, y: CGFloat(i / n) * cell + cell / 2)
            }
            ForEach(tiles) { t in
                MergeTileView(tier: t.tier)
                    .frame(width: cell - 8, height: cell - 8)
                    .scaleEffect(t.fused ? 1.12 : 1)
                    .position(x: CGFloat(t.c) * cell + cell / 2, y: CGFloat(t.r) * cell + cell / 2)
                    .transition(.scale(scale: 0.2).combined(with: .opacity))
            }
        }
        .frame(width: side, height: side)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 14)
                .onChanged { v in
                    guard !swiped, playing, !busy else { return }
                    let dx = v.translation.width, dy = v.translation.height
                    guard max(abs(dx), abs(dy)) > 24 else { return }
                    swiped = true
                    let dir = abs(dx) > abs(dy) ? (0, dx > 0 ? 1 : -1) : (dy > 0 ? 1 : -1, 0)
                    Task { @MainActor in await move(dr: dir.0, dc: dir.1) }
                }
                .onEnded { _ in swiped = false }
        )
        .accessibilityLabel("Crystal board")
        .accessibilityAction(named: "Slide left") { Task { await move(dr: 0, dc: -1) } }
        .accessibilityAction(named: "Slide right") { Task { await move(dr: 0, dc: 1) } }
        .accessibilityAction(named: "Slide up") { Task { await move(dr: -1, dc: 0) } }
        .accessibilityAction(named: "Slide down") { Task { await move(dr: 1, dc: 0) } }
    }

    // MARK: Board logic

    func reset() {
        tiles = []
        spawn(); spawn()
        best = tiles.map(\.tier).max() ?? 1
    }

    func spawn() {
        let n = CrystalMergeView.n
        let used = Set(tiles.map { $0.r * n + $0.c })
        guard let i = Array(0..<(n * n)).filter({ !used.contains($0) }).randomElement() else { return }
        nextID += 1
        tiles.append(Tile(id: nextID, tier: Double.random(in: 0..<1) < 0.9 ? 1 : 2, r: i / n, c: i % n))
    }

    func canMove() -> Bool {
        let n = CrystalMergeView.n
        if tiles.count < n * n { return true }
        var g = Array(repeating: Array(repeating: 0, count: n), count: n)
        for t in tiles { g[t.r][t.c] = t.tier }
        for r in 0..<n {
            for c in 0..<n {
                if c + 1 < n && g[r][c] == g[r][c + 1] { return true }
                if r + 1 < n && g[r][c] == g[r + 1][c] { return true }
            }
        }
        return false
    }

    @MainActor
    func move(dr: Int, dc: Int) async {
        guard playing, !busy else { return }
        let n = CrystalMergeView.n
        busy = true
        var next = tiles.map { var t = $0; t.fused = false; return t }
        var removed: Set<Int> = []
        var gained = 0
        var moved = false
        // walk lines in the direction of travel, front first
        for line in 0..<n {
            let idx: [Int] = (0..<n).map { k in
                let step = (dr + dc) > 0 ? n - 1 - k : k
                return dr != 0 ? step * n + line : line * n + step
            }
            var slot = 0
            var lastIdx: Int?
            for cellIdx in idx {
                guard let ti = next.firstIndex(where: { $0.r * n + $0.c == cellIdx && !removed.contains($0.id) }) else { continue }
                if let li = lastIdx, next[li].tier == next[ti].tier, !next[li].fused {
                    // fuse into the last placed tile
                    next[li].tier += 1
                    next[li].fused = true
                    gained += 1 << next[li].tier
                    next[ti].r = next[li].r; next[ti].c = next[li].c
                    removed.insert(next[ti].id)
                    moved = true
                } else {
                    let target = idx[slot]
                    let (r, c) = (target / n, target % n)
                    if next[ti].r != r || next[ti].c != c { moved = true }
                    next[ti].r = r; next[ti].c = c
                    lastIdx = ti
                    slot += 1
                }
            }
        }
        guard moved else { busy = false; return }
        Haptics.soft()
        withAnimation(.spring(duration: 0.18)) { tiles = next }
        try? await Task.sleep(for: .milliseconds(150))
        withAnimation(.spring(duration: 0.3, bounce: 0.6)) {
            tiles.removeAll { removed.contains($0.id) }
            score += gained
            movesLeft -= 1
            spawn()
        }
        if gained > 0 { Haptics.tap(); store.addHeat(gained >= 16 ? 1 : 0) }
        best = max(best, tiles.map(\.tier).max() ?? 1)
        try? await Task.sleep(for: .milliseconds(200))
        withAnimation(.spring(duration: 0.2)) { for i in tiles.indices { tiles[i].fused = false } }
        busy = false
        if movesLeft <= 0 || !canMove() { finish() }
    }

    // MARK: Round

    func start() {
        guard !playing else { return }
        guard store.spend(bet) else { store.show(toast: "Not enough coins for this entry"); return }
        store.trackPlay(bet: bet)
        Haptics.thud()
        score = 0; movesLeft = CrystalMergeView.moves
        withAnimation(.spring(duration: 0.4)) { reset(); playing = true }
    }

    func finish() {
        guard playing else { return }
        playing = false
        Haptics.win()
        withAnimation(.spring(duration: 0.45, bounce: 0.4)) { result = coins }
    }

    func collect(_ c: Int) {
        withAnimation(.spring(duration: 0.35)) { result = nil }
        if c > 0 {
            store.add(coins: c, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            store.trackWin(c)
        }
        withAnimation(.snappy) { score = 0; movesLeft = CrystalMergeView.moves; reset() }
    }
}

/// One crystal on the merge board: icy plate, the tier's symbol and its value.
struct MergeTileView: View {
    let tier: Int
    var body: some View {
        GeometryReader { g in
            let s = g.size.width
            let ladder = CrystalMergeView.ladder
            let sym = ladder[min(tier - 1, ladder.count - 1)]
            ZStack {
                RoundedRectangle(cornerRadius: s * 0.18, style: .continuous)
                    .fill(LinearGradient(colors: [sym.color.opacity(0.45), Color(hex: 0x1A1E48)], startPoint: .top, endPoint: .bottom))
                RoundedRectangle(cornerRadius: s * 0.18, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [.white.opacity(0.8), sym.color], startPoint: .top, endPoint: .bottom), lineWidth: 2)
                SymbolView(sym: sym, value: .mult(1)).padding(s * 0.14).offset(y: -s * 0.04)
                Text("\(1 << tier)")
                    .font(F.display(s * 0.2))
                    .foregroundStyle(.white)
                    .shadow(color: .black, radius: 2)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, s * 0.04)
            }
            .shadow(color: tier >= 5 ? sym.color.opacity(0.7) : .clear, radius: 8)
        }
    }
}
