import SwiftUI

// Pieces shared by both slot screens.

struct GameTopBar: View {
    @Environment(Store.self) private var store
    let realm: RealmDef
    var busy = false
    var onHome: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onHome) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 17, weight: .black))
                    .foregroundStyle(busy ? M.ash.opacity(0.4) : M.gold)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.black.opacity(0.5)))
                    .overlay(Circle().strokeBorder(M.gold.opacity(busy ? 0.2 : 0.8), lineWidth: 1.5))
            }
            .buttonStyle(PressScale())
            .disabled(busy)
            .accessibilityLabel("Back to island")
            LevelRing()
            Spacer()
            CoinPill()
        }
        .padding(.horizontal, 14)
    }
}

/// Molten-edged frame around the reels.
struct ReelFrame<Content: View>: View {
    var glow: Color
    var hot = false
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(8)
            .background {
                let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
                let face = LinearGradient(colors: [Color(hex: 0x240A33), Color(hex: 0x12041A)], startPoint: .top, endPoint: .bottom)
                ZStack {
                    if hot {
                        shape.fill(face)
                            .shadow(color: glow.opacity(0.75), radius: 18)
                            .phaseAnimator([0.47, 1]) { layer, opacity in
                                layer.opacity(opacity)
                            } animation: { _ in .easeInOut(duration: .pi / 6) }
                    } else {
                        shape.fill(face).shadow(color: glow.opacity(0.47), radius: 18)
                    }
                    shape.fill(face)
                }
            }
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [M.goldHi, glow, M.goldDeep, glow, M.goldHi], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 4)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(M.crust, lineWidth: 2).padding(-3)
            )
    }
}

/// One reel cell: dark socket with a faint ring pattern.
struct Socket: View {
    var lit = false
    var hot: Color = M.lava
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(LinearGradient(colors: [Color(hex: 0x3A1450), Color(hex: 0x220A30)], startPoint: .top, endPoint: .bottom))
            Circle().strokeBorder(Color(hex: 0x5A2878).opacity(0.6), lineWidth: 2).padding(10)
            Circle().strokeBorder(Color(hex: 0x5A2878).opacity(0.35), lineWidth: 1).padding(18)
            if lit {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(LinearGradient(colors: [M.goldHi, hot], startPoint: .top, endPoint: .bottom), lineWidth: 2.5)
                    .shadow(color: hot, radius: 6)
            }
        }
    }
}

/// A column of blurred symbols scrolling down while a reel spins.
struct ReelBlur: View {
    let pool: [Sym]
    let rows: Int
    let cell: CGSize
    let seed: Int
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { tl in
            let t = tl.date.timeIntervalSinceReferenceDate
            let shift = CGFloat((t * 14).truncatingRemainder(dividingBy: 1)) * cell.height
            let base = Int(t * 14) + seed * 7
            VStack(spacing: 0) {
                ForEach(0..<(rows + 1), id: \.self) { i in
                    let s = pool[abs(base * 31 - i * 17 + seed * 13) % pool.count]
                    SymbolView(sym: s, value: .mult(1), animated: false)
                        .equatable()
                        .frame(width: cell.width, height: cell.height)
                }
            }
            .offset(y: shift - cell.height)
            .blur(radius: 2.2)
            .opacity(0.9)
        }
        .frame(width: cell.width, height: cell.height * CGFloat(rows), alignment: .top)
        .clipped()
    }
}

/// Bet stepper in the style of a stone plaque with arrows.
struct BetStepper: View {
    let bets: [Int]
    @Binding var index: Int
    var disabled: Bool

