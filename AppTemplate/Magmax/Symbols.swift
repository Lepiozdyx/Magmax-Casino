import SwiftUI

// MARK: - Reel symbols

enum Sym: Int, CaseIterable {
    case ruby, emerald, sapphire, amethyst, topaz, seven, wild, coin, orb

    static let gems: [Sym] = [.ruby, .emerald, .sapphire, .amethyst, .topaz]

    var color: Color {
        switch self {
        case .ruby: M.ruby
        case .emerald: M.emerald
        case .sapphire: M.sapphire
        case .amethyst: M.amethyst
        case .topaz: M.topaz
        case .seven: M.magma
        case .wild: M.lava
        case .coin: M.gold
        case .orb: M.magma
        }
    }

    var name: String {
        switch self {
        case .ruby: "Ruby"
        case .emerald: "Emerald"
        case .sapphire: "Sapphire"
        case .amethyst: "Amethyst"
        case .topaz: "Topaz"
        case .seven: "Fire 7"
        case .wild: "Volcano Wild"
        case .coin: "Lava Coin"
        case .orb: "Mystery Orb"
        }
    }
}

enum Jackpot: Int, CaseIterable {
    case mini, minor, major, grand
    var title: String { ["MINI", "MINOR", "MAJOR", "GRAND"][rawValue] }
    var mult: Int { [10, 25, 100, 500][rawValue] }
    var rim: Color { [M.emerald, M.sapphire, M.amethyst, M.ruby][rawValue] }
}

/// Value printed on a lava coin: a bet multiple or a jackpot.
enum CoinValue: Equatable {
    case mult(Double)
    case jackpot(Jackpot)

    func coins(bet: Int) -> Int {
        switch self {
        case .mult(let m): Int((Double(bet) * m).rounded())
        case .jackpot(let j): bet * j.mult
        }
    }

    func label(bet: Int) -> String {
        switch self {
        case .mult: short(coins(bet: bet))
        case .jackpot(let j): j.title
        }
    }
}

struct SymbolView: View, Equatable {
    let sym: Sym
    var value: CoinValue? = nil
    var bet = 100
    var dim = false
    var animated = true

    var body: some View {
        GeometryReader { g in
            let s = min(g.size.width, g.size.height)
            ZStack {
                switch sym {
                case .coin: LavaCoin(value: value ?? .mult(1), bet: bet, size: s * 0.92)
                case .orb: MysteryOrb(size: s * 0.96, animated: animated && !dim)
                case .seven: FireSeven(size: s, animated: animated && !dim)
                case .wild: WildVolcano(size: s, animated: animated && !dim)
                default: GemView(sym: sym, size: s * 0.8)
                }
            }
            .frame(width: g.size.width, height: g.size.height)
        }
        .saturation(dim ? 0.25 : 1)
        .opacity(dim ? 0.45 : 1)
    }
}

// MARK: Gems

struct GemView: View {
    let sym: Sym
    let size: CGFloat

    private struct Geometry {
        let outline: Path
        let table: Path
        let facets: [(path: Path, paint: Color)]
    }

    private static let geometry = Dictionary(uniqueKeysWithValues: Sym.allCases.map { sym in
        let (outer, table) = shape(sym)
        let facets = outer.indices.map { i in
            let next = (i + 1) % outer.count
            let path = poly([outer[i], outer[next], table[next], table[i]])
            let shade = Double((i * 37) % 5) / 5
            let paint = i.isMultiple(of: 2) ? Color.white.opacity(0.10 + shade * 0.25) : Color.black.opacity(0.12 + shade * 0.2)
            return (path, paint)
        }
        return (sym, Geometry(outline: poly(outer), table: poly(table), facets: facets))
    })

    private static let sparkle = poly([
        CGPoint(x: 34, y: 22), CGPoint(x: 37, y: 31), CGPoint(x: 46, y: 34), CGPoint(x: 37, y: 37),
        CGPoint(x: 34, y: 46), CGPoint(x: 31, y: 37), CGPoint(x: 22, y: 34), CGPoint(x: 31, y: 31)
    ])

