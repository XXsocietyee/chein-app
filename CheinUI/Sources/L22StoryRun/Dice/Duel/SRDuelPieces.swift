#if canImport(UIKit)
import SwiftUI

extension Color {
    init(duel hex: String) { self = SRGroundRGB(hex: hex).color }
}

extension Animation {
    /// 网页没写快慢时用的那条：cubic-bezier(.25, .1, .25, 1)。
    static func duelEase(_ seconds: Double) -> Animation { .timingCurve(0.25, 0.1, 0.25, 1, duration: seconds) }
}

extension View {
    /// 网页写明一行有多高，系统照字体自己的行高排；差的那点上下各摊一半，字就落在同一个地方。
    func duelLine(_ size: CGFloat, _ ratio: Double = 1) -> some View {
        padding(.vertical, CGFloat(SRDuelType.slack(size: Double(size), ratio: ratio, natural: SRDuelFont.height(size))))
    }
}
enum SRDuelFont {
    static func height(_ size: CGFloat) -> Double { let f = UIFont.systemFont(ofSize: size); return Double(f.ascender - f.descender + f.leading) }
    /// 大字里的汉字指明用苹方中粗：系统自己挑的粗体更粗、每个字还窄一点，和网页对不上。
    static func heavy(_ size: CGFloat, _ letter: Character) -> Font {
        letter.unicodeScalars.allSatisfy { $0.value >= 0x2e80 } ? .custom("PingFangSC-Semibold", fixedSize: size) : .system(size: size, weight: .bold)
    }
    /// 几行字时，行和行之间补多少。
    static func spacing(_ size: CGFloat, _ ratio: Double) -> CGFloat { CGFloat(max(0, Double(size) * ratio - height(size))) }
}

// MARK: 三个图标，照网页的路径，24 格见方

struct SRDuelHeart: Shape {
    func path(in rect: CGRect) -> Path {
        SRDuelIcon.fit(rect) { p in
            p.move(to: CGPoint(x: 12, y: 20.5))
            p.addCurve(to: CGPoint(x: 4.5, y: 10.3), control1: CGPoint(x: 12, y: 20.5), control2: CGPoint(x: 4.5, y: 15.9))
            p.addArc(center: CGPoint(x: 8.7967, y: 10.4686), radius: 4.3, startAngle: .degrees(182.25), endAngle: .degrees(318.16), clockwise: false)
            p.addArc(center: CGPoint(x: 15.2033, y: 10.4686), radius: 4.3, startAngle: .degrees(221.84), endAngle: .degrees(357.75), clockwise: false)
            p.addCurve(to: CGPoint(x: 12, y: 20.5), control1: CGPoint(x: 19.5, y: 15.9), control2: CGPoint(x: 12, y: 20.5))
            p.closeSubpath()
        }
    }
}
struct SRDuelBolt: Shape {
    func path(in rect: CGRect) -> Path {
        SRDuelIcon.fit(rect) { p in
            SRDuelIcon.polygon(&p, [(13.5, 2.5), (5, 13.5), (10.5, 13.5), (9.5, 21.5), (19, 10), (13, 10)])
        }
    }
}
struct SRDuelStar: Shape {
    func path(in rect: CGRect) -> Path {
        SRDuelIcon.fit(rect) { p in
            SRDuelIcon.polygon(&p, [(12, 3), (14.4, 8.6), (20.5, 9.2), (15.9, 13.2), (17.3, 19.2), (12, 16), (6.7, 19.2), (8.1, 13.2), (3.5, 9.2), (9.6, 8.6)])
        }
    }
}
enum SRDuelIcon {
    static func polygon(_ path: inout Path, _ points: [(Double, Double)]) {
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
    }
    static func fit(_ rect: CGRect, _ draw: (inout Path) -> Void) -> Path {
        var p = Path()
        draw(&p)
        let k = min(rect.width, rect.height) / 24
        return p.applying(CGAffineTransform(translationX: rect.midX - 12 * k, y: rect.midY - 12 * k).scaledBy(x: k, y: k))
    }
}
struct SRDuelStatIcon: View {
    let stat: DGStat
    var body: some View {
        switch stat {
        case .hp: SRDuelHeart().fill(Color(duel: SRDuelInk.hp))
        case .stamina: SRDuelBolt().fill(Color(duel: "#e8a800"))
        case .luck: SRDuelStar().fill(Color(duel: "#2fb255"))
        }
    }
}

// MARK: 加成那一排

