import Foundation

typealias SRPassportPoint = SIMD3<Double>

/// 页有多大、摆在哪、从哪儿看。单位是点：中缝在 y = 0，上页为负，x 从页的正中算，z 朝着人。照 book.js 的 size、pose、fit。
struct SRPassportCamera: Equatable {
    /// 三行。
    struct Turn: Equatable {
        var x: SRPassportPoint, y: SRPassportPoint, z: SRPassportPoint
        func callAsFunction(_ p: SRPassportPoint) -> SRPassportPoint { .init((x * p).sum(), (y * p).sum(), (z * p).sum()) }
        static func * (a: Turn, b: Turn) -> Turn {
            func row(_ r: SRPassportPoint) -> SRPassportPoint { b.x * r.x + b.y * r.y + b.z * r.z }
            return Turn(x: row(a.x), y: row(a.y), z: row(a.z))
        }
        var columns: [SRPassportPoint] { [.init(x.x, y.x, z.x), .init(x.y, y.y, z.y), .init(x.z, y.z, z.z)] }
    }
    static let eye = 1250.0, radian = Double.pi / 180
    /// 摊开以后上片还翘着几度；翻过去的纸比它再低一点，压在上面。
    static let tilt = 7.0, top = 180 - tilt - 0.6
    /// 印在下页的哪里（页宽、页高的倍数），半径是页宽的几倍。
    static let seal = (x: 0.683, y: 0.455, r: 0.225)

    let screen: (width: Double, height: Double), width: Double, height: Double, edge: Double
    /// 摊开、合着时的放大和中心。
    private(set) var open = (scale: 1.0, x: 0.0, y: 0.0), shut = (scale: 1.0, x: 0.0, y: 0.0)
    private(set) var title = 0.0

    static func == (a: Self, b: Self) -> Bool { a.screen == b.screen }

    init(width sw: Double, height sh: Double) {
        let head = 118.0, foot = 96.0, small = sh < 700
        screen = (sw, sh)
        width = max(1, min(sw * 0.92, (sh - head - 40) / (2 / 1.63 + 0.1))); height = width / 1.63; edge = width * 0.013
        let w = width / 2 + edge, h = height + edge, a = Self.tilt * Self.radian, W = width
        func box(_ turn: Turn, _ points: [SRPassportPoint], _ s: Double = 1) -> (left: Double, right: Double, top: Double, bottom: Double) {
            let q = points.map { Self.project($0, turn, s) }
            return (q.map(\.x).min()!, q.map(\.x).max()!, q.map(\.y).min()!, q.map(\.y).max()!)
        }
        let low: [SRPassportPoint] = [.init(-w, h, -13), .init(w, h, -13), .init(w, 0, -13), .init(-w, 0, -13)]
        let all = low + [Self.fold(-w, h, 0, a), Self.fold(w, h, 0, a)], photos = [Self.fold(-W * 0.46, W * 0.67, 2, a), Self.fold(W * 0.46, W * 0.67, 2, a)]
        let flat = Self.turn(1), b1 = box(flat, all), p1 = box(flat, photos).top
        let s = min(sw * 0.955 / (b1.right - b1.left), (sh - head - 66 - (small ? 34 : 60)) / (b1.bottom - p1), (sh - foot - head - (small ? 42 : 86)) / (b1.bottom - p1))
        let b = box(flat, all, s), top = box(flat, photos, s).top, y0 = head + (small ? 2 : 46) + 40, room = max(0, sh - y0 - (b.bottom - top) - 60) * 0.12
        open = (s, -(b.left + b.right) / 2, y0 + room - top - sh / 2)
        title = y0 + room - 46
        let b0 = box(Self.turn(0), [low[0], low[1], low[2], low[3], Self.fold(-w, h, -13, .pi), Self.fold(w, h, -13, .pi)]), s0 = sw * 0.84 / (b0.right - b0.left)
        shut = (s0, -(b0.left + b0.right) / 2 * s0, -(b0.top + b0.bottom) / 2 * s0 - sh * 0.01)
    }

