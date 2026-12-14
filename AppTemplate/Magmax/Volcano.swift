import SwiftUI

/// A whole volcano scene for one realm, drawn in a 300×280 space.
/// It grows with the realm level: more lava streams, torches and a bigger plume.
struct VolcanoArt: View, Equatable {
    @Environment(\.scenePhase) private var scenePhase
    let realm: RealmDef
    var level = 1
    var locked = false
    var erupting = false
    var lava: Color? = nil
    var hot: Color? = nil
    var animated = true

    nonisolated static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.realm.id == rhs.realm.id && lhs.level == rhs.level && lhs.locked == rhs.locked &&
            lhs.erupting == rhs.erupting && lhs.lava == rhs.lava && lhs.hot == rhs.hot && lhs.animated == rhs.animated
    }

    var body: some View {
        let painter = VolcanoPainter(realm: realm, level: max(1, level), locked: locked, erupting: erupting,
                                     lava: lava ?? realm.lava, hot: hot ?? realm.lavaHot)
        TimelineView(.animation(minimumInterval: 1.0 / (erupting ? 30 : 24), paused: !animated || scenePhase != .active)) { tl in
            let time = animated ? tl.date.timeIntervalSinceReferenceDate : 0
            Canvas(rendersAsynchronously: true) { context, size in
                var context = context
                let scale = min(size.width / 300, size.height / 280)
                context.translateBy(x: (size.width - 300 * scale) / 2, y: (size.height - 280 * scale) / 2)
                context.scaleBy(x: scale, y: scale)
                painter.draw(context, at: time)
            }
        }
        .saturation(locked ? 0.15 : 1)
        .brightness(locked ? -0.12 : 0)
    }
}

private struct VolcanoPainter {
    typealias G = GraphicsContext
    let realm: RealmDef
    let level: Int
    let locked: Bool
    let erupting: Bool
    let lava: Color
    let hot: Color
    private let farSky: Color
    private let nearRock: Color
    private let litRock: Color
    private let darkLava: Color
    private let lavaCrust: Color
    private let streamCore: Color
    private let craterCore: Color
    private let poolCore: Color
    private var t = 0.0

    init(realm: RealmDef, level: Int, locked: Bool, erupting: Bool, lava: Color, hot: Color) {
        self.realm = realm
        self.level = level
        self.locked = locked
        self.erupting = erupting
        self.lava = lava
        self.hot = hot
        farSky = realm.sky.mix(lava, 0.18)
        nearRock = realm.rock.mix(realm.sky, 0.35)
        litRock = Color(hex: 0x8A5C72).mix(realm.rock, 0.35)
        darkLava = lava.mix(.black, 0.25)
        lavaCrust = lava.mix(.black, 0.45)
        streamCore = hot.mix(.white, 0.35)
        craterCore = hot.mix(.white, 0.5)
        poolCore = hot.mix(.white, 0.4)
    }

    func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

    func draw(_ ctx: G, at time: Double) {
        var frame = self
        frame.t = time
        frame.draw(ctx)
    }

    private func draw(_ ctx: G) {
        if !locked { halo(ctx) }
        backRange(ctx)
        smoke(ctx, behind: true)
        if !locked { plume(ctx, behind: true) }
        cone(ctx)
        if !locked { cracks(ctx); streams(ctx) }
        crater(ctx)
        if !locked { plume(ctx, behind: false) }
        smoke(ctx, behind: false)
        base(ctx)
        prop(ctx)
        if !locked { torches(ctx) }
    }

    /// Soft warm light behind the whole mountain.
    func halo(_ ctx: G) {
        let g = 0.8 + 0.2 * sin(t * 1.6) + (erupting ? 0.5 : 0)
        ctx.fill(Path(CGRect(x: -40, y: 0, width: 380, height: 280)),
                 with: .radialGradient(Gradient(colors: [lava.opacity(0.42 * g), lava.opacity(0.1 * g), .clear]),
                                       center: p(150, 120), startRadius: 6, endRadius: 118))
    }