    var body: some View {
        Canvas { ctx, sz in
            guard let gem = Self.geometry[sym] else { return }
            let k = sz.width / 100
            ctx.scaleBy(x: k, y: k)
            let base = sym.color
            ctx.drawLayer { l in
                l.addFilter(.shadow(color: base.opacity(0.8), radius: 6))
                l.fill(gem.outline, with: .color(base))
            }
            for facet in gem.facets {
                ctx.fill(facet.path, with: .color(facet.paint))
            }
            ctx.fill(gem.table, with: .linearGradient(Gradient(colors: [.white.opacity(0.75), base.opacity(0.3)]),
                                                        startPoint: CGPoint(x: 30, y: 20), endPoint: CGPoint(x: 70, y: 80)))
            ctx.stroke(gem.outline, with: .color(.white.opacity(0.85)), lineWidth: 2.2)
            ctx.stroke(gem.table, with: .color(.white.opacity(0.5)), lineWidth: 1)
            ctx.fill(Self.sparkle, with: .color(.white))
        }
        .frame(width: size, height: size)
    }

    static func shape(_ s: Sym) -> ([CGPoint], [CGPoint]) {
        func ring(_ n: Int, _ r: CGFloat, _ rot: Double, cy: CGFloat = 50, sx: CGFloat = 1) -> [CGPoint] {
            (0..<n).map { i in
                let a = Double(i) / Double(n) * 2 * .pi + rot
                return CGPoint(x: 50 + CGFloat(cos(a)) * r * sx, y: cy + CGFloat(sin(a)) * r)
            }
        }
        switch s {
        case .ruby: return (ring(8, 46, .pi / 8), ring(8, 24, .pi / 8))
        case .emerald:
            let o = [CGPoint(x: 22, y: 8), CGPoint(x: 78, y: 8), CGPoint(x: 94, y: 24), CGPoint(x: 94, y: 76),
                     CGPoint(x: 78, y: 92), CGPoint(x: 22, y: 92), CGPoint(x: 6, y: 76), CGPoint(x: 6, y: 24)]
            let t = o.map { CGPoint(x: 50 + ($0.x - 50) * 0.55, y: 50 + ($0.y - 50) * 0.55) }
            return (o, t)
        case .sapphire:
            let o = [CGPoint(x: 50, y: 4), CGPoint(x: 80, y: 30), CGPoint(x: 92, y: 60), CGPoint(x: 72, y: 92),
                     CGPoint(x: 28, y: 92), CGPoint(x: 8, y: 60), CGPoint(x: 20, y: 30)]
            let t = o.map { CGPoint(x: 50 + ($0.x - 50) * 0.5, y: 58 + ($0.y - 58) * 0.5) }
            return (o, t)
        case .amethyst:
            let o = [CGPoint(x: 50, y: 4), CGPoint(x: 96, y: 50), CGPoint(x: 50, y: 96), CGPoint(x: 4, y: 50)]
            let t = o.map { CGPoint(x: 50 + ($0.x - 50) * 0.45, y: 50 + ($0.y - 50) * 0.45) }
            return (o, t)
        default:
            let o = [CGPoint(x: 50, y: 6), CGPoint(x: 96, y: 86), CGPoint(x: 4, y: 86)]
            let t = o.map { CGPoint(x: 50 + ($0.x - 50) * 0.45, y: 60 + ($0.y - 60) * 0.45) }
            return (o, t)
        }
    }
}

func poly(_ p: [CGPoint]) -> Path {
    var path = Path()
    path.addLines(p)
    path.closeSubpath()
    return path
}

// MARK: Fire 7

struct FireSeven: View {
    let size: CGFloat
    let animated: Bool
    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animated)) { tl in
                Flame(t: animated ? tl.date.timeIntervalSinceReferenceDate : 0, colors: [M.magma, M.lava, M.ember])
                    .frame(width: size * 0.82, height: size * 0.9)
                    .offset(y: -size * 0.05)
            }
            Text("7")
                .font(.system(size: size * 0.62, weight: .black).italic())
                .molten(outline: M.crust, glow: M.magma)
                .offset(y: size * 0.05)
        }
    }
}

