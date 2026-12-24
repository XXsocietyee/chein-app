import Foundation
import SRCore
import SRSkins

// 圆形句号怎么画：节奏、整屏的两种颜色、一条条钢闸、进场时字掉到哪、做旧的漆。照 7-dot.js 和 kit/play.js。

/// 时间曲线。
public enum QZChoiceDotPace {
    public static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    public static func ease(_ k: Double) -> Double { k <= 0 ? 0 : k >= 1 ? 1 : k < 0.5 ? pow(2, 18 * k - 9) / 2 : (2 - pow(2, 9 - 18 * k)) / 2 }
    public static func out(_ k: Double) -> Double { let x = min(1, max(0, k)); return 1 - pow(1 - x, 3) }
    /// 冲过头再回来。
    public static func back(_ k: Double) -> Double { let x = min(1, max(0, k)) - 1; return 1 + 2.3 * x * x * x + 1.3 * x * x }
    public static func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
    /// 第 i 行顶上来多少（0 还没有，1 到位），一共 n 行。
    public static func rise(_ k: Double, line i: Int, of n: Int) -> Double { out(k * (1 + Double(n) * 0.16) - Double(i) * 0.16) }
    /// 从一个圆胀到盖住整屏要多大。
    public static func cover(_ x: Double, _ y: Double, width: Double, height: Double) -> Double { hypot(max(x, width - x), max(y, height - y)) + 40 }
}

/// 一屏只有两种颜色：底和字。单数、双数两张来回换。
public struct QZChoiceDotPage: Equatable, Sendable {
    public var ground: RGBA, ink: RGBA
    /// 末世这一版自己的颜色，不跟配色走，只分深浅底（kit/play.js:16）：醒目的橙、铁板、铁板上的字、橙上的字。
    private static func steel(_ isLight: Bool) -> (hot: RGBA, plate: RGBA, onPlate: RGBA, onHot: RGBA) {
        if isLight { return (hot: RGBA(0xD9480F), plate: RGBA(0x23282A), onPlate: RGBA(0xEEF0EA), onHot: RGBA(0x141819)) }
        return (hot: RGBA(0xFF6B1A), plate: RGBA(0xDDE0D6), onPlate: RGBA(0x141819), onHot: RGBA(0x141819))
    }
    /// 第 0 张是能玩的那一屏，第 1 张是胀破以后的。圆用的是下一张的颜色（7-dot.js:38 的 gr）。
    /// 星尘的墨是 `deep`，不是正文的 `ink`（kit/core.js:34 的 k）。
    public static func of(_ skin: Skin, _ k: Int) -> QZChoiceDotPage {
        let isOdd = k % 2 == 1
        if skin.look == .survival {
            let c = steel(skin.isLight)
            return isOdd ? QZChoiceDotPage(ground: c.plate, ink: c.onPlate) : QZChoiceDotPage(ground: c.hot, ink: c.onHot)
        }
        return isOdd ? QZChoiceDotPage(ground: skin.ground, ink: skin.deep) : QZChoiceDotPage(ground: skin.deep, ink: skin.ground)
    }
    /// 留在故事里的那个句号（7-dot.js:82 的 C）。
    public static func stop(_ skin: Skin) -> RGBA { skin.look == .survival ? steel(skin.isLight).hot : skin.deep }

    /// 多选亮着的圆：星尘是一盏灯的黄，末世是灯泡的白（q-dot/engine/many.js 的 lamp）。
    public static func lamp(_ look: Look) -> QZChoiceDotPage {
        QZChoiceDotPage(ground: look == .survival ? RGBA(0xffe14a) : RGBA(0xf2b63c), ink: RGBA(0x1c1a18))
    }

