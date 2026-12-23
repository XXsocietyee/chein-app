import Foundation
import SRCore

/// 选图的排版：几张图按自己的宽高拼，尽量都大。照 kinds/image/kind.js 的 layout。
public struct QZImageLayout: Equatable, Sendable {
    /// 中心、半宽、半高、歪多少（弧度）。
    public struct Photo: Equatable, Sendable {
        public var x: Double, y: Double, halfWidth: Double, halfHeight: Double, tilt: Double
        /// 点落在这张图里的哪：四边是 ±1。
        public func local(_ p: QZPoint) -> QZPoint {
            let dx = p.x - x, dy = p.y - y, c = cos(tilt), s = sin(tilt)
            return QZPoint((dx * c + dy * s) / halfWidth, (-dx * s + dy * c) / halfHeight)
        }
        public func world(_ u: Double, _ v: Double) -> QZPoint { let a = u * halfWidth, b = v * halfHeight, c = cos(tilt), s = sin(tilt); return QZPoint(x + a * c - b * s, y + a * s + b * c) }
        func reach(_ p: QZPoint) -> Double { let l = local(p); return hypot(l.x, l.y) }
        /// 歪着放占的外框。
        public var bounds: QZRect { let c = abs(cos(tilt)), s = abs(sin(tilt)), w = halfWidth * c + halfHeight * s, h = halfWidth * s + halfHeight * c; return QZRect(x: x - w, y: y - h, width: w * 2, height: h * 2) }
    }
    public var photos: [Photo], width: Double, top: Double, bottom: Double

    /// 太长太宽的图裁到这个范围里。
    public static func ratio(_ width: Double, _ height: Double) -> Double { min(2.2, max(0.45, width / max(1, height))) }

    /// - ratios: 每张图的宽除以高；没下载好的按 4:3。
    public init(ratios: [Double], context: QZContext) {
        width = context.width; top = context.top + 58; bottom = context.bottom
        let ar = ratios.map { min(2.2, max(0.45, $0)) }, n = ar.count, gap = 30.0, w = width - 52, hh = bottom - top
        typealias Column = [Int]
        func wide(_ c: Column, _ h: Double) -> Double { c.count == 1 ? h * ar[c[0]] : (h - gap) / (1 / ar[c[0]] + 1 / ar[c[1]]) }
        func fit(_ r: [Column]) -> Double {
            var a = 0.0, b = 0.0
            for c in r { if c.count == 1 { a += ar[c[0]] } else { let q = 1 / (1 / ar[c[0]] + 1 / ar[c[1]]); a += q; b += q * gap } }
            return min(330 + (r.contains { $0.count > 1 } ? 60 : 0), (w - gap * Double(r.count - 1) + b) / a)
        }
        var best: (score: Double, rows: [[Column]], heights: [Double], sum: Double)?, fallback: (score: Double, rows: [[Column]], heights: [Double], sum: Double)?
        func judge(_ rows: [[Column]]) {
            var hs = rows.map(fit); let sum = hs.reduce(0, +), k = min(1, (hh - gap * Double(rows.count - 1)) / sum); guard k > 0 else { return }
            hs = hs.map { $0 * k }; var least = 1e9, total = 0.0, bad = false
            for (a, r) in rows.enumerated() { for c in r { let ww = wide(c, hs[a]); for j in c { let h = ww / ar[j], q = max(0, ww * h).squareRoot(); if ww < 40 || h < 40 { bad = true }; least = min(least, q, min(ww, h) * 1.3); total += q } } }
            let score = least * 1.7 + total / Double(n), new = (score, rows, hs, sum * k + gap * Double(rows.count - 1))
            if !bad, best == nil || score > best!.score { best = new }
            if least > 0, fallback == nil || score > fallback!.score { fallback = new }
        }
        func go(_ i: Int, _ rows: [[Column]]) {
            if i == n { return judge(rows) }
            func row(_ j: Int, _ r: [Column]) {
                if !r.isEmpty { go(j, rows + [r]) }
                if r.count == 3 { return }
                if j < n { row(j + 1, r + [[j]]) }
                if j + 1 < n, rows.count < 3 { row(j + 2, r + [[j, j + 1]]) }
            }
            row(i, [])
        }
        photos = Array(repeating: Photo(x: 0, y: 0, halfWidth: 1, halfHeight: 1, tilt: 0), count: n)
        guard n > 0 else { return }
        go(0, []); guard let b = best ?? fallback else { return }
        let tilts: [Double] = context.look == .paper ? [-1.5, 1.1, 0.8, -1.2, 1.6, -0.7] : context.look == .cyber ? [1.1, -0.9, -0.6, 1.3, -0.8, 0.7] : [0]
        var y = top + (hh - b.sum) * 0.42
        for (r, h) in zip(b.rows, b.heights) {
            var x = (width - gap * Double(r.count - 1) - r.reduce(0) { $0 + wide($1, h) }) / 2
            for c in r { let ww = wide(c, h); var yy = y; for j in c { let z = ww / ar[j]; photos[j] = Photo(x: x + ww / 2, y: yy + z / 2, halfWidth: ww / 2, halfHeight: z / 2, tilt: tilts[j % tilts.count] * .pi / 180); yy += z + gap }; x += ww + gap }
            y += h + gap
        }
    }
    public func hit(_ p: QZPoint) -> Int? { photos.firstIndex { let l = $0.local(p); return abs(l.x) <= 1 && abs(l.y) <= 1 } }
}

/// 笔迹：手画的一串点，认出它绕着哪张图转了一圈。照 loopOf、inside、shut。
public enum QZLoop {
    public struct Dot: Equatable, Sendable { public var x: Double, y: Double, r: Double; public init(_ x: Double, _ y: Double, _ r: Double) { self.x = x; self.y = y; self.r = r }; var p: QZPoint { QZPoint(x, y) } }
    public enum Found: Equatable, Sendable { case none, two, one(photo: Int, from: Int) }

