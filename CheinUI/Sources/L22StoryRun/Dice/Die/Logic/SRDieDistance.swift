import Foundation

/// 把一个数字的黑白图变成距离图：里面是正的，外面是负的。放大不糊，还能算刻痕、透光、两个数之间怎么变。
enum SRDieDistance {
    /// 一格多大，和网页一样；数字面上 1 个单位是 200 格点。
    static let width = 128, height = 160, spread = 32.0

    /// coverage：每格 0…255 的盖住程度，从上到下、从左到右。
    static func field(_ coverage: [UInt8], width w: Int = width, height h: Int = height) -> [UInt8] {
        guard w > 0, h > 0, coverage.count == w * h else { return [] }
        var inside = [Double](repeating: 0, count: w * h), outside = inside
        for i in 0..<(w * h) {
            let v = Double(coverage[i]) / 255
            outside[i] = v >= 1 ? 0 : v <= 0 ? 1e20 : pow(max(0, 0.5 - v), 2)
            inside[i] = v <= 0 ? 0 : v >= 1 ? 1e20 : pow(max(0, v - 0.5), 2)
        }
        transform(&outside, w, h)
        transform(&inside, w, h)
        return (0..<(w * h)).map { i in
            UInt8(min(255, max(0, (127.5 + (inside[i].squareRoot() - outside[i].squareRoot()) / spread * 127.5).rounded())))
        }
    }

    /// 平方距离变换，横一遍竖一遍（Felzenszwalb）。
    private static func transform(_ g: inout [Double], _ w: Int, _ h: Int) {
        let n = max(w, h)
        var f = [Double](repeating: 0, count: n), v = [Int](repeating: 0, count: n), z = [Double](repeating: 0, count: n + 1)
        func run(_ g: inout [Double], _ o: Int, _ step: Int, _ m: Int) {
            for i in 0..<m { f[i] = g[o + i * step] }
            var k = 0
            v[0] = 0; z[0] = -.infinity; z[1] = .infinity
            for q in 1..<max(1, m) {
                var s = 0.0
                while true {
                    let r = v[k]
                    s = (f[q] - f[r] + Double(q * q - r * r)) / Double(2 * q - 2 * r)
                    if s <= z[k] && k > 0 { k -= 1 } else { break }
                }
                k += 1
                v[k] = q; z[k] = s; z[k + 1] = .infinity
            }
            k = 0
            for q in 0..<m {
                while z[k + 1] < Double(q) { k += 1 }
                let r = v[k]
                g[o + q * step] = f[r] + Double((q - r) * (q - r))
            }
        }
        for x in 0..<w { run(&g, x, w, h) }
        for y in 0..<h { run(&g, y * w, 1, w) }
    }
}
