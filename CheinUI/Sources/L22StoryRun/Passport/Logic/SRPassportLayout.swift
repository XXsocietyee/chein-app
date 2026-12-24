import Foundation

/// 会动的小东西摆在哪：两张照片、一张贴纸在印的上一面；清点那两页是走过的站和收到的东西。照 book.js 的 SHOT、PETS 和 tally.js。
struct SRPassportThing: Equatable {
    enum Kind: Equatable { case photo(Int), sticker, stop(Int), item(Int) }
    var kind: Kind, spread: Int, isLow: Bool
    /// 中心：x 从页的正中算，v 是离中缝多远。turn 是歪几度，顺时针。
    var x: Double, v: Double, width: Double, height: Double, turn: Double
    /// 清点开始以后第几毫秒落。
    var at = 0.0
    static let fallLong = 270.0

    /// 落到第几成：离纸多高（点）、看不看得见。
    func fall(_ t: Double) -> (lift: Double, opacity: Double) {
        let u = SRPassportEase.part(t, at, at + Self.fallLong)
        return (170 * (1 - u * u), SRPassportEase.part(u, 0, 0.16))
    }
    /// 平躺在页上时，横着 a、竖着 b（自己的中心是 0，往下是正）的那一点在页上哪里。
    func spot(_ a: Double, _ b: Double) -> SRPassportPoint {
        let r = turn * SRPassportCamera.radian, dx = a * cos(r) - b * sin(r), dy = a * sin(r) + b * cos(r)
        return isLow ? .init(x + dx, v + dy, 0) : SRPassportCamera.fold(x + dx, v - dy, 0, SRPassportCamera.tilt * SRPassportCamera.radian)
    }
    /// 停稳时在屏幕上的样子。
    func box(_ camera: SRPassportCamera) -> (x: Double, y: Double, width: Double, height: Double, turn: Double) {
        let c = camera.onScreen(spot(0, 0)), e = camera.onScreen(spot(width / 2, 0)), g = camera.onScreen(spot(0, height / 2))
        return (c.x, c.y, 2 * hypot(e.x - c.x, e.y - c.y), 2 * hypot(g.x - c.x, g.y - c.y), atan2(e.y - c.y, e.x - c.x) / SRPassportCamera.radian)
    }
}

enum SRPassportLayout {
    /// photos 是有几张照片，stickerRatio 是贴纸宽比高（没有就是 nil）。
    static func front(photos: Int, stickerRatio: Double?, width W: Double) -> [SRPassportThing] {
        let shots = [(x: 0.207, v: 0.405, turn: -3.0), (x: 0.772, v: 0.40, turn: 4.0)]
        var all = shots.prefix(photos).enumerated().map { i, q in
            SRPassportThing(kind: .photo(i), spread: 0, isLow: false, x: (q.x - 0.5) * W, v: q.v * W, width: 0.4 * W, height: 0.51 * W, turn: q.turn)
        }
        if let stickerRatio {
            let w = 97.0
            all.append(.init(kind: .sticker, spread: 0, isLow: false, x: min(0.85 * W, W - w / 2) - W / 2, v: max(0.19 * W, w * 0.64), width: w, height: w / stickerRatio, turn: -6))
        }
        return all
    }

    /// 清点：上页最后一站放大压住右边，其余排成一格格，跟它同一条底边；下页一条底边，第一件最大。
    /// hasDice：掷出的点数印在下页上半，东西就只占下面六成多。
    static func tally(stops n: Int, items: Int, hasDice: Bool, width w: Double, height: Double) -> [SRPassportThing] {
        let pad = (w * 0.055).rounded(), W = w - pad * 2, H = height - pad * 2, dt = min(110, 620 / Double(max(1, n))), spread = SRPassportScript.last
        var random = DGRandom(seed: 41), all: [SRPassportThing] = []
        func roll() -> Double { Double.random(in: 0..<1, using: &random) }
        func put(_ kind: SRPassportThing.Kind, _ isLow: Bool, _ a: Double, _ b: Double, _ x: Double, _ y: Double, _ turn: Double, _ at: Double) {
            all.append(.init(kind: kind, spread: spread, isLow: isLow, x: x + a / 2 - w / 2, v: isLow ? y + b / 2 : height - y - b / 2, width: a, height: b, turn: turn, at: at))
        }
        if n > 0 {
            let isBig = n > 2, rest = isBig ? n - 1 : n, gap = 9.0
            let bw = isBig ? min(H / 1.2, W * (n > 6 ? 0.36 : 0.44)) : 0, left = W - (isBig ? bw + gap * 1.8 : 0)
            var best = (size: -1.0, columns: 1, rows: 1)
            for c in 1...rest {
                let q = (rest + c - 1) / c
                let a = min((left - gap * Double(c - 1)) / Double(c), (H - gap * Double(q - 1)) / Double(q) / 1.2, W * 0.3)
                if a > best.size { best = (a, c, q) }
            }
            let a = best.size, c = best.columns, q = best.rows, bh = bw * 1.2, tall = Double(q) * a * 1.2 + Double(q - 1) * gap
            let bottom = pad + H - max(0, (H - max(bh, tall)) / 2), gx = c > 1 ? min(gap * 1.6, (left - Double(c) * a) / Double(c - 1)) : 0
            let wide = Double(c) * a + Double(c - 1) * gx, x0 = pad + (isBig ? max(0, W - wide - bw - gap * 1.8) : W - wide) / 2
            for i in 0..<rest {
                let up = Double(q - 1 - i / c)
                put(.stop(i), false, a, a * 1.2, x0 + Double(i % c) * (a + gx), bottom - (up + 1) * a * 1.2 - up * gap, (roll() - 0.5) * 3.4, Double(i) * dt)
            }
            if isBig { put(.stop(n - 1), false, bw, bh, x0 + wide + gap * 1.8, bottom - bh, 1.4, Double(rest) * dt) }
        }
        let count = min(4, items)
        if count > 0 {
            let size = [1, 0.78, 0.68, 0.6], total = size.prefix(count).reduce(0, +), gap = -4.0, gaps = gap * Double(count - 1)
            let one = min(hasDice ? H * 0.64 : H, (W - gaps) / total), start = itemsAt(stops: n)
            var x = pad + max(0, W - one * total - gaps) / 2
            for i in 0..<count {
                let z = one * size[i]
                put(.item(i), true, z, z, x, height - pad - z * 0.95, (i % 2 == 0 ? -1 : 1) * (1 + roll() * 2), start + Double(i) * 80)
                x += z + gap
            }
        }
        // 东西太多就压紧一点，最后一样落完还剩一口气。
        if let end = all.map(\.at).max(), end > 1210 { for i in all.indices { all[i].at *= 1210 / end } }
        return all
    }
    /// 站都落完以后，歇一下才轮到东西。
    static func itemsAt(stops n: Int) -> Double { Double(n) * min(110, 620 / Double(max(1, n))) + 130 }
}
