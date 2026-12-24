import Foundation

/// 宠物说话的气泡是什么料：四套外观各一种，颜色、边、影子都在这里，别处不写。只算数，画在 SRPetBubbleSkin。
/// 数照网页 docs/delivery/dice-run/bubble-numbers.md 和 proto/run/src/bubble.css，两边同一组。
/// 料是本来的颜色，不跟配色走，浅底深底也是同一块：底是实的，后面多亮都不影响字。
struct SRPetBubbleTone: Equatable, Sendable {
    /// 一层颜色，盖多厚。
    struct Wash: Equatable, Sendable {
        var color: SRGroundRGB, alpha = 1.0
        func over(_ back: SRGroundRGB) -> SRGroundRGB { back.mixed(color, alpha) }
    }
    /// 外面的影子和光。blur 是网页写的那个数，界面里要除以 2。
    struct Cast: Equatable, Sendable { var wash: Wash, blur: Double, y: Double }
    /// 沿着边的一圈，从边往里 from 到 to；负的在外面。
    struct Ring: Equatable, Sendable { var wash: Wash, from: Double, to: Double }
    /// 顶上漫进来的光：最上面多厚，往下多远化完。
    struct Shine: Equatable, Sendable { var wash: Wash, reach: Double }

    /// 哪一套；nil 是没开掷骰的主题，照旧白底黑字。
    var look: DGLook?
    var isPlain: Bool { look == nil }
    /// 底从 top 到 low，尖角和 low 同色。
    var top: SRGroundRGB, low: SRGroundRGB, rim: Wash, ink: SRGroundRGB
    /// 数字、能点的边、箭头。
    var number: SRGroundRGB
    /// 玩家说的、等着玩家说的。
    var mineBack: SRGroundRGB, mineInk: SRGroundRGB, mineRim: SRGroundRGB
    /// 料里的细纹、锈、漆磨掉以后露出来的。
    var fleck: Wash?, rust: Wash?, bare: SRGroundRGB?

    static let plain = SRPetBubbleTone(look: nil, top: .white, low: .white, rim: Wash(color: .white, alpha: 0), ink: .init(hex: "#111111"), number: .init(hex: "#111111"),
                                       mineBack: .init(hex: "#111111"), mineInk: .white, mineRim: .init(hex: "#111111"))

    static func of(_ look: DGLook) -> SRPetBubbleTone {
        func c(_ hex: String) -> SRGroundRGB { SRGroundRGB(hex: hex) }
        switch look {
        case .stardust: // 烟色深玻璃，一道冷光
            return SRPetBubbleTone(look: look, top: c("#353a45"), low: c("#1c2028"), rim: Wash(color: .init(196, 215, 248), alpha: 0.66), ink: c("#f3f6ff"), number: c("#ffd27a"),
                                   mineBack: c("#3b5b9d"), mineInk: c("#ffffff"), mineRim: c("#86a9ee"))
        case .paper: // 撕下来的牛皮纸
            return SRPetBubbleTone(look: look, top: c("#4f3722"), low: c("#412c1a"), rim: Wash(color: c("#d3b183")), ink: c("#fbeed2"), number: c("#f6cb69"),
                                   mineBack: c("#8a2b1c"), mineInk: c("#fff1dc"), mineRim: c("#c9705c"), fleck: Wash(color: c("#5e4327")))
        case .survival: // 旧铁皮，边上的漆磨掉了几处
            return SRPetBubbleTone(look: look, top: c("#3a4042"), low: c("#272c2d"), rim: Wash(color: c("#f2aa70")), ink: c("#fbf1e0"), number: c("#ffad6b"),
                                   mineBack: c("#8f4014"), mineInk: c("#fff3e2"), mineRim: c("#e08a4c"),
                                   fleck: Wash(color: c("#4c5456"), alpha: 0.5), rust: Wash(color: c("#57290f"), alpha: 0.8), bare: c("#3a2114"))
        case .cyber: // 深色灯箱，一圈细灯管
            return SRPetBubbleTone(look: look, top: c("#1b1d2e"), low: c("#11121e"), rim: Wash(color: c("#c4f5ff")), ink: c("#f1f8ff"), number: c("#f3e600"),
                                   mineBack: c("#0b5866"), mineInk: c("#f0fdff"), mineRim: c("#24e0e8"))
        }
    }

    /// 灯管的管身；能点的换成黄灯。
    static func tube(isActive: Bool) -> SRGroundRGB { SRGroundRGB(hex: isActive ? "#c9b800" : "#1fa6c6") }

