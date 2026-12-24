import SRCore
import SwiftUI

// 宠物说话的气泡只在这里画，四套外观各一种料；数在 Logic/SRPetBubbleTone。各处自己只管多大、放哪、哪个角是尖的。
// 料是代码画的，框的大小不变就不重画：跟着宠物走时只挪位置。

private struct SRPetBubbleKey: EnvironmentKey { static let defaultValue = SRPetBubbleTone.plain }
extension EnvironmentValues {
    /// 宠物的气泡是什么料。没人说就是原来的白底黑字：没开掷骰的主题答题里也有同一只宠物，那里不能变。
    var srPetBubble: SRPetBubbleTone {
        get { self[SRPetBubbleKey.self] }
        set { self[SRPetBubbleKey.self] = newValue }
    }
}
public extension View {
    /// 开了掷骰的一局，最外面叫一次：里面宠物说的话都换成这套外观的料。没开掷骰的不要叫。
    func petBubbles(_ look: Look) -> some View { environment(\.srPetBubble, DGLook(rawValue: look.rawValue).map(SRPetBubbleTone.of) ?? .plain) }
}

extension SRPetBubbleTone {
    /// 一句话，数字换成主色加粗。没开掷骰就是原来那句。
    func text(_ words: String) -> Text {
        guard !isPlain else { return Text(verbatim: words) }
        return Self.cut(words).reduce(Text(verbatim: "")) { all, piece in
            let one = Text(verbatim: piece.text)
            return all + (piece.isNumber ? one.fontWeight(.heavy).monospacedDigit().foregroundColor(number.color) : one)
        }
    }
}
private extension SRPetBubbleTone.Wash { var paint: Color { color.color.opacity(alpha) } }
private extension SRPetBubbleCorners {
    var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: CGFloat(topLeft), bottomLeadingRadius: CGFloat(bottomLeft), bottomTrailingRadius: CGFloat(bottomRight), topTrailingRadius: CGFloat(topRight), style: .circular)
    }
}

/// 气泡后面那块料，垫在字底下，跟着字的框一样大。
struct SRPetBubblePlate: View {
    /// 白底那时候的影子，各处本来不一样；nil 是没有。
    struct Shade { var alpha: Double, radius: Double, y: Double }
    let tone: SRPetBubbleTone, corners: SRPetBubbleCorners
    /// 尖角离正中多远；nil 是没有朝下的尖角。drop：它露在框外面多高。
    var tail: Double?, drop = 7.9
    var isActive = false, isFlat = false, shade: Shade?

    var body: some View {
        if tone.isPlain {
            corners.shape.fill(tone.low.color)
                .overlay(alignment: .bottom) {
                    if let tail { RoundedRectangle(cornerRadius: 3).fill(tone.low.color).frame(width: 14, height: 14).rotationEffect(.degrees(45)).offset(x: tail, y: drop - 2.9) }
                }
                .compositingGroup().shadow(color: .black.opacity(shade?.alpha ?? 0), radius: shade?.radius ?? 0, y: shade?.y ?? 0)
        } else {
            SRPetBubbleSheet(tone: tone, corners: corners, isActive: isActive, isFlat: isFlat).equatable()
                .overlay(alignment: .bottom) { if let tail { SRPetBubbleTip(tone: tone, drop: drop, isActive: isActive).equatable().offset(x: tail, y: drop) } }
        }
    }
}

/// 整块料。相等就不重画。
private struct SRPetBubbleSheet: View, Equatable {
    let tone: SRPetBubbleTone, corners: SRPetBubbleCorners, isActive: Bool, isFlat: Bool
    /// 外面那几圈最多伸出去 3，再留 1。
    private static let bleed: CGFloat = 4

    var body: some View {
        let casts = tone.casts(isActive: isActive, isFlat: isFlat)
        ZStack {
            // 影子从里面一块实的上投下来，缩 1.5，纸的毛边豁口里不露出来
            ForEach(casts.indices, id: \.self) { i in
                corners.shape.inset(by: 1.5).fill(tone.low.color).shadow(color: casts[i].wash.paint, radius: casts[i].blur / 2, y: casts[i].y)
            }
            Canvas { c, size in draw(c, CGRect(origin: .zero, size: size).insetBy(dx: Self.bleed, dy: Self.bleed)) }.padding(-Self.bleed)
        }
    }

