import SwiftUI
import Observation

// MARK: - Content

enum GameKind { case gemMatch, memory, echo, whack, merge, strike, lavaCoins }

enum Prop { case shore, forge, temple, dragon, crystal, crown }

struct RealmDef: Identifiable {
    let id: Int
    let name: String
    let game: String
    let tagline: String
    let blurb: String
    let kind: GameKind
    let cols: Int
    let rows: Int
    let level: Int
    let cost: Int
    let bets: [Int]
    let lava: Color
    let lavaHot: Color
    let rock: Color
    let sky: Color
    let prop: Prop

    func upgradeCost(to lvl: Int) -> Int { max(4_000, cost) * lvl / 2 }

    static let all: [RealmDef] = [
        RealmDef(id: 0, name: "Ember Cove", game: "Magma Match", tagline: "Match 3 · 20 moves",
                 blurb: "A sleepy volcano on a black-sand beach. Match glowing gems before the magma cools.",
                 kind: .gemMatch, cols: 7, rows: 7, level: 1, cost: 0, bets: [50, 100, 250],
                 lava: M.magma, lavaHot: M.ember, rock: Color(hex: 0x3B2030), sky: M.plum, prop: .shore),
        RealmDef(id: 1, name: "Ruby Forge", game: "Ruby Memory", tagline: "Memory · find the pairs",
                 blurb: "The dwarves hid their rubies under hot stone tiles. Remember where each one lies.",
                 kind: .memory, cols: 4, rows: 4, level: 2, cost: 6_000, bets: [100, 250, 500],
                 lava: M.ruby, lavaHot: Color(hex: 0xFF8FA8), rock: Color(hex: 0x40202A), sky: Color(hex: 0x5A1033), prop: .forge),
        RealmDef(id: 2, name: "Ash Temple", game: "Temple Echo", tagline: "Repeat the rune song",
                 blurb: "The temple runes glow in a pattern. Repeat it back, one rune longer every round.",
                 kind: .echo, cols: 2, rows: 2, level: 4, cost: 20_000, bets: [200, 500, 1000],
                 lava: M.lava, lavaHot: M.gold, rock: Color(hex: 0x4A3A3E), sky: Color(hex: 0x4A2440), prop: .temple),
        RealmDef(id: 3, name: "Dragon Peak", game: "Dragon Eggs", tagline: "Tap fast · 30 seconds",
                 blurb: "Dragon eggs pop out of the vents. Grab them fast, but never touch a lava bomb.",
                 kind: .whack, cols: 3, rows: 3, level: 6, cost: 60_000, bets: [500, 1000, 2500],
                 lava: Color(hex: 0xFF3D00), lavaHot: M.ember, rock: Color(hex: 0x2A1A24), sky: Color(hex: 0x3A0A2A), prop: .dragon),
        RealmDef(id: 4, name: "Frost Caldera", game: "Crystal Merge", tagline: "Merge 4×4 · 40 moves",
                 blurb: "Slide ice crystals together. Two of a kind fuse into a bigger, brighter one.",
                 kind: .merge, cols: 4, rows: 4, level: 9, cost: 150_000, bets: [1000, 2500, 5000],
                 lava: Color(hex: 0x2E9BFF), lavaHot: M.ice, rock: Color(hex: 0x2A2E4A), sky: Color(hex: 0x1C1F4A), prop: .crystal),
        RealmDef(id: 5, name: "Golden Crown", game: "Forge Strike", tagline: "Timing · 10 strikes",
                 blurb: "Strike the golden ingot at the perfect moment to forge the crown.",
                 kind: .strike, cols: 1, rows: 1, level: 12, cost: 400_000, bets: [2500, 5000, 10000],
                 lava: M.gold, lavaHot: M.goldHi, rock: Color(hex: 0x3E2A1A), sky: Color(hex: 0x4A2A10), prop: .crown),
    ]

    /// The daily casino slot, separate from the island realms.
    static let casino = RealmDef(id: 100, name: "Magmax Casino", game: "Lava Coins", tagline: "5×3 · Hold & Respin",
                                 blurb: "", kind: .lavaCoins, cols: 5, rows: 3, level: 1, cost: 0, bets: [100],
                                 lava: M.magma, lavaHot: M.ember, rock: Color(hex: 0x3B2030), sky: M.plum, prop: .crown)
}