    /// 边，先画的在底下。isFlat：聊天框里一句挨一句，外面那几圈不要。
    func rings(isActive: Bool, isFlat: Bool = false) -> [Ring] {
        let lit = Wash(color: number)
        switch look {
        case nil: return []
        case .stardust?:
            let edge = isActive ? Ring(wash: lit, from: 0, to: 1.5) : Ring(wash: rim, from: 0, to: 1)
            return isFlat ? [edge] : [Ring(wash: Wash(color: .init(5, 8, 18), alpha: 0.5), from: -1, to: 0), edge]
        case .paper?: return isActive ? [Ring(wash: lit, from: -2.5, to: 0)] : []
        case .survival?:
            let dark = Ring(wash: Wash(color: .init(12, 9, 7), alpha: 0.88), from: -3, to: 0)
            return (isFlat ? [] : [dark]) + (isActive ? [Ring(wash: lit, from: -2.5, to: 0)] : [])
        case .cyber?:
            return [Ring(wash: Wash(color: Self.tube(isActive: isActive)), from: 0, to: 2.5), Ring(wash: isActive ? Wash(color: .init(hex: "#fffbd0")) : rim, from: 0, to: 1)]
        }
    }
    func casts(isActive: Bool, isFlat: Bool = false) -> [Cast] {
        func dark(_ alpha: Double, _ blur: Double, _ y: Double, _ color: SRGroundRGB = .black) -> Cast { Cast(wash: Wash(color: color, alpha: alpha), blur: blur, y: y) }
        switch look {
        case nil: return []
        case .stardust?: return isFlat ? [] : [dark(0.42, 26, 10, .init(3, 6, 16))]
        case .paper?: return isFlat ? [] : [dark(0.36, 18, 8, .init(40, 24, 8))]
        case .survival?: return isFlat ? [] : [dark(0.45, 20, 8)]
        case .cyber?: return [dark(0.5, 22, 8), isActive ? dark(0.45, 14, 0, .init(243, 230, 0)) : dark(0.5, 14, 0, .init(43, 185, 216))]
        }
    }
    /// 网页的内阴影化到最上面那一行只剩这么厚：透明度 × 高斯在那里的值。
    func shine(isActive: Bool) -> Shine? {
        switch look {
        case .stardust?: isActive ? Shine(wash: Wash(color: .white, alpha: 0.18), reach: 18) : Shine(wash: Wash(color: .init(200, 216, 248), alpha: 0.1), reach: 16)
        case .cyber?: isActive ? Shine(wash: Wash(color: .init(243, 230, 0), alpha: 0.215), reach: 18) : Shine(wash: Wash(color: .init(43, 185, 216), alpha: 0.3), reach: 18)
        default: nil
        }
    }

    /// 字底下会出现的每一种颜色，对比照最差的算。
    func surfaces(isActive: Bool) -> [SRGroundRGB] {
        var all = [top, low]
        if let s = shine(isActive: isActive) { all.append(s.wash.over(top)) }
        for wash in [fleck, rust].compactMap({ $0 }) { all += [wash.over(top), wash.over(low)] }
        return all
    }

    // MARK: 一句话里的数字

    struct Piece: Equatable, Sendable { var text: String, isNumber: Bool }
    /// 切成字和数字，拼回去一字不差。小数算一个数，和网页同一条规则。
    static func cut(_ words: String) -> [Piece] {
        func digit(_ c: Character) -> Bool { c >= "0" && c <= "9" }
        let all = Array(words)
        var out: [Piece] = []
        for (i, c) in all.enumerated() {
            let last = out.last?.isNumber == true
            let dot = c == "." && last && i + 1 < all.count && digit(all[i + 1]) && !(out.last?.text.contains(".") ?? false)
            let isNumber = digit(c) || dot
            if out.isEmpty || last != isNumber { out.append(Piece(text: String(c), isNumber: isNumber)) } else { out[out.count - 1].text.append(c) }
        }
        return out
    }
}

/// 四个角各多圆。
struct SRPetBubbleCorners: Equatable, Sendable {
    var topLeft: Double, topRight: Double, bottomRight: Double, bottomLeft: Double
    init(_ all: Double) { topLeft = all; topRight = all; bottomRight = all; bottomLeft = all }
    init(topLeft: Double, topRight: Double, bottomRight: Double, bottomLeft: Double) { self.topLeft = topLeft; self.topRight = topRight; self.bottomRight = bottomRight; self.bottomLeft = bottomLeft }
    func map(_ change: (Double) -> Double) -> SRPetBubbleCorners { .init(topLeft: change(topLeft), topRight: change(topRight), bottomRight: change(bottomRight), bottomLeft: change(bottomLeft)) }
    /// 框太小时不超过一半。
    func fitting(width: Double, height: Double) -> SRPetBubbleCorners { let most = max(0, min(width, height) / 2); return map { min($0, most) } }
}

