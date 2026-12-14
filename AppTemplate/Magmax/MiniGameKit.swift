import SwiftUI

// Shared frame for the island mini-games: header with the realm volcano and a star meter,
// three stat plates, the board, entry stepper and the end-of-round card.

struct GameStat {
    let title: String
    let value: String
    let raw: Int
    var warn = false
    var gold = false
}

struct GameRule: Identifiable {
    let id = UUID()
    let icon: AnyView
    let title: String
    let text: String
}

/// Paid round bookkeeping shared by every mini-game.
struct RoundMath {
    let pointsPerBet: Int
    func coins(score: Int, bet: Int, boost: Double) -> Int {
        Int((Double(score * bet) / Double(pointsPerBet) * boost).rounded())
    }
}

struct MiniGameShell<Board: View>: View {
    @Environment(Store.self) private var store
    let realm: RealmDef
    let stats: [GameStat]
    let score: Int
    let stars: [Int]
    let hint: String
    let startTitle: String
    let startText: String
    let rules: [GameRule]
    let pointsPerBet: Int
    @Binding var betIndex: Int
    let playing: Bool
    let busy: Bool
    let result: Int?
    var erupting = false
    var canEndEarly = true
    let onStart: () -> Void
    let onEnd: () -> Void
    let onCollect: (Int) -> Void
    @ViewBuilder let board: (CGFloat) -> Board

    @State private var side: CGFloat = 320
    @State private var showInfo = false

    var bet: Int { realm.bets[betIndex] }
    var lava: Color { store.lava(for: realm) }
    var hot: Color { store.s.skin == "classic" ? realm.lavaHot : store.skin.hot }