    // distant peaks, two layers with lit edges
    func backRange(_ ctx: G) {
        var far = Path()
        far.move(to: p(-10, 236)); far.addLine(to: p(22, 168)); far.addLine(to: p(44, 182)); far.addLine(to: p(78, 128))
        far.addLine(to: p(104, 160)); far.addLine(to: p(126, 236)); far.closeSubpath()
        far.move(to: p(176, 236)); far.addLine(to: p(206, 150)); far.addLine(to: p(226, 166)); far.addLine(to: p(262, 116))
        far.addLine(to: p(288, 156)); far.addLine(to: p(312, 236)); far.closeSubpath()
        ctx.fill(far, with: .linearGradient(Gradient(colors: [farSky.opacity(0.75), realm.sky.opacity(0.35)]),
                                            startPoint: p(0, 116), endPoint: p(0, 236)))
        var near = Path()
        near.move(to: p(-10, 244)); near.addLine(to: p(30, 196)); near.addLine(to: p(52, 208)); near.addLine(to: p(76, 186))
        near.addLine(to: p(110, 244)); near.closeSubpath()
        near.move(to: p(196, 244)); near.addLine(to: p(226, 192)); near.addLine(to: p(246, 204)); near.addLine(to: p(276, 178))
        near.addLine(to: p(312, 244)); near.closeSubpath()
        ctx.fill(near, with: .linearGradient(Gradient(colors: [nearRock, Color(hex: 0x14070F)]),
                                             startPoint: p(0, 178), endPoint: p(0, 244)))
        if !locked {
            var rim = Path()
            rim.move(to: p(30, 196)); rim.addLine(to: p(52, 208)); rim.addLine(to: p(76, 186)); rim.addLine(to: p(90, 210))
            rim.move(to: p(212, 216)); rim.addLine(to: p(226, 192)); rim.addLine(to: p(246, 204)); rim.addLine(to: p(276, 178))
            ctx.stroke(rim, with: .color(lava.opacity(0.35)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, lineJoin: .round))
        }
    }

    private static let conePath: Path = {
        let p: (CGFloat, CGFloat) -> CGPoint = CGPoint.init(x:y:)
        var c = Path()
        c.move(to: p(12, 252))
        c.addCurve(to: p(72, 172), control1: p(40, 238), control2: p(58, 200))
        c.addCurve(to: p(114, 82), control1: p(86, 140), control2: p(104, 106))
        c.addLine(to: p(122, 74)); c.addLine(to: p(132, 79)); c.addLine(to: p(141, 71)); c.addLine(to: p(151, 76))
        c.addLine(to: p(161, 70)); c.addLine(to: p(171, 77)); c.addLine(to: p(180, 72)); c.addLine(to: p(187, 82))
        c.addCurve(to: p(230, 170), control1: p(198, 108), control2: p(216, 138))
        c.addCurve(to: p(288, 252), control1: p(244, 200), control2: p(264, 238))
        c.closeSubpath()
        return c
    }()

    private static let coneDetails: (lit: Path, shade: Path, strata: Path, edges: Path, rocks: Path, highlights: Path) = {
        let p: (CGFloat, CGFloat) -> CGPoint = CGPoint.init(x:y:)
        var lit = Path()
        lit.move(to: p(114, 82)); lit.addCurve(to: p(12, 252), control1: p(80, 150), control2: p(40, 232))
        lit.addLine(to: p(96, 252)); lit.addCurve(to: p(132, 80), control1: p(108, 190), control2: p(120, 120))
        var shade = Path()
        shade.move(to: p(160, 76)); shade.addLine(to: p(187, 82))
        shade.addCurve(to: p(230, 170), control1: p(198, 108), control2: p(216, 138))
        shade.addCurve(to: p(288, 252), control1: p(244, 200), control2: p(264, 238))
        shade.addLine(to: p(176, 252)); shade.addCurve(to: p(160, 76), control1: p(180, 180), control2: p(166, 120))
        var strata = Path()
        var edges = Path()
        for (i, y) in [118.0, 150.0, 184.0, 216.0].enumerated() {
            strata.move(to: p(0, y + 6)); strata.addQuadCurve(to: p(300, y + 2), control: p(150, y - 10 - Double(i) * 2))
            edges.move(to: p(0, y + 9)); edges.addQuadCurve(to: p(300, y + 5), control: p(150, y - 7 - Double(i) * 2))
        }
        var rocks = Path()
        var highlights = Path()
        for (x, y, r) in [(92.0, 206.0, 7.0), (204.0, 214.0, 9.0), (120.0, 160.0, 5.0), (184.0, 150.0, 6.0), (66.0, 232.0, 6.0), (238.0, 236.0, 7.0)] {
            rocks.addEllipse(in: CGRect(x: x - r, y: y - r * 0.7, width: r * 2, height: r * 1.4))
            highlights.addEllipse(in: CGRect(x: x - r * 0.8, y: y - r * 0.75, width: r * 1.3, height: r * 0.7))
        }
        return (lit, shade, strata, edges, rocks, highlights)
    }()