    private static func turn(_ a: Double, _ b: Double) -> Double { var d = a - b; if d > .pi { d -= .pi * 2 }; if d < -.pi { d += .pi * 2 }; return d }

    /// 从最后一点往回数，绕着哪张转够了。圈住两张不算。
    public static func find(_ P: [Dot], _ photos: [QZImageLayout.Photo], need: Double, inner: Double) -> Found {
        guard P.count > 2 else { return .none }
        var got: (Int, Int)?, many = 0
        for (i, r) in photos.enumerated() {
            var a = 0.0, k = P.count - 1, th = atan2(P[k].y - r.y, P[k].x - r.x), near = 9.0, sum = 0.0, c = 0.0
            while k > 0, abs(a) < need { let t2 = atan2(P[k - 1].y - r.y, P[k - 1].x - r.x); a += turn(th, t2); th = t2; let e = r.reach(P[k].p); near = min(near, e); sum += e; c += 1; k -= 1 }
            if abs(a) >= need, near > inner { many += 1; if sum / c < 2.1 { got = (i, k) } }
        }
        if many > 1 { return .two }
        guard let g = got else { return .none }
        for (j, r) in photos.enumerated() where j != g.0 && covered(r, P, g.1) > 0.3 { return .two }
        return .one(photo: g.0, from: g.1)
    }
    /// 这张图有多少落在圈里。
    static func covered(_ r: QZImageLayout.Photo, _ P: [Dot], _ from: Int) -> Double {
        let A = P[from...]; var n = 0.0
        for u in -2...2 { for v in -2...2 { let q = r.world(Double(u) * 0.45, Double(v) * 0.45); var o = false, k = A.last!; for p in A { if (p.y > q.y) != (k.y > q.y), q.x < (k.x - p.x) * (q.y - p.y) / (k.y - p.y) + p.x { o.toggle() }; k = p }; if o { n += 1 } } }
        return n / 25
    }

    /// 合上：理顺，只留这一圈，接口顺着补上。
    public static func close(_ stroke: [Dot], from: Int, around r: QZImageLayout.Photo) -> [Dot] {
        let P = Array(stroke[from...]); guard let a = P.first, let b = P.last, P.count > 2 else { return P }
        var Q: [Dot] = []; for p in P where Q.isEmpty || hypot(p.x - Q.last!.x, p.y - Q.last!.y) > 4.5 { Q.append(p) }
        for _ in 0..<2 where Q.count > 2 { for i in 1..<Q.count - 1 { Q[i].x = Q[i].x * 0.5 + (Q[i - 1].x + Q[i + 1].x) * 0.25; Q[i].y = Q[i].y * 0.5 + (Q[i - 1].y + Q[i + 1].y) * 0.25 } }
        func polar(_ p: Dot) -> (Double, Double) { let l = r.local(p.p); return (atan2(l.y, l.x), hypot(l.x, l.y)) }
        var dir = 0.0; for i in 1..<P.count { dir += turn(polar(P[i]).0, polar(P[i - 1]).0) }; dir = dir < 0 ? -1 : 1
        let e = polar(Q.last!), f = polar(a); var go = ((f.0 - e.0) * dir).truncatingRemainder(dividingBy: .pi * 2); if go < 0 { go += .pi * 2 }; if go > 3 { go -= .pi * 2 }
        if go <= 0 {
            let cut = min(Q.count - 1, max(8, Int((Double(Q.count) * 0.2).rounded())))
            if cut > 0 { for i in 1...cut { let z = 1 - Double(i - 1) / Double(cut), h = z * z * (3 - 2 * z), n = Q.count - i; Q[n].x += (a.x - b.x) * h; Q[n].y += (a.y - b.y) * h } }
        } else {
            let k = max(1, Int((go * (r.halfWidth + r.halfHeight) / 2 / 5).rounded(.up))), w = Q.last!.r
            for i in 1...k { let u = Double(i) / Double(k), h = u * u * (3 - 2 * u), th = e.0 + go * dir * u, rr = e.1 + (f.1 - e.1) * h, q = r.world(cos(th) * rr, sin(th) * rr); Q.append(Dot(q.x, q.y, w + (a.r - w) * u)) }
        }
        return Q
    }
    /// 自己走一圈：示范、旁白、点一下。
    public static func around(_ r: QZImageLayout.Photo, _ i: Int, look: Look, steps n: Int = 90) -> [Dot] {
        (0...n).map { k in
            let t = Double(k) / Double(n), a = -2.2 + Double(i) * 0.4 + t * .pi * 2, c = cos(a), s = sin(a), wb = 1 + 0.018 * sin(a * 3 + Double(i)) + 0.012 * sin(a * 5)
            let X = (c < 0 ? -1 : 1) * pow(abs(c), 0.66) * (r.halfWidth + 11) * wb, Y = (s < 0 ? -1 : 1) * pow(abs(s), 0.66) * (r.halfHeight + 11) * wb, q = r.world(X / r.halfWidth, Y / r.halfHeight)
            return Dot(q.x + t * 2.5, q.y - t * 2.5, width(look, speed: 7 + 5 * sin(Double(k) * 0.2), at: k))
        }
    }
    /// 笔有多粗：走得快就细。
    public static func width(_ look: Look, speed v: Double, at k: Int) -> Double {
        switch look {
        case .cyber: 3.3
        case .survival: 2.9 + sin(Double(k) * 0.7) * 0.35
        case .paper: 3.7 - min(1.9, v * 0.11) + sin(Double(k) * 0.31) * 0.3
        case .stardust: 2.7 - min(0.7, v * 0.04)
        }
    }
}
