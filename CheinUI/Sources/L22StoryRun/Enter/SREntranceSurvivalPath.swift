import CoreGraphics
import Foundation

/// 末世进场的时间表、镜头和纸，数全部照网页定稿 in-survival.js。只看时间，倒着给也对；网页里走自己的钟的地方，这里也用这一个毫秒数。
enum SREntranceSurvivalPath {
    /// near：看见阿蓬，开始走近；join：网页前后两半在这儿交接，纸已经全部出画；open：掷骰屏该开始演了；land：镜头停稳；gone：这一层让开；length：全透明。
    static let near = 2400.0, join = 2640.0, open = 4070.0, land = 4420.0, gone = 4770.0, length = 4910.0
    /// 票从纸上那张换成路上那张。
    static let swap = (from: 2060.0, to: 2160.0)
    /// 六块纸各在几时开始撕。撕开用 720 毫秒；撕了 430 毫秒以后往镜头飞，再过 700 毫秒出画。
    static let rips = [1330.0, 1250.0, 1450.0, 1390.0, 1480.0, 1420.0], ripping = 720.0, leaving = 430.0, left = 1130.0

    static func mix(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func line(_ x: Double, _ a: Double, _ b: Double) -> Double { clamp((x - a) / (b - a)) }
    static func smooth(_ x: Double, _ a: Double, _ b: Double) -> Double { let u = line(x, a, b); return u * u * (3 - 2 * u) }
    static func in2(_ x: Double, _ a: Double, _ b: Double) -> Double { let u = line(x, a, b); return u * u }
    static func out2(_ x: Double, _ a: Double, _ b: Double) -> Double { let u = 1 - line(x, a, b); return 1 - u * u }
    /// 一半匀着走、一半两头慢。
    private static func blend(_ x: Double, _ a: Double, _ b: Double, even: Double) -> Double { even * line(x, a, b) + (1 - even) * smooth(x, a, b) }

    // MARK: 走到哪

    private static let speeds: [(Double, Double)] = [(0, 0), (0.06, 0), (0.10, -1.2), (0.135, 3), (0.19, 36), (0.27, 58), (0.38, 60), (0.48, 26), (0.54, 13), (0.60, 9), (0.67, 7.5), (0.745, 5), (0.80, 2.2), (0.835, 0.5), (0.855, 0), (1, 0)]
    private static let slopes: [Double] = {
        let n = speeds.count, rise = (0..<n - 1).map { (speeds[$0 + 1].1 - speeds[$0].1) / (speeds[$0 + 1].0 - speeds[$0].0) }
        return (0..<n).map { i in
            guard i > 0, i < n - 1, rise[i - 1] * rise[i] > 0 else { return 0 }
            return 2 * rise[i - 1] * rise[i] / (rise[i - 1] + rise[i])
        }
    }()
    private static func speed(_ u: Double) -> Double {
        var i = 0
        while i < speeds.count - 2, u > speeds[i + 1].0 { i += 1 }
        let a = speeds[i], b = speeds[i + 1], h = b.0 - a.0, s = (u - a.0) / h, q = s * s, c = q * s
        let first = (2 * c - 3 * q + 1) * a.1 + (c - 2 * q + s) * h * slopes[i]
        return first + (3 * q - 2 * c) * b.1 + (c - q) * h * slopes[i + 1]
    }
    private static let road: [Double] = {
        var sum = [0.0]
        for i in 1...400 { sum.append(sum[i - 1] + speed((Double(i) - 0.5) / 400) * 6.2 / 400) }
        return sum
    }()
    private static let seen = 0.53, stop = 0.86
    /// 看见阿蓬以后匀着走近；往回倒推，越早越慢，纸撕开起一直差不多快。
    static func progress(at ms: Double) -> Double {
        let rate = (stop - seen) / (land - near)
        return ms >= near ? min(stop, seen + (ms - near) * rate) : seen - 0.25 * (1 - exp((ms - near) * rate / 0.25))
    }

    /// 某一刻的镜头、天色和火。世界里 1 是一米，掷骰屏的一个单位是 0.25 米。
    struct Shot {
        var ms = 0.0, size = CGSize.zero, camera = DGCamera(width: 0, height: 0)
        var u = 0.0, z = 0.0, end = 0.0, walked = 0.0
        /// 天色换了几成；地湿了几成；火凉了几成。
        var dusk = 0.0, wet = 0.0, cool = 0.0, set = 0.0, burn = 0.0, sway = 0.0, horizon = 0.0
        var eye = SIMD3<Double>.zero, right = SIMD3<Double>.zero, up = SIMD3<Double>.zero, ahead = SIMD3<Double>.zero
        var pet = DGGround(distance: 0, x: 0), rivalX = 0.0, mine = 0.0
        var rival: Double { pet.distance - 5 }
        func turned(_ v: SIMD3<Double>) -> SIMD3<Double> { SIMD3((right * v).sum(), (up * v).sum(), (ahead * v).sum()) }
        /// 地上一点落在屏幕哪里，z 是离镜头多远。
        func look(_ p: SIMD3<Double>) -> SIMD3<Double> {
            let q = turned(p - eye), f = camera.focal / q.z
            return SIMD3(camera.width / 2 + f * q.x, horizon - f * q.y, q.z)
        }
    }
    static let unit = 0.25

    static func shot(at ms: Double, in size: CGSize) -> Shot {
        var s = Shot(ms: ms, size: size, camera: DGCamera(width: Double(size.width), height: Double(size.height)))
        let camera = s.camera, raw = progress(at: ms), early = 0.075 * (1 - exp(-raw / 0.03)), late = smooth(raw, 0.52, 0.86)
        let u = raw + early * (1 - late), step = clamp(u) * 400, i = min(399, Int(step))
        s.u = u; s.z = road[i] + (road[i + 1] - road[i]) * (step - Double(i)); s.end = road[400]
        let p = clamp((raw - seen) / (stop - seen)), v = max(0, speed(u)) / 86
        s.walked = p; s.dusk = blend(p, 0.06, 0.85, even: 0.45); s.wet = mix(0.10, 1, blend(p, 0.02, 0.85, even: 0.7)); s.cool = blend(p, 0.02, 0.82, even: 0.6)
        s.set = smooth(p, 0.40, 0.68); s.burn = line(p, 0.66, 1)
        s.pet = SRDuelLayout.home(camera); s.rivalX = camera.width * s.rival / camera.focal * 0.25; s.mine = camera.distance(atScreenY: camera.line(0.93))

        let bend = 1 - smooth(u, 0.62, 0.76), beat = s.z / 47, rough = v * v * 0.022
        s.sway = sin(beat) * 1.5 * bend
        let low = mix(mix(1.62, 1.02, smooth(u, 0.12, 0.3)), DGCamera.eye * unit, smooth(u, 0.50, 0.74))
        s.eye = SIMD3(s.sway + sin(ms * 0.071) * rough, low + sin(ms * 0.093 + 1) * rough, s.z)
        let roll = -cos(beat) * 0.045 * bend * v, yaw = cos(beat) * 0.03 * bend
        let dive = (1 - smooth(u, 0.24, 0.42)) * 0.035 - sin(line(u, 0.735, 0.85) * .pi) * 0.045
        let side = SIMD3(cos(yaw), 0, -sin(yaw)), top = SIMD3(-sin(yaw) * sin(dive), cos(dive), -cos(yaw) * sin(dive))
        s.right = side * cos(roll) + top * sin(roll); s.up = top * cos(roll) - side * sin(roll)
        s.ahead = SIMD3(sin(yaw) * cos(dive), sin(dive), cos(yaw) * cos(dive))
        let rise = line(u, 0.70, 0.835), eased = rise < 0.5 ? 4 * rise * rise * rise : 1 - pow(2 - 2 * rise, 3) / 2
        s.horizon = mix(camera.height * mix(0.56, 0.52, smooth(u, 0.12, 0.3)), camera.horizon, eased)
        return s
    }

    /// 真的掷骰屏从屏幕正中缩放，再挪 x、y 点，阿蓬的脚正好踩在这条路上它站的地方。
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose {
        guard ms < land else { return SREntrancePose() }
        let s = shot(at: ms, in: size), home = s.camera.project(s.pet), foot = s.look(SIMD3(s.pet.x * unit, 0, s.end + s.pet.distance * unit))
        let k = unit * s.pet.distance / foot.z, w = Double(size.width) / 2, h = Double(size.height) / 2
        return SREntrancePose(scale: k, x: foot.x - w - k * (home.x - w), y: foot.y - h - k * (home.y - h), eye: s.eye.y / unit)
    }

    // MARK: 路上那张票

    struct Ticket { var at: SIMD3<Double>, x: SIMD3<Double>, y: SIMD3<Double>, face: SIMD3<Double>, wave: Double, shadow: SIMD4<Double> }
    private static func cross(_ a: SIMD3<Double>, _ b: SIMD3<Double>) -> SIMD3<Double> { SIMD3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x) }
    private static func unitary(_ a: SIMD3<Double>) -> SIMD3<Double> { a / (a * a).sum().squareRoot() }
    private static func blend(_ a: SIMD3<Double>, _ b: SIMD3<Double>, _ u: Double) -> SIMD3<Double> { a + (b - a) * u }

