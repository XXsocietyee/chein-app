import Foundation

/// 一条随时间变的数。每两格之间各走一遍同一条快慢，和 CSS 的 keyframes 一样。数照小程序 run-hp/index.wxss，`node/Meter.mjs` 逐项对。
struct SRFeelTrack: Sendable {
    let seconds: Double, curve: SRFeelCurve, keys: [(at: Double, value: Double)]
    init(_ seconds: Double, _ curve: SRFeelCurve, _ keys: [(at: Double, value: Double)]) { self.seconds = seconds; self.curve = curve; self.keys = keys }

    /// 从开始算起 time 秒时是几。演完停在最后一格。
    func value(_ time: Double) -> Double {
        guard time > 0 else { return keys[0].value }
        let p = time / seconds
        guard p < 1, let next = keys.firstIndex(where: { $0.at > p }), next > 0 else { return keys[keys.count - 1].value }
        let a = keys[next - 1], b = keys[next]
        return a.value + (b.value - a.value) * curve.at((p - a.at) / (b.at - a.at))
    }
    /// 一轮接一轮。
    func loop(_ time: Double) -> Double { value(max(0, time).truncatingRemainder(dividingBy: seconds)) }
}

/// 小程序那几条快慢。
enum SRFeelCurve: Sendable {
    case ease, easeInOut, easeOut, slab
    private var points: (Double, Double, Double, Double) {
        switch self { case .ease: (0.25, 0.1, 0.25, 1); case .easeInOut: (0.42, 0, 0.58, 1); case .easeOut: (0, 0, 0.58, 1); case .slab: (0.3, 0.8, 0.3, 1) }
    }
    func at(_ t: Double) -> Double {
        if !(t > 0) { return 0 }
        if t >= 1 { return 1 }
        let p = points
        func bend(_ a: Double, _ b: Double, _ s: Double) -> Double { let r = 1 - s; return 3 * r * r * s * a + 3 * r * s * s * b + s * s * s }
        var low = 0.0, high = 1.0
        for _ in 0..<40 { let s = (low + high) / 2; if bend(p.0, p.2, s) < t { low = s } else { high = s } }
        return bend(p.1, p.3, (low + high) / 2)
    }
}

/// 所有的大小和时刻。
enum SRFeelBeat {
    /// 平时心轻轻跳；只剩 1 跳得快；星慢慢转一点再回来（度）；闪电隔一会儿闪一下（浓淡）。
    static let beat = SRFeelTrack(1.1, .easeInOut, [(0, 1), (0.14, 1.07), (0.34, 1), (1, 1)])
    static let last = SRFeelTrack(0.62, .easeInOut, [(0, 1), (0.24, 1.17), (0.58, 1), (1, 1)])
    static let turn = SRFeelTrack(3.6, .easeInOut, [(0, 0), (0.4, 16), (0.8, 0), (1, 0)])
    static let blink = SRFeelTrack(2.8, .easeInOut, [(0, 1), (0.8, 1), (0.84, 0.5), (0.88, 1), (1, 1)])
    /// 得幸运那半圈。
    static let spin = SRFeelTrack(0.7, .easeInOut, [(0, -180), (0.6, 0), (1, 0)])
    /// 扣：放大、缩、裂开、合上。加：胀一下、亮一下。1 是最大的那一下（图形长 44），平时 0.59。
    static let lose = SRFeelTrack(0.9, .easeInOut, [(0, 0.59), (0.16, 1), (0.3, 0.86), (0.62, 0.94), (0.74, 0.94), (1, 0.59)])
    static let gain = SRFeelTrack(0.7, .easeInOut, [(0, 0.59), (0.32, 1), (0.58, 1), (1, 0.59)])
    static let gap = SRFeelTrack(0.9, .easeInOut, [(0, 0), (0.14, 0), (0.3, 1), (0.52, 1), (0.72, 0), (1, 0)])
    static let lit = SRFeelTrack(0.7, .easeOut, [(0, 0), (0.32, 0.85), (0.8, 0), (1, 0)])
    /// 数字：少了往下翻，多了往上翻。
    static let down = SRFeelTrack(0.32, .slab, [(0, -22), (1, 0)])
    static let up = SRFeelTrack(0.32, .slab, [(0, 0), (1, -22)])
    static let rest = 0.59
    /// 先看清原来的数再换；演完留多久；淡掉 0.3 秒，0.32 秒后收走；减弱动态时两件事隔多久。
    static let lead = 0.12, holdLose = 0.9, holdGain = 1.5, fade = 0.3, bye = 0.32, between = 0.3, enter = 0.2, calm = 0.2
}

