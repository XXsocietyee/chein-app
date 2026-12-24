import CoreGraphics
import Foundation

/// 纸本进场的时间表和镜头，数全部照网页定稿 in-paper.js。只看时间，倒着给也对。
/// 卡宽 10、长 15，折线在 y=0、z=0；1 个卡的单位等于掷骰屏的 7 个单位。
enum SREntrancePaperPath {
    /// fall：抬起停住以后开始翻；stand：卡立住；inside：镜头进门，一直往里走；hand：网页前后两半在这儿交接，门框刚好出画；
    /// open：掷骰屏该开始演了，这一层也从这儿让开；length：镜头停稳，全透明。
    static let fall = 440.0, stand = 1400.0, inside = 2050.0, hand = 3000.0, open = 4240.0, length = 4500.0
    static let unit = 7.0, cardWidth = 10.0, cardLength = 15.0
    /// 票的圆角，照网页那张票的比例。
    static let corner = cardWidth * 28 / 300

    static func mix(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }
    static func clamp(_ x: Double, _ a: Double = 0, _ b: Double = 1) -> Double { min(b, max(a, x)) }
    static func smooth(_ x: Double, _ a: Double, _ b: Double) -> Double { let u = clamp((x - a) / (b - a)); return u * u * (3 - 2 * u) }

    // MARK: 折

    /// 卡开了多少度：先抬 17 度停住，再慢慢翻，越过折线自己往下掉，立住时回弹一下。
    static func fold(at t: Double) -> Double {
        if t < fall { return 17 * (1 - pow(1 - clamp(t / 320), 3)) }
        if t < stand { return 17 + 73 * pow((t - fall) / (stand - fall), 2.7) }
        let bounce = sin(clamp((t - stand) / 150, 0, 2) * .pi)
        return 90 - 5 * bounce * bounce * exp(-(t - stand) / 170)
    }

    /// 树和云晚半拍，各是一根软弹簧。先算成一张表，倒着放才对得上。
    private static func spring(_ speed: Double, _ damping: Double, _ pull: Double) -> [Double] {
        let w = speed * 6.2832, step = 1.0 / 240, d = 1000.0 / 240
        var out = [0.0], x = 0.0, v = 0.0
        for i in 1...640 {
            let t = Double(i) * d, bend = fold(at: t + d) - 2 * fold(at: t) + fold(at: t - d)
            let push = t < fall ? 0 : clamp(bend * .pi / 180 / step / step, -900, 60)
            v += (-w * w * x - 2 * damping * w * v - push * pull) * step
            x += v * step
            out.append(x)
        }
        return out
    }
    private static let trees = spring(2.3, 0.24, 0.55), clouds = spring(1.45, 0.26, 0.22)
    static func sway(at t: Double) -> (tree: Double, cloud: Double) {
        let u = clamp(t * 0.24, 0, 639), i = Int(u), f = u - Double(i)
        return (mix(trees[i], trees[i + 1], f), mix(clouds[i], clouds[i + 1], f))
    }

    // MARK: 镜头

    /// y 多高、z 离折线多远、俯仰几度、画面正中那条线在屏幕哪一行。
    struct Camera: Equatable { var y = 0.0, z = 0.0, pitch = 0.0, line = 0.0 }

    private static func keys(_ size: CGSize, _ ticket: CGRect) -> [[Double]] {
        let w = Double(size.width), screen = DGCamera(width: w, height: Double(size.height)), f = screen.focal, horizon = screen.horizon
        let point = Double(ticket.width) / cardWidth, far = f / point, up = (Double(ticket.maxY) - 170) / point, end = -2.0
        // 离终点的路按 (1-s)^n 收。n 照屏幕宽窄算，让门扇最里头那条边在 hand 正好擦出画面。
        let n = log(10.4 / (2 * f / w - 1.74 - end)) / log((length - inside) / (length - hand))
        func z(_ t: Double) -> Double { end + 10.4 * pow(1 - (t - inside) / (length - inside), n) }
        func row(_ t: Double, _ y: Double, _ line: Double) -> [Double] { [t, y, z(t), 0, line] }
        return [
            [0, up, far, 0, 170], [fall, up, far + 0.1, 0, 170], [1000, 13.6, 20.3, -3, 243], [1420, 7.9, 17.8, -5, 335], [1720, 4.7, 13.2, -2, 405],
            row(inside, 2.95, 455), row(2350, 2.45, 458), row(2650, 2.25, 436), row(hand, 2.08, mix(horizon, 436, 0.66)), row(3350, 1.86, mix(horizon, 436, 0.38)),
            row(3750, 1.60, mix(horizon, 436, 0.13)), row(4100, 1.44, mix(horizon, 436, 0.03)), [length, DGCamera.eye / unit, end, 0, horizon],
        ]
    }

    static func camera(at t: Double, in size: CGSize, ticket: CGRect) -> Camera {
        let k = keys(size, ticket)
        var i = 0
        while i < k.count - 2, t > k[i + 1][0] { i += 1 }
        let a = k[i], b = k[i + 1], h = b[0] - a[0], u = clamp((t - a[0]) / h), q = u * u, c = q * u
        func at(_ j: Int) -> Double {
            let m0 = i > 0 ? (b[j] - k[i - 1][j]) / (b[0] - k[i - 1][0]) * h : 0
            let m1 = i + 2 < k.count ? (k[i + 2][j] - a[j]) / (k[i + 2][0] - a[0]) * h : 0
            let first = (2 * c - 3 * q + 1) * a[j] + (c - 2 * q + u) * m0
            return first + (3 * q - 2 * c) * b[j] + (c - q) * m1
        }
        return Camera(y: at(1), z: at(2), pitch: at(3), line: at(4))
    }