    /// 在前面翻着飞，带到阿蓬脚边落平，从挨着骰子那头烧完。
    /// 票从哪一下摆起（秒）：和定稿录像同一拍。
    private static let beat = 1.02
    static func ticket(_ s: Shot) -> Ticket {
        let u = s.u, t = s.ms / 1000 + beat, near = smooth(u, 0.56, 0.672), spot = SIMD3(0.7 * unit, 0.05, s.end + (s.pet.distance - 8) * unit), drift = sin(t * 1.9 + 1)
        let fly = SIMD3(mix(drift * 0.22 - 0.05 + s.sway, -0.90 + drift * 0.12, near), mix(1.62 + sin(t * 2.7) * 0.10, 0.74 + sin(t * 2.7) * 0.06, near), max(s.eye.z + 0.5, s.z + mix(3.3, 6.6, smooth(u, 0.50, 0.672))))
        let at = SIMD3(mix(fly.x, spot.x, s.set), mix(fly.y, spot.y, out2(s.walked, 0.40, 0.66)), mix(fly.z, spot.z, s.set))
        let ry = 0.5 + sin(t * 2.3) * 0.5, rx = -0.30 + sin(t * 3.1 + 0.7) * 0.34 - near * 0.22, swing = sin(t * 1.6 + 2), rz = mix(swing * 0.5 - 0.15, -0.36 + swing * 0.10, near) - 0.012
        let a = SIMD3(cos(ry), 0, sin(ry)), b = SIMD3(sin(ry) * sin(rx), cos(rx), -cos(ry) * sin(rx)), lay = smooth(s.walked, 0.46, 0.70)
        let x = unitary(blend(a * cos(rz) + b * sin(rz), SIMD3(0.80, 0, 0.60), lay)), y0 = blend(b * cos(rz) - a * sin(rz), SIMD3(-0.60, 0.05, 0.80), lay), y = unitary(y0 - x * (x * y0).sum())
        let shadow = SIMD4(mix(-0.90 + drift * 0.12, spot.x, s.set), mix(s.z + 6.6, spot.z, s.set), mix(0.75, 0.55, s.set), line(u, 0.62, 0.665) * (1 - line(s.burn, 0.3, 1)))
        return Ticket(at: at, x: x, y: y, face: -cross(x, y), wave: 0.62 * (1 - 0.9 * lay) * smooth(s.ms, swap.to - 40, swap.to + 400), shadow: shadow)
    }