    var body: some View {
        HStack(spacing: 0) {
            arrow("chevron.left", enabled: index > 0) { index -= 1 }
            VStack(spacing: 0) {
                Text("BET").font(F.caps(9)).foregroundStyle(M.ash)
                HStack(spacing: 4) {
                    CoinIcon(size: 16)
                    Text(fmt(bets[index])).font(F.display(16)).molten()
                        .contentTransition(.numericText(value: Double(bets[index])))
                }
            }
            .frame(minWidth: 92)
            arrow("chevron.right", enabled: index < bets.count - 1) { index += 1 }
        }
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(M.gold.opacity(0.6), lineWidth: 1.2))
        .opacity(disabled ? 0.5 : 1)
        .disabled(disabled)
    }

    func arrow(_ icon: String, enabled: Bool, _ f: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            withAnimation(.snappy) { f() }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 15, weight: .black))
                .foregroundStyle(.white)
                .frame(width: 38, height: 40)
                .background(RoundedRectangle(cornerRadius: 12).fill(LinearGradient(colors: enabled ? [M.violet, Color(hex: 0x4A1470)] : [M.rock, M.rock], startPoint: .top, endPoint: .bottom)))
        }
        .buttonStyle(PressScale())
        .disabled(!enabled)
        .accessibilityLabel(icon == "chevron.left" ? "Lower bet" : "Raise bet")
    }
}

/// Big round spin button. Long-press toggles auto spin.
struct SpinButton: View {
    var busy: Bool
    var auto: Bool
    var label = "SPIN"
    var action: () -> Void
    var toggleAuto: () -> Void

    var body: some View {
        ZStack {
            Circle().fill(RadialGradient(colors: [M.lava.opacity(busy ? 0.2 : 0.6), .clear], center: .center, startRadius: 30, endRadius: 62))
                .phaseAnimator([0.94, 1.06]) { glow, scale in
                    glow.scaleEffect(scale)
                } animation: { _ in .easeInOut(duration: 1) }
            Circle().fill(M.crust).frame(width: 96, height: 96).offset(y: 5)
            Circle().fill(LinearGradient(colors: busy ? [M.rockHi, M.rock] : [M.ember, M.lava, M.magma], startPoint: .top, endPoint: .bottom))
                .frame(width: 96, height: 96)
            Circle().strokeBorder(LinearGradient(colors: [M.goldHi, M.goldDeep], startPoint: .top, endPoint: .bottom), lineWidth: 4)
                .frame(width: 96, height: 96)
            if auto {
                TimelineView(.animation) { tl in
                    let turn = tl.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1)
                    Circle().trim(from: 0, to: 0.25)
                        .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .frame(width: 84, height: 84)
                        .rotationEffect(.degrees(turn * 360))
                }
            }
            Ellipse().fill(.white.opacity(0.35)).frame(width: 56, height: 20).offset(y: -26)
            VStack(spacing: 0) {
                Text(auto ? "AUTO" : label).font(F.display(auto ? 15 : 17))
                if !auto { Text("hold: auto").font(.system(size: 8, weight: .bold)).opacity(0.75) }
            }
            .foregroundStyle(.white)
            .shadow(color: M.crust, radius: 0, y: 2)
        }
        .frame(width: 118, height: 118)
        .contentShape(Circle())
        .onTapGesture { if auto { toggleAuto() } else { action() } }
        .onLongPressGesture(minimumDuration: 0.5) { Haptics.thud(); toggleAuto() }
        .accessibilityElement()
        .accessibilityLabel(auto ? "Stop auto spin" : "Spin")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { action() }
    }
}

struct RoundIcon: View {
    let icon: String
    var label: String
    var action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .black))
                .foregroundStyle(M.gold)
                .frame(width: 50, height: 50)
                .background(Circle().fill(Color.black.opacity(0.5)))
                .overlay(Circle().strokeBorder(M.gold.opacity(0.7), lineWidth: 1.5))
        }
        .buttonStyle(PressScale())
        .accessibilityLabel(label)
    }
}