struct SRDuelRow: View {
    @ObservedObject var flights: SRDuelFlightModel
    @ObservedObject var director: SRDuelDirector
    let picture: (String) -> Image?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let count = director.bonuses.count, gap = SRDuelType.rowGap(count)
        let natural = director.bonuses.map { SRDuelType.rowPiece($0.kind, count: count, hasSlip: !director.input.clue.isEmpty) }
        let slots = SRDuelLayout.rowWidths(natural, gap: gap, available: director.camera.width - 48)
        HStack(spacing: CGFloat(gap)) {
            ForEach(Array(director.bonuses.enumerated()), id: \.offset) { i, bonus in
                piece(bonus, natural: natural[i], slot: slots[i])
                    .modifier(SRDuelFlying(pose: flights.pieces.indices.contains(i) ? flights.pieces[i] : .init()))
                    // 量的是它原来的格子，飞起来也不变。
                    .background {
                        Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SRDuelSpace.name)) } action: { director.pieceFrames[i] = $0 }
                    }
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, maxHeight: 44)
        .opacity(director.row == .shown ? 1 : director.row == .hushed ? 0.32 : 0)
        .offset(y: director.row == .shown ? 0 : director.row == .hushed ? 5 : 14)
        .animation(reduceMotion ? nil : .duelEase(0.22), value: director.row)
        .allowsHitTesting(false)
        .accessibilityHidden(true)   // 骰子那一格会念
    }

    private func piece(_ bonus: DGBonus, natural: Double, slot: Double) -> some View {
        Group {
            switch bonus.kind {
            case .hp: SRDuelHeart().fill(Color(duel: SRDuelInk.hp)).frame(width: 28, height: 28)
            case .clue where !director.input.clue.isEmpty: slip
            default: art(bonus, edge: CGFloat(natural))
            }
        }
        // 格子收窄了，图不缩，从格子左边起往右压过去，和网页一样。
        .frame(width: CGFloat(slot), height: 44, alignment: slot < natural ? .leading : .center)
        .overlay(alignment: .bottomTrailing) {
            if bonus.value > 1 {
                Text("+\(bonus.value)").font(.system(size: 13, weight: .heavy)).foregroundStyle(Color(duel: director.ink.ink)).fixedSize().duelLine(13).offset(x: 5, y: 1)
            }
        }
    }

    @ViewBuilder private func art(_ bonus: DGBonus, edge: CGFloat) -> some View {
        if let image = bonus.art.flatMap(picture) {
            image.resizable().scaledToFit().frame(width: edge, height: edge)
        } else {
            // 图没到：一枚印记，还是数得清有几件。
            SRDuelStar().fill(Color(duel: director.ink.accent)).frame(width: 28, height: 28)
        }
    }

    /// 开局赢来的那张纸条，缩成一小张带在身边。
    private var slip: some View {
        // 网页是一张 290 宽、字号 34 的纸缩到 0.159 倍。
        SRDuelAtMost(height: .infinity) {
            Text(director.input.clue).font(.system(size: 5.4, weight: .semibold)).multilineTextAlignment(.center)
                .lineSpacing(SRDuelFont.spacing(5.4, SRDuelType.slip)).duelLine(5.4, SRDuelType.slip)
                .foregroundStyle(Color(duel: SRDuelInk.paperInk))
        }
            .padding(.horizontal, 2.86).padding(.top, 4.45)
            .frame(width: 46, height: 30, alignment: .top)
            .background { Color(duel: SRDuelInk.paper) }
            .clipped()
            .compositingGroup()
            .shadow(color: .black.opacity(0.27), radius: 3, y: 2)
            .rotationEffect(.degrees(-4))
    }
}

private struct SRDuelFlying: ViewModifier {
    let pose: SRDuelFlightModel.Pose
    func body(content: Content) -> some View {
        content
            .scaleEffect(pose.scale)
            .rotationEffect(.degrees(pose.degrees))
            .offset(x: pose.x, y: pose.y)
            .opacity(pose.isUsed ? 0 : pose.opacity)
    }
}

// MARK: 正在飞的

/// 尾巴、尘、星、光点、宠物手里晃的小纸，一张画布画完。
struct SRDuelFlightLayer: View {
    @ObservedObject var flights: SRDuelFlightModel
    let ink: SRDuelInk

