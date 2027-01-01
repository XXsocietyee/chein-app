import CoreGraphics
import Foundation

/// 纸本的桌面：一块饱和的朱红，很淡、很宽的等高线。离这条路线一样远的地方连成一圈，每条路线都不同。
enum SRPassportPaperDesk {
    private typealias Kit = SRPassportPaperKit

    /// 路线放进屏幕，方向不变；站上没有坐标就排成一条弯的。
    static func route(_ t: SRPassportContent, _ w: Double, _ h: Double, _ seed: Int) -> [CGPoint] {
        let known = t.stops.compactMap(\.point), all = known.count == t.stops.count ? known : t.stops.indices.map { CGPoint(x: sin(Double($0) * 1.25 + Double(seed % 7)) * 120, y: Double($0) * 110) }
        let xs = all.map { Double($0.x) }, ys = all.map { Double($0.y) }
        guard let a = xs.min(), let b = xs.max(), let c = ys.min(), let d = ys.max() else { return [] }
        let k = b - a + d - c > 0 ? min(w * 0.7 / max(1e-9, b - a), h * 0.72 / max(1e-9, d - c)) : 1
        return zip(xs, ys).map { CGPoint(x: ($0 - (a + b) / 2) * k + w / 2, y: ($1 - (c + d) / 2) * k + h / 2) }
    }

    static func distance(_ x: Double, _ y: Double, _ route: [CGPoint]) -> Double {
        guard let first = route.first else { return hypot(x, y) }
        var best = hypot(x - first.x, y - first.y)
        for (a, b) in zip(route, route.dropFirst()) {
            let dx = Double(b.x - a.x), dy = Double(b.y - a.y), px = x - Double(a.x), py = y - Double(a.y), u = Kit.clamp((px * dx + py * dy) / max(1e-3, dx * dx + dy * dy))
            best = min(best, hypot(px - dx * u, py - dy * u))
        }
        return best
    }

    static func draw(_ t: SRPassportContent, _ w: Double, _ h: Double, _ scale: Double, _ seed: Int) -> CGImage {
        let c = Kit.canvas(w, h, scale), points = route(t, w, h, seed), z = Double(seed % 97), step = 5.0
        // 中间亮，四周深，加一点点抖动，不出色带
        Kit.shade(c) { px, py in
            let a = ((Double(px) + 0.5) / scale / w - 0.5) * 0.95, b = (Double(py) + 0.5) / scale / h - 0.42, e = a * a + b * b, v = 1.05 - 0.95 * e / (e + 0.55), deep = pow(v, 1.7)
            let shake = (SRPassportStardustInk.hash(Double(px), Double(py)) - 0.5) / 255
            return SIMD4(0.878 * v + shake, 0.271 * deep + shake, 0.173 * deep + shake, 1)
        }
        let columns = Int((w / step).rounded(.up)) + 1, rows = Int((h / step).rounded(.up)) + 1
        var far = (0..<columns * rows).map { at -> Double in
            let x = Double(at % columns) * step, y = Double(at / columns) * step
            return distance(x, y, points) + sin(x * 0.017 + z) * 16 + sin(y * 0.013 + x * 0.006 + z * 2) * 20
        }
        for _ in 0..<3 { far = soften(soften(far, columns, rows, 1, columns), columns, rows, columns, rows) }
        let sorted = far.sorted(), low = sorted[0], high = sorted[sorted.count - 1], lines = CGMutablePath()
        for l in 1..<11 {
            let u = Double(l) / 11, level = (sorted[Int(u * Double(sorted.count - 1))] + low + (high - low) * u * 0.8) / 2 + 1e-4
            for j in 0..<rows - 1 { for i in 0..<columns - 1 {
                let at = j * columns + i, a = far[at] - level, b = far[at + 1] - level, d = far[at + columns + 1] - level, e = far[at + columns] - level, x = Double(i), y = Double(j)
                var cuts: [CGPoint] = []
                func cut(_ u: Double, _ v: Double) { cuts.append(CGPoint(x: u * step, y: v * step)) }
                if a * b < 0 { cut(x + a / (a - b), y) }
                if b * d < 0 { cut(x + 1, y + b / (b - d)) }
                if d * e < 0 { cut(x + e / (e - d), y + 1) }
                if e * a < 0 { cut(x, y + a / (a - e)) }
                for k in stride(from: 0, to: cuts.count - 1, by: 2) { lines.move(to: cuts[k]); lines.addLine(to: cuts[k + 1]) }
            } }
        }
        c.setLineCap(.round)
        Kit.stroke(c, lines, Kit.rgb(255, 176, 140, 0.17), 2)
        return c.makeImage()!
    }

    /// 沿一个方向抹匀，前后各两格。
    private static func soften(_ from: [Double], _ columns: Int, _ rows: Int, _ step: Int, _ length: Int) -> [Double] {
        from.indices.map { at in
            let place = step == 1 ? at % columns : at / columns
            var sum = 0.0
            for delta in -2...2 {
                let sample = min(length - 1, max(0, place + delta))
                sum += from[at + (sample - place) * step]
            }
            return sum / 5
        }
    }
}