    /// 0 合着时的角度，1 摊开时的角度。
    static func turn(_ v: Double) -> Turn {
        let t = (24 - 5 * v) * radian, y = (6 - 2.8 * v) * radian, z = (-4.5 + 3.9 * v) * radian
        let tilt = Turn(x: .init(1, 0, 0), y: .init(0, cos(t), -sin(t)), z: .init(0, sin(t), cos(t)))
        let side = Turn(x: .init(cos(y), 0, -sin(y)), y: .init(0, 1, 0), z: .init(sin(y), 0, cos(y)))
        return Turn(x: .init(cos(z), -sin(z), 0), y: .init(sin(z), cos(z), 0), z: .init(0, 0, 1)) * (tilt * side)
    }
    static func project(_ p: SRPassportPoint, _ turn: Turn, _ scale: Double) -> (x: Double, y: Double) {
        let v = turn(p) * scale, w = 1 - v.z / eye
        return (v.x / w, v.y / w)
    }
    /// 上片上的一点：离中缝 v、离纸面 h，上片张开 angle 弧度。
    static func fold(_ x: Double, _ v: Double, _ h: Double, _ angle: Double) -> SRPassportPoint {
        .init(x, -v * cos(angle) + h * sin(angle), v * sin(angle) + h * cos(angle))
    }
    private static let settled = turn(1)
    /// 摊平停住的时候，页上一点在屏幕的哪里。
    func onScreen(_ p: SRPassportPoint) -> (x: Double, y: Double) {
        let q = Self.project(p, Self.settled, open.scale)
        return (q.x + open.x + screen.width / 2, q.y + open.y + screen.height / 2)
    }

    /// 票夹正中那张票（core.js 的 hand().ticket）：合上的护照退到它背后。
    var ticket: (x: Double, y: Double, width: Double, height: Double) {
        let w = min(300, 300 * screen.width / 390, (screen.height - 248) / 1.5), h = w * 1.5
        return ((screen.width - w) / 2, min(max(screen.height / 2 - h * 0.478, 148), screen.height - h - 100), w, h)
    }
}

/// 翻过去的一张纸：从中缝长出来的一段圆弧。
struct SRPassportLeaf: Equatable {
    /// 正面是哪个跨页的下页，背面是哪个跨页的上页。
    var front: Int, back: Int
    /// 平均几度、弯多少（弧度，正的是外沿走在前面）、往哪边偏。
    var turn: Double, bend = 0.0, twist = 0.0, isResting = false

    /// 弯得再多，外沿也不穿过桌面。
    static func bend(_ b: Double, turn m: Double) -> Double {
        let k = min(1.15, 2 * min(m, SRPassportCamera.top - m) * SRPassportCamera.radian)
        return SRPassportEase.clamp(b, -k, k)
    }
    /// 中缝那头的角度，度。
    var root: Double { turn - bend / 2 / SRPassportCamera.radian }
    /// 离中缝 v、横着 x 的那一点。
    func point(_ v: Double, x: Double, page: (width: Double, height: Double)) -> SRPassportPoint {
        let k = bend / page.height * (1 + twist * x / (page.width / 2)), t = root * SRPassportCamera.radian, a = t + k * v
        return abs(k) < 1e-6 ? .init(x, cos(t) * v, sin(t) * v) : .init(x, (sin(a) - sin(t)) / k, (cos(t) - cos(a)) / k)
    }
}

/// 空中那几张纸落下来的影子：到离中缝多远、多软、多深。
struct SRPassportShade: Equatable {
    var reach = 0.0, soft = 1.0, deep = 0.0
    static func cast(_ leaves: [SRPassportLeaf], page: (width: Double, height: Double)) -> (low: Self, top: Self) {
        var low = Self(), top = Self()
        for leaf in leaves where !leaf.isResting {
            let e = leaf.point(page.height, x: 0, page: page), f = min(1, e.z / (page.height * 0.12)), s = e.y + 0.97 * e.z, u = -(e.y + 0.3 * e.z)
            if s > 0, 0.46 * f > low.deep { low = Self(reach: s, soft: page.height * 0.05 + e.z * 0.26, deep: 0.46 * f) }
            if u > 0, 0.5 * f > top.deep { top = Self(reach: u, soft: page.height * 0.04 + e.z * 0.3, deep: 0.5 * f) }
        }
        return (low, top)
    }
}