    private func outline(_ box: CGRect, _ inset: Double) -> Path {
        corners.fitting(width: Double(box.width), height: Double(box.height)).map { max(0, $0 - inset) }.shape.path(in: box.insetBy(dx: CGFloat(inset), dy: CGFloat(inset)))
    }
    private func rough(_ box: CGRect, inset: Double, seed: UInt64, wobble: Double, step: Double) -> [CGPoint] {
        SRPetBubbleEdge.ring(width: Double(box.width), height: Double(box.height), corners: corners, inset: inset, seed: seed, wobble: wobble, step: step)
            .map { CGPoint(x: box.minX + CGFloat($0.x), y: box.minY + CGFloat($0.y)) }
    }
    private func closed(_ points: [CGPoint]) -> Path { var p = Path(); p.addLines(points); p.closeSubpath(); return p }
    private func stroke(_ ring: SRPetBubbleTone.Ring, _ box: CGRect, _ c: GraphicsContext) {
        c.stroke(outline(box, (ring.from + ring.to) / 2), with: .color(ring.wash.paint), lineWidth: CGFloat(ring.to - ring.from))
    }

    private func draw(_ c: GraphicsContext, _ box: CGRect) {
        guard box.width > 4, box.height > 4 else { return }
        let rings = tone.rings(isActive: isActive, isFlat: isFlat), isCut = tone.look == .paper || tone.look == .survival
        for ring in rings where ring.to <= 0 { stroke(ring, box, c) }
        // 最后 13 点是纯色，尖角接上去看不出缝；纸和铁皮照小图，八成的地方就到底
        let solid = isCut ? 0.8 : Double(max(0, 1 - 13 / box.height))
        let fill = GraphicsContext.Shading.linearGradient(Gradient(stops: [.init(color: tone.top.color, location: 0), .init(color: tone.low.color, location: CGFloat(solid))]),
                                                          startPoint: CGPoint(x: box.midX, y: box.minY), endPoint: CGPoint(x: box.midX, y: box.maxY))
        switch tone.look {
        case .paper?:
            c.fill(closed(rough(box, inset: 0, seed: 11, wobble: 1.15, step: 4)), with: .color(tone.rim.paint))
            c.fill(closed(rough(box, inset: 1.7, seed: 12, wobble: 0.8, step: 4)), with: fill)
            lines(SRPetBubbleEdge.fibres(width: Double(box.width), height: Double(box.height)), box, c)
        case .survival?:
            c.fill(closed(rough(box, inset: 0.4, seed: 12, wobble: 0.2, step: 8)), with: fill)
            lines(SRPetBubbleEdge.scratches(width: Double(box.width), height: Double(box.height)), box, c)
            rust(box, c)
            let edge = rough(box, inset: 1.3, seed: 11, wobble: 0.22, step: 5)
            c.stroke(closed(edge), with: .color(tone.rim.paint), style: StrokeStyle(lineWidth: 2.1, lineJoin: .round))
            if let bare = tone.bare {
                var chips = Path()
                for one in SRPetBubbleEdge.chips(edge.count, seed: 11) { chips.addLines(Array(edge[one])) }
                c.stroke(chips, with: .color(bare.color), lineWidth: 2.3)
            }
        default:
            let whole = outline(box, 0)
            c.fill(whole, with: fill)
            if let shine = tone.shine(isActive: isActive) {
                c.fill(whole, with: .linearGradient(Gradient(colors: [shine.wash.paint, shine.wash.color.color.opacity(0)]), startPoint: CGPoint(x: box.midX, y: box.minY), endPoint: CGPoint(x: box.midX, y: box.minY + CGFloat(shine.reach))))
            }
            if tone.look == .stardust, !isActive, !isFlat { // 顶上一道反光，1.5 高，顺着圆角收掉
                var inside = c, gap = Path(box.insetBy(dx: -2, dy: -2))
                inside.clip(to: whole)
                gap.addPath(whole.offsetBy(dx: 0, dy: 1.5))
                inside.fill(gap, with: .color(.white.opacity(0.22)), style: FillStyle(eoFill: true))
            }
        }
        for ring in rings where ring.to > 0 { stroke(ring, box, c) }
    }
    private func lines(_ all: [SRPetBubbleEdge.Scratch], _ box: CGRect, _ c: GraphicsContext) {
        guard let fleck = tone.fleck else { return }
        var p = Path()
        for one in all { p.move(to: CGPoint(x: box.minX + CGFloat(one.from.x), y: box.minY + CGFloat(one.from.y))); p.addLine(to: CGPoint(x: box.minX + CGFloat(one.to.x), y: box.minY + CGFloat(one.to.y))) }
        c.stroke(p, with: .color(fleck.paint), lineWidth: 0.7)
    }
    /// 左下、右上、顶边中间各一块锈，照网页那三块的走线。
    private func rust(_ box: CGRect, _ c: GraphicsContext) {
        guard let rust = tone.rust else { return }
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        var low = Path(), high = Path(), middle = Path()
        low.move(to: at(1, -20)); low.addQuadCurve(to: at(11, -19), control: at(8, -26)); low.addQuadCurve(to: at(20, -16), control: at(14, -12)); low.addQuadCurve(to: at(42, -10), control: at(34, -15))
        low.addLine(to: at(41, -4)); low.addLine(to: at(18, -4)); low.addQuadCurve(to: at(1, -20), control: at(3, 0)); low.closeSubpath()
        high.move(to: at(-20, 1)); high.addQuadCurve(to: at(-1, 18), control: at(-3, 1)); high.addQuadCurve(to: at(-9, 16), control: at(-7, 23)); high.addQuadCurve(to: at(-18, 12), control: at(-11, 9)); high.addQuadCurve(to: at(-42, 1), control: at(-29, 9)); high.closeSubpath()
        middle.move(to: at(0, 1)); middle.addLine(to: at(34, 1)); middle.addQuadCurve(to: at(21, 5), control: at(29, 6)); middle.addQuadCurve(to: at(0, 1), control: at(13, 4)); middle.closeSubpath()
        var inside = c
        inside.clip(to: outline(box, 1))
        inside.fill(low.offsetBy(dx: box.minX, dy: box.maxY), with: .color(rust.paint))
        inside.fill(high.offsetBy(dx: box.maxX, dy: box.minY), with: .color(rust.paint))
        if box.width > 150 { inside.fill(middle.offsetBy(dx: box.minX + box.width * 0.43, dy: box.minY), with: .color(rust.paint)) }
    }
}