    // MARK: 纸

    /// 一块纸怎么掀、往哪飞、撕口那头朝哪边卷。前两个数是合页和这块纸的中心在页面的几成。
    private struct Shard { var hinge: SIMD2<Double>, middle: SIMD2<Double>, axis: SIMD3<Double>, turn: Double, to: SIMD3<Double>, curl: SIMD2<Double>, radius: Double, rolled: Double, nudge: SIMD2<Double> }
    private static let shards: [Shard] = [
        Shard(hinge: SIMD2(0, 0.10), middle: SIMD2(0.16, 0.10), axis: SIMD3(0.30, 1, 0), turn: -0.85, to: SIMD3(-250, -330, 560), curl: SIMD2(0.80, 0.60), radius: 26, rolled: 142, nudge: SIMD2(-12, -20)),
        Shard(hinge: SIMD2(1, 0.05), middle: SIMD2(0.80, 0.07), axis: SIMD3(-0.4, 1, 0), turn: 1.15, to: SIMD3(330, -380, 640), curl: SIMD2(-0.72, 0.69), radius: 26, rolled: 118, nudge: SIMD2(20, -26)),
        Shard(hinge: SIMD2(0, 0.50), middle: SIMD2(0, 0.50), axis: SIMD3(-0.1, 1, 0), turn: -0.80, to: SIMD3(-360, 60, 600), curl: SIMD2(1, 0), radius: 24, rolled: 84, nudge: SIMD2(-16, 0)),
        Shard(hinge: SIMD2(1, 0.45), middle: SIMD2(1, 0.42), axis: SIMD3(0.12, 1, 0), turn: 0.80, to: SIMD3(380, -60, 660), curl: SIMD2(-1, 0.05), radius: 24, rolled: 84, nudge: SIMD2(16, 0)),
        Shard(hinge: SIMD2(0.05, 1), middle: SIMD2(0.20, 0.97), axis: SIMD3(-1, 0.25, 0), turn: 0.62, to: SIMD3(-240, 420, 600), curl: SIMD2(0.55, -0.83), radius: 26, rolled: 132, nudge: SIMD2(-14, 16)),
        Shard(hinge: SIMD2(0.95, 1), middle: SIMD2(0.84, 0.93), axis: SIMD3(-1, -0.3, 0), turn: 0.66, to: SIMD3(300, 430, 640), curl: SIMD2(-0.50, -0.86), radius: 26, rolled: 136, nudge: SIMD2(14, 10)),
    ]

