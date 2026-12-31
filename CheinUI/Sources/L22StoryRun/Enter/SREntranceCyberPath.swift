import Foundation

/// 城市进场的时间表、镜头、十二栋楼的位置，照网页 in-cyber.js 逐项搬。
/// 单位是米：x 右、y 往里、z 高，原点是停下来时脚下那一点。毫秒数以外没有别的钟，倒着给就倒着放。
enum SREntranceCyberPath {
    static let open = 440.0, rise = 880.0, step = 210.0, stand = 640.0, pass = 2070.0, door = 2250.0
    /// 门框刚好全部出画的那一刻。
    static let join = 2370.0
    static let back = 2460.0, stride = 2900.0, rest = 4274.0, end = 4660.0
    static let eye = 1.6, wall = 36.0, near = 2.2, thick = 30.0
    /// 一米是掷骰那一屏的六个单位。
    static let units = 6.0

    static func mix(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }
    static func clamp(_ x: Double, _ a: Double, _ b: Double) -> Double { min(b, max(a, x)) }
    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let u = clamp((x - a) / (b - a), 0, 1)
        return u * u * (3 - 2 * u)
    }

    // MARK: 楼

    enum Material: Int { case red, grey, wash, tile, plaster, block, shutter, wood, roof, room, shopA, shopB, wire, spot, part, neon, flat }
    /// 一栋：side 左 -1 右 1；沿街从 y0 到 y1，两头离街心 x0、x1；墙多高、什么料、染成什么颜色。
    struct House { var side: Double, y0: Double, y1: Double, x0: Double, x1: Double, height: Double, wall: Material, tint: SIMD3<Double> }
    static let houses: [House] = [
        House(side: -1, y0: -35.1, y1: -29.5, x0: 2.75, x1: 2.45, height: 17.6, wall: .plaster, tint: SIMD3(0.50, 0.54, 0.47)),   // 老公房
        House(side: -1, y0: -29.5, y1: -23.2, x0: 3.35, x1: 2.95, height: 6.7, wall: .grey, tint: SIMD3(0.46, 0.49, 0.52)),       // 石库门
        House(side: -1, y0: -23.2, y1: -19.4, x0: 2.2, x1: 2.2, height: 13.6, wall: .flat, tint: SIMD3(0.10, 0.11, 0.12)),        // 玻璃门面
        House(side: -1, y0: -19.4, y1: -11.7, x0: 2.75, x1: 2.35, height: 11.2, wall: .wash, tint: SIMD3(0.58, 0.54, 0.46)),      // 骑楼
        House(side: -1, y0: -11.7, y1: -5.2, x0: 3.0, x1: 2.75, height: 5.7, wall: .wood, tint: SIMD3(0.52, 0.40, 0.34)),         // 木板楼
        House(side: -1, y0: -5.2, y1: 5, x0: 3.6, x1: 3.9, height: 7.6, wall: .shutter, tint: SIMD3(0.44, 0.52, 0.54)),           // 铁皮仓库
        House(side: 1, y0: -35.1, y1: -29.2, x0: 2.35, x1: 2.3, height: 10.4, wall: .red, tint: SIMD3(0.56, 0.48, 0.46)),         // 红砖小楼
        House(side: 1, y0: -29.2, y1: -22.7, x0: 3.25, x1: 3.15, height: 12.2, wall: .block, tint: SIMD3(0.50, 0.49, 0.46)),      // 正在修的
        House(side: 1, y0: -22.7, y1: -17.3, x0: 2.25, x1: 2.3, height: 4.2, wall: .plaster, tint: SIMD3(0.60, 0.50, 0.38)),      // 平房面馆
        House(side: 1, y0: -17.3, y1: -11.3, x0: 2.75, x1: 2.4, height: 16.2, wall: .wash, tint: SIMD3(0.50, 0.47, 0.42)),        // 水刷石大楼
        House(side: 1, y0: -11.3, y1: -5.2, x0: 2.3, x1: 2.3, height: 13.6, wall: .tile, tint: SIMD3(0.50, 0.54, 0.52)),          // 小瓷砖楼
        House(side: 1, y0: -5.2, y1: 5.2, x0: 3.7, x1: 3.9, height: 6.6, wall: .plaster, tint: SIMD3(0.56, 0.52, 0.44)),          // 带外楼梯的矮楼
    ]
    /// 街尽头横在路上的三栋。turn 是第几个掀起来。
    struct EndHouse { var x: Double, y: Double, width: Double, height: Double, turn: Int }
    static let ends = [EndHouse(x: -4.3, y: 13, width: 6.4, height: 15, turn: 1), EndHouse(x: 4.9, y: 16, width: 6.8, height: 21, turn: 2), EndHouse(x: 0.35, y: 30, width: 2.7, height: 34, turn: 0)]

    /// 尽头那栋转到几弧度：-1.56 是平躺在路上，立稳时过一点头再回来。
    static func tilt(at t: Double, turn: Int) -> Double {
        let q = clamp((t - rise - Double(turn) * step) / stand, 0, 1.5)
        if q >= 1.5 { return 0 }
        if q >= 1 { let v = (q - 1) / 0.5; return 0.045 * sin(v * .pi) * (1 - v) }
        let left = (1 - q) / 0.55
        return (1 - (q < 0.45 ? 2.2 * q * q : 1 - left * left * 0.5545)) * -1.56
    }
    /// 立稳以后窗才亮，先闪一下。
    static func lit(at t: Double, turn: Int) -> Double {
        let q = t - rise - Double(turn) * step - stand * 0.8
        return q < 0 ? 0 : q < 50 ? 0.7 : q < 90 ? 0.2 : smooth(90, 300, q) * 0.8 + 0.2
    }

    // MARK: 门

    /// 两扇门各推开几个点。
    static func gap(at t: Double) -> Double {
        t < open ? 1.7 * smooth(0, open, t) + 0.25 * smooth(0, 90, t) : 1.95 + 110 * pow(smooth(open - 60, 1980, t), 1.25)
    }
    /// 缝里的光多强。
    static func glare(at t: Double) -> Double {
        if t <= 0 { return 0 }
        if t <= 70 { return 0.35 * t / 70 }
        if t <= 130 { return mix(0.35, 0.2, (t - 70) / 60) }
        if t <= open { let u = 1 - (t - 130) / (open - 130); return mix(0.2, 1, 1 - u * u) }
        if t <= 1300 { return mix(1, 1.2, (t - open) / (1300 - open)) }
        return mix(1.2, 1.3, min(1, (t - 1300) / 800))
    }

    // MARK: 走

    /// 票夹页上票平常的位置，照网页 core.js。底下那一屏的镜头不知道真的票在哪，用它。
    static func ticket(in size: CGSize) -> CGRect {
        let w = Double(size.width), h = Double(size.height), tw = min(300, 300 * w / 390, (h - 248) / 1.5), th = tw * 1.5
        return CGRect(x: (w - tw) / 2, y: min(max(h / 2 - th * 0.478, 148), h - th - 100), width: tw, height: th)
    }

    /// 眼睛一路的 y，只跟屏幕大小和票的位置有关。三段在接口处位置、速度、快慢变化都接上。
    struct Walk {
        /// top、bottom 是票的上下沿，从屏幕正中量起；meter 是一米几个点，票底正好踩在地上；out 是离门多近时门框全部出画。
        let focal: Double, top: Double, bottom: Double, meter: Double, start: Double, y0: Double, out: Double
        private let p0: Double, v0: Double, p1: Double, v1: Double, pull: Double, k3: Double, k4: Double, k5: Double

        init(size: CGSize, ticket: CGRect, scale: Double = 2) {
            let w = Double(size.width), h = Double(size.height)
            func snap(_ v: Double) -> Double { (v * scale).rounded() / scale }
            let focal = 603 * max(0.72, h / 844), top = snap(Double(ticket.minY)) - h / 2, bottom = top + snap(Double(ticket.height)), meter = bottom / eye, start = focal / meter
            let out = min(-2 * top / h, 2 * bottom / h, 224 / w) * start - thick / meter - 0.01
            self.focal = focal; self.top = top; self.bottom = bottom; self.meter = meter; self.start = start; self.out = out
            y0 = -wall + thick / meter
            func far(_ t: Double) -> Double { Self.toDoor(t, start) }
            let s = join - pass, l = SREntranceCyberPath.stride - join, e = SREntranceCyberPath.stride
            p0 = -wall - far(pass); v0 = -(far(pass + 1) - far(pass - 1)) / 2; p1 = -wall - out
            pull = 2 * (p1 - p0 - v0 * s) / s / s
            v1 = v0 + pull * s
            let p2 = Self.toRest(e), v2 = (Self.toRest(e + 1) - Self.toRest(e - 1)) / 2, a2 = Self.toRest(e + 1) - 2 * p2 + Self.toRest(e - 1)
            let dp = p2 - p1 - v1 * l - pull * l * l / 2, dv = (v2 - v1 - pull * l) * l, da = (a2 - pull) * l * l
            k3 = 10 * dp - 4 * dv + da / 2; k4 = -15 * dp + 7 * dv - da; k5 = 6 * dp - 3 * dv + da / 2
        }
        private static func toDoor(_ t: Double, _ start: Double) -> Double {
            let q = clamp((t - 760) / (door - 760), 0, 1)
            return mix(start, near, q * q * (1.6 - 0.6 * q))
        }
        private static func toRest(_ t: Double) -> Double {
            (0.18 - wall - near) * pow(1 - pow(clamp((t - back) / (rest - back), 0, 1), 1.9), 2.9)
        }
        func at(_ t: Double) -> Double {
            if t <= pass { return -wall - Self.toDoor(t, start) }
            if t <= join { let x = t - pass; return p0 + v0 * x + pull * x * x / 2 }
            if t >= SREntranceCyberPath.stride { return Self.toRest(t) }
            let x = t - join, u = x / (SREntranceCyberPath.stride - join), bend = u * u * u * (k3 + u * (k4 + u * k5))
            return p1 + v1 * x + pull * x * x / 2 + bend
        }
    }

    /// 这一刻的光、雾、雨。far 是还剩几成路；calm 到 1 就只剩掷骰那一屏自己。
    struct Air {
        var y = 0.0, bob = 0.0, rise = 0.0, far = 1.0
        var glow = 0.0, spread = 0.0, night = 0.0, clear = 0.0, fog = 0.0
        var calm = 0.0, wet = 0.0, rain = 0.0, slant = 0.0
        /// 灯下那几样从雨雾里显出来几成，灯柱几成。
        var shown = 0.0, lamp = 0.0
    }
    static func air(at t: Double, walk: Walk, camera: DGCamera) -> Air {
        let y = walk.at(t)
        var a = Air(y: y)
        guard t >= join else {
            a.glow = 0.5; a.spread = mix(0.24, 0.34, smooth(500, 2000, t)); a.night = 0.95; a.clear = -wall - y + 10; a.fog = 0.011
            a.wet = 1; a.rain = 0.9 * smooth(250, 800, t)
            return a
        }
        let far = clamp(-y / wall, 0, 1), k = smooth(join, SREntranceCyberPath.stride, t), calm = 1 - smooth(0, 0.26, far)
        a.far = far; a.calm = calm
        a.rise = (camera.height / 2 - camera.horizon) * (1 - smooth(0, 0.92, far))
        a.bob = k * 0.016 * sin(y * 0.42) * smooth(0.02, 0.2, far) * smooth(1, 0.8, far)
        a.glow = mix(0.5, 0.46 * (1 - calm), k); a.spread = mix(0.2, 0.34, smooth(0.3, 1, far)); a.night = mix(0.95, 1 - 0.3 * calm, k)
        a.clear = mix(-wall - y + 10, 5, k); a.fog = mix(0.011, 0.026, k)
        a.wet = smooth(0, 0.17, far)
        a.rain = mix(0.9, smooth(0.02, 0.2, far) * mix(0.8, 1.5, smooth(0.5, 1, far)), k); a.slant = k * 0.75 * smooth(0.25, 0.85, far)
        a.shown = smooth(join, join + 380, t); a.lamp = smooth(0.03, 0.22, far) * a.shown
        return a
    }

    /// 真的掷骰屏缩到多小、挪到哪，阿蓬的脚才正好踩在街上它该在的地方。以屏幕正中为准，单位是点。
    struct Lens: Equatable { var scale = 1.0, y = 0.0 }
    static func lens(at t: Double, size: CGSize) -> Lens {
        guard t < rest else { return Lens() }
        let camera = DGCamera(width: Double(size.width), height: Double(size.height))
        let a = air(at: t, walk: Walk(size: size, ticket: ticket(in: size)), camera: camera)
        // 短屏的场地镜头有最小焦距。开门前按实际屏高取景，门开时已对齐场地。
        let fit = min(1, (603 * camera.height / 844) / camera.focal)
        let home = camera.distance(atScreenY: camera.line(0.4)) * mix(fit, 1, smooth(0, open, t))
        let away = home - units * a.y, scale = home / away
        let half = camera.height / 2, horizon = half - a.rise
        return Lens(scale: scale, y: horizon + scale * (half - camera.horizon) - half + units * a.bob * camera.focal / away)
    }
}