/// 朝下的尖角：和底同色，盖住框的边线。画布的下沿就是尖头，框的下沿在 14 那一行。
private struct SRPetBubbleTip: View, Equatable {
    let tone: SRPetBubbleTone, drop: Double, isActive: Bool
    var body: some View { Canvas { c, _ in tone.look == .paper || tone.look == .survival ? cut(c) : bent(c) }.frame(width: 24, height: CGFloat(14 + drop)) }

    /// 玻璃和灯箱：14 见方转 45°，只画朝下那一半。
    private func bent(_ base: GraphicsContext) {
        func turned(_ from: GraphicsContext) -> GraphicsContext { var c = from; c.translateBy(x: 12, y: CGFloat(14 + drop - 9.9)); c.rotate(by: .degrees(45)); return c }
        let c = turned(base)
        let box = CGRect(x: -7, y: -7, width: 14, height: 14), from: CGFloat = tone.look == .cyber ? 0.37 : 0.44
        func path(_ inset: CGFloat) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: 7 - inset, y: -7)); p.addLine(to: CGPoint(x: 7 - inset, y: 4))
            p.addQuadCurve(to: CGPoint(x: 4, y: 7 - inset), control: CGPoint(x: 7 - inset, y: 7 - inset)); p.addLine(to: CGPoint(x: -7, y: 7 - inset))
            return p
        }
        var face = path(0)
        face.addLine(to: CGPoint(x: -7, y: -7)); face.closeSubpath()
        c.fill(face, with: .linearGradient(Gradient(stops: [.init(color: tone.low.color.opacity(0), location: from), .init(color: tone.low.color, location: from)]), startPoint: box.origin, endPoint: CGPoint(x: box.maxX, y: box.maxY)))
        // 边从框的边线那里接出来，不往框里伸
        for ring in tone.rings(isActive: isActive) where ring.to > 0 {
            var below = base
            below.clip(to: Path(CGRect(x: 0, y: CGFloat(14 - ring.to), width: 24, height: CGFloat(drop + ring.to))))
            turned(below).stroke(path(CGFloat(ring.from + ring.to) / 2), with: .color(ring.wash.paint), lineWidth: CGFloat(ring.to - ring.from))
        }
    }
    /// 纸和铁皮：照网页 22 × 14 的那张小图，露出来的高按 drop 收。
    private func cut(_ base: GraphicsContext) {
        var c = base
        c.translateBy(x: 1, y: 10); c.scaleBy(x: 1, y: CGFloat((4 + drop) / 14))
        func path(_ all: [(Double, Double)], isClosed: Bool = true) -> Path { var p = Path(); p.addLines(all.map { CGPoint(x: $0.0, y: $0.1) }); if isClosed { p.closeSubpath() }; return p }
        if tone.look == .paper {
            c.fill(path([(1, 3.8), (4, 5.3), (5.3, 7.6), (7.5, 8.8), (8.8, 11.3), (11.2, 13.6), (13, 11.5), (14.6, 9.2), (17, 7.4), (18.3, 5), (21, 3.8)]), with: .color(tone.rim.paint))
            c.fill(path([(1, 0), (1, 3.2), (5.2, 4.7), (6.6, 6.7), (8.7, 8), (9.9, 10.3), (11.1, 11.5), (12.2, 10.3), (13.5, 8.2), (15.8, 6.5), (17, 4.5), (21, 3.2), (21, 0)]), with: .color(tone.low.color))
        } else {
            c.fill(path([(1, 0), (1, 3), (3.5, 4), (11, 11.6), (18.5, 4), (21, 3), (21, 0)]), with: .color(tone.low.color))
            c.stroke(path([(1.3, 2.7), (11, 12.3), (20.7, 2.7)], isClosed: false), with: .color(tone.rim.paint), style: StrokeStyle(lineWidth: 2.1, lineJoin: .round))
            if let bare = tone.bare { c.stroke(path([(14.6, 8.7), (16.8, 6.6)], isClosed: false), with: .color(bare.color), lineWidth: 2.3) }
        }
    }
}