/// 占多大，按 390 宽的画面算。照 run-hp/size.js 和 run-feel 的 rowBox。
enum SRFeelMeterSize {
    static let box = 41.0, font = 17.0, line = 22.0, most = 6.0, side = 2.0, gap = 5.0, full = 70.0, right = 106.0, middle = 71.5
    /// 小图是 23 格见方画成 70，图形本身长 14.5 格。
    static let long = full * 14.5 / 23
    private static func wide(_ c: Character) -> Double { c.unicodeScalars.allSatisfy { $0.value < 256 } ? 0.68 : 1 }
    static func wide(_ text: String) -> Double { text.reduce(0) { $0 + wide($1) } * font }
    static func width(_ name: String, most cap: Int) -> Double { (box - side + min(wide(name), most * font) + gap + wide("\(cap)/\(cap)")).rounded(.up) }
    /// 名字最多占六个字宽，再长就省略。
    static func short(_ name: String) -> String {
        guard wide(name) > most * font else { return name }
        var out = ""
        for c in name { if wide(out) + (wide(c) + 1) * font > most * font { break }; out.append(c) }
        return out + "…"
    }
    /// 左上角在哪：右边对着原来那一排的右边，上下居中在原来那一行。
    static func origin(_ name: String, most cap: Int) -> SRFeelPoint { SRFeelPoint(x: 390 - right - width(name, most: cap), y: middle - box / 2) }
}

/// 一颗实心的图形，加「HP 4/5」。n 变小裂一道再合上，变大胀一下、亮一下（星再转半圈），数字跟着翻。n、most 照抄服务器的，自己不算。
struct SRFeelMeter: Equatable, Sendable {
    enum Did: Equatable, Sendable { case none, lose, gain }
    /// 这一刻的样子。roll 是两个数那一条往上挪多少（负的）；upper、lower 是上下两个数。
    struct Pose: Equatable, Sendable {
        var scale = SRFeelBeat.rest, beat = 1.0, degrees = 0.0, alpha = 1.0, gap = 0.0, lit = 0.0, roll = 0.0, upper = 0, lower = 0
        /// 露在外面的那个数。
        var shown: Int { roll < -11 ? lower : upper }
    }
    let stat: DGStat, most: Int
    private(set) var n: Int, was: Int, did = Did.none, since: Double
    /// 这道题做完了：不用再催，照平时那样跳。
    var isCalm = false

    init(_ stat: DGStat, _ n: Int, most: Int, now: Double) { self.stat = stat; self.most = most; self.n = n; was = n; since = now }

    /// 变成 next。一样的数是已经满了：只胀一下，数字不翻。
    mutating func turn(to next: Int, now: Double) { was = n; n = next; did = next < was ? .lose : .gain; since = now }

    /// 只剩 1 才跳得快。
    var isLast: Bool { stat == .hp && n == 1 && !isCalm }

    func pose(now: Double, reduced: Bool = false) -> Pose {
        var p = Pose()
        p.upper = did == .gain ? was : n; p.lower = did == .gain ? n : was
        let isRolling = p.upper != p.lower, age = now - since
        guard !reduced else { p.upper = n; p.lower = n; return p }
        if isRolling { p.roll = did == .lose ? SRFeelBeat.down.value(age) : SRFeelBeat.up.value(age) }
        switch did {
        case .none: break
        case .lose: p.scale = SRFeelBeat.lose.value(age); p.gap = SRFeelBeat.gap.value(age)
        case .gain: p.scale = SRFeelBeat.gain.value(age); p.lit = SRFeelBeat.lit.value(age)
        }
        guard n > 0 else { return p }   // 一点都没有了，不跳
        switch stat {
        case .hp: p.beat = (isLast ? SRFeelBeat.last : SRFeelBeat.beat).loop(age)
        case .luck: p.degrees = did == .gain ? (age < SRFeelBeat.spin.seconds ? SRFeelBeat.spin.value(age) : SRFeelBeat.turn.loop(age - SRFeelBeat.spin.seconds)) : SRFeelBeat.turn.loop(age)
        case .stamina: p.alpha = SRFeelBeat.blink.loop(age)
        }
        return p
    }
    /// 裂开的那一道，24 格里的坐标。
    static let crack: [(Double, Double)] = [(10.6, 6), (13.6, 6), (12.9, 9.6), (14.9, 12), (12.6, 14.6), (13.4, 17.2), (12, 21), (11.2, 17.4), (9.9, 14.9), (12.1, 12.1), (10.3, 9.9)]
}
