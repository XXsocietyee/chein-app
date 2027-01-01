import Foundation
import SRCore
import SRSkins

// 排序的材料：噪声、撕口、颜色、大词怎么拆、宠物站哪。数字照 kinds/order/kind.js 和 kit/core.js。
// 和对错有关的一样都没有：大词只在服务器说对以后才画，之前连碎片都不画（碎片会说出这一条该在第几）。

/// 原型 `U.noise()` 的同一张 512 × 512 噪声表。撕口的曲线靠它，所以要一格不差。
public enum QZOrderNoise {
    public static let size = 512
    /// 平滑的一张、逐点乱的一张。
    public static let tables: (soft: [Float], white: [Float]) = make()

    private static func make() -> (soft: [Float], white: [Float]) {
        let n = size
        var seed = 7
        func random() -> Double { seed = (seed * 16807) % 2147483647; return Double(seed) / 2147483647 }
        var white = [Float](repeating: 0, count: n * n), soft = [Float](repeating: 0, count: n * n)
        for i in 0..<(n * n) { white[i] = Float(random()) }
        var amp = 0.5, sum = 0.0, c = 8
        while c <= 256 {
            var grid = [Double](repeating: 0, count: c * c)
            for i in 0..<(c * c) { grid[i] = Double(Float(random())) }
            let q = n / c
            for y in 0..<n {
                let y0 = y / q, y1 = (y0 + 1) % c
                var fy = Double(y % q) / Double(q)
                fy = fy * fy * (3 - 2 * fy)
                for x in 0..<n {
                    let x0 = x / q, x1 = (x0 + 1) % c
                    var fx = Double(x % q) / Double(q)
                    fx = fx * fx * (3 - 2 * fx)
                    let a = grid[y0 * c + x0] + (grid[y0 * c + x1] - grid[y0 * c + x0]) * fx
                    let b = grid[y1 * c + x0] + (grid[y1 * c + x1] - grid[y1 * c + x0]) * fx
                    soft[y * n + x] = Float(Double(soft[y * n + x]) + amp * (a + (b - a) * fy))
                }
            }
            sum += amp; amp *= 0.56; c *= 2
        }
        for i in 0..<(n * n) { soft[i] = Float(min(1, max(0, (Double(soft[i]) / sum - 0.5) * 2.1 + 0.5))) }
        return (soft, white)
    }

    private static func cell(_ x: Double, _ y: Double) -> Int { (Int(y) & 511) * size + (Int(x) & 511) }
    public static func soft(_ x: Double, _ y: Double) -> Double { Double(tables.soft[cell(x, y)]) }
    public static func white(_ x: Double, _ y: Double) -> Double { Double(tables.white[cell(x, y)]) }
    /// 第 r 行上，两格之间平滑过渡。
    public static func along(_ x: Double, _ r: Double) -> Double {
        let f = x.rounded(.down)
        var t = x - f
        t = t * t * (3 - 2 * t)
        let a = soft(f, r), b = soft(f + 1, r)
        return a + (b - a) * t
    }
}

/// 撕口：每一条缝都用同一条曲线，形状不说出谁挨着谁。
public enum QZOrderEdge {
    public static func y(_ x: Double, _ look: Look) -> Double {
        switch look {
        case .paper: return (QZOrderNoise.along(x * 0.32, 40) - 0.5) * 11 + (QZOrderNoise.along(x * 1.6, 91) - 0.5) * 3.2
        case .survival:
            let q = x / 13, a = q.rounded(.down), t = q - a
            let from = QZOrderNoise.soft(a * 7, 140), to = QZOrderNoise.soft(a * 7 + 7, 140)
            return (from + (to - from) * t) * 13 - 6.5 + (QZOrderNoise.along(x * 1.3, 210) - 0.5) * 1.8
        case .cyber, .stardust: return 0
        }
    }
}

