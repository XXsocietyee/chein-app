import Foundation

/// 几个点连成的曲线，不会冲过头。两头以外停在头尾的值。
struct SREntranceStardustCurve {
    private let points: [(Double, Double)], slopes: [Double]

    init(_ points: [(Double, Double)]) {
        self.points = points
        let n = points.count
        let rise = (0..<n - 1).map { (points[$0 + 1].1 - points[$0].1) / (points[$0 + 1].0 - points[$0].0) }
        slopes = (0..<n).map { i in
            if i == 0 { return rise[0] }
            if i == n - 1 { return rise[n - 2] }
            guard rise[i - 1] * rise[i] > 0 else { return 0 }
            let a = points[i].0 - points[i - 1].0, b = points[i + 1].0 - points[i].0
            return 3 * (a + b) / ((2 * b + a) / rise[i - 1] + (b + 2 * a) / rise[i])
        }
    }

    func callAsFunction(_ t: Double) -> Double {
        guard t > points[0].0 else { return points[0].1 }
        guard let next = points.firstIndex(where: { $0.0 >= t }) else { return points[points.count - 1].1 }
        let a = points[next - 1], b = points[next], h = b.0 - a.0, s = (t - a.0) / h, q = s * s, c = q * s
        let near = (2 * c - 3 * q + 1) * a.1 + (c - 2 * q + s) * h * slopes[next - 1]
        return near + (3 * q - 2 * c) * b.1 + (c - q) * h * slopes[next]
    }
}

/// 掉进洞里那一段，某一刻镜头和整页的全部数。角度是度。
struct SREntranceStardustShot {
    var spin, fall, open, tilt, roll, look, orbit, focal, eat, twist, shred, gone, disc: Double
    /// 离洞多远，一个洞半径算 1。
    var distance: Double { 1 + exp(fall + open) }

    /// 看出去的右、上、后，在洞那边是哪个方向。
    var axes: [SIMD3<Double>] {
        let c = cos(roll * .pi / 180), z = sin(roll * .pi / 180), a = cos(look * .pi / 180), b = sin(look * .pi / 180)
        return [SIMD3(c, z * a, z * b), SIMD3(-z, c * a, c * b), SIMD3(0, -b, a)]
    }
}

/// 穿过去以后，某一刻离阿蓬还有多远。屏幕单位是点。
struct SREntranceStardustDrop {
    /// left 是剩下的路取对数，归零就是到了；ahead 是还差几个单位；tempo 是网页旧时间表上的毫秒数，地和星按它亮灭。
    var left, scale, ahead, tempo: Double
    /// 阿蓬的脚，和整格图有多高；地平线在哪一行，眼睛多高。
    var foot: CGPoint, tall: Double, horizon: Double, eye: Double
    /// 大得看得出是谁了几成：之前只是一点光。
    var known: Double { SREntranceStardustPath.smooth(11, 26, tall) }
    /// 那一点光的正中。
    var lamp: CGPoint { CGPoint(x: foot.x, y: foot.y - tall * 0.42) }
}

/// 星尘进场的时间表和镜头，数全部照网页定稿 hole-a.js。只看时间，倒着给也对。
enum SREntranceStardustPath {
    /// hand：穿过洞，换成迎着阿蓬掉；touch：停稳。
    static let hand = 3400.0, touch = 4880.0

    static func mix(_ a: Double, _ b: Double, _ u: Double) -> Double { a + (b - a) * u }
    static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double { let u = min(1, max(0, (x - a) / (b - a))); return u * u * (3 - 2 * u) }

    // MARK: 掉进洞里，0 到 hand

    private static let opening = SREntranceStardustCurve([(0, 2.6), (120, 0.9), (450, 0)])
    private static let tilt = SREntranceStardustCurve([(0, 0), (300, 2), (900, 16), (1500, 42), (2000, 67), (2500, 80), (2900, 82), (3400, 72)])
    private static let roll = SREntranceStardustCurve([(0, 0), (500, -2), (1200, -10), (1900, -24), (2600, -35), (3400, -46)])
    private static let look = SREntranceStardustCurve([(0, 0), (2000, 0), (2600, 3), (3400, 0)])
    private static let orbit = SREntranceStardustCurve([(0, 0), (1200, 8), (2000, 32), (2700, 76), (3400, 140)])
    private static let focal = SREntranceStardustCurve([(0, 900), (1200, 860), (2200, 700), (3000, 590), (3400, 540)])
    private static let eat = SREntranceStardustCurve([(0, 0), (430, 0.034), (680, 0.016), (1000, 0.075), (1400, 0.2), (1800, 0.46), (2200, 0.78), (2600, 0.95)])
    private static let twist = SREntranceStardustCurve([(0, 0), (430, 0.10), (680, 0.08), (1100, 0.34), (1600, 1), (2100, 2), (2600, 3.2)])
    private static let shred = SREntranceStardustCurve([(650, 0), (1050, 0.2), (1500, 0.56), (2100, 1)])
    private static let gone = SREntranceStardustCurve([(1150, -0.6), (1700, 0.02), (2150, 0.6), (2600, 1.75)])
    private static let disc = SREntranceStardustCurve([(0, 0), (160, 0.7), (700, 1)])
    // 这两样按每秒多快来写，一毫秒一毫秒加起来，才保证一路只快不慢。
    private static let spin = summed(from: 0, SREntranceStardustCurve([(0, 2.5), (800, 3.4), (1600, 5.4), (2600, 9.5), (3400, 17)]))
    private static let fall = summed(from: 4.57, SREntranceStardustCurve([(0, -0.25), (800, -0.5), (1600, -0.88), (2400, -1.35), (3000, -2.1), (3400, -3.6)]))

