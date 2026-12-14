import SwiftUI
import UIKit

// MARK: - Palette

enum M {
    static let night = Color(hex: 0x1A0726)
    static let dusk = Color(hex: 0x3B0F4F)
    static let plum = Color(hex: 0x5E1A6B)
    static let violet = Color(hex: 0x8A2BB8)
    static let panel = Color(hex: 0x2A0C3A)
    static let panelHi = Color(hex: 0x431659)
    static let magma = Color(hex: 0xFF4A1C)
    static let lava = Color(hex: 0xFF8A00)
    static let ember = Color(hex: 0xFFC23A)
    static let gold = Color(hex: 0xFFD54F)
    static let goldHi = Color(hex: 0xFFF3B0)
    static let goldDeep = Color(hex: 0xC46A00)
    static let crust = Color(hex: 0x5A1606)
    static let rock = Color(hex: 0x3A2230)
    static let rockHi = Color(hex: 0x6B4558)
    static let ash = Color(hex: 0xB9A3B6)
    static let cream = Color(hex: 0xFFF1D6)
    static let ruby = Color(hex: 0xE8204E)
    static let emerald = Color(hex: 0x22C46A)
    static let sapphire = Color(hex: 0x2E7BF6)
    static let amethyst = Color(hex: 0xA34DFF)
    static let topaz = Color(hex: 0xFFB01E)
    static let ice = Color(hex: 0x6FE3FF)
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255, opacity: alpha)
    }
}

enum F {
    /// Chunky wide display type for titles and numbers.
    static func display(_ s: CGFloat) -> Font { .system(size: s, weight: .black).width(.expanded) }
    static func heavy(_ s: CGFloat) -> Font { .system(size: s, weight: .heavy).width(.standard) }
    static func body(_ s: CGFloat = 15, _ w: Font.Weight = .semibold) -> Font { .system(size: s, weight: w) }
    static func caps(_ s: CGFloat) -> Font { .system(size: s, weight: .heavy).width(.expanded) }
}

private let integerFormatter: NumberFormatter = {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.groupingSeparator = ","
    return f
}()

func fmt(_ n: Int) -> String {
    integerFormatter.string(from: NSNumber(value: n)) ?? "\(n)"
}

func short(_ n: Int) -> String {
    if n >= 1_000_000 { return String(format: n % 1_000_000 == 0 ? "%.0fM" : "%.1fM", Double(n) / 1_000_000) }
    if n >= 10_000 { return String(format: n % 1000 == 0 ? "%.0fK" : "%.1fK", Double(n) / 1000) }
    return fmt(n)
}

// MARK: - Molten gold lettering

/// Gold gradient letters with a dark crust outline and a warm glow, the house style for titles.
struct MoltenText: ViewModifier {
    var outline: Color = M.crust
    var glow: Color = M.lava
    var colors: [Color] = [M.goldHi, M.gold, M.lava]
    func body(content: Content) -> some View {
        content
            .foregroundStyle(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
            .shadow(color: outline, radius: 0, x: 1.5, y: 0)
            .shadow(color: outline, radius: 0, x: -1.5, y: 0)
            .shadow(color: outline, radius: 0, x: 0, y: -1.5)
            .shadow(color: outline, radius: 0, x: 0, y: 3)
            .shadow(color: glow.opacity(0.7), radius: 10)
    }
}

extension View {
    func molten(outline: Color = M.crust, glow: Color = M.lava) -> some View { modifier(MoltenText(outline: outline, glow: glow)) }
    func moltenWhite(_ outline: Color = M.crust) -> some View {
        modifier(MoltenText(outline: outline, glow: M.magma, colors: [.white, M.cream, M.goldHi]))
    }
}

// MARK: - Buttons

/// Faceted button with a hot glossy face and a dark lip underneath that presses in.
struct LavaButton: ButtonStyle {
    var colors: [Color] = [M.ember, M.lava, M.magma]
    var lip: Color = M.crust
    var wide = false
    var big = false
    func makeBody(configuration: Configuration) -> some View {
        let p = configuration.isPressed
        let shape = RoundedRectangle(cornerRadius: big ? 18 : 14, style: .continuous)
        configuration.label
            .font(F.display(big ? 20 : 15))
            .foregroundStyle(.white)
            .shadow(color: lip, radius: 0, y: 2)
            .lineLimit(1).minimumScaleFactor(0.6)
            .padding(.horizontal, big ? 26 : 18).padding(.vertical, big ? 16 : 11)
            .frame(maxWidth: wide ? .infinity : nil)
            .background(
                ZStack {
                    shape.fill(lip).offset(y: p ? 1 : 5)
                    shape.fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom))
                    shape.fill(LinearGradient(colors: [.white.opacity(0.45), .white.opacity(0)], startPoint: .top, endPoint: .center))
                        .padding(3).mask(shape.padding(3))
                    shape.strokeBorder(M.goldHi.opacity(0.8), lineWidth: 1.5)
                }
            )
            .offset(y: p ? 4 : 0)
            .shadow(color: colors.last!.opacity(0.55), radius: p ? 4 : 12)
            .animation(.spring(duration: 0.18), value: p)
    }
}