/// 四种材料横着传开的快慢（每点多少秒）、参差多少秒。
public struct QZOrderMaterial: Equatable, Sendable {
    public var spread: Double, jitter: Double
    public static func of(_ look: Look) -> QZOrderMaterial {
        switch look {
        case .paper: QZOrderMaterial(spread: 0.0035, jitter: 0.3)
        case .survival: QZOrderMaterial(spread: 0, jitter: 0)
        case .cyber: QZOrderMaterial(spread: 0.0004, jitter: 0.05)
        case .stardust: QZOrderMaterial(spread: 0.0022, jitter: 0.28)
        }
    }
}

/// 颜色：全从主题的底、字、点缀色调出来（原型 palette()）。
public struct QZOrderInk: Equatable, Sendable {
    public var sheet: RGBA, fiber: RGBA, text: RGBA, wash: RGBA, wet: RGBA, tube: RGBA, rim: RGBA
    public init(_ skin: Skin) {
        let bg = skin.ground, ink = skin.ink, light = skin.isLight
        fiber = light ? RGBA(0xffffff) : bg.mixed(ink, 0.34)
        wash = RGBA(light ? 0xAE2F22 : 0xE9705A)
        wet = light ? bg.mixed(RGBA(0x6a4a22), 0.8) : RGBA(0x000000)
        let c = skin.accent, most = max(c.r, c.g, c.b), least = min(c.r, c.g, c.b)
        let vivid = most > 0 && (most - least) / most > 0.35 && c.r * 0.3 + c.g * 0.59 + c.b * 0.11 > 0.3
        let lamp = vivid ? c : RGBA(0xFF4F64)
        tube = lamp
        rim = RGBA(lamp.b * 255 > 190 && lamp.r * 255 < 160 ? 0xFF6A7C : 0x9FD4FF)
        switch skin.look {
        case .paper: sheet = light ? bg.mixed(RGBA(0xfffdf6), 0.5) : bg.mixed(ink, 0.13); text = ink
        case .survival: sheet = bg.mixed(ink, light ? 0.2 : 0.17); text = ink
        case .cyber: sheet = light ? bg.mixed(RGBA(0x0b0f16), 0.9) : bg.mixed(RGBA(0x05070b), 0.62); text = light ? RGBA(0xEDF1F6) : ink
        case .stardust:
            let v = QZOrderInk.photo(skin)
            var paper = RGBA(0xffffff)
            paper.r = v; paper.g = v; paper.b = v * 0.985
            sheet = paper; text = RGBA(0x141414)
        }
    }
    /// 星尘整张显完影以后句子的颜色。kind.js 的 whole()：字盖住的地方 v = .9，红绿是 v，蓝是 v × .985，也就是 #e6e6e2。
    public static var developed: RGBA {
        let v = 0.9
        var c = RGBA(0xffffff)
        c.r = v; c.g = v; c.b = v * 0.985
        return c
    }
    /// 相纸有多白。
    public static func photo(_ skin: Skin) -> Double { skin.isLight ? 0.97 : 0.88 }
}

/// 捋出来的词怎么摆。没有词时照原型用「先后」。
public struct QZOrderWord: Equatable, Sendable {
    /// 从上到下一格一个。横着躺的英文只有一格。
    public var rows: [String]
    /// 三个字母以上的英文整个转过来，竖着躺。
    public var isSideways: Bool
    public init(_ word: String?) {
        let given = (word ?? "").trimmingCharacters(in: .whitespacesAndNewlines), plain = given.isEmpty ? "先后" : given
        let latin = plain.unicodeScalars.allSatisfy { ($0.value >= 0x20 && $0.value <= 0x7e) || $0 == "’" }
        let kept = latin ? String(plain.prefix(12)) : String(plain.filter { !$0.isWhitespace }.prefix(4))
        isSideways = latin && kept.count > 2 && !kept.allSatisfy(\.isNumber)
        rows = isSideways ? [kept] : kept.map(String.init)
    }
    public var text: String { rows.joined() }