extension View {
    /// 能点的：右边那条空里一个小箭头，框不变大。pad 是字到框边。白底那时候没有，用的是下划线。
    func petBubbleArrow(_ tone: SRPetBubbleTone, isOn: Bool, pad: Double) -> some View {
        overlay(alignment: .trailing) {
            if isOn, !tone.isPlain {
                SRPetBubbleChevron().stroke(tone.number.color, lineWidth: 2).frame(width: 3.5, height: 7).padding(.trailing, CGFloat(max(1, min(9, pad / 2) - 1.75))).accessibilityHidden(true)
            }
        }
    }
    /// 玩家说的、等着玩家说的：另一种颜色，一圈细边画在里面。没开掷骰的用 plain 那两个颜色。
    @ViewBuilder func petBubbleMine<S: InsettableShape>(_ tone: SRPetBubbleTone, in shape: S, line: Double = 1.5, plain: SRGroundRGB) -> some View {
        if tone.isPlain { background(plain.color, in: shape) } else {
            background { shape.fill(tone.mineBack.color).overlay { shape.strokeBorder(tone.mineRim.color, lineWidth: CGFloat(line)) } }
        }
    }
}
private struct SRPetBubbleChevron: Shape {
    func path(in r: CGRect) -> Path { var p = Path(); p.addLines([CGPoint(x: r.minX, y: r.minY), CGPoint(x: r.maxX, y: r.midY), CGPoint(x: r.minX, y: r.maxY)]); return p }
}

/// 它旁边那颗收起来的小圆钮，和气泡同一块料。
struct SRPetBubbleKnob: View {
    let tone: SRPetBubbleTone
    var body: some View {
        if tone.isPlain { Circle().fill(tone.low.color.opacity(0.92)).shadow(color: .black.opacity(0.2), radius: 4, y: 2) } else {
            Circle().fill(LinearGradient(colors: [tone.top.color, tone.low.color], startPoint: .top, endPoint: .bottom))
                .overlay { Circle().strokeBorder(tone.rim.paint, lineWidth: 1) }
                .shadow(color: .black.opacity(0.34), radius: 4, y: 2)
        }
    }
}
