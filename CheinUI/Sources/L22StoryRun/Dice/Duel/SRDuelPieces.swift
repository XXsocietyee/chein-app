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
struct SRDuelStatShape: Shape {
    let stat: DGStat
    func path(in rect: CGRect) -> Path {
        switch stat { case .hp: SRDuelHeart().path(in: rect); case .stamina: SRDuelBolt().path(in: rect); case .luck: SRDuelStar().path(in: rect) }
    }
}

// MARK: 加成那一排

/// 贴着自己那颗骰子的下沿排一行，一样大，底下写着各给几点。
struct SRDuelRow: View {
    @ObservedObject var flights: SRDuelFlightModel
    @ObservedObject var director: SRDuelDirector
    let size: CGSize, picture: (String) -> Image?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pieces = director.pieces, slot = SRDuelRowRule.slot(count: pieces.count, width: Double(size.width))
        // 轮到玩家动手才亮出来，之前先收着。
        let isTucked = director.phase == .enter, isUp = isTucked || director.phase == .waiting
        HStack(spacing: 0) {
            ForEach(pieces.indices, id: \.self) { i in
                piece(pieces[i], slot: slot)
                    .modifier(SRDuelFlying(pose: flights.pieces.indices.contains(i) ? flights.pieces[i] : .init()))
                    // 量的是它原来的格子，飞起来也不变。
                    .background {
                        Color.clear.onGeometryChange(for: CGRect.self) { $0.frame(in: .named(SRDuelSpace.name)) } action: { director.pieceFrames[i] = $0 }
                    }
            }
        }
        .frame(width: size.width, height: CGFloat(SRDuelRowRule.height))
        .scaleEffect(isTucked ? 0.94 : 1)
        .opacity(isTucked ? 0 : director.row == .shown ? 1 : director.row == .hushed ? 0.3 : 0)
        .offset(y: isTucked ? -10 : director.row == .gone ? 14 : 0)
        .animation(reduceMotion ? nil : .duelEase(0.22), value: director.row)
        .animation(reduceMotion ? nil : .duelEase(0.22), value: isTucked)
        // 等你掷的时候在引导上面，掷出去就回到骰子下面。
        .offset(y: CGFloat(isUp ? SRDuelRowRule.perch(height: Double(size.height), bottom: director.bottomInset) : SRDuelRowRule.seat(width: Double(size.width), height: Double(size.height))))
        .animation(reduceMotion ? nil : .duelEase(0.22), value: isUp)
        .allowsHitTesting(false)
        .accessibilityHidden(true)   // 骰子那一格会念
    }

    private func piece(_ piece: SRDuelPiece, slot: Double) -> some View {
        VStack(spacing: CGFloat(SRDuelRowRule.gap)) {
            icon(piece)
                .frame(width: CGFloat(SRDuelRowRule.box), height: CGFloat(SRDuelRowRule.box))
                // 同一块小底，暗图也看得见。
                .background(RoundedRectangle(cornerRadius: 14, style: .circular).fill(Color(duel: director.ink.ink).opacity(0.13)))
            Text("+\(piece.value)").font(.system(size: 17, weight: .heavy)).monospacedDigit()
                .foregroundStyle(Color(duel: director.ink.ink)).fixedSize().duelLine(17)
        }
        .fixedSize()
        .scaleEffect(CGFloat(SRDuelRowRule.shrink(slot: slot)))
        .frame(width: CGFloat(slot), height: CGFloat(SRDuelRowRule.height))
    }

    @ViewBuilder private func icon(_ piece: SRDuelPiece) -> some View {
        switch piece.kind {
        case .hp: SRDuelHeart().fill(Color(duel: SRDuelInk.hp)).frame(width: 32, height: 32)
        case .clue where !director.input.clue.isEmpty: slip
        default:
            if let image = piece.art.flatMap(picture) {
                image.resizable().scaledToFit().frame(width: 34, height: 34)
            } else {
                // 图没到：一枚印记，还是数得清有几件。
                SRDuelStar().fill(Color(duel: director.ink.accent)).frame(width: 32, height: 32)
            }
        }
    }

    /// 开局赢来的那张纸条，缩成一小张带在身边。
    private var slip: some View {
        // 网页是一张 290 宽、字号 34 的纸缩到 0.138 倍。
        SRDuelAtMost(height: .infinity) {
            Text(SRWrap.fold(director.input.clue, per: 7.4)).font(.system(size: 4.69, weight: .semibold)).multilineTextAlignment(.center)
                .lineSpacing(SRDuelFont.spacing(4.69, SRDuelType.slip)).duelLine(4.69, SRDuelType.slip)
                .foregroundStyle(Color(duel: SRDuelInk.paperInk))
        }
            .padding(.horizontal, 2.48).padding(.top, 3.86)
            .frame(width: 40, height: 26, alignment: .top)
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

// MARK: 引导

/// 轮到你掷：一个小手机和「摇一摇手机」，或者「往上划，掷出去」。开局那两行大字退了以后就在它们那儿出。
struct SRDuelGuideView: View {
    @ObservedObject var guide: SRDuelGuideModel
    let ink: SRDuelInk, size: CGSize, bottom: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let now = guide.shown, type = CGFloat(SRDuelGuidePlace.size(width: Double(size.width)))
        HStack(spacing: 12) {
            if now.hasPhone { SRDuelPhone(ink: ink, lean: now.lean, isStill: reduceMotion).padding(.leading, -8) }
            HStack(spacing: 0) {
                ForEach(Array(now.text.enumerated()), id: \.offset) { Text(String($0.element)).font(SRDuelFont.heavy(type, $0.element)) }
            }
            .fixedSize().frame(height: CGFloat(SRDuelGuidePlace.line)).foregroundStyle(Color(duel: ink.ink)).id(now.text)   // 换一句就整排换掉，字数不一样
        }
        .frame(width: max(0, size.width - 48), height: CGFloat(SRDuelGuidePlace.half * 2))
        .duelLowShade(ink)
        .position(x: size.width / 2, y: CGFloat(SRDuelGuidePlace.middle(height: Double(size.height), bottom: bottom)))
        .offset(y: now.isOn || reduceMotion ? 0 : 10)
        .opacity(now.isOn ? 1 : 0)
        // 出来 0.36 秒，手一按 0.16 秒就没。
        .animation(reduceMotion ? nil : now.isOn ? .timingCurve(0.2, 0.8, 0.3, 1, duration: 0.36) : .duelEase(0.16), value: now.isOn)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(now.text)
        .accessibilityHidden(!now.isOn)
    }
}

