import Foundation

/// 几毫秒时走到哪、镜头在哪。数从网页 rmap.js 的 `path`、`cam` 抄，都是 t 的纯函数。
struct SRRouteClock: Equatable, Sendable {
    struct Eye: Equatable, Sendable {
        /// 屏幕正中对着图上哪一点；放大几倍，1 是全景。
        var x: Double, y: Double, zoom: Double
        /// 0 是远看，1 是跟着走。
        var near: Double { SRRouteClock.part(zoom, 0.8, 2.2) }
    }

    /// 走一遍、第一站亮起、走到最后一站、结局先从最后一站升起来、升到第几毫秒开始走。
    static let walk = 4000.0, first = 420.0, last = 3040.0, rise = 980.0, lead = 620.0
    let isEnd: Bool, width: Double, height: Double
    /// 每个有坐标的站几毫秒到。
    let arrive: [Double]
    private let stopAt: [Double], path: [SRRoutePoint], soft: [SRRoutePoint], dwell: Double

    init(map: SRRouteMap, isEnd: Bool, width: Double, height: Double) {
        self.isEnd = isEnd; self.width = width; self.height = height
        stopAt = map.stopAt; path = map.path
        dwell = min(110, 700 / Double(max(1, stopAt.count)))
        // 长的多给，但不按比例，短的也看得清
        let share = zip(stopAt.dropFirst(), stopAt).map { 0.35 + ($0 - $1).squareRoot() }, sum = share.reduce(0, +)
        arrive = stopAt.isEmpty ? [] : share.reduce(into: [Self.first]) { $0.append($0.last! + (Self.last - Self.first) * $1 / sum) }
        // 镜头跟的是前后一大段的平均，拐弯时不甩
        let line = map.path
        soft = line.isEmpty ? [] : (0...120).map { j in
            var x = 0.0, y = 0.0, weight = 0.0
            for k in -10...14 {
                let q = Self.point(line, Double(j) / 120 + Double(k) * 0.012), g = exp(-pow(Double(k - 2) / 7, 2))
                x += q.x * g; y += q.y * g; weight += g
            }
            return SRRoutePoint(x: x / weight, y: y / weight)
        }
    }

    /// 一共多久。没有线可走就是 0。
    var total: Double { path.isEmpty ? 0 : isEnd ? Self.lead + Self.walk : Self.walk }
    /// 走路自己的钟：结局那次晚 `lead` 才开始。
    func step(_ t: Double) -> Double { isEnd ? min(Self.walk, max(0, t - Self.lead)) : min(Self.walk, t) }

    /// 走到全程的几分之几。t 是 `step` 给的。
    func reach(_ t: Double) -> Double {
        guard t > Self.first else { return stopAt.first ?? 0 }
        guard let i = arrive.firstIndex(where: { t < $0 }) else { return stopAt.last ?? 0 }
        let u = Self.part(t, arrive[i - 1] + dwell / 2, arrive[i] - dwell / 2)
        return stopAt[i - 1] + (stopAt[i] - stopAt[i - 1]) * u * u * (3 - 2 * u)
    }
    func point(_ s: Double) -> SRRoutePoint { Self.point(path, s) }

    /// t 是从头算的毫秒。
    func eye(_ t: Double) -> Eye {
        guard !path.isEmpty else { return Eye(x: width / 2, y: height / 2, zoom: 1) }
        let now = step(t), at = Self.point(soft, reach(now)), start = Self.point(soft, 0), a = Self.ease(Self.part(now, 60, Self.first + 260)), b = Self.ease(Self.part(now, Self.last - 60, Self.walk))
        let from = isEnd ? Eye(x: start.x, y: start.y, zoom: 1.9) : Eye(x: width / 2, y: height / 2, zoom: 1)
        var e = held(Eye(x: from.x + (at.x - from.x) * a, y: from.y + (at.y - from.y) * a, zoom: from.zoom + (2.25 - from.zoom) * a))
        if b > 0 { e = pulled(e, to: Eye(x: width / 2, y: height / 2, zoom: 1), b, 1) }
        let up = isEnd ? 1 - Self.ease(Self.part(t, 0, Self.rise)) : 0
        if up > 0 { let end = point(1); e = pulled(e, to: held(Eye(x: end.x, y: end.y, zoom: 6)), up, 1.6) }
        return e
    }
    /// 不看到图外面去。
    private func held(_ e: Eye) -> Eye {
        let w = width / 2 / e.zoom, h = height / 2 / e.zoom
        return Eye(x: min(width - w, max(w, e.x)), y: min(height - h, max(h, e.y)), zoom: e.zoom)
    }
    /// 远近按倍数匀着变，平移跟着远近走，看上去是一个镜头。
    private func pulled(_ e: Eye, to: Eye, _ u: Double, _ power: Double) -> Eye {
        let zoom = exp(log(e.zoom) + (log(to.zoom) - log(e.zoom)) * u), f = pow(max(0, (1 / zoom - 1 / e.zoom) / (1 / to.zoom - 1 / e.zoom)), power)
        return Eye(x: e.x + (to.x - e.x) * f, y: e.y + (to.y - e.y) * f, zoom: zoom)
    }

    private static func point(_ p: [SRRoutePoint], _ s: Double) -> SRRoutePoint {
        let f = min(1, max(0, s)) * Double(p.count - 1), i = min(max(0, p.count - 2), Int(f))
        return p[i].mixed(p[min(p.count - 1, i + 1)], f - Double(i))
    }
    static func part(_ t: Double, _ a: Double, _ b: Double) -> Double { min(1, max(0, (t - a) / (b - a))) }
    static func ease(_ u: Double) -> Double { u < 0.5 ? 4 * u * u * u : 1 - pow(2 - 2 * u, 3) / 2 }
    static func spring(_ u: Double) -> Double { u <= 0 ? 0 : u >= 1 ? 1 : 1 - exp(-6.2 * u) * cos(12 * u) }
}