    func cone(_ ctx: G) {
        let c = Self.conePath
        let details = Self.coneDetails
        ctx.fill(c, with: .linearGradient(Gradient(colors: [litRock, realm.rock, Color(hex: 0x1A0A14), Color(hex: 0x0E050A)]),
                                          startPoint: p(150, 72), endPoint: p(150, 252)))
        var inner = ctx
        inner.clip(to: c)
        inner.fill(details.lit, with: .linearGradient(Gradient(colors: [Color.white.opacity(0.14), .clear]), startPoint: p(60, 120), endPoint: p(110, 200)))
        inner.fill(details.shade, with: .color(.black.opacity(0.32)))
        inner.stroke(details.strata, with: .color(.black.opacity(0.16)), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        inner.stroke(details.edges, with: .color(.white.opacity(0.05)), lineWidth: 1)
        inner.fill(details.rocks, with: .color(.black.opacity(0.28)))
        inner.fill(details.highlights, with: .color(.white.opacity(0.07)))
        // warm glow from the pool at the foot
        if !locked {
            let g = 0.75 + 0.25 * sin(t * 2)
            inner.fill(Path(CGRect(x: 0, y: 170, width: 300, height: 90)),
                       with: .radialGradient(Gradient(colors: [lava.opacity(0.45 * g), .clear]), center: p(150, 252), startRadius: 4, endRadius: 110))
            inner.fill(Path(CGRect(x: 90, y: 60, width: 120, height: 70)),
                       with: .radialGradient(Gradient(colors: [hot.opacity(0.35 * g), .clear]), center: p(150, 78), startRadius: 2, endRadius: 46))
        }
        ctx.stroke(c, with: .color(Color(hex: 0x10050B)), style: StrokeStyle(lineWidth: 2.5, lineJoin: .round))
    }

    private static let crackPath: Path = {
        let p: (CGFloat, CGFloat) -> CGPoint = CGPoint.init(x:y:)
        var k = Path()
        k.move(to: p(98, 132)); k.addLine(to: p(92, 146)); k.addLine(to: p(98, 156)); k.addLine(to: p(90, 172))
        k.move(to: p(208, 140)); k.addLine(to: p(214, 154)); k.addLine(to: p(207, 166)); k.addLine(to: p(216, 182))
        k.move(to: p(60, 214)); k.addLine(to: p(70, 222)); k.addLine(to: p(66, 232))
        k.move(to: p(236, 210)); k.addLine(to: p(228, 220)); k.addLine(to: p(236, 230))
        return k
    }()

    /// Thin glowing fissures on the slopes.
    func cracks(_ ctx: G) {
        var inner = ctx
        inner.clip(to: Self.conePath)
        let pulse = 0.5 + 0.5 * sin(t * 2.6)
        let k = Self.crackPath
        inner.drawLayer { l in
            l.addFilter(.blur(radius: 3))
            l.stroke(k, with: .color(lava.opacity(0.8 * pulse)), lineWidth: 4)
        }
        inner.stroke(k, with: .color(hot.opacity(0.4 + 0.5 * pulse)), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, lineJoin: .round))
    }

    private static let streamPoints: [[CGPoint]] = {
        let p: (CGFloat, CGFloat) -> CGPoint = CGPoint.init(x:y:)
        return [
            [p(148, 82), p(140, 118), p(152, 150), p(138, 192), p(148, 240)],
            [p(130, 80), p(112, 116), p(104, 160), p(84, 204), p(70, 242)],
            [p(170, 80), p(188, 122), p(182, 164), p(206, 204), p(216, 242)],
            [p(122, 82), p(96, 110), p(80, 150), p(46, 240)],
            [p(178, 82), p(210, 114), p(232, 170), p(256, 240)],
        ]
    }()

    private static let streamPaths: [Path] = {
        var all = Path()
        return streamPoints.map { pts in
            var s = Path()
            s.move(to: pts[0])
            for j in 1..<pts.count {
                let a = pts[j - 1], b = pts[j]
                let control = CGPoint(x: (a.x + b.x) / 2 + (j % 2 == 0 ? 8 : -8), y: (a.y + b.y) / 2)
                s.addQuadCurve(to: b, control: control)
            }
            all.addPath(s)
            return all
        }
    }()