    /// 真的地平线在屏幕哪一行：镜头仰着的时候比画面正中那条线高一点。
    static func horizon(_ c: Camera, in size: CGSize) -> Double {
        c.line - DGCamera(width: Double(size.width), height: Double(size.height)).focal * tan(-c.pitch * .pi / 180)
    }
    /// 比掷骰屏的镜头退后多少、眼睛多高，都用掷骰屏的单位。
    static func back(_ c: Camera) -> Double { (c.z + 2) * unit }
    static func eye(_ c: Camera) -> Double { c.y * unit }

    // MARK: 灯和天

    /// 门里那盏灯：交接前后一直是满的，走过灯下才让给白天。
    static func lamp(at t: Double, z: Double) -> Double { max(1.12 * smooth(z, -2.1, 0.2), 0.74 * (1 - smooth(t, 3650, length - 40))) }
    /// 天亮了几成。亮纸上房子跟着一起亮，所以更早、更慢。
    static func day(at t: Double, isLight: Bool) -> Double {
        isLight ? 0.45 * clamp((t - 2750) / (length - 2790)) + 0.55 * smooth(t, 2750, length - 40) : smooth(t, 2850, length - 160)
    }
    /// 桌面上的光打到纸上几成、门里看得见几成、这一层让开几成。
    static func lit(at t: Double) -> Double { smooth(t, 0, 260) }
    static func seen(at t: Double) -> Double { smooth(t, 1080, 1380) }
    static func bare(at t: Double) -> Double { smooth(t, open, length - 40) }
    static func cardLamp(at t: Double) -> Double { smooth(t, 200, 1300) * mix(1.45, lamp(at: hand, z: 1), smooth(t, 1900, hand)) }

    // MARK: 底下那一屏

    /// 约定里 pose 拿不到票在哪；只有门里露出来以后才看得见底下，那时镜头跟票在哪几乎没有关系。
    private static func usual(_ size: CGSize) -> CGRect {
        let w = Double(size.width) * 0.77
        return CGRect(x: Double(size.width) * 0.115, y: Double(size.height) * 0.226, width: w, height: w * 1.5)
    }

    /// 真的掷骰屏从屏幕正中缩放，再挪 x、y 点，阿蓬的脚正好踩在门里它站的地方。灯下它们偏暖，天亮了才是本来的样子。
    static func pose(at t: Double, in size: CGSize) -> SREntrancePose {
        guard t < length else { return SREntrancePose() }
        let screen = DGCamera(width: Double(size.width), height: Double(size.height)), pet = SRDuelLayout.home(screen), home = screen.project(pet)
        let c = camera(at: t, in: size, ticket: usual(size)), far = pet.distance + back(c), k = pet.distance / far, w = screen.width / 2, h = screen.height / 2
        let foot = (x: w + pet.x * screen.focal / far, y: horizon(c, in: size) + eye(c) * screen.focal / far)
        // 灯在头顶，上半身比脚边亮；整只只乘一个颜色，取中间那一档。
        let dark = 1 - day(at: t, isLight: false), glow = 0.5 * lamp(at: t, z: c.z) * dark
        let warm = SIMD3(mix(1, 0.80, dark) + 0.42 * glow, mix(1, 0.60, dark) + 0.24 * glow, mix(1, 0.44, dark) + 0.10 * glow).clamped(lowerBound: SIMD3(repeating: 0), upperBound: SIMD3(repeating: 1))
        return SREntrancePose(scale: k, x: foot.x - w - k * (home.x - w), y: foot.y - h - k * (home.y - h), eye: eye(c), tint: warm)
    }

    // MARK: 票夹那一页

    /// 页面沿票的四条边折：折痕两端、往外的方向、多长、转多少。四片都由卡开了多少度算出来。
    struct Flap { var from: SIMD2<Double>, to: SIMD2<Double>, out: SIMD2<Double>, length: Double, turn: Double }
    static func flaps(at t: Double, in size: CGSize, ticket: CGRect) -> [Flap] {
        let point = Double(ticket.width) / cardWidth, a = fold(at: t) * .pi / 180, left = -Double(ticket.midX) / point, right = left + Double(size.width) / point
        let top = Double(ticket.maxY) / point, bottom = (Double(ticket.maxY) - Double(size.height)) / point, low = -0.42, high = cardLength + 0.42, side = cardWidth / 2 + 0.06
        return [
            Flap(from: SIMD2(-side, low + 0.03), to: SIMD2(-side, high - 0.03), out: SIMD2(-1, 0), length: max(0.1, -left - side), turn: a * 0.92),
            Flap(from: SIMD2(side, low + 0.03), to: SIMD2(side, high - 0.03), out: SIMD2(1, 0), length: max(0.1, right - side), turn: a * 0.92),
            Flap(from: SIMD2(left, high), to: SIMD2(right, high), out: SIMD2(0, 1), length: max(0.1, top - high), turn: a * 0.42),
            Flap(from: SIMD2(left, low), to: SIMD2(right, low), out: SIMD2(0, -1), length: max(0.1, low - bottom), turn: a * 0.74),
        ]
    }
}
