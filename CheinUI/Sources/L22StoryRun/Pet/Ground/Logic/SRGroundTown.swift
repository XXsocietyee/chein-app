import Foundation

/// 网页那只骰子似的随机数：同一个种子，两边撕出来的纸、立起来的房子一样。
struct SRGroundDice {
    private var state: UInt32
    init(_ seed: UInt32) { state = seed }
    mutating func roll() -> Double {
        state &+= 0x6D2B_79F5
        var t = (state ^ (state >> 15)) &* (1 | state)
        t = (t &+ ((t ^ (t >> 7)) &* (61 | t))) ^ t
        return Double(t ^ (t >> 14)) / 4_294_967_296
    }
}

/// 纸里看得见的一根长纤维，画在 1024 见方、四边接得上的一张透明图里。
struct SRGroundStrand: Equatable {
    var x: Double, y: Double, length: Double, angle: Double, bend: Double, width: Double, alpha: Double, isPale: Bool
    static let side = 1024.0

    static func all(isLight: Bool) -> [SRGroundStrand] {
        var r = SRGroundDice(77)
        return (0..<620).map { _ in
            let long = r.roll() < 0.3, length = long ? 70 + r.roll() * 150 : 14 + r.roll() * 40, angle = r.roll() * 6.28, bend = (r.roll() - 0.5) * 1.5
            let x = r.roll() * side, y = r.roll() * side, pale = r.roll() >= 0.6, alpha = 0.22 + r.roll() * (isLight ? 0.4 : 0.34)
            return SRGroundStrand(x: x, y: y, length: length, angle: angle, bend: bend, width: long ? 1 + r.roll() * 1.3 : 0.9 + r.roll() * 0.9, alpha: alpha, isPale: pale)
        }
    }
}

/// 纸本远处那座城：每一座是一张纸从中间折一道立住，两面一明一暗。三排，远的先画。
struct SRGroundTown: Equatable {
    /// 三角形的一个角。u 是沿着这张纸走了多远，top 是这一处的纸有多高。
    struct Corner: Equatable { var x: Double, y: Double, distance: Double, isLit: Bool, u: Double, top: Double, id: Double, row: Int }

    static let corners: [Corner] = {
        var r = SRGroundDice(41), out: [Corner] = []
        func wall(_ a: (x: Double, distance: Double, top: Double, u: Double), _ b: (x: Double, distance: Double, top: Double, u: Double), lit: Bool, id: Double, row: Int) {
            for (p, up) in [(a, false), (b, false), (b, true), (a, false), (b, true), (a, true)] {
                out.append(Corner(x: p.x, y: up ? p.top : 0, distance: p.distance, isLit: lit, u: p.u, top: p.top, id: id, row: row))
            }
        }
        for (row, line) in [(96.0, 5.0, 15.0, 21.0), (74, 4.4, 9, 16), (55, 3.6, 5, 10.5)].enumerated() {
            let (far, wide, low, high) = line
            var x = -far * 0.42
            while x < far * 0.42 {
                let left = wide * (0.6 + r.roll() * 0.6), right = wide * (0.6 + r.roll() * 0.6), shape = r.roll()
                // 中间矮、两边高，把路让出来。
                let middle = abs(x + left) / far, share = min(1.15, row == 2 ? 0.45 + 1.7 * middle : 0.7 + 0.9 * middle)
                let top = (low + (high - low) * r.roll()) * share, side = shape < 0.4 ? top * 0.8 : shape < 0.7 ? top : top * 0.9
                let back = far - r.roll() * 3, front = back - (1.4 + r.roll() * 2.2), id = r.roll() * 99
                let fold = (x: x + left, distance: front, top: top, u: left)
                wall((x, back, side, 0), fold, lit: true, id: id, row: row)
                wall(fold, (x + left + right, back, shape < 0.7 ? side : top * 0.72, left + right), lit: false, id: id + 1, row: row)
                x += left + right + (r.roll() < 0.3 ? wide * 0.5 : -0.4)
            }
        }
        return out
    }()
}