    func streams(_ ctx: G) {
        let count = min(level, Self.streamPaths.count)
        let all = Self.streamPaths[count - 1]
        let pulse = 0.75 + 0.25 * sin(t * 2.2)
        let round = StrokeStyle(lineWidth: 1, lineCap: .round, lineJoin: .round)
        // bloom
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 7))
            var st = round; st.lineWidth = 16
            l.stroke(all, with: .color(lava.opacity(0.65 * pulse)), style: st)
        }
        var crust = round; crust.lineWidth = 10
        ctx.stroke(all, with: .color(Color(hex: 0x2A0A08)), style: crust)
        var body = round; body.lineWidth = 7
        ctx.stroke(all, with: .linearGradient(Gradient(colors: [hot, lava, darkLava]), startPoint: p(0, 80), endPoint: p(0, 245)), style: body)
        var core = round; core.lineWidth = 2.5
        ctx.stroke(all, with: .color(streamCore.opacity(pulse)), style: core)
        // bright blobs travelling down
        for (i, pts) in Self.streamPoints.prefix(count).enumerated() {
            let ph = (t * 0.25 + Double(i) * 0.37).truncatingRemainder(dividingBy: 1)
            let seg = min(pts.count - 2, Int(ph * Double(pts.count - 1)))
            let local = CGFloat(ph * Double(pts.count - 1) - Double(seg))
            let a = pts[seg], b = pts[seg + 1]
            let q = p(a.x + (b.x - a.x) * local, a.y + (b.y - a.y) * local)
            ctx.fill(Path(ellipseIn: CGRect(x: q.x - 7, y: q.y - 7, width: 14, height: 14)), with: .radialGradient(Gradient(colors: [.white.opacity(0.9), hot.opacity(0.5), .clear]), center: q, startRadius: 0, endRadius: 7))
        }
    }

    func crater(_ ctx: G) {
        let pool = Path(ellipseIn: CGRect(x: 118, y: 72, width: 64, height: 16))
        if locked {
            ctx.fill(pool, with: .color(Color(hex: 0x1A0E14)))
            ctx.stroke(pool, with: .color(Color(hex: 0x10050B)), lineWidth: 2)
            return
        }
        let glow = 0.7 + 0.3 * sin(t * 3) + (erupting ? 0.4 : 0)
        ctx.drawLayer { l in
            l.addFilter(.blur(radius: 10))
            l.fill(Path(ellipseIn: CGRect(x: 104, y: 52, width: 92, height: 50)), with: .color(lava.opacity(0.75 * glow)))
        }
        // heat column rising
        var col = Path()
        col.move(to: p(124, 80)); col.addQuadCurve(to: p(150, 20), control: p(128, 40))
        col.addQuadCurve(to: p(176, 80), control: p(172, 40)); col.closeSubpath()
        ctx.fill(col, with: .linearGradient(Gradient(colors: [hot.opacity(0.35 * glow), .clear]), startPoint: p(150, 80), endPoint: p(150, 22)))
        // molten surface
        ctx.fill(pool, with: .radialGradient(Gradient(colors: [craterCore, hot, lava]), center: p(150, 79), startRadius: 1, endRadius: 34))
        // crust plates drifting on the surface
        for i in 0..<3 {
            let x = 128 + CGFloat((t * 6 + Double(i) * 17).truncatingRemainder(dividingBy: 40))
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: 77 + CGFloat(i % 2) * 4, width: 9, height: 3)), with: .color(lavaCrust.opacity(0.7)))
        }
        // bubbles
        for i in 0..<4 {
            let ph = (t * 1.3 + Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
            let x = 130 + CGFloat(i) * 12
            let r = CGFloat(ph) * 4
            ctx.stroke(Path(ellipseIn: CGRect(x: x - r, y: 79 - r * 0.6, width: r * 2, height: r * 1.2)), with: .color(.white.opacity(0.7 * (1 - ph))), lineWidth: 1.2)
        }
        // dark lip in front
        var lip = Path()
        lip.move(to: p(116, 80)); lip.addQuadCurve(to: p(184, 80), control: p(150, 96))
        lip.addLine(to: p(187, 84)); lip.addQuadCurve(to: p(113, 84), control: p(150, 102)); lip.closeSubpath()
        ctx.fill(lip, with: .color(Color(hex: 0x1A0810)))
        ctx.stroke(pool, with: .color(Color(hex: 0x10050B).opacity(0.8)), lineWidth: 1.5)
    }

    /// Lava bombs arcing out of the crater. Bigger and faster when erupting.
    func plume(_ ctx: G, behind: Bool) {
        let n = erupting ? 34 : 6 + level * 2
        let power: CGFloat = erupting ? 150 : 50 + CGFloat(level) * 8
        for i in 0..<n where (i % 2 == 0) == behind {
            let seed = Double(i) * 1.731
            let life = erupting ? 1.2 : 1.8
            let ph = ((t + fract(sin(seed) * 917.3) * life) / life).truncatingRemainder(dividingBy: 1)
            let dir = CGFloat(sin(seed * 4.1)) * (erupting ? 1.2 : 0.7)
            let v = power * (0.7 + 0.3 * fract(sin(seed * 2.7) * 77.1))
            let x = 150 + dir * v * CGFloat(ph) * 0.9
            let y = 76 - v * CGFloat(ph) * 1.6 + 120 * CGFloat(ph * ph) * (erupting ? 1.2 : 1.6)
            let r = (erupting ? 5 : 3.5) * (1 - CGFloat(ph) * 0.5)
            let c = i % 3 == 0 ? hot : lava
            ctx.fill(Path(ellipseIn: CGRect(x: x - r * 2.4, y: y - r * 2.4, width: r * 4.8, height: r * 4.8)),
                   with: .radialGradient(Gradient(colors: [c.opacity(0.45 * (1 - ph)), .clear]), center: p(x, y), startRadius: 0, endRadius: r * 2.4))
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c.opacity(1 - ph * 0.6)))
            ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.4, y: y - r * 0.4, width: r * 0.8, height: r * 0.8)), with: .color(.white.opacity(0.8 * (1 - ph))))
        }
        if erupting && !behind {
            var col = Path()
            col.move(to: p(130, 80)); col.addQuadCurve(to: p(150, -10), control: p(120, 30))
            col.addQuadCurve(to: p(170, 80), control: p(180, 30)); col.closeSubpath()
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 4))
                l.fill(col, with: .linearGradient(Gradient(colors: [poolCore, hot, lava.opacity(0)]), startPoint: p(150, 80), endPoint: p(150, -10)))
            }
        }
    }

    /// Rolling smoke, lit from below by the lava.
    func smoke(_ ctx: G, behind: Bool) {
        let count = 6
        for i in 0..<count where (i % 2 == 0) == behind {
            let ph = (t * 0.1 + Double(i) / Double(count)).truncatingRemainder(dividingBy: 1)
            let x = 150 + CGFloat(sin(Double(i) * 1.9 + ph * 3)) * 22 + CGFloat(ph) * 46
            let y = 58 - CGFloat(ph) * 78
            let r = 10 + CGFloat(ph) * 28
            let a = (locked ? 0.14 : 0.42) * (ph < 0.15 ? ph / 0.15 : 1 - ph)
            let puff = Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.72, width: r * 2, height: r * 1.44))
            ctx.fill(puff, with: .linearGradient(Gradient(colors: [Color(hex: 0x9C8AA6).opacity(a), Color(hex: 0x4A3A56).opacity(a)]),
                                                 startPoint: p(x, y - r), endPoint: p(x, y + r)))
            if !locked {
                ctx.fill(Path(ellipseIn: CGRect(x: x - r * 0.8, y: y + r * 0.1, width: r * 1.6, height: r * 0.6)),
                         with: .color(lava.opacity(0.22 * (1 - ph))))
            }
        }
    }

    func base(_ ctx: G) {
        let ground = Path(ellipseIn: CGRect(x: -24, y: 232, width: 348, height: 58))
        ctx.fill(ground, with: .linearGradient(Gradient(colors: [Color(hex: 0x2E1424), Color(hex: 0x10060B)]), startPoint: p(0, 232), endPoint: p(0, 290)))
        var rim = Path()
        rim.move(to: p(-10, 252)); rim.addQuadCurve(to: p(310, 252), control: p(150, 222))
        ctx.stroke(rim, with: .color(.white.opacity(0.06)), lineWidth: 2)
        // pebbles
        for (x, y, r) in [(30.0, 268.0, 5.0), (268.0, 270.0, 6.0), (84.0, 276.0, 4.0), (220.0, 278.0, 4.0), (150.0, 280.0, 3.0)] {
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.6, width: r * 2, height: r * 1.2)), with: .color(Color(hex: 0x3A1E2C)))
        }
        if !locked {
            let g = 0.8 + 0.2 * sin(t * 2)
            ctx.drawLayer { l in
                l.addFilter(.blur(radius: 8))
                l.fill(Path(ellipseIn: CGRect(x: 80, y: 232, width: 140, height: 32)), with: .color(lava.opacity(0.7 * g)))
            }
            let pool = Path(ellipseIn: CGRect(x: 96, y: 238, width: 108, height: 18))
            ctx.fill(pool, with: .radialGradient(Gradient(colors: [poolCore, hot, lava]), center: p(150, 246), startRadius: 2, endRadius: 56))
            // ripples
            for i in 0..<2 {
                let ph = (t * 0.6 + Double(i) * 0.5).truncatingRemainder(dividingBy: 1)
                let w = 30 + CGFloat(ph) * 70
                ctx.stroke(Path(ellipseIn: CGRect(x: 150 - w / 2, y: 247 - w * 0.08, width: w, height: w * 0.16)),
                           with: .color(.white.opacity(0.45 * (1 - ph))), lineWidth: 1)
            }
            ctx.stroke(pool, with: .color(Color(hex: 0x2A0A08)), lineWidth: 2)
        }
    }

    func torches(_ ctx: G) {
        let spots: [CGPoint] = [p(54, 246), p(246, 246), p(86, 260), p(214, 260)]
        for i in 0..<max(0, min(level - 1, spots.count)) {
            let s = spots[i]
            ctx.fill(Path(CGRect(x: s.x - 2, y: s.y - 18, width: 4, height: 18)), with: .color(Color(hex: 0x3A2216)))
            let f = 1 + 0.2 * sin(t * 9 + Double(i))
            ctx.fill(Path(ellipseIn: CGRect(x: s.x - 10, y: s.y - 34, width: 20, height: 20)), with: .color(M.lava.opacity(0.3)))
            var fl = Path()
            fl.move(to: p(s.x - 5, s.y - 18)); fl.addQuadCurve(to: p(s.x, s.y - 18 - 14 * f), control: p(s.x - 6, s.y - 26))
            fl.addQuadCurve(to: p(s.x + 5, s.y - 18), control: p(s.x + 6, s.y - 26)); fl.closeSubpath()
            ctx.fill(fl, with: .linearGradient(Gradient(colors: [M.ember, M.magma]), startPoint: p(0, s.y - 32), endPoint: p(0, s.y - 18)))
        }
    }

    // MARK: Realm props

    func prop(_ ctx: G) {
        switch realm.prop {
        case .shore: shore(ctx)
        case .forge: forge(ctx)
        case .temple: temple(ctx)
        case .dragon: dragon(ctx)
        case .crystal: crystals(ctx)
        case .crown: crown(ctx)
        }
    }

    func shore(_ ctx: G) {
        // palm on the left, swaying
        let sway = CGFloat(sin(t * 1.2)) * 3
        var trunk = Path()
        trunk.move(to: p(30, 262)); trunk.addQuadCurve(to: p(44 + sway, 196), control: p(26, 226))
        ctx.stroke(trunk, with: .color(Color(hex: 0x5A3420)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        for a in stride(from: -2.6, through: -0.4, by: 0.55) {
            var leaf = Path()
            let tip = p(44 + sway + CGFloat(cos(a)) * 34, 196 + CGFloat(sin(a)) * 18 + 14)
            leaf.move(to: p(44 + sway, 196)); leaf.addQuadCurve(to: tip, control: p(44 + sway + CGFloat(cos(a)) * 18, 180))
            ctx.stroke(leaf, with: .color(Color(hex: 0x1F8A4C)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
        }
        // sea line on the right
        for i in 0..<3 {
            var w = Path()
            let y = 258 + CGFloat(i) * 7
            w.move(to: p(218, y))
            for j in 0..<4 { w.addQuadCurve(to: p(232 + CGFloat(j) * 16, y), control: p(225 + CGFloat(j) * 16, y - 4 + CGFloat(sin(t * 2 + Double(i + j))) * 2)) }
            ctx.stroke(w, with: .color(M.ice.opacity(0.5 - Double(i) * 0.12)), lineWidth: 2)
        }
    }

    func forge(_ ctx: G) {
        // anvil
        var a = Path()
        a.move(to: p(206, 238)); a.addLine(to: p(260, 238)); a.addQuadCurve(to: p(276, 228), control: p(272, 238))
        a.addLine(to: p(246, 228)); a.addLine(to: p(240, 246)); a.addLine(to: p(252, 258)); a.addLine(to: p(214, 258))
        a.addLine(to: p(226, 246)); a.addLine(to: p(220, 238)); a.closeSubpath()
        ctx.fill(a, with: .linearGradient(Gradient(colors: [Color(hex: 0x8A8FA8), Color(hex: 0x3A3E52)]), startPoint: p(0, 228), endPoint: p(0, 258)))
        ctx.stroke(a, with: .color(.black.opacity(0.6)), lineWidth: 1.5)
        // glowing ingot and hammer
        ctx.fill(Path(roundedRect: CGRect(x: 226, y: 222, width: 22, height: 7), cornerRadius: 2), with: .color(locked ? .gray : M.ember))
        let swing = locked ? 0 : max(0, sin(t * 3)) * 0.9
        var h = ctx
        h.translateBy(x: 266, y: 236); h.rotate(by: .radians(-0.6 - swing))
        h.fill(Path(CGRect(x: -2, y: -34, width: 4, height: 34)), with: .color(Color(hex: 0x6A4026)))
        h.fill(Path(roundedRect: CGRect(x: -10, y: -42, width: 20, height: 10), cornerRadius: 2), with: .color(Color(hex: 0x9AA0B8)))
        // ruby pile
        for (i, x) in [44.0, 58.0, 51.0].enumerated() {
            let y: CGFloat = i == 2 ? 244 : 254
            ctx.fill(poly([p(x, y - 8), p(x + 7, y - 2), p(x + 4, y + 6), p(x - 4, y + 6), p(x - 7, y - 2)]), with: .color(M.ruby))
            ctx.stroke(poly([p(x, y - 8), p(x + 7, y - 2), p(x + 4, y + 6), p(x - 4, y + 6), p(x - 7, y - 2)]), with: .color(.white.opacity(0.7)), lineWidth: 1)
        }
    }

    func temple(_ ctx: G) {
        let col = Color(hex: 0xD9C6A8), dark = Color(hex: 0x8A7558)
        var roof = Path()
        roof.move(to: p(196, 214)); roof.addLine(to: p(240, 194)); roof.addLine(to: p(284, 214)); roof.closeSubpath()
        ctx.fill(roof, with: .color(col)); ctx.stroke(roof, with: .color(dark), lineWidth: 1.5)
        ctx.fill(Path(CGRect(x: 198, y: 214, width: 84, height: 6)), with: .color(dark))
        for i in 0..<4 {
            let x = 204 + CGFloat(i) * 22
            ctx.fill(Path(CGRect(x: x, y: 220, width: 9, height: 36)), with: .linearGradient(Gradient(colors: [col, dark]), startPoint: p(x, 0), endPoint: p(x + 9, 0)))
        }
        ctx.fill(Path(CGRect(x: 196, y: 256, width: 88, height: 6)), with: .color(dark))
        if !locked {
            let g = 0.6 + 0.4 * sin(t * 2)
            ctx.fill(Path(ellipseIn: CGRect(x: 228, y: 226, width: 24, height: 24)), with: .color(M.gold.opacity(0.5 * g)))
            ctx.fill(Path(ellipseIn: CGRect(x: 234, y: 232, width: 12, height: 12)), with: .color(M.goldHi))
        }
        // broken column on the left
        ctx.fill(Path(CGRect(x: 40, y: 232, width: 10, height: 24)), with: .color(col))
        ctx.fill(poly([p(38, 232), p(52, 228), p(52, 232)]), with: .color(dark))
    }

    func dragon(_ ctx: G) {
        // a dragon perched on the right shoulder of the cone, wings slowly flapping
        let flap = locked ? 0 : CGFloat(sin(t * 1.6)) * 10
        let body = Color(hex: 0x6A0F1A), belly = M.ember
        var wing = Path()
        wing.move(to: p(206, 120)); wing.addLine(to: p(236, 70 - flap)); wing.addLine(to: p(246, 96 - flap * 0.5))
        wing.addLine(to: p(262, 84 - flap)); wing.addLine(to: p(258, 116)); wing.closeSubpath()
        ctx.fill(wing, with: .color(body.opacity(0.95)))
        ctx.stroke(wing, with: .color(.black.opacity(0.6)), lineWidth: 1.5)
        var b = Path()
        b.move(to: p(196, 140)); b.addQuadCurve(to: p(240, 116), control: p(214, 112))
        b.addQuadCurve(to: p(262, 150), control: p(262, 124)); b.addQuadCurve(to: p(196, 140), control: p(230, 156))
        ctx.fill(b, with: .color(body))
        // neck and head
        var n = Path()
        n.move(to: p(212, 128)); n.addQuadCurve(to: p(196, 98), control: p(194, 118))
        ctx.stroke(n, with: .color(body), style: StrokeStyle(lineWidth: 10, lineCap: .round))
        ctx.fill(poly([p(186, 94), p(204, 90), p(206, 102), p(188, 104)]), with: .color(body))
        ctx.fill(poly([p(196, 90), p(200, 80), p(203, 91)]), with: .color(belly))
        ctx.fill(Path(ellipseIn: CGRect(x: 192, y: 94, width: 4, height: 3)), with: .color(locked ? .gray : M.ember))
        // little fire breath
        if !locked && sin(t * 0.9) > 0.3 {
            var f = Path()
            f.move(to: p(186, 98)); f.addQuadCurve(to: p(160, 92), control: p(172, 88)); f.addQuadCurve(to: p(186, 102), control: p(170, 102))
            ctx.fill(f, with: .linearGradient(Gradient(colors: [M.ember, M.magma.opacity(0)]), startPoint: p(186, 98), endPoint: p(160, 92)))
        }
        // tail curling down
        var tl = Path()
        tl.move(to: p(258, 146)); tl.addQuadCurve(to: p(270, 196), control: p(284, 170))
        ctx.stroke(tl, with: .color(body), style: StrokeStyle(lineWidth: 6, lineCap: .round))
    }

    func crystals(_ ctx: G) {
        let spots: [(CGFloat, CGFloat, CGFloat)] = [(46, 258, 30), (62, 260, 20), (232, 258, 34), (252, 262, 22), (214, 262, 18)]
        for (x, y, h) in spots {
            let c = poly([p(x - 6, y), p(x - 7, y - h * 0.7), p(x, y - h), p(x + 7, y - h * 0.7), p(x + 6, y)])
            ctx.fill(c, with: .linearGradient(Gradient(colors: [.white, M.ice, Color(hex: 0x2E7BF6)]), startPoint: p(x, y - h), endPoint: p(x, y)))
            ctx.stroke(c, with: .color(.white.opacity(0.8)), lineWidth: 1)
        }
        // snow caps on the cone
        var cap = Path()
        cap.move(to: p(112, 90)); cap.addQuadCurve(to: p(104, 116), control: p(100, 104)); cap.addLine(to: p(116, 108))
        cap.addLine(to: p(126, 120)); cap.addLine(to: p(132, 96)); cap.closeSubpath()
        cap.move(to: p(188, 90)); cap.addLine(to: p(196, 118)); cap.addLine(to: p(184, 110)); cap.addLine(to: p(174, 118)); cap.addLine(to: p(170, 96)); cap.closeSubpath()
        ctx.fill(cap, with: .color(.white.opacity(0.85)))
    }

    func crown(_ ctx: G) {
        // a golden crown floating over the crater
        let bob = locked ? 0 : CGFloat(sin(t * 1.5)) * 4
        var c = Path()
        let y = 30 + bob
        c.move(to: p(124, y + 26)); c.addLine(to: p(120, y)); c.addLine(to: p(135, y + 12)); c.addLine(to: p(150, y - 6))
        c.addLine(to: p(165, y + 12)); c.addLine(to: p(180, y)); c.addLine(to: p(176, y + 26)); c.closeSubpath()
        if !locked {
            ctx.fill(Path(ellipseIn: CGRect(x: 110, y: y - 20, width: 80, height: 70)), with: .radialGradient(Gradient(colors: [M.gold.opacity(0.5), .clear]), center: p(150, y + 12), startRadius: 2, endRadius: 40))
        }
        ctx.fill(c, with: .linearGradient(Gradient(colors: [M.goldHi, M.gold, M.goldDeep]), startPoint: p(0, y - 6), endPoint: p(0, y + 26)))
        ctx.stroke(c, with: .color(M.crust), lineWidth: 1.5)
        for (i, x) in [135.0, 150.0, 165.0].enumerated() {
            ctx.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: y + 16, width: 7, height: 7)), with: .color([M.ruby, M.sapphire, M.emerald][i]))
        }
        // gold bars at the foot
        for (i, x) in [36.0, 54.0, 45.0, 236.0, 254.0].enumerated() {
            let yy: CGFloat = i == 2 ? 246 : 256
            let bar = poly([p(x - 9, yy), p(x - 6, yy - 7), p(x + 6, yy - 7), p(x + 9, yy)])
            ctx.fill(bar, with: .linearGradient(Gradient(colors: [M.goldHi, M.goldDeep]), startPoint: p(0, yy - 7), endPoint: p(0, yy)))
            ctx.stroke(bar, with: .color(M.crust.opacity(0.7)), lineWidth: 1)
        }
    }
}

extension Color {
    /// Linear mix toward another colour in sRGB.
    func mix(_ o: Color, _ k: Double) -> Color {
        let a = UIColor(self), b = UIColor(o)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        a.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        b.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let k = CGFloat(k)
        return Color(.sRGB, red: Double(r1 + (r2 - r1) * k), green: Double(g1 + (g2 - g1) * k), blue: Double(b1 + (b2 - b1) * k), opacity: Double(a1 + (a2 - a1) * k))
    }
}