    private static func summed(from start: Double, _ speed: SREntranceStardustCurve) -> [Double] {
        var sum = [start]
        for i in 0...Int(hand) { sum.append(sum[i] + speed(Double(i) + 0.5) / 1000) }
        return sum
    }
    private static func value(_ sum: [Double], _ ms: Double) -> Double { let i = Int(ms); return mix(sum[i], sum[i + 1], ms - Double(i)) }

    static func shot(at ms: Double) -> SREntranceStardustShot {
        let s = min(hand, max(0, ms))
        return SREntranceStardustShot(spin: value(spin, s), fall: value(fall, s), open: opening(s), tilt: tilt(s), roll: roll(s), look: look(s), orbit: orbit(s),
                                      focal: focal(s), eat: eat(s), twist: twist(s), shred: shred(s), gone: gone(s), disc: disc(s))
    }

    /// 屏幕大小不同，亮环也要在同一刻擦出四角：后半程按最远的那个角缩放焦距。
    static func lens(at ms: Double, ticket: CGPoint, in size: CGSize) -> Double {
        let corner = hypot(Double(size.width) / 2, Double(max(ticket.y, size.height - ticket.y)))
        return focal(min(hand, max(0, ms))) * mix(1, corner / 474, smooth(1500, 3000, ms))
    }

    /// 洞的正中：从票那儿慢慢移到灯那儿，换过去才接得上。
    static func hole(at ms: Double, ticket: CGPoint, in size: CGSize) -> CGPoint {
        let to = drop(at: hand, in: size).lamp, u = smooth(1600, 2800, ms)
        return CGPoint(x: mix(Double(ticket.x), Double(to.x), u), y: mix(Double(ticket.y), Double(to.y), u))
    }

    /// 洞里洞外的光还剩几成。换过去那一下只剩灯，前后合起来不到十分之一秒。
    static func glow(at ms: Double) -> Double { ms < hand ? 1 - smooth(hand - 50, hand - 2, ms) : smooth(hand, hand + 45, ms) }

    // MARK: 迎着阿蓬掉，hand 到 touch

    private static let tempo = SREntranceStardustCurve([(0, 5400), (0.38, 5060), (1.115, 4800), (2.374, 4450), (3.36, 4150), (4.1, 3700)])

    /// 网页里票的正中在哪一行。镜头只给了屏幕大小，拿不到真的票，灯最远的时候就按它放。
    private static func ticketLine(_ size: CGSize) -> Double {
        let w = Double(size.width), h = Double(size.height), tall = min(300, 300 * w / 390, (h - 248) / 1.5) * 1.5
        return min(max(h / 2 - tall * 0.478, 148), h - tall - 100) + tall / 2
    }

    static func drop(at ms: Double, in size: CGSize) -> SREntranceStardustDrop {
        let camera = DGCamera(width: Double(size.width), height: Double(size.height)), home = SRDuelLayout.home(camera), stand = camera.project(home)
        let left = 3.8 * pow(1 - min(1, max(0, (ms - hand) / (touch - hand))), 2.3), scale = exp(-left), ahead = home.distance * (exp(left) - 1)
        let y = mix(stand.y, ticketLine(size) + 8, smooth(0, 420, ahead)), eye = DGCamera.eye + min(120, ahead * 0.16)
        let tall = SRRunSetup.petTall(kind: .first, camera: camera) * stand.scale * 508 / 330   // 图里 330 是身高，整只连耳朵 508
        return SREntranceStardustDrop(left: left, scale: scale, ahead: ahead, tempo: tempo(left),
                                      foot: CGPoint(x: camera.width / 2 + (stand.x - camera.width / 2) * scale, y: y), tall: tall * scale,
                                      horizon: y - camera.focal * eye / (home.distance + ahead), eye: eye)
    }

    /// 真的地和真的天各显出来几成：先看见脚下的地，快到了天才亮。
    static func bare(_ drop: SREntranceStardustDrop) -> (ground: Double, sky: Double) { (smooth(4100, 4700, drop.tempo), smooth(4800, 5400, drop.tempo)) }
    /// 没有显卡时才用：露出真的掷骰屏的那一圈有多大：远的时候只圈住阿蓬，快到了才一倍一倍张开，屏幕最后都在圈里。早张开会看见缩小的那一屏的方框。
    static func window(_ drop: SREntranceStardustDrop, in size: CGSize) -> Double {
        let near = drop.tall * 0.9, all = hypot(Double(size.width), Double(size.height)) * 2.2 * drop.scale
        return near * pow(all / near, smooth(4800, 5400, drop.tempo))
    }

    /// 真的掷骰屏从屏幕正中缩放，再挪 x、y 点，脚正好落在 drop 的脚上。还在洞里时它是黑的。
    static func pose(at ms: Double, in size: CGSize) -> SREntrancePose {
        guard ms < touch else { return SREntrancePose() }
        let now = drop(at: ms, in: size), bare = ms < hand ? (ground: 0, sky: 0) : bare(now), end = drop(at: touch, in: size).foot, middle = CGPoint(x: size.width / 2, y: size.height / 2)
        return SREntrancePose(scale: now.scale, x: Double(now.foot.x - middle.x) - Double(end.x - middle.x) * now.scale,
                              y: Double(now.foot.y - middle.y) - Double(end.y - middle.y) * now.scale, seen: ms < hand ? 0 : now.known, soil: bare.ground, sky: bare.sky, eye: ms < hand ? nil : now.eye)
    }
}
