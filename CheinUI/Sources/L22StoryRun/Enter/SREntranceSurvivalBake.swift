#if canImport(UIKit)
import Foundation

/// 进场要的底子：撕口走向和水渍的种子、能平铺的噪声、雨。只跟页面有关，跟封面无关。
enum SREntranceSurvivalBake {
    /// 网页 bake.py 那份随机数：先是撕口走向横竖各四层噪声的格子（9×5、15×8、28×14、41×20），再是 89 滴雨、130 道墨，各四个数。换种子撕口就变样了。
    static let seed: [Float] = Data(base64Encoded: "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")!.map { Float($0) / 255 }

    /// 网页的 rng(seed)，一个数不差。
    static func random(_ seed: UInt32) -> () -> Double {
        var a = seed
        return {
            a = a &+ 0x6D2B79F5
            var t = (a ^ (a >> 15)) &* (1 | a)
            t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
            return Double(t ^ (t >> 14)) / 4294967296
        }
    }

    /// 256 见方，四边接得上：r 大块，g 细碎，b 裂缝，a 白噪声。
    static func noise() -> [UInt8] {
        let n = 256, next = random(9)
        func layer(_ f: Int) -> [Double] {
            let g = (0..<f * f).map { _ in next() }
            var out = [Double](repeating: 0, count: n * n)
            for y in 0..<n {
                let v = Double(y) / Double(n) * Double(f), j = Int(v), b = (j + 1) % f, q = v - Double(j), w = q * q * (3 - 2 * q)
                for x in 0..<n {
                    let h = Double(x) / Double(n) * Double(f), i = Int(h), a = (i + 1) % f, p = h - Double(i), u = p * p * (3 - 2 * p)
                    let top = g[j * f + i] * (1 - u) + g[j * f + a] * u, low = g[b * f + i] * (1 - u) + g[b * f + a] * u
                    out[y * n + x] = top * (1 - w) + low * w
                }
            }
            return out
        }
        func byte(_ v: Double) -> UInt8 { UInt8(min(1, max(0, v)) * 255) }
        func sum(_ i: Int, _ parts: [([Double], Double)]) -> Double { parts.reduce(0) { $0 + $1.0[i] * $1.1 } }
        let l = [4, 8, 16, 32, 64, 128].map(layer), r = [6, 12, 24].map(layer)
        let big = [(l[0], 0.42), (l[1], 0.27), (l[2], 0.17), (l[3], 0.09), (l[4], 0.05)], fine = [(l[2], 0.4), (l[3], 0.3), (l[4], 0.2), (l[5], 0.1)], crack = [(r[0], 0.55), (r[1], 0.3), (r[2], 0.15)]
        var out: [UInt8] = []
        out.reserveCapacity(n * n * 4)
        for i in 0..<n * n {
            out.append(byte((sum(i, big) - 0.5) * 1.7 + 0.5)); out.append(byte((sum(i, fine) - 0.5) * 1.7 + 0.5))
            out.append(byte(1 - min(1, abs(sum(i, crack) - 0.5) * 9))); out.append(byte(next()))
        }
        return out
    }

    /// 每一丝在哪、起点、远近。
    static func rain() -> [SIMD4<Float>] {
        let next = random(5)
        return (0..<90).map { _ in
            let x = next(), y = next(), z = pow(next(), 1.8)
            return SIMD4(Float(x), Float(y), Float(z), 0)
        }
    }
}
#endif