/// Status plate under the reels: win amount or a hint.
struct WinPlate: View {
    var win: Int
    var message: String
    var body: some View {
        ZStack {
            if win > 0 {
                HStack(spacing: 8) {
                    Text("WIN").font(F.caps(12)).foregroundStyle(M.ember)
                    CoinIcon(size: 22)
                    Text(fmt(win)).font(F.display(24)).molten()
                        .contentTransition(.numericText(value: Double(win)))
                }
                .transition(.scale.combined(with: .opacity))
            } else {
                Text(message).font(F.heavy(13)).foregroundStyle(M.cream.opacity(0.85))
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.8)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity).frame(height: 50)
        .slab(radius: 14, rim: win > 0 ? M.gold : M.lava.opacity(0.4), padding: 6)
        .animation(.spring(duration: 0.35), value: win)
    }
}

/// Full-screen big win celebration with a rolling counter.
struct BigWinView: View {
    let amount: Int
    let title: String
    var subtitle: String = ""
    var onDone: () -> Void
    @State private var shown = 0
    @State private var start = Date()

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            Sparks(start: start).ignoresSafeArea()
            VStack(spacing: 16) {
                ZStack {
                    Rays(color: M.lava).frame(width: 340, height: 340)
                    VStack(spacing: 6) {
                        Text(title).font(F.display(44)).molten().multilineTextAlignment(.center)
                            .phaseAnimator([1.0, 1.08]) { v, p in v.scaleEffect(p) } animation: { _ in .easeInOut(duration: 0.5) }
                        if !subtitle.isEmpty {
                            Text(subtitle).font(F.caps(12)).foregroundStyle(M.ember)
                        }
                    }
                }
                .frame(height: 200)
                HStack(spacing: 10) {
                    CoinIcon(size: 40)
                    Text(fmt(shown)).font(F.display(40)).molten().monospacedDigit()
                        .contentTransition(.numericText(value: Double(shown)))
                }
                Button("COLLECT") { onDone() }
                    .buttonStyle(LavaButton(big: true))
                    .padding(.top, 10)
            }
            .padding(.horizontal, 20)
        }
        .onAppear {
            start = Date()
            Haptics.win()
            Task { @MainActor in
                let steps = 24
                for i in 1...steps {
                    try? await Task.sleep(for: .milliseconds(45))
                    withAnimation(.snappy(duration: 0.1)) { shown = amount * i / steps }
                }
            }
        }
        .transition(.opacity)
    }
}

/// Banner that slams in over the reels ("LAVA RESPINS!").
struct SlamBanner: View {
    let text: String
    var body: some View {
        Text(text)
            .font(F.display(34))
            .molten()
            .padding(.horizontal, 24).padding(.vertical, 14)
            .background(
                Capsule().fill(LinearGradient(colors: [M.crust.opacity(0.95), Color(hex: 0x2A0610).opacity(0.95)], startPoint: .top, endPoint: .bottom))
            )
            .overlay(Capsule().strokeBorder(LinearGradient(colors: [M.goldHi, M.lava], startPoint: .top, endPoint: .bottom), lineWidth: 3))
            .shadow(color: M.lava, radius: 20)
            .transition(.scale(scale: 2.2).combined(with: .opacity))
    }
}

/// Weighted random pick.
func pick<T>(_ items: [(T, Double)]) -> T {
    let total = items.reduce(0) { $0 + $1.1 }
    var r = Double.random(in: 0..<total)
    for (v, w) in items {
        if r < w { return v }
        r -= w
    }
    return items.last!.0
}

/// Shown when the player can't afford the smallest bet.
struct BrokeCard: View {
    @Environment(Store.self) private var store
    var minBet: Int
    @State private var claimed = false
    var body: some View {
        VStack(spacing: 8) {
            Text("Out of coins for this realm").font(F.heavy(14)).foregroundStyle(M.cream)
            Button {
                guard !claimed else { return }
                claimed = true
                store.add(coins: 3_000, from: CGPoint(x: UIScreen.main.bounds.midX, y: UIScreen.main.bounds.midY))
            } label: {
                HStack(spacing: 6) { Text("GET FREE"); CoinIcon(size: 18); Text("3,000") }
            }
            .buttonStyle(LavaButton.jade)
        }
        .slab(radius: 18, rim: M.emerald, padding: 12)
    }
}