extension LavaButton {
    static let cool = LavaButton(colors: [Color(hex: 0xC48BFF), M.violet, Color(hex: 0x5A168A)], lip: Color(hex: 0x2A0846))
    static let stone = LavaButton(colors: [M.rockHi, M.rock, Color(hex: 0x24121D)], lip: Color(hex: 0x12080E))
    static let jade = LavaButton(colors: [Color(hex: 0x7CF5B0), M.emerald, Color(hex: 0x0E7A3F)], lip: Color(hex: 0x063A1D))
}

struct PressScale: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .animation(.spring(duration: 0.2), value: configuration.isPressed)
    }
}

// MARK: - Panels

/// Obsidian slab with a thin gold rim, used for cards and sheets.
struct Slab: ViewModifier {
    var radius: CGFloat = 22
    var rim: Color = M.gold
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient(colors: [M.panelHi, M.panel], startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [rim, rim.opacity(0.25), rim.opacity(0.7)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5)
            )
            .shadow(color: .black.opacity(0.4), radius: 10, y: 6)
    }
}

extension View {
    func slab(radius: CGFloat = 22, rim: Color = M.gold, padding: CGFloat = 16) -> some View {
        modifier(Slab(radius: radius, rim: rim, padding: padding))
    }
}

/// The night sky behind every screen: deep plum gradient, a lava glow at the bottom, drifting embers.
struct NightBackdrop: View {
    var glow: Color = M.magma
    var embers = true
    var body: some View {
        ZStack {
            LinearGradient(colors: [M.night, M.dusk, M.plum], startPoint: .top, endPoint: .bottom)
            RadialGradient(colors: [glow.opacity(0.55), .clear], center: .bottom, startRadius: 10, endRadius: 520)
                .animation(.easeOut(duration: 0.18), value: glow)
            if embers { Embers() }
        }
        .ignoresSafeArea()
    }
}

/// Rising sparks with fixed properties shared across frames.
struct Embers: View {
    @Environment(\.scenePhase) private var scenePhase

    private struct Particle {
        let seed: Double
        let speed: Double
        let phase: Double
        let position: CGFloat
        let radius: CGFloat
        let color: Color
    }

    private static let particles = (0..<34).map { i in
        let seed = Double(i) * 12.9898
        return Particle(seed: seed, speed: 18 + (sin(seed) * 0.5 + 0.5) * 40,
                        phase: fract(sin(seed * 3.1) * 43758.5), position: fract(sin(seed * 7.7) * 9123.1),
                        radius: 1.2 + fract(sin(seed * 5.3) * 311.7) * 2.4, color: [M.ember, M.lava, M.gold][i % 3])
    }