/// Flickering flame shape built from a few wobbling bezier tongues.
struct Flame: View {
    var t: Double
    var colors: [Color]
    var body: some View {
        Canvas { ctx, sz in
            let w = sz.width, h = sz.height
            for (i, c) in colors.enumerated() {
                let k = 1 - CGFloat(i) * 0.25
                var p = Path()
                let base = CGPoint(x: w / 2, y: h)
                let wob = CGFloat(sin(t * 7 + Double(i)) * 0.06)
                p.move(to: CGPoint(x: w / 2 - w * 0.42 * k, y: h * 0.85))
                p.addCurve(to: CGPoint(x: w / 2 + w * wob, y: h * (1 - 0.98 * k)),
                           control1: CGPoint(x: w / 2 - w * 0.5 * k, y: h * 0.45),
                           control2: CGPoint(x: w / 2 - w * 0.1 * k, y: h * 0.4))
                p.addCurve(to: CGPoint(x: w / 2 + w * 0.42 * k, y: h * 0.85),
                           control1: CGPoint(x: w / 2 + w * 0.12 * k, y: h * 0.4),
                           control2: CGPoint(x: w / 2 + w * 0.5 * k, y: h * 0.5))
                p.addQuadCurve(to: CGPoint(x: w / 2 - w * 0.42 * k, y: h * 0.85), control: base)
                ctx.fill(p, with: .linearGradient(Gradient(colors: [c, c.opacity(0.6)]), startPoint: CGPoint(x: 0, y: h), endPoint: CGPoint(x: 0, y: 0)))
            }
        }
        .blendMode(.screen)
    }
}

// MARK: Wild

struct WildVolcano: View {
    let size: CGFloat
    let animated: Bool
    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animated)) { tl in
                MiniVolcano(t: animated ? tl.date.timeIntervalSinceReferenceDate : 0)
            }
            .frame(width: size * 0.86, height: size * 0.72)
            .offset(y: -size * 0.08)
            Text("WILD")
                .font(F.display(size * 0.17))
                .foregroundStyle(.white)
                .padding(.horizontal, size * 0.07).padding(.vertical, size * 0.02)
                .background(Capsule().fill(LinearGradient(colors: [M.magma, M.crust], startPoint: .top, endPoint: .bottom)))
                .overlay(Capsule().strokeBorder(M.gold, lineWidth: 1.5))
                .offset(y: size * 0.32)
        }
    }
}

struct MiniVolcano: View {
    var t: Double
    var body: some View {
        Canvas { ctx, sz in
            let k = sz.width / 100
            ctx.scaleBy(x: k, y: sz.height / 80)
            // plume
            for i in 0..<6 {
                let ph = (t * 0.9 + Double(i) / 6).truncatingRemainder(dividingBy: 1)
                let x = 50 + CGFloat(sin(Double(i) * 2.3)) * CGFloat(ph) * 26
                let y = 26 - CGFloat(ph) * 26 + CGFloat(ph * ph) * 20
                let r = 4 + CGFloat(1 - ph) * 3
                ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color((i % 2 == 0 ? M.ember : M.lava).opacity(1 - ph)))
            }
            var cone = Path()
            cone.move(to: CGPoint(x: 4, y: 78)); cone.addLine(to: CGPoint(x: 38, y: 28))
            cone.addQuadCurve(to: CGPoint(x: 62, y: 28), control: CGPoint(x: 50, y: 34))
            cone.addLine(to: CGPoint(x: 96, y: 78)); cone.closeSubpath()
            ctx.fill(cone, with: .linearGradient(Gradient(colors: [M.rockHi, M.rock]), startPoint: CGPoint(x: 0, y: 28), endPoint: CGPoint(x: 0, y: 78)))
            var lava = Path()
            lava.move(to: CGPoint(x: 44, y: 30)); lava.addQuadCurve(to: CGPoint(x: 36, y: 64), control: CGPoint(x: 50, y: 48))
            lava.move(to: CGPoint(x: 56, y: 30)); lava.addQuadCurve(to: CGPoint(x: 70, y: 70), control: CGPoint(x: 52, y: 52))
            ctx.stroke(lava, with: .color(M.lava.opacity(0.4)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
            ctx.stroke(lava, with: .color(M.ember), style: StrokeStyle(lineWidth: 4, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: 38, y: 24, width: 24, height: 8)), with: .color(M.ember))
            ctx.stroke(cone, with: .color(M.crust), lineWidth: 2)
        }
    }
}

// MARK: Lava coin

struct LavaCoin: View {
    let value: CoinValue
    let bet: Int
    let size: CGFloat