struct LavaSkin: Identifiable {
    let id: String
    let name: String
    let price: Int
    let lava: Color
    let hot: Color
    static let all: [LavaSkin] = [
        LavaSkin(id: "classic", name: "Classic Magma", price: 0, lava: M.magma, hot: M.ember),
        LavaSkin(id: "blue", name: "Blue Flame", price: 12_000, lava: Color(hex: 0x2E8BFF), hot: M.ice),
        LavaSkin(id: "toxic", name: "Toxic Lava", price: 20_000, lava: Color(hex: 0x3BD12E), hot: Color(hex: 0xD8FF5A)),
        LavaSkin(id: "violet", name: "Violet Inferno", price: 30_000, lava: Color(hex: 0xB43BFF), hot: Color(hex: 0xFF9BF0)),
        LavaSkin(id: "gold", name: "Molten Gold", price: 60_000, lava: M.goldDeep, hot: M.goldHi),
    ]
}

enum GuardianKind: String { case salamander, phoenix, golem, dragon }

struct Guardian: Identifiable {
    let id: GuardianKind
    let name: String
    let price: Int
    let perk: String
    static let all: [Guardian] = [
        Guardian(id: .salamander, name: "Salamander", price: 15_000, perk: "Volcano heats 25% faster"),
        Guardian(id: .phoenix, name: "Phoenix", price: 35_000, perk: "Lava Vent gives 50% more"),
        Guardian(id: .golem, name: "Rock Golem", price: 50_000, perk: "+5% on every win"),
        Guardian(id: .dragon, name: "Fire Drake", price: 100_000, perk: "Eruptions pay double"),
    ]
}

struct Quest: Identifiable {
    let id: Int
    let title: String
    let icon: String
    let goal: Int
    let reward: Int
    let value: (GameState) -> Int

    static let all: [Quest] = [
        Quest(id: 0, title: "Play 5 island games", icon: "gamecontroller.fill", goal: 5, reward: 1_500) { $0.dayGames },
        Quest(id: 1, title: "Win 10,000 coins", icon: "dollarsign.circle.fill", goal: 10_000, reward: 3_000) { $0.dayWon },
        Quest(id: 2, title: "Use your 20 free casino spins", icon: "circle.hexagongrid.fill", goal: 20, reward: 2_500) { $0.daySpins },
        Quest(id: 3, title: "Make the volcano erupt", icon: "mountain.2.fill", goal: 1, reward: 2_000) { $0.dayEruptions },
    ]
}

// MARK: - Saved state

struct GameState: Codable, Sendable {
    var onboarded = false
    var coins = 0
    var level = 1
    var xp = 0
    var built: [Int: Int] = [0: 1]
    var heat = 0
    var ventAt = Date.distantPast
    var skin = "classic"
    var skins: Set<String> = ["classic"]
    var guardians: Set<String> = []
    var sound = true
    var haptics = true
    var spins = 0
    var totalWon = 0
    var biggestWin = 0
    var respins = 0
    var eruptions = 0
    var day = ""
    var daySpins = 0
    var dayWon = 0
    var dayRespins = 0
    var dayEruptions = 0
    var claimed: Set<Int> = []
    var chest = false
    var lastRealm = 0
    var games = 0
    var dayGames = 0
    var casinoDay = ""
    var casinoUsed = 0
    var casinoGauge = 0