/// 小手机，四套材料各一种：星尘是透亮的壳里几粒星，纸本是剪出来的一片、屏是挖空的，末世是带天线的旧机子，城市是一圈亮线。
/// 两边各一道弧，晃的时候才亮。尺寸照小程序 index.wxss 的 .dz__ph，单位点。
private struct SRDuelPhone: View {
    let ink: SRDuelInk, lean: Double, isStill: Bool

    var body: some View {
        let word = Color(duel: ink.ink)
        ZStack {
            SRDuelArcs().stroke(word, style: StrokeStyle(lineWidth: 2.8, lineCap: .round)).frame(width: 48, height: 48)
                .opacity(isStill || lean != 0 ? 0.8 : 0).animation(isStill ? nil : .duelEase(0.18), value: lean != 0)
            shell(word).rotationEffect(.degrees(isStill ? 14 : lean * SRDuelGuide.tilt), anchor: UnitPoint(x: 0.5, y: 0.9))
        }
        .frame(width: 48, height: 48)
        .accessibilityHidden(true)
    }

    @ViewBuilder private func shell(_ word: Color) -> some View {
        let accent = Color(duel: ink.accent), hole = Color(duel: ink.panel)
        switch ink.look {
        case .stardust:
            RoundedRectangle(cornerRadius: 7).fill(.white.opacity(0.1)).overlay { RoundedRectangle(cornerRadius: 7).strokeBorder(word, lineWidth: 2) }
                .overlay(alignment: .topLeading) {
                    Circle().fill(word).frame(width: 4, height: 4).offset(x: 6, y: 12)
                    Circle().fill(word).frame(width: 2, height: 2).offset(x: 14, y: 21)
                    Capsule().fill(word).frame(width: 6, height: 2).offset(x: 9, y: 5)
                }
                .frame(width: 24, height: 40).shadow(color: .white.opacity(0.28), radius: 6)
        case .paper:
            RoundedRectangle(cornerRadius: 2).fill(word)
                .overlay(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 1).fill(hole).frame(width: 16, height: 25).offset(x: 4, y: 6)
                    Capsule().fill(hole).frame(width: 6, height: 2).offset(x: 9, y: 34)
                }
                .frame(width: 24, height: 40).shadow(color: .black.opacity(0.22), radius: 0, x: 2, y: 3)
        case .survival:
            RoundedRectangle(cornerRadius: 3).strokeBorder(word, lineWidth: 3)
                .overlay(alignment: .topLeading) {
                    Rectangle().fill(word).opacity(0.55).frame(width: 12, height: 9).offset(x: 6, y: 6)
                    Rectangle().fill(word).frame(width: 3, height: 9).offset(x: 15, y: -8)
                }
                .frame(width: 24, height: 34)
        case .cyber:
            RoundedRectangle(cornerRadius: 2).strokeBorder(accent, lineWidth: 1.5)
                .overlay(alignment: .topLeading) {
                    VStack(spacing: 10) { Rectangle().fill(accent).frame(height: 1); Rectangle().fill(accent).frame(height: 1) }.frame(width: 15, height: 12).offset(x: 4.5, y: 8.5)
                    Rectangle().fill(accent).frame(width: 9, height: 1).offset(x: 4.5, y: 29.5)
                }
                .frame(width: 24, height: 40).shadow(color: accent, radius: 4)
        }
    }
}

