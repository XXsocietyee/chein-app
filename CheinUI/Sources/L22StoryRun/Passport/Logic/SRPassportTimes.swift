import Foundation

/// 护照的时刻表，一个数一个数照 book-time.js 抄。毫秒，每段从自己的 0 算起。
enum SRPassportTimes {
    typealias Span = (from: Double, to: Double)
    typealias Flip = (at: Double, long: Double)

    enum Pass {
        static let long = 5600.0, shade = 0.0, land = 1060.0
        static let open: Span = (1560, 5500), cover: Span = (1560, 2420), rest: Span = (3820, 5500)
        static let flips: [Flip] = [(2260, 640), (2470, 520), (2640, 480), (2790, 470), (2950, 520), (3150, 720)]
        /// 最后一张落平。
        static let flipped = 3870.0
    }
    enum Press {
        static let long = 1700.0
        /// 星尘的章有自己的两拍。
        static func hit(_ look: DGLook) -> Double { look == .stardust ? 620 : 560 }
        static func gone(_ look: DGLook) -> Double { look == .stardust ? 1000 : 860 }
    }
    enum Tally {
        static let long = 3420.0, turn: Span = (120, 1500), items: Span = (1500, 3200)
        static let flips: [Flip] = [(120, 660), (390, 600), (720, 780)]
    }
    enum Home {
        static let long = 3760.0, shut = 820.0, breath: Span = (820, 1500), go: Span = (1860, 2380), rise: Span = (1940, 2660)
        /// 书看不见了；后面的 hit、side 是票夹那边的。
        static let gone = 2680.0, hit = 3080.0, side: Span = (3340, 3720)
    }
    /// 停在第一页就要合上，先用这么久翻回第二页（hand.settle）；点一下翻一页（book-hand.js 的 TAPMS）。
    static let settle = 620.0, tap = 640.0

    enum Part: CaseIterable {
        case pass, press, tally, home
        var long: Double { switch self { case .pass: Pass.long; case .press: Press.long; case .tally: Tally.long; case .home: Home.long } }
        var start: Double { switch self { case .pass: 0; case .press: Pass.long; case .tally: Pass.long + Press.long; case .home: Pass.long + Press.long + Tally.long } }
    }
    /// 清点完，停下来归手翻。
    static let rests = Part.home.start
    /// 书退到票的背后，这里就没有东西可画了。
    static let ends = Part.home.start + Home.gone

    static func part(_ ms: Double) -> (part: Part, ms: Double) {
        let part = Part.allCases.last { ms >= $0.start } ?? .pass
        return (part, min(max(0, ms - part.start), part.long))
    }
}

/// core.js 和 book.js 里那几条曲线。
enum SRPassportEase {
    static func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { x < a ? a : x > b ? b : x }
    static func mix(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }
    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let u = clamp((x - a) / (b - a)); return u * u * (3 - 2 * u) }
    /// 从 a 到 b 走成 0～1。
    static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { clamp((t - a) / max(1e-6, b - a)) }
    static func part(_ t: Double, _ span: SRPassportTimes.Span) -> Double { part(t, span.from, span.to) }
    static func out2(_ u: Double) -> Double { 1 - (1 - u) * (1 - u) }
    static func out3(_ u: Double) -> Double { 1 - pow(1 - u, 3) }
    static func inOut(_ u: Double) -> Double { u < 0.5 ? 4 * u * u * u : 1 - pow(2 - 2 * u, 3) / 2 }
    static func ease5(_ u: Double) -> Double { u * u * u * (u * (u * 6 - 15) + 10) }
    /// 翻：慢慢揭起来，中间快，落平前收住。
    static func lift(_ x: Double) -> Double { let u = clamp(x); return u < 0.5 ? 4 * u * u * u : 1 - pow(2 - 2 * u, 2.6) / 2 }
    /// 碰一下以后还剩多少劲。
    static func jolt(_ t: Double, at a: Double, _ long: Double) -> Double { t > a ? exp(-(t - a) / long) : 0 }
}