    var body: some View {
        Canvas { c, _ in
            let word = Color(duel: ink.ink), accent = Color(duel: ink.accent)
            for d in flights.dust { Self.puff(c, d, flights.now, word) }
            for t in flights.trails { Self.tail(c, t, flights.now, ink.look, word, accent) }
            if let card = flights.card {
                var g = c
                g.translateBy(x: card.x, y: card.y)
                g.rotate(by: .radians(-card.radians))
                g.scaleBy(x: card.scale, y: card.scale)
                let w = card.width, h = w * 3.2 / 4.6
                g.fill(Path(CGRect(x: -w / 2, y: -h / 2, width: w, height: h)), with: .color(Color(duel: SRDuelInk.paper)))
                g.fill(Path(CGRect(x: -w * 0.008, y: -h / 2, width: max(1, w * 0.016), height: h)), with: .color(Color(duel: "#cbbd9b")))
            }
            for one in flights.loose {
                var g = c
                g.translateBy(x: one.x, y: one.y)
                g.rotate(by: .degrees(one.degrees))
                g.scaleBy(x: one.scale, y: one.scale)
                let r = one.size / 2, box = CGRect(x: -r, y: -r, width: one.size, height: one.size)
                switch one.kind {
                case .star: g.fill(SRDuelStar().path(in: box), with: .color(Color(duel: SRDuelInk.luck)))
                case .spark:
                    let glow = Color(duel: "#ffe9a8")
                    g.fill(Path(ellipseIn: box.insetBy(dx: -13, dy: -13)), with: .radialGradient(Gradient(colors: [glow.opacity(0.8), glow.opacity(0)]), center: .zero, startRadius: r * 0.8, endRadius: r + 13))
                    g.fill(Path(ellipseIn: box), with: .color(Color(duel: SRDuelInk.spark)))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func tail(_ c: GraphicsContext, _ t: SRDuelFlightModel.Trail, _ now: Double, _ look: DGLook, _ ink: Color, _ accent: Color) {
        let u = SRDuelLayout.clamp((now - t.born) / SRDuelFlightModel.trailLife, 0, 1), e = SRDuelLead.curve(u, 0, 0, 0.58, 1), k = 1 - 0.8 * e
        var g = c
        g.opacity = 0.6 * (1 - e)
        g.translateBy(x: t.x, y: t.y)
        g.scaleBy(x: k, y: k)
        switch look {
        case .stardust: g.fill(Path(ellipseIn: CGRect(x: -3.5, y: -3.5, width: 7, height: 7)), with: .color(ink))
        case .paper:
            g.rotate(by: .degrees(30 * (1 - e)))
            g.fill(Path(roundedRect: CGRect(x: -3.5, y: -3.5, width: 7, height: 7), cornerRadius: 1), with: .color(accent))
        case .survival: g.fill(Path(CGRect(x: -1, y: -6, width: 2, height: 12)), with: .color(ink))
        case .cyber: g.fill(Path(CGRect(x: -4.5, y: -1.5, width: 9, height: 3)), with: .color(accent))
        }
    }

    private static func puff(_ c: GraphicsContext, _ d: SRDuelFlightModel.Dust, _ now: Double, _ ink: Color) {
        var random = DGRandom(seed: d.seed)
        let t = max(0, now - d.born), fade = max(0, 1 - t / SRDuelFlightModel.dustLife)
        for _ in 0..<d.count {
            let side = Double.random(in: -0.5...0.5, using: &random), rise = Double.random(in: 1.5...3.9, using: &random), start = Double.random(in: -0.75...0.75, using: &random)
            let x = d.x + (start + side * 5 * t) * d.unit, y = d.y - rise * t * d.unit, r = (0.45 + t * 1.3) * d.unit
            c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                   with: .radialGradient(Gradient(colors: [ink.opacity(0.32 * fade), ink.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r))
        }
    }
}

/// 故事里那颗平面小骰子，飞进来、掷完再飞回去。
struct SRDuelChipLayer: View {
    @ObservedObject var flights: SRDuelFlightModel
    let skin: SRDieSkin

    var body: some View {
        ZStack {
            if let one = flights.chip {
                SRDieMarkView(skin: skin, state: one.state, size: 140)
                    .rotationEffect(.degrees(one.degrees))
                    .scaleEffect(one.scale)
                    .position(x: one.x, y: one.y)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// 骰子头上往上飘的箭头：拎起来，扔出去。
struct SRDuelArrow: View {
    let die: SRDuelDie, isPaper: Bool, camera: DGCamera
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { time in
            let u = reduceMotion ? 0.5 : (time.date.timeIntervalSinceReferenceDate * 0.9).truncatingRemainder(dividingBy: 1)
            Canvas { c, _ in
                let p = die.onScreen
                guard p.radius > 0 else { return }
                let at = SRDuelLayout.arrow(u, die: p, camera: camera), k = at.size / 128
                var g = c
                g.opacity = 0.95 * sin(u * .pi)
                g.translateBy(x: at.x - 64 * k, y: at.y - 64 * k)
                g.scaleBy(x: k, y: k)
                // 先叠好再一起变淡；分开淡的话，底下那道白会从橙色里透出来。
                g.drawLayer { g in
                var path = Path()
                path.move(to: CGPoint(x: 64, y: 108)); path.addLine(to: CGPoint(x: 64, y: 24))
                path.move(to: CGPoint(x: 34, y: 54)); path.addLine(to: CGPoint(x: 64, y: 24)); path.addLine(to: CGPoint(x: 94, y: 54))
                g.stroke(path, with: .color(.white.opacity(0.95)), style: StrokeStyle(lineWidth: 17, lineCap: .round, lineJoin: .round))
                g.stroke(path, with: .color(Color(duel: isPaper ? "#ae3826" : "#e8590c")), style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
                }
            }
        }
    }
}
#endif
