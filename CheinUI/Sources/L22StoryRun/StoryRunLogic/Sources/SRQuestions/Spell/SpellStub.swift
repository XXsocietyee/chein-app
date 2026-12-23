import Foundation
import SRCore

/// 一格里的缺口：椭圆加毛边，照 kinds/spell/kind.js 的 dist、build。坐标是画面里的两倍像素。
public struct QZSpellGap: Equatable, Sendable {
    /// 没有残字的格子，缺口偏在哪边按第几格轮，不看字。
    static let offsets: [(Double, Double)] = [(-0.1, 0.1), (0.1, 0.1), (0.08, -0.08), (-0.08, -0.1), (0, 0.12), (0.12, 0), (-0.12, 0), (0, -0.1)]
    static let wide = 0.152, tall = 0.14
    let x: Int, y: Int, width: Int, height: Int, order: Int, shiftX: Double, shiftY: Double

    init(x: Int, y: Int, width: Int, height: Int, order: Int, shiftX: Double, shiftY: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height; self.order = order; self.shiftX = shiftX; self.shiftY = shiftY
    }
    init(_ layout: QZSpellLayout, _ i: Int) {
        let cell = layout.cells[i], f = cell.frame, c = layout.canvas, o = Self.offset(cell, i)
        x = Int(((f.x - c.x) * 2).rounded()); y = Int(((f.y - c.y) * 2).rounded())
        width = Int((f.width * 2).rounded()); height = Int((f.height * 2).rounded())
        order = i; shiftX = o.0; shiftY = o.1
    }
    static func offset(_ cell: QZSpellLayout.Cell, _ i: Int) -> (Double, Double) {
        if let o = cell.stub?.o, o.count == 2 { return (o[0], o[1]) }
        return offsets[i % offsets.count]
    }
    /// 小于 1 就在缺口里。
    func far(_ px: Int, _ py: Int) -> Double {
        let dx = Double(px - x) / Double(width) - 0.5 - shiftX, dy = Double(py - y) / Double(height) - 0.5 - shiftY
        let rough = Double(QZSpellGrain.shared.cloud(Double(px) * 1.1 + Double(order) * 97, Double(py) * 1.1)) - 0.5
        return (dx * dx / Self.wide + dy * dy / Self.tall).squareRoot() + rough * 0.62
    }
    func contains(_ px: Int, _ py: Int) -> Bool { px >= x && py >= y && px < x + width && py < y + height && far(px, py) < 1 }
}

public extension QZStub {
    /// 服务器切残字用的那个椭圆比缺口小一圈。
    static let keep = 0.94

    /// 残字的墨形：和写别的字同一个算法，量出来的框换成 `box`。奇偶填充，边上按盖住多少算。
    func ink(width: Int, height: Int, stretch: Bool) -> [Float] {
        var out = [Float](repeating: 0, count: max(0, width * height))
        guard width > 0, height > 0 else { return out }
        let fit = place(width: width, height: height, stretch: stretch), lines = 8, share = Float(1) / Float(lines)
        // 每条横线上有哪些边穿过
        var hits = [[Double]](repeating: [], count: height * lines)
        for ring in d {
            let n = ring.count / 2
            for k in 0..<n {
                let m = (k + 1) % n
                var x0 = fit.midX + (ring[k * 2] - fit.boxX) * fit.scaleX, y0 = (fit.midY + (ring[k * 2 + 1] - fit.boxY) * fit.scaleY) * Double(lines)
                var x1 = fit.midX + (ring[m * 2] - fit.boxX) * fit.scaleX, y1 = (fit.midY + (ring[m * 2 + 1] - fit.boxY) * fit.scaleY) * Double(lines)
                if y0 == y1 { continue }
                if y0 > y1 { swap(&x0, &x1); swap(&y0, &y1) }
                let from = max(0, (y0 - 0.5).rounded(.up)), to = min(Double(hits.count), (y1 - 0.5).rounded(.up))
                guard from < to else { continue }
                for row in Int(from)..<Int(to) { hits[row].append(x0 + (x1 - x0) * (Double(row) + 0.5 - y0) / (y1 - y0)) }
            }
        }
        for row in hits.indices where hits[row].count > 1 {
            let xs = hits[row].sorted(), base = row / lines * width
            var k = 0
            while k + 1 < xs.count {
                let a = min(Double(width), max(0, xs[k])), b = min(Double(width), max(0, xs[k + 1]))
                k += 2
                guard b > a else { continue }
                let first = Int(a), last = min(width - 1, Int(b))
                for x in first...last {
                    let cover = min(b, Double(x + 1)) - max(a, Double(x))
                    if cover > 0 { out[base + x] += Float(cover) * share }
                }
            }
        }
        for i in out.indices where out[i] > 1 { out[i] = 1 }
        return out
    }

    /// 这一点的笔画是不是服务器切掉的：这里只能由放上来的字补。`x`、`y` 是格子里的像素。
    func isCut(_ x: Int, _ y: Int, width: Int, height: Int, stretch: Bool) -> Bool {
        let w = Double(width), h = Double(height), plain = place(width: width, height: height, stretch: false), fit = place(width: width, height: height, stretch: stretch)
        let kx = fit.scaleX / plain.scaleX, ky = fit.scaleY / plain.scaleY
        let dx = (Double(x) + 0.5 - w / 2) / (w * kx) - o[0], dy = (Double(y) + 0.5 - h / 2) / (h * ky) - o[1]
        return dx * dx / QZSpellGap.wide + dy * dy / QZSpellGap.tall < Self.keep * Self.keep
    }

    private struct Place { var midX: Double, midY: Double, boxX: Double, boxY: Double, scaleX: Double, scaleY: Double }
    private func place(width: Int, height: Int, stretch: Bool) -> Place {
        let w = Double(width), h = Double(height), em = h * QZSpellFit.size / 1000
        let k = QZSpellFit.scale(inkWidth: (box[2] - box[0]) * em, inkHeight: (box[3] - box[1]) * em, width: w, height: h, stretch: stretch)
        return Place(midX: w / 2, midY: h / 2, boxX: (box[0] + box[2]) / 2, boxY: (box[1] + box[3]) / 2, scaleX: em * k.x, scaleY: em * k.y)
    }
}