    /// 一个字放进它那一格：横竖各放大多少（字形按 100 点量）。
    public static func fit(glyphWidth: Double, glyphHeight: Double, cell: Double, column: Double, aspect: Double) -> (x: Double, y: Double) {
        guard glyphWidth > 0, glyphHeight > 0 else { return (0, 0) }
        var y = cell * 0.93 / glyphHeight, x = column * 0.97 / glyphWidth
        y = min(y, x * max(1.5, aspect)); x = min(x, y * 1.4)
        return (x, y)
    }
    /// 躺着的英文：沿着整张的长、横过那一栏。
    public static func fitSideways(glyphWidth: Double, glyphHeight: Double, height: Double, column: Double, look: Look) -> (x: Double, y: Double) {
        guard glyphWidth > 0, glyphHeight > 0 else { return (0, 0) }
        var x = (height - (look == .cyber || look == .stardust ? 28 : 16)) / glyphWidth
        let y = min(column * 0.9 / glyphHeight, x * 1.7)
        x = min(x, y * 1.7)
        return (x, y)
    }
}

public extension QZOrderLayout {
    static let pad = 10.0
    /// 显字的那一块从哪起（从整张左沿算）、多宽。左边多留 26，药水和墨从那里漫出来。
    var revealX: Double { (columnX - column / 2 - 26).rounded() }
    var revealWidth: Double { width - revealX }
    /// 大词的字最多拉多长。
    func aspect(_ count: Int, look: Look) -> Double {
        let edge: Double = look == .cyber ? 12 : look == .stardust ? 10 : 4
        return max(1.5, min(2.8, (height - edge * 2) / Double(max(1, count)) / column))
    }
}

/// 答错时宠物站在左下角：右下角是掉下来的工具。
public struct QZOrderPetSpot: Equatable, Sendable {
    /// 离右边、底边多远。底边可以是负的，只露一点头。
    public var right: Double, bottom: Double
    /// 底下没剩多少地方：不说话，免得挡住最后一条。
    public var isTight: Bool
    public init(right: Double, bottom: Double, isTight: Bool) { self.right = right; self.bottom = bottom; self.isTight = isTight }
}

public enum QZOrderPet {
    public static let cue = QZPetCue(right: ["一条缝都没有！", "顺了顺了！", "我早就看出来了。"], rightAfterMiss: ["这回接上了。", "排着排着就顺了。"],
                                     wrong: ["有谁站错队了。", "好像漏风了。", "别急，再捋捋。"], waitRight: 1.8, waitWrong: 1.75)
    /// `sag`：缝裂开以后最下面那条往下掉了多少；`screen`：屏幕多高。
    public static func spot(layout: QZOrderLayout, sag: Double, screen: Double, reduced: Bool) -> QZOrderPetSpot {
        let foot = layout.top + layout.height, tight = screen - (foot + 7 * Double(layout.lines.count - 1)) < 70
        return QZOrderPetSpot(right: layout.width + 32 - 118, bottom: tight ? min(0, screen - (foot + sag) - (reduced ? 58 : 46)) : 0, isTight: tight)
    }
}

/// 旁白念的话。不说哪条该在哪，只说玩家摆成了什么、服务器说了什么。
public enum QZOrderVoice {
    public static func place(slot: Int, count: Int, isBroken: Bool) -> String { "第 \(slot + 1) 条，共 \(count) 条" + (isBroken ? "，和上面一条接不上" : "") }
    public static let tool = "从头捋到尾，交上去"
    public static let sending = "捋好了，在等结果"
    public static let unsent = "没送到，摆好的还在"
    public static func moved(_ text: String, to slot: Int) -> String { "\(text)，放到第 \(slot + 1) 条" }
    public static func right(_ word: String?) -> String {
        guard let word, !word.trimmingCharacters(in: .whitespaces).isEmpty else { return "排对了，全接上了" }
        return "排对了，全接上了，捋出来的词是：\(word)"
    }
    /// 外壳念完「对了。」以后补一句捋出来的词。没有词就不念。
    public static func spelled(_ word: String?) -> String {
        guard let word, !word.allSatisfy(\.isWhitespace) else { return "" }
        return "捋出来的词是：\(word)"
    }
    /// 外壳念完「不对。」以后补一句断在哪。服务器没说就不念。
    public static func wrong(_ slots: [Int]) -> String {
        slots.isEmpty ? "" : "第 " + slots.sorted().map { String($0 + 1) }.joined(separator: "、") + " 条和上面一条接不上"
    }
}