    /// 绕一根轴转，三列。
    private static func rotation(_ axis: SIMD3<Double>, _ angle: Double) -> [SIMD3<Double>] {
        let a = unitary(axis), c = cos(angle), s = sin(angle)
        let sides: [SIMD3<Double>] = [SIMD3(1, 0, 0), SIMD3(0, 1, 0), SIMD3(0, 0, 1)]
        return sides.map { (e: SIMD3<Double>) -> SIMD3<Double> in
            let along = (a * e).sum() * (1 - c)
            return e * c + cross(a, e) * s + a * along
        }
    }
    /// 整张纸皱了几成、从上往下皱到哪。
    private static func crease(_ t: Double) -> (much: Double, down: Double) {
        (0.40 * out2(t, 40, 420) + 0.24 * smooth(t, 520, 1080) + 0.36 * smooth(t, 1000, 1750), mix(-0.05, 1.6, out2(t, 20, 900)))
    }
    private static func lift(_ t: Double) -> Double { smooth(t, 1150, 1700) }
    private static func wide(_ v: SIMD3<Double>, _ w: Double = 0) -> SIMD4<Float> { SIMD4(Float(v.x), Float(v.y), Float(v.z), Float(w)) }
    private static func pack(_ x: Double, _ y: Double, _ z: Double, _ w: Double) -> SIMD4<Float> { SIMD4(Float(x), Float(y), Float(z), Float(w)) }

    /// 这一刻还在画面里的纸，一块九组数，意思见着色器。从远到近。
    static func sheets(at t: Double, in size: CGSize) -> [[SIMD4<Float>]] {
        let w = Double(size.width), h = Double(size.height), paper = crease(t), slow = 1 - pow(1 - line(t, 90, 560), 3), corner = slow * 0.72 + smooth(t, 600, 1300) * 0.28
        var far: [[SIMD4<Float>]] = [], close: [[SIMD4<Float>]] = []
        for (i, q) in shards.enumerated() {
            let open = smooth(t, rips[i], rips[i] + ripping), gone = line(t, rips[i] + leaving, rips[i] + left), fly = gone * gone
            guard fly < 1 else { continue }
            let isClose = gone > 0.25, edge = q.middle.x * q.curl.x * w + q.middle.y * q.curl.y * h + mix(260, q.rolled, min(1, open * 1.25))
            // 没撕开的时候只有三个角翘着
            let bent: SIMD4<Float> = switch i {
            case 0: pack(-0.42, -0.907, mix(16, -78, corner), mix(13, 15, corner))
            case 1: pack(0.60, -0.80, mix(250, 160, smooth(t, 480, 1300)), 38)
            case 5: pack(0.70, 0.71, mix(890, 742, corner), mix(22, 40, corner))
            default: .zero
            }
            let to = q.to * fly + SIMD3(q.nudge.x, q.nudge.y, 26) * open, m = rotation(q.axis, q.turn * (open * 0.62 + fly * 0.4))
            let head = pack(Double(i), open, line(fly, 0.45, 1) * 0.7, isClose ? 0 : 2), torn = pack(q.curl.x, q.curl.y, edge, open > 0 ? q.radius : 0)
            let hinge = pack(q.hinge.x * w, q.hinge.y * h, w, h), wrinkle = pack(paper.much, paper.down, line(t, 60, 300), 1)
            let one = [head, bent, torn, hinge, wide(to), wide(m[0]), wide(m[1]), wide(m[2]), wrinkle]
            if isClose { close.append(one) } else { far.append(one) }
        }
        return far + close
    }