/// 纸的撕边、铁皮的掉漆边，照网页 proto/run/bubble_art.py 的画法按真的大小走一圈。同一个框每次一样，不闪。
enum SRPetBubbleEdge {
    struct Point: Equatable, Sendable { var x: Double, y: Double }
    struct Scratch: Equatable, Sendable { var from: Point, to: Point }
    /// 自己带的一串数，同一个种子出来的一样。
    struct Chance {
        private var state: UInt64
        init(_ seed: UInt64) { state = seed &* 0x9E37_79B9_7F4A_7C15 &+ 1 }
        mutating func next(_ low: Double, _ high: Double) -> Double {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return low + (high - low) * Double(state >> 33) / 2_147_483_648
        }
        mutating func pick(_ all: [Int]) -> Int { all[min(all.count - 1, Int(next(0, Double(all.count))))] }
    }

    /// 沿圆角框走一圈，每一点往里外抖不超过 wobble。inset：框边往里多少。
    static func ring(width: Double, height: Double, corners: SRPetBubbleCorners, inset: Double, seed: UInt64, wobble: Double, step: Double) -> [Point] {
        guard width > inset * 2 + 4, height > inset * 2 + 4 else { return [] }
        var chance = Chance(seed), out: [Point] = []
        let a = inset, right = width - inset, floor = height - inset
        let r = corners.fitting(width: width, height: height).map { max(1.5, $0 - inset) }
        func side(_ p: Point, _ q: Point, _ nx: Double, _ ny: Double) {
            let long = hypot(q.x - p.x, q.y - p.y), n = max(1, Int((long / step).rounded()))
            for i in 0..<n {
                let t = Double(i) / Double(n), d = i == 0 ? 0 : chance.next(-wobble, wobble)
                out.append(Point(x: p.x + (q.x - p.x) * t + nx * d, y: p.y + (q.y - p.y) * t + ny * d))
            }
        }
        func arc(_ x: Double, _ y: Double, _ radius: Double, _ start: Double) {
            let n = max(2, Int((radius * 1.57 / step).rounded()))
            for i in 0..<n {
                let t = start + Double.pi / 2 * Double(i) / Double(n), d = radius + (i > 0 && radius > 4 ? chance.next(-wobble, wobble) : 0)
                out.append(Point(x: x + cos(t) * d, y: y + sin(t) * d))
            }
        }
        side(Point(x: a + r.topLeft, y: a), Point(x: right - r.topRight, y: a), 0, -1); arc(right - r.topRight, a + r.topRight, r.topRight, -Double.pi / 2)
        side(Point(x: right, y: a + r.topRight), Point(x: right, y: floor - r.bottomRight), 1, 0); arc(right - r.bottomRight, floor - r.bottomRight, r.bottomRight, 0)
        side(Point(x: right - r.bottomRight, y: floor), Point(x: a + r.bottomLeft, y: floor), 0, 1); arc(a + r.bottomLeft, floor - r.bottomLeft, r.bottomLeft, Double.pi / 2)
        side(Point(x: a, y: floor - r.bottomLeft), Point(x: a, y: a + r.topLeft), -1, 0); arc(a + r.topLeft, a + r.topLeft, r.topLeft, Double.pi)
        return out
    }
    /// 漆磕掉的几段：从第几点到第几点。长短不一，几处挨着，其余是整条。
    static func chips(_ count: Int, seed: UInt64) -> [ClosedRange<Int>] {
        var chance = Chance(seed), out: [ClosedRange<Int>] = [], i = Int(chance.next(3, 9))
        while i < count - 4 { let k = chance.pick([1, 1, 1, 2, 3]); out.append(i...(i + k)); i += k + chance.pick([2, 3, 9, 14, 20]) }
        return out
    }
    /// 牛皮纸里的短纤维：网页 280 × 92 里 30 根，照面积来。
    static func fibres(width: Double, height: Double) -> [Scratch] { scatter(width, height, per: 859, seed: 7) { Point(x: $0.next(-5, 5), y: $0.next(-2.5, 2.5)) } }
    /// 铁皮上横着的划痕：网页 280 × 92 里 12 道。
    static func scratches(width: Double, height: Double) -> [Scratch] { scatter(width, height, per: 2147, seed: 5) { Point(x: $0.next(14, 52), y: 0) } }
    private static func scatter(_ width: Double, _ height: Double, per area: Double, seed: UInt64, _ way: (inout Chance) -> Point) -> [Scratch] {
        guard width > 20, height > 20 else { return [] }
        var chance = Chance(seed)
        return (0..<min(60, max(2, Int(width * height / area)))).map { _ in
            let p = Point(x: chance.next(6, width - 6), y: chance.next(6, height - 6)), d = way(&chance)
            return Scratch(from: p, to: Point(x: min(width - 4, max(4, p.x + d.x)), y: min(height - 4, max(4, p.y + d.y))))
        }
    }
}