    var body: some View {
        ZStack {
            VStack(spacing: 10) {
                GameTopBar(realm: realm, busy: busy) {
                    if playing { onEnd() } else { store.go(.hub) }
                }
                header
                Spacer(minLength: 0)
                HStack(spacing: 8) { ForEach(stats.indices, id: \.self) { statView(stats[$0]) } }
                    .padding(.horizontal, 14)
                ReelFrame(glow: lava, hot: playing) {
                    board(side)
                        .frame(width: side, height: side)
                        .overlay {
                            if !playing && result == nil { startCard }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                    side = min(340, (w - 28 - 16).rounded(.down))
                }
                .padding(.horizontal, 14)
                Spacer(minLength: 0)
                controls.padding(.bottom, 8)
            }
            .padding(.top, 4)

            if let r = result {
                MatchResult(score: score, coins: r, stars: stars) { onCollect(r) }
                    .transition(.opacity.combined(with: .scale(scale: 1.1)))
                    .zIndex(3)
            }
        }
        .sheet(isPresented: $showInfo) { rulesSheet.presentationDetents([.large]) }
    }

    // MARK: Parts

    private var header: some View {
        HStack(spacing: 12) {
            VolcanoArt(realm: realm, level: max(1, store.level(of: realm.id)), erupting: erupting, lava: lava, hot: hot)
                .equatable()
                .frame(width: 104, height: 90)
            VStack(alignment: .leading, spacing: 6) {
                Text(realm.game.uppercased()).font(F.display(22)).molten().lineLimit(1).minimumScaleFactor(0.6)
                Text("STAR METER").font(F.caps(8.5)).foregroundStyle(M.ash)
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.black.opacity(0.55))
                        Capsule().fill(LinearGradient(colors: [lava, hot], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(8, g.size.width * min(1, Double(score) / Double(stars[2]))))
                            .animation(.spring, value: score)
                        ForEach(0..<3, id: \.self) { i in
                            Image(systemName: "star.fill")
                                .font(.system(size: 13, weight: .black))
                                .foregroundStyle(score >= stars[i] ? M.gold : M.rockHi)
                                .shadow(color: score >= stars[i] ? M.lava : .clear, radius: 4)
                                .position(x: g.size.width * Double(stars[i]) / Double(stars[2]) - (i == 2 ? 8 : 0), y: 5)
                        }
                    }
                    .overlay(Capsule().strokeBorder(M.gold.opacity(0.5), lineWidth: 1))
                }
                .frame(height: 10)
                Text(hint).font(F.body(11, .bold)).foregroundStyle(M.cream.opacity(0.7)).lineLimit(2).minimumScaleFactor(0.8)
            }
        }
        .padding(.horizontal, 16)
    }

    private func statView(_ s: GameStat) -> some View {
        VStack(spacing: 1) {
            Text(s.title).font(F.caps(9)).foregroundStyle(M.ash)
            HStack(spacing: 4) {
                if s.gold { CoinIcon(size: 16) }
                Text(s.value).font(F.display(19))
                    .foregroundStyle(s.warn ? M.magma : .white)
                    .contentTransition(.numericText(value: Double(s.raw)))
                    .lineLimit(1).minimumScaleFactor(0.6)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 46)
        .slab(radius: 14, rim: s.gold ? M.gold : (s.warn ? M.magma : M.lava.opacity(0.4)), padding: 4)
        .animation(.snappy, value: s.raw)
    }

    private var startCard: some View {
        ZStack {
            Color.black.opacity(0.62)
            VStack(spacing: 12) {
                Text(startTitle).font(F.display(26)).molten().multilineTextAlignment(.center)
                Text(startText)
                    .font(F.body(13, .medium)).foregroundStyle(M.cream.opacity(0.9)).multilineTextAlignment(.center)
                    .padding(.horizontal, 22)
                if store.s.coins < realm.bets[0] {
                    BrokeCard(minBet: realm.bets[0])
                } else {
                    Button(action: onStart) {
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
            if playing && canEndEarly {
                Button(action: onEnd) {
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

    private var rulesSheet: some View {
        ZStack {
            NightBackdrop(embers: false)
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(realm.game.uppercased()).font(F.display(26)).molten()
                    Text(realm.blurb).font(F.body(14)).foregroundStyle(M.cream.opacity(0.85))
                    ForEach(rules) { r in
                        HStack(spacing: 14) {
                            r.icon.frame(width: 56, height: 56)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(r.title).font(F.heavy(16)).foregroundStyle(.white)
                                Text(r.text).font(F.body(13)).foregroundStyle(M.cream.opacity(0.8))
                            }
                        }
                    }
                    Text("Each round costs its entry. Your score turns into coins at the end: every \(fmt(pointsPerBet)) points pays back one full entry. Stars show how well you did.")
                        .font(F.body(14)).foregroundStyle(M.cream.opacity(0.85))
                        .slab(radius: 16, padding: 14)
                    Text("Coins are virtual and have no cash value.").font(F.body(12)).foregroundStyle(M.ash)
                }
                .padding(22)
            }
        }
    }
}

/// Glyph used in rule rows and on game pieces: a round badge with an SF Symbol.
struct RuneBadge: View {
    let icon: String
    let color: Color
    var lit = false
    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                Circle().fill(RadialGradient(colors: [color.mix(.white, lit ? 0.5 : 0.15), color, color.mix(.black, 0.55)],
                                             center: .init(x: 0.35, y: 0.3), startRadius: 0, endRadius: s * 0.6))
                Circle().strokeBorder(M.goldHi.opacity(lit ? 1 : 0.5), lineWidth: s * 0.05)
                Image(systemName: icon).font(.system(size: s * 0.42, weight: .black))
                    .foregroundStyle(.white.opacity(lit ? 1 : 0.85))
                    .shadow(color: .black.opacity(0.4), radius: 1, y: 1)
                Ellipse().fill(.white.opacity(0.35)).frame(width: s * 0.5, height: s * 0.16).offset(y: -s * 0.3)
            }
            .shadow(color: lit ? color : .clear, radius: s * 0.25)
            .frame(width: s, height: s)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