    /// 纸上那张票：一起皱，纸撕开后飘一下，再飞去和路上那张叠上。两边视野不一样宽，前后的深浅按比例补回来。
    static func loose(_ s: Shot, _ r: Ticket, box k: CGRect) -> [SIMD4<Float>] {
        let t = s.ms, deep = 1000.0, up = lift(t), paper = crease(t), g = smooth(t, 1560, swap.from + 60), w = Double(s.size.width), h = Double(s.size.height), kw = Double(k.width), kh = Double(k.height)
        let there = s.look(r.at), x = s.turned(r.x) * SIMD3(1, -1, -1), y = s.turned(r.y) * SIMD3(-1, 1, 1), m = rotation(SIMD3(0.55, 0.8, 0.22), -up * (0.34 + 0.10 * sin(t / 1000 * 2.1)))
        let a = unitary(blend(m[0], x, g)), b0 = blend(m[1], y, g), b = unitary(b0 - a * (a * b0).sum()), flat = SIMD3(1, 1, mix(1, deep / s.camera.focal, g))
        let z = deep - exp(mix(log(deep - up * 30), log(deep * there.z / 2), g)), near = (deep - z) / deep
        let cx = mix(Double(k.midX) + up * 4, there.x, g), cy = mix(Double(k.midY) - up * 16, there.y, g), roll = line(t, 120, 1700)
        let one = mix(kw * 0.77 + 10, kw * 0.77 - 74 * (1 - g), 0.32 * out2(roll, 0, 0.3) + 0.68 * smooth(roll, 0.3, 1)), two = mix(kh * 0.8 + 10, kh * 0.8 - 104 * (1 - g), smooth(t, 900, 1900))
        let left = w / 2 + (cx - w / 2) * near - kw / 2, top = h / 2 + (cy - h / 2) * near - kh / 2, wrinkle = pack(paper.much * 0.9, paper.down * 1.4 + 0.2, 0, 0.62 * (1 - g))
        return [pack(6, 0, 0, 1), pack(0.77, -0.64, one, 34), pack(-0.6, 0.8, two, 44), pack(kw / 2, kh / 2, kw, kh), pack(left, top, z, 0), wide(a * flat), wide(b * flat), wide(cross(a, b) * flat), wrinkle]
    }

    // MARK: 雨

    /// 雨有多密、一共几丝。火收下去才歇。
    static func rain(at t: Double) -> (much: Double, count: Int) {
        let start = (line(t, 180, 900) * 0.8 + 0.2) * line(t, 180, 260), stop = mix(1, 0.85, line(t, 2700, 3300)) * (1 - line(t, 3320, 4120))
        return (start * stop, Int(mix(2, 90, smooth(t, 250, 1500))))
    }
    /// 停在纸上的水珠：在页面几成的地方、多大、几时落、几时渗下去。
    static let beads: [(Double, Double, Double, Double, Double)] = [(0.45, 0.40, 11.0, 250.0, 440.0), (0.80, 0.20, 7, 700, 900), (0.20, 0.53, 6, 860, 1080), (0.66, 0.60, 7.5, 960, 1190), (0.38, 0.17, 6, 1100, 1330), (0.30, 0.78, 7, 1180, 1400)]

    /// 票的圆角，照网页那张票的比例。
    static func radius(_ box: CGRect) -> Double { Double(box.width) * 28 / 300 }