    /// 亮度和对比度，按 WCAG。
    public static func contrast(_ a: RGBA, _ b: RGBA) -> Double {
        func light(_ c: RGBA) -> Double {
            func f(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
            return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
        }
        let x = light(a), y = light(b)
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }
}

public enum QZChoiceDotShape {
    /// 末世的圆是一条条横闸：`off` 错开多少，`count` 几条。
    public static func bars(x: Double, y: Double, r: Double, off: Double = 0, count: Int = 9) -> [QZRect] {
        let r = max(0.01, r), n = max(1, count), h = r * 2 / Double(n), gap = off != 0 ? 2.5 : 0
        return (0..<n).map { i in
            let v = -r + h * (Double(i) + 0.5), d = off != 0 ? off * Double(i * 7 % 5 - 2) / 2 : 0
            let w = max(0, max(0, r * r - v * v).squareRoot() * (1 - abs(d) / (r * 5 + 1)))
            // 小到比缝还窄时不画，不给负的高
            return QZRect(x: x - w + d, y: y + v - h / 2, width: w * 2, height: max(0, h - gap + 0.4))
        }
    }
    /// 居中的行：两头的标点空着半格，不算宽度，整行挪回来多少。
    public static func center(_ line: String, _ size: Double) -> Double {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard let a = t.first, let b = t.last else { return 0 }
        let left: Double = opens.contains(a) ? -1 : 0, right: Double = closes.contains(b) ? 1 : 0
        return (left + right) * size * 0.25
    }
    private static let opens = Set("（「『《【"), closes = Set("）」』》】，。")
}

/// 进场：故事最后那个句号从哪开始胀，正在读的那些字掉进哪个圆。
public struct QZChoiceDotEnter: Equatable, Sendable {
    public var glyphs: [QZGlyph], stop: Int?, x: Double, y: Double, size: Double
    /// 有字就从最后一个句号开始；没有就从 `end`（句尾）；都没有就从屏幕中间偏下。
    public init(glyphs: [QZGlyph], end: QZPoint?, width: Double, height: Double) {
        self.glyphs = glyphs
        stop = glyphs.lastIndex { $0.char == "。" }
        if let i = stop ?? glyphs.indices.last {
            let g = glyphs[i]
            x = g.x + g.width * 0.3; y = g.y - g.size * 0.12; size = g.size * 0.17
        } else { x = end?.x ?? width / 2; y = end?.y ?? height * 0.6; size = 4 }
    }
    public func radius(_ t: Double, width: Double, height: Double) -> Double {
        let a = QZChoiceDotPace.back(QZChoiceDotPace.part(t, 0.04, 0.34))
        return QZChoiceDotPace.mix(size * (1 + a * 2.4), QZChoiceDotPace.cover(x, y, width: width, height: height), pow(swell(t), 2.8))
    }
    /// 开始往外胀了多少。0 的时候它还是个空心的句号。
    public func swell(_ t: Double) -> Double { QZChoiceDotPace.part(t, 0.34, 1.02) }
    /// 第 j 个字往圆 `to` 里掉，掉到哪了。
    public func mark(_ j: Int, to o: QZChoiceDotLayout.Disc, at t: Double) -> QZGlyphMark {
        let g = glyphs[j], late = Double(j % 11) * 0.016, u = QZChoiceDotPace.ease(QZChoiceDotPace.part(t, 0.84 + late, 1.5 + late))
        return QZGlyphMark(index: j, x: QZChoiceDotPace.mix(g.x + g.width / 2, o.x + Double(j * 37 % 17 - 8) * 2, u),
                           y: QZChoiceDotPace.mix(g.y - g.size * 0.36, o.y + Double(j * 53 % 17 - 8) * 2, u),
                           scaleX: 1 - u * 0.5, scaleY: 1 - u * 0.5, angle: u * Double(j % 5 - 2) * 0.6, alpha: 1 - QZChoiceDotPace.part(u, 0.86, 1))
    }
    /// 第 n 个圆长出来多少。
    public static func grow(_ n: Int, _ t: Double) -> Double { QZChoiceDotPace.part(t, 0.98 + Double(n) * 0.05, 1.5 + Double(n) * 0.05) }
}

/// 末世的做旧：小块崩漆和划痕，露出底色。这种玩法全屏护着字，只磨掉一成。
public enum QZChoiceDotWear {
    public static let width = 390, height = 844, strength = 0.1
    public struct Scratch: Equatable, Sendable { public var x: Double, y: Double, dx: Double, dy: Double, width: Double, alpha: Double, dash: [Double] }