    var body: some View {
        let particles = Self.particles
        TimelineView(.animation(minimumInterval: 1.0 / 20, paused: scenePhase != .active)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            Canvas(rendersAsynchronously: true) { ctx, size in
                let distance = size.height + 40
                for particle in particles {
                    let life = Double(distance) / particle.speed
                    let ph = (t / life + particle.phase).truncatingRemainder(dividingBy: 1)
                    let x = particle.position * size.width + CGFloat(sin(t * 0.9 + particle.seed) * 14)
                    let y = size.height + 20 - CGFloat(ph) * distance
                    let r = particle.radius
                    let a = sin(ph * .pi) * 0.9
                    let c = particle.color
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r * 2.5, y: y - r * 2.5, width: r * 5, height: r * 5)), with: .color(c.opacity(a * 0.18)))
                    ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c.opacity(a)))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

func fract(_ x: Double) -> CGFloat { CGFloat(x - floor(x)) }

/// Rotating light rays behind big rewards.
struct Rays: View {
    @Environment(\.scenePhase) private var scenePhase

    var color: Color
    var count = 16
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24, paused: scenePhase != .active)) { tl in
            let rot = tl.date.timeIntervalSinceReferenceDate * 0.3
            Canvas(rendersAsynchronously: true) { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let r = min(size.width, size.height) / 2
                var rays = Path()
                for i in 0..<count {
                    let a0 = Double(i) / Double(count) * 2 * .pi + rot
                    let a1 = a0 + .pi / Double(count)
                    rays.move(to: c)
                    rays.addLine(to: CGPoint(x: c.x + CGFloat(cos(a0)) * r, y: c.y + CGFloat(sin(a0)) * r))
                    rays.addLine(to: CGPoint(x: c.x + CGFloat(cos(a1)) * r, y: c.y + CGFloat(sin(a1)) * r))
                    rays.closeSubpath()
                }
                ctx.fill(rays, with: .radialGradient(Gradient(colors: [color.opacity(0.75), .clear]), center: c, startRadius: 0, endRadius: r))
            }
        }
        .allowsHitTesting(false)
    }
}

/// Burst of fire confetti for wins.
struct Sparks: View {
    var start: Date
    @State private var expired = false
    private static let duration = 2.6

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: expired)) { tl in
            if !expired {
                let t = tl.date.timeIntervalSince(start)
                Canvas(rendersAsynchronously: true) { ctx, size in
                    guard t >= 0, t < Self.duration else { return }
                    let c = CGPoint(x: size.width / 2, y: size.height * 0.42)
                    let alpha = 1 - t / Self.duration
                    let colors: [Color] = [M.gold, M.lava, M.ember, .white]
                    for i in 0..<70 {
                        let seed = Double(i) * 3.7
                        let a = fract(sin(seed) * 4375.5) * 2 * .pi
                        let v = 160 + fract(sin(seed * 2.1) * 1234.5) * 260
                        let x = c.x + cos(a) * v * t
                        let y = c.y + sin(a) * v * t + 260 * t * t
                        let s = 3 + fract(sin(seed * 9.1) * 77.7) * 5
                        var g = ctx
                        g.translateBy(x: x, y: y)
                        g.rotate(by: .radians(t * 6 + seed))
                        g.fill(Path(CGRect(x: -s / 2, y: -s / 4, width: s, height: s / 2)), with: .color(colors[i % 4].opacity(alpha)))
                    }
                }
            }
        }
        .task(id: start) {
            let remaining = start.addingTimeInterval(Self.duration).timeIntervalSinceNow
            expired = remaining <= 0
            if remaining > 0 {
                try? await Task.sleep(for: .seconds(remaining))
                if !Task.isCancelled { expired = true }
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Feedback

enum Haptics {
    static var on = true
    static func tap() { guard on else { return }; UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    static func thud() { guard on else { return }; UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
    static func win() { guard on else { return }; UINotificationFeedbackGenerator().notificationOccurred(.success) }
    static func soft() { guard on else { return }; UIImpactFeedbackGenerator(style: .soft).impactOccurred() }
}