    /// 着色器要的数，四个一组，次序见 SREntranceSurvivalShader。
    static func slots(_ s: Shot, _ r: Ticket, box k: CGRect, scale: Double) -> [SIMD4<Float>] {
        let t = s.ms, u = s.u, p = s.walked, f = s.camera.focal, w = s.camera.width, h = s.camera.height, pose = Self.pose(at: t, in: s.size), up = lift(t), home = s.camera.project(s.pet)
        let flick = 1 + 0.10 * sin(t * 0.013) + 0.07 * sin(t * 0.031 + 2), fire = mix(0.62, 0.10, s.cool) * mix(flick, 1, s.cool), flame = 1.15 * (1 - line(p, 0.10, 0.85)) * flick
        let away = smooth(t, gone, length), glow = 0.30 * smooth(p, 0.35, 0.85) * (1 - 0.6 * smooth(t, land, length)), haze = 0.0125 * mix(mix(1.25, 1, line(u, 0.3, 0.5)), 0.62, line(u, 0.56, 0.68))
        let veil = mix(mix(0.95, 0.42, smooth(u, 0.24, 0.38)), 0.6, line(u, 0.6, 0.7)), rivalX = w / 2 + s.rivalX * f / s.rival, body = SRRunSetup.petTall(kind: .first, camera: s.camera) * home.scale * 508 / 330   // 图里身高 330，连耳朵 508
        let bare = max(0, abs(pose.x) + (1 - pose.scale) * w / 2, abs(pose.y) + (1 - pose.scale) * h / 2), dieEye = DGCamera.eye - 1.6, rivalZ = s.end + s.rival * unit
        let thin = flame > 0.01 ? mix(flame * 0.72, min(0.5, flame * 1.5), s.cool) : 1, tw = Double(k.width) * 2 / f, th = Double(k.height) * 2 / f, corner = radius(k)
        var out: [SIMD4<Float>] = []
        out.reserveCapacity(31)
        out.append(pack(w, h, f, s.horizon)); out.append(wide(s.eye, t / 1000)); out.append(wide(s.right, s.end)); out.append(wide(s.up, s.dusk)); out.append(wide(s.ahead, s.wet))
        out.append(pack(s.rivalX * unit, 0.55, rivalZ, fire)); out.append(pack(haze, veil, glow, rivalX)); out.append(pack(pose.scale, pose.x, pose.y, bare))
        out.append(pack(home.x, home.y - body * 0.47, body * 0.6, body * 0.6)); out.append(pack(rivalX, s.camera.horizon + dieEye * f / s.rival, 2.62 * f / s.rival, flame))
        out.append(pack(w / 2, s.camera.horizon + dieEye * f / s.mine, 2.05 * f / s.mine, 0))
        out.append(pack(s.pet.x * unit, s.end + s.pet.distance * unit - 0.1, thin, 2.62 * unit * 1.1 + flame / 2 - 0.1 - 0.22 * s.cool)); out.append(pack(scale, away, 0, 0))
        out.append(SIMD4<Float>(r.shadow)); out.append(pack(s.rivalX * unit, rivalZ, 2.62 * unit * 0.8, 0)); out.append(pack(0, s.end + s.mine * unit, 2.05 * unit * 0.8, 0))
        out.append(wide(r.at, tw)); out.append(wide(r.x, th)); out.append(wide(r.y, corner * 2 / f)); out.append(wide(r.face, s.burn)); out.append(pack(r.wave, t * 0.009, 0, 0))
        out.append(pack(Double(k.minX), Double(k.minY), Double(k.width), Double(k.height))); out.append(pack(line(t, 150, 2080), line(t, 900, 1700), 1 - line(t, swap.from, swap.to), 0))
        out.append(pack(10 + up * 26, 14 + up * 34, 0.55 * line(t, 200, 700) * (1 - 0.45 * up), corner))
        for b in beads {
            let grown = mix(0.7, 1, line(t, b.3, b.3 + 50)) * (1 + 0.25 * line(t, b.4 - 60, b.4))
            out.append(pack(b.0 * w, b.1 * h, b.2 * grown, line(t, b.3, b.3 + 16) * (1 - line(t, b.4 - 40, b.4 + 90))))
        }
        out.append(pack(t / 1000 * 1.35 + 0.1, rain(at: t).much, 0, 0))
        return out
    }
}
