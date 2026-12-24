import Foundation

/// 星尘印模的侧影：车出来的一件钢，一层层圆片摞起来。照 book-stardust.js 的 LATHE，半径以印的半径为 1，高按页宽 360 算。
enum SRPassportLathe {
    struct Layer: Equatable { var radius: Double, next: Double, isTop: Bool, high: Double }
    private static let profile: [(high: Double, radius: Double)] = [(0, 0.985), (1.5, 1), (9, 1), (12, 0.95), (14, 0.84), (15.5, 0.82), (16, 0.40), (19, 0.31), (30, 0.24), (40, 0.25), (46, 0.33), (50, 0.39), (57, 0.40), (60, 0.37), (62, 0.30)]
    private static func radius(_ z: Double) -> Double {
        var i = 1
        while i < profile.count - 1, profile[i].high < z { i += 1 }
        let a = profile[i - 1], b = profile[i]
        return SRPassportEase.mix(a.radius, b.radius, SRPassportEase.clamp((z - a.high) / (b.high - a.high)))
    }
    /// 从底往上。next 是上面那层的半径；上面收进去了，这一层就露出一圈朝上的面。
    static let layers: [Layer] = (0...77).map { i in
        let z = Double(i) * 0.8, r = radius(z), next = i < 77 ? radius(z + 0.8) : 0
        return Layer(radius: r, next: next, isTop: i == 77 || next < r - 0.012, high: z)
    }
}

/// 木章、铁章：座、颈、柄三件各一张图，抬起来的时候各挪各的，柄比座错开得更多，还往右边歪一点。照 seal.js 的 set(h)，印面 144 宽。
enum SRPassportCarved {
    /// 一件画在多大一格里，正中是落点。
    static let tile = 176.0
    /// 正中挪多少、放大多少；颈是斜的：从 pivot 那一行起，每往上一格往右挪 -shear。
    struct Piece: Equatable { var x: Double, y: Double, wide: Double, tall: Double, shear = 0.0, pivot = 0.0 }

    static func pieces(lift h: Double) -> [Piece] {
        let sa = sin(24 * Double.pi / 180), u = max(0, h), a = SRPassportEase.mix(0.27, 0.6, min(u, 1.4)), k = 1.045 + u * 0.125, by = 2.5 - u * 62 * a
        let len = 44 * sa, q = 1 + 66 * (a - sa) / len, foot = -22 * sa, z = 80.0, big = k * (1 + z * u * 0.0007), top = -z * sa
        return [Piece(x: 0, y: by, wide: k, tall: k),
                Piece(x: 0, y: by + foot * (1 - k * q), wide: k, tall: k * q, shear: -66 * u * 0.07 / len, pivot: foot),
                Piece(x: z * u * 0.07, y: by - z * (a - sa) * k + top * (1 - big), wide: big, tall: big)]
    }
}