    init() {}

    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ k: CodingKeys, _ def: T) -> T { (try? c.decodeIfPresent(T.self, forKey: k)) ?? def }
        let z = GameState()
        onboarded = v(.onboarded, z.onboarded); coins = v(.coins, z.coins); level = v(.level, z.level); xp = v(.xp, z.xp)
        built = v(.built, z.built); heat = v(.heat, z.heat); ventAt = v(.ventAt, z.ventAt)
        skin = v(.skin, z.skin); skins = v(.skins, z.skins); guardians = v(.guardians, z.guardians)
        sound = v(.sound, z.sound); haptics = v(.haptics, z.haptics)
        spins = v(.spins, z.spins); totalWon = v(.totalWon, z.totalWon); biggestWin = v(.biggestWin, z.biggestWin)
        respins = v(.respins, z.respins); eruptions = v(.eruptions, z.eruptions)
        day = v(.day, z.day); daySpins = v(.daySpins, z.daySpins); dayWon = v(.dayWon, z.dayWon)
        dayRespins = v(.dayRespins, z.dayRespins); dayEruptions = v(.dayEruptions, z.dayEruptions)
        claimed = v(.claimed, z.claimed); chest = v(.chest, z.chest); lastRealm = v(.lastRealm, z.lastRealm)
        games = v(.games, z.games); dayGames = v(.dayGames, z.dayGames)
        casinoDay = v(.casinoDay, z.casinoDay); casinoUsed = v(.casinoUsed, z.casinoUsed); casinoGauge = v(.casinoGauge, z.casinoGauge)
    }
}

enum Screen: Equatable { case onboarding, hub, game(Int), casino }
enum Tab: Int, CaseIterable { case island, quests, ranks, vault, settings }

struct CoinFlight: Identifiable {
    static let duration = 0.8

    let id = UUID()
    let from: CGPoint
    let delay: Double
    let born: Date
}

// MARK: - Store

@Observable
@MainActor
final class Store {
    var s: GameState { didSet { scheduleSave() } }
    var screen: Screen
    var tab: Tab = .island
    var realm = 0
    var vaultSection = 0
    var displayCoins: Int
    var toast: String?
    var levelUp: Int?
    var eruption: Int?
    var flights: [CoinFlight] = []
    var coinTarget = CGPoint(x: 300, y: 70)

    static let heatMax = 100
    static let ventEvery: TimeInterval = 2 * 3600
    static let startCoins = 10_000
    private nonisolated static let key = "magmax.state.v1"
    private let saveQueue = DispatchQueue(label: "com.magmax.save", qos: .utility)
    @ObservationIgnored private var saveScheduled = false