private struct SRDuelArcs: Shape {
    func path(in rect: CGRect) -> Path {
        let k = min(rect.width, rect.height) / 48
        var p = Path()
        p.move(to: CGPoint(x: 7, y: 16.9)); p.addCurve(to: CGPoint(x: 7, y: 31.1), control1: CGPoint(x: 4.6, y: 21.3), control2: CGPoint(x: 4.6, y: 26.7))
        p.move(to: CGPoint(x: 41, y: 16.9)); p.addCurve(to: CGPoint(x: 41, y: 31.1), control1: CGPoint(x: 43.4, y: 21.3), control2: CGPoint(x: 43.4, y: 26.7))
        return p.applying(CGAffineTransform(scaleX: k, y: k))
    }
}

// MARK: 正在飞的

/// 尾巴、尘、星、光点、宠物手里晃的小纸，一张画布画完；骰子肩上的「+N」叠在最上面。
struct SRDuelFlightLayer: View {
    @ObservedObject var flights: SRDuelFlightModel
    let ink: SRDuelInk

    var body: some View {
        ZStack(alignment: .topLeading) {
            canvas
            if let plus = flights.plus {
                let back = Color(duel: ink.bg)
                Text("+\(plus.value)").font(.system(size: 38, weight: .heavy)).monospacedDigit().kerning(-1.14)
                    .foregroundStyle(Color(duel: ink.ink)).fixedSize()
                    .shadow(color: back, radius: 1.5, y: 1).shadow(color: back, radius: 7)
                    .scaleEffect(CGFloat(plus.scale))
                    .opacity(plus.opacity)
                    .position(x: plus.x, y: plus.y)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var canvas: some View {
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
    let die: SRDuelDie, pet: DGPetHandle, isPaper: Bool, camera: DGCamera, isOn: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 上一次出来或收起是什么时候、那一刻淡到几成。
    @State private var fade = (isOn: false, from: 0.0, at: Date.distantPast)
    /// 收干净了，钟也停。
    @State private var isResting = true

    private func shown(_ now: Date) -> Double {
        if reduceMotion { return isOn ? 1 : 0 }
        let t = max(0, now.timeIntervalSince(fade.at))
        return fade.isOn ? min(1, fade.from + t / SRDuelLayout.arrowIn) : max(0, fade.from - t / SRDuelLayout.arrowOut)
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion || isResting)) { time in
            let shown = shown(time.date), u = reduceMotion ? 0.5 : (time.date.timeIntervalSinceReferenceDate * 0.9).truncatingRemainder(dividingBy: 1)
            Canvas { c, _ in
                let p = die.onScreen
                guard shown > 0, p.radius > 0, let at = SRDuelLayout.arrow(u, die: p, foot: camera.project(pet.spot).y, camera: camera) else { return }
                let k = at.size / 128
                var g = c
                g.opacity = 0.95 * sin(u * .pi) * shown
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
        .onChange(of: isOn, initial: true) { _, on in
            let now = Date()
            fade = (on, shown(now), now)
            if on { isResting = false }
        }
        .task(id: isOn) {
            guard !isOn else { return }
            try? await Task.sleep(for: .seconds(SRDuelLayout.arrowOut + 0.05))
            if !Task.isCancelled { isResting = true }
        }
    }
}
#endif