    public static func chip(_ x: Int, _ y: Int) -> UInt8 {
        let g = QZMatchGrain.shared, X = Double(x), Y = Double(y)
        let s = g.at(X * 2.6 + 90, Y * 2.2), w = Double(g.speck[(y & 511) * 512 + (x & 511)]), b = g.at(X * 0.55 + 31, Y * 0.4 + 12)
        return s * 0.82 + w * 0.1 + b * 0.22 > 0.875 ? 235 : w > 0.965 && b > 0.5 ? 170 : 0
    }
    /// 一行一行的不透明度。
    public static func chips() -> [UInt8] {
        var out = [UInt8](repeating: 0, count: width * height)
        for y in 0..<height { for x in 0..<width { out[y * width + x] = chip(x, y) } }
        return out
    }
    public static func scratches() -> [Scratch] {
        var q = 77
        func next() -> Double { q = q * 16807 % 2147483647; return Double(q) / 2147483647 }
        return (0..<34).map { _ in
            let x = next() * Double(width), y = next() * Double(height), long = 24 + next() * 90, slope = -0.5 + next() * 0.34
            let thick = 0.5 + next() * 0.9, alpha = 0.55 + next() * 0.4
            let a = 6 + next() * 22, b = 1 + next() * 5, c = 3 + next() * 9
            return Scratch(x: x, y: y, dx: long, dy: long * slope, width: thick, alpha: alpha, dash: [a, b, c, 2])
        }
    }
}

public extension QZChoiceDotLayout {
    /// 留在故事里的那一件有多高。答案几行都一样高，外壳不用知道选了哪一项就能接过去。
    static let keepsakeHeight = 144.0
    var keepsakeTop: Double { top + 238 - Self.keepsakeHeight / 2 }
}

public enum QZChoiceDotPet {
    public static let cue = QZPetCue(right: ["我也想选它！", "嘿，跟我想的一样。", "就是它，我刚要说。"], rightAfterMiss: ["这回选稳了。", "绕了一圈，找着了。"],
                                     wrong: ["它装得真像。", "我差点也信了。", "少一个，更好挑了。"], waitRight: 1.3, waitWrong: 1.8)
    /// 右下角探头，身子低着，不碰最底下那个圆。
    public static let spot = QZPetSpot(right: -22, bottom: -6)
}

/// 旁白念的一个元素。
public struct QZChoiceDotVoice: Identifiable, Equatable, Sendable {
    public var id: String, option: Int?, label: String, value: String, rect: QZRect, canChoose: Bool, isSelected: Bool, priority: Double

    /// 题目、每个圆（坏掉的也在）。对、错、没送到由外壳念，这里只写状态。
    public static func all(_ desk: QZChoiceDotDesk, options: [QZItem], phase: QZSession.Phase) -> [QZChoiceDotVoice] {
        guard !desk.isOver else { return [] }
        if let many = desk.ring.many { return together(desk, many, options: options, phase: phase) }
        let l = desk.layout, ring = desk.ring.ring, head = desk.ring.head, miss = desk.misses.map(\.index)
        var out = [QZChoiceDotVoice(id: "题目", option: nil, label: l.title, value: "", rect: QZRect(x: 24, y: l.top, width: l.width - 48, height: max(44, head.title.height)), canChoose: false, isSelected: false, priority: 100)]
        for (i, item) in options.enumerated() {
            if let k = miss.firstIndex(of: i) {
                // 坏掉的几个排在话的后面，各占一格
                let w = min(44, (l.width - 48) / Double(max(1, miss.count)))
                out.append(QZChoiceDotVoice(id: "选过" + item.id, option: i, label: item.text, value: "选过了，不对。" + desk.misses[k].reply,
                                            rect: QZRect(x: 24 + Double(k) * w, y: ring.headBottom - 44, width: w, height: 44), canChoose: false, isSelected: false, priority: 50 - Double(k)))
            } else if let a = ring.angles[i] {
                let mine = desk.pending == i, x = l.width / 2 + cos(a) * ring.reach, y = ring.centerY + sin(a) * ring.reach
                let value = !mine ? "" : desk.isUnsent ? "选了，没送到" : "选了，等结果"
                out.append(QZChoiceDotVoice(id: item.id, option: i, label: item.text, value: value, rect: QZRect(x: x - ring.r, y: y - ring.r, width: ring.r * 2, height: ring.r * 2),
                                            canChoose: desk.pending == nil && phase.canTouch, isSelected: mine, priority: 90 - Double(i)))
            }
        }
        return out
    }

    /// 多选：题目、每个圆选没选。
    private static func together(_ desk: QZChoiceDotDesk, _ many: QZChoiceDotMany, options: [QZItem], phase: QZSession.Phase) -> [QZChoiceDotVoice] {
        let l = desk.layout, ring = desk.ring.ring, isWaiting = desk.pending != nil
        var out = [QZChoiceDotVoice(id: "题目", option: nil, label: l.title, value: "", rect: QZRect(x: 24, y: l.top, width: l.width - 48, height: max(44, desk.ring.head.title.height)), canChoose: false, isSelected: false, priority: 100)]
        for (i, item) in options.enumerated() {
            guard let a = ring.angles[i], many.isOn.indices.contains(i) else { continue }
            let on = many.isOn[i], x = l.width / 2 + cos(a) * ring.reach, y = ring.centerY + sin(a) * ring.reach
            out.append(QZChoiceDotVoice(id: item.id, option: i, label: item.text, value: QZChoiceMultiVoice.state(isOn: on, isWaiting: isWaiting, isUnsent: desk.isUnsent, isRight: false),
                                        rect: QZRect(x: x - ring.r, y: y - ring.r, width: ring.r * 2, height: ring.r * 2),
                                        canChoose: !isWaiting && phase.canTouch, isSelected: on, priority: 90 - Double(i)))
        }
        return out
    }
}