    init() {
        var st = (try? JSONDecoder().decode(GameState.self, from: UserDefaults.standard.data(forKey: Store.key) ?? Data())) ?? GameState()
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-demoState") {
            st.onboarded = true; st.level = 5; st.coins = 80_000; st.built = [0: 2, 1: 1, 2: 1, 3: 1, 4: 1, 5: 1]; st.heat = 85
        }
        if let i = args.firstIndex(of: "-addCoins"), i + 1 < args.count, let n = Int(args[i + 1]) { st.coins += n }
        if let i = args.firstIndex(of: "-demoSkin"), i + 1 < args.count { st.skin = args[i + 1] }
        #endif
        s = st
        displayCoins = st.coins
        screen = st.onboarded ? .hub : .onboarding
        #if DEBUG
        if let i = ProcessInfo.processInfo.arguments.firstIndex(of: "-openRealm"), i + 1 < ProcessInfo.processInfo.arguments.count,
           let n = Int(ProcessInfo.processInfo.arguments[i + 1]), RealmDef.all.indices.contains(n) { screen = .game(n) }
        #endif
        realm = min(st.lastRealm, RealmDef.all.count - 1)
        Haptics.on = st.haptics
        rollDay()
    }

    private func scheduleSave() {
        guard !saveScheduled else { return }
        saveScheduled = true
        // Capture one snapshot after the current action has finished mutating state.
        DispatchQueue.main.async { [weak self] in
            guard let self, let snapshot = self.takePendingSave() else { return }
            self.saveQueue.async { Self.write(snapshot) }
        }
    }

    private func takePendingSave() -> GameState? {
        guard saveScheduled else { return nil }
        saveScheduled = false
        return s
    }

    func flushSave() {
        let snapshot = takePendingSave()
        // Wait for earlier writes before committing the latest pending snapshot.
        saveQueue.sync {
            if let snapshot { Self.write(snapshot) }
        }
    }

    private nonisolated static func write(_ state: GameState) {
        if let data = try? JSONEncoder().encode(state) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }

    func go(_ sc: Screen) {
        if case .game(let id) = sc, s.lastRealm != id { s.lastRealm = id }
        screen = sc
    }

    func show(toast t: String) {
        withAnimation(.spring(duration: 0.4, bounce: 0.35)) { toast = t }
        let mine = t
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) {
            if self.toast == mine { withAnimation { self.toast = nil } }
        }
    }

    // MARK: Coins and XP

    func spend(_ n: Int) -> Bool {
        guard s.coins >= n else { return false }
        s.coins -= n
        withAnimation(.snappy) { displayCoins = s.coins }
        return true
    }

    func add(coins n: Int, from: CGPoint?) {
        guard n > 0 else { return }
        s.coins += n
        if let from {
            let count = min(12, 3 + n / 500)
            let born = Date()
            let batch = (0..<count).map { i in
                let j = CGPoint(x: from.x + .random(in: -30...30), y: from.y + .random(in: -20...20))
                return CoinFlight(from: j, delay: Double(i) * 0.05, born: born)
            }
            flights.append(contentsOf: batch)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { withAnimation(.snappy) { self.displayCoins = self.s.coins } }
            let ids = Set(batch.map(\.id))
            let animationDuration = CoinFlight.duration + (batch.last?.delay ?? 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + animationDuration) {
                self.flights.removeAll { ids.contains($0.id) }
            }
        } else {
            withAnimation(.snappy) { displayCoins = s.coins }
        }
    }

    func need(_ l: Int) -> Int { 80 + (l - 1) * 110 }

    func add(xp n: Int) {
        s.xp += n
        while s.xp >= need(s.level) {
            s.xp -= need(s.level)
            s.level += 1
            let l = s.level
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                withAnimation(.spring(duration: 0.5, bounce: 0.4)) { self.levelUp = l }
            }
        }
    }

    func levelReward(_ l: Int) -> Int { 1_500 * l }

    // MARK: Realms

    func level(of id: Int) -> Int { s.built[id] ?? 0 }

    func build(_ r: RealmDef) {
        guard s.level >= r.level, level(of: r.id) == 0 else { return }
        guard spend(r.cost) else { show(toast: "Need \(fmt(r.cost - s.coins)) more coins"); return }
        s.built[r.id] = 1
        Haptics.win()
        show(toast: "\(r.name) awakens!")
    }

    func upgrade(_ r: RealmDef) {
        let l = level(of: r.id)
        guard l > 0, l < 5 else { return }
        let c = r.upgradeCost(to: l + 1)
        guard spend(c) else { show(toast: "Need \(fmt(c - s.coins)) more coins"); return }
        s.built[r.id] = l + 1
        Haptics.win()
        show(toast: "\(r.name) is now level \(l + 1)")
    }

    func payBoost(_ r: RealmDef) -> Double {
        1 + 0.05 * Double(max(0, level(of: r.id) - 1)) + (owns(.golem) ? 0.05 : 0)
    }

    // MARK: Heat, eruption, vent

    func addHeat(_ n: Int) {
        guard s.heat < Store.heatMax else { return }
        let k = owns(.salamander) ? Double(n) * 1.25 : Double(n)
        s.heat = min(Store.heatMax, s.heat + Int(k.rounded(.up)))
    }

    var eruptionReward: Int { 2_000 * s.level * (owns(.dragon) ? 2 : 1) }

    func erupt(from p: CGPoint) {
        guard s.heat >= Store.heatMax else { return }
        let r = eruptionReward
        s.heat = 0
        s.eruptions += 1
        rollDay(); s.dayEruptions += 1
        Haptics.thud()
        withAnimation(.spring(duration: 0.5)) { eruption = r }
        _ = p
    }

    func collectEruption() {
        guard let r = eruption else { return }
        withAnimation(.spring(duration: 0.35)) { eruption = nil }
        add(coins: r, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
    }

    var ventReward: Int { Int(Double(1_000 + 250 * s.level) * (owns(.phoenix) ? 1.5 : 1)) }
    func ventLeft(at d: Date) -> TimeInterval { max(0, s.ventAt.addingTimeInterval(Store.ventEvery).timeIntervalSince(d)) }

    func collectVent(from p: CGPoint) {
        guard ventLeft(at: .now) == 0 else { return }
        s.ventAt = .now
        Haptics.win()
        add(coins: ventReward, from: p)
    }

    // MARK: Vault

    var skin: LavaSkin { LavaSkin.all.first { $0.id == s.skin } ?? LavaSkin.all[0] }
    func lava(for realm: RealmDef) -> Color { s.skin == "classic" ? realm.lava : skin.lava }
    func owns(_ g: GuardianKind) -> Bool { s.guardians.contains(g.rawValue) }

    func buy(skin k: LavaSkin) {
        if s.skins.contains(k.id) { s.skin = k.id; Haptics.tap(); return }
        guard spend(k.price) else { show(toast: "Need \(fmt(k.price - s.coins)) more coins"); return }
        s.skins.insert(k.id); s.skin = k.id
        Haptics.win()
        show(toast: "\(k.name) unlocked!")
    }

    func buy(guardian g: Guardian) {
        guard !owns(g.id) else { return }
        guard spend(g.price) else { show(toast: "Need \(fmt(g.price - s.coins)) more coins"); return }
        s.guardians.insert(g.id.rawValue)
        Haptics.win()
        show(toast: "\(g.name) guards your island!")
    }

    // MARK: Daily quests

    static func dayKey(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day], from: d)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    func rollDay() {
        let k = Store.dayKey(.now)
        guard s.day != k else { return }
        s.day = k
        s.daySpins = 0; s.dayWon = 0; s.dayRespins = 0; s.dayEruptions = 0; s.dayGames = 0
        s.claimed = []; s.chest = false
    }

    func trackSpin(bet: Int) {
        rollDay()
        s.spins += 1; s.daySpins += 1
        add(xp: max(4, bet / 25))
        addHeat(2)
    }

    /// One paid round of an island mini-game.
    func trackPlay(bet: Int) {
        rollDay()
        s.games += 1; s.dayGames += 1
        add(xp: max(6, bet / 15))
        addHeat(6)
    }

    // MARK: Daily casino

    static let dailySpins = 20
    var casinoBet: Int { 100 + 50 * (s.level - 1) }
    var freeSpinsLeft: Int {
        freeSpinsLeft(at: .now)
    }
    func freeSpinsLeft(at date: Date) -> Int {
        s.casinoDay == Store.dayKey(date) ? max(0, Store.dailySpins - s.casinoUsed) : Store.dailySpins
    }
    /// Uses one free spin; false when today's spins are gone.
    func useFreeSpin() -> Bool {
        let k = Store.dayKey(Date())
        if s.casinoDay != k { s.casinoDay = k; s.casinoUsed = 0 }
        guard s.casinoUsed < Store.dailySpins else { return false }
        s.casinoUsed += 1
        return true
    }

    func trackWin(_ n: Int) {
        rollDay()
        s.totalWon += n; s.dayWon += n; s.biggestWin = max(s.biggestWin, n)
    }

    func trackRespins() { rollDay(); s.respins += 1; s.dayRespins += 1 }

    func progress(_ q: Quest) -> Int { min(q.goal, q.value(s)) }
    func canClaim(_ q: Quest) -> Bool { !s.claimed.contains(q.id) && q.value(s) >= q.goal }
    var allClaimed: Bool { s.claimed.count == Quest.all.count }
    var questBadge: Int { Quest.all.filter(canClaim).count + (allClaimed && !s.chest ? 1 : 0) }
    static let chestReward = 6_000

    func claim(_ q: Quest, from p: CGPoint) {
        guard canClaim(q) else { return }
        s.claimed.insert(q.id)
        Haptics.win()
        add(coins: q.reward, from: p)
    }

    func claimChest(from p: CGPoint) {
        guard allClaimed, !s.chest else { return }
        s.chest = true
        Haptics.win()
        add(coins: Store.chestReward, from: p)
    }

    func reset() {
        s = GameState()
        displayCoins = 0
        realm = 0
        tab = .island
        go(.onboarding)
    }
}