    var rim: Color {
        if case .jackpot(let j) = value { return j.rim }
        return M.goldDeep
    }

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [M.lava.opacity(0.6), .clear], center: .center, startRadius: size * 0.3, endRadius: size * 0.62))
                .frame(width: size * 1.25, height: size * 1.25)
            Circle().fill(LinearGradient(colors: [M.goldHi, M.gold, M.goldDeep], startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(rim, lineWidth: size * 0.07)
            Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.9), .clear, M.crust.opacity(0.5)], startPoint: .top, endPoint: .bottom), lineWidth: size * 0.02)
                .padding(size * 0.08)
            Circle().fill(LinearGradient(colors: [M.gold, M.goldDeep.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                .padding(size * 0.14)
            Ellipse().fill(.white.opacity(0.35)).frame(width: size * 0.5, height: size * 0.18).offset(y: -size * 0.27)
            label
        }
        .frame(width: size, height: size)
    }

    @ViewBuilder var label: some View {
        switch value {
        case .jackpot(let j):
            Text(j.title)
                .font(F.display(size * (j == .minor || j == .major || j == .grand ? 0.17 : 0.2)))
                .foregroundStyle(LinearGradient(colors: [.white, j.rim.opacity(0.4)], startPoint: .top, endPoint: .bottom))
                .shadow(color: j.rim, radius: 0, x: 1, y: 1).shadow(color: j.rim, radius: 0, x: -1, y: -1)
                .shadow(color: .black.opacity(0.4), radius: 0, y: 2)
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, size * 0.12)
        case .mult:
            Text(value.label(bet: bet))
                .font(F.display(size * 0.22))
                .foregroundStyle(LinearGradient(colors: [.white, M.cream], startPoint: .top, endPoint: .bottom))
                .shadow(color: M.crust, radius: 0, x: 1, y: 1).shadow(color: M.crust, radius: 0, x: -1, y: -1)
                .shadow(color: M.crust, radius: 0, y: 2.5)
                .lineLimit(1).minimumScaleFactor(0.5)
                .padding(.horizontal, size * 0.14)
        }
    }
}

// MARK: Mystery orb

struct MysteryOrb: View {
    let size: CGFloat
    let animated: Bool
    var body: some View {
        ZStack {
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !animated)) { tl in
                let t = animated ? tl.date.timeIntervalSinceReferenceDate : 0
                Circle().fill(RadialGradient(colors: [M.magma.opacity(0.7), .clear], center: .center, startRadius: size * 0.25, endRadius: size * 0.6))
                    .scaleEffect(1 + 0.06 * sin(t * 4))
                Canvas { ctx, sz in
                    let k = sz.width / 100
                    ctx.scaleBy(x: k, y: k)
                    let ball = Path(ellipseIn: CGRect(x: 10, y: 10, width: 80, height: 80))
                    ctx.fill(ball, with: .radialGradient(Gradient(colors: [Color(hex: 0x8A2A12), Color(hex: 0x3A0E08), Color(hex: 0x1A0604)]),
                                                         center: CGPoint(x: 40, y: 36), startRadius: 2, endRadius: 52))
                    // glowing cracks
                    var cr = Path()
                    let pts: [[CGPoint]] = [
                        [CGPoint(x: 22, y: 40), CGPoint(x: 36, y: 46), CGPoint(x: 44, y: 34), CGPoint(x: 58, y: 42), CGPoint(x: 70, y: 30)],
                        [CGPoint(x: 30, y: 70), CGPoint(x: 42, y: 60), CGPoint(x: 56, y: 66), CGPoint(x: 66, y: 56), CGPoint(x: 82, y: 60)],
                        [CGPoint(x: 44, y: 34), CGPoint(x: 48, y: 50), CGPoint(x: 42, y: 60)],
                        [CGPoint(x: 58, y: 42), CGPoint(x: 66, y: 56)],
                    ]
                    for line in pts { cr.addLines(line) }
                    let pulse = 0.6 + 0.4 * sin(t * 5)
                    ctx.stroke(cr, with: .color(M.lava.opacity(0.5 * pulse)), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
                    ctx.stroke(cr, with: .color(M.ember), style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                    ctx.fill(Path(ellipseIn: CGRect(x: 26, y: 18, width: 26, height: 12)), with: .color(.white.opacity(0.25)))
                    ctx.stroke(ball, with: .color(M.crust), lineWidth: 2)
                }
            }
            .frame(width: size, height: size)
            Text("MYSTERY")
                .font(F.display(size * 0.16))
                .moltenWhite(M.crust)
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(width: size * 1.05)
        }
    }
}
