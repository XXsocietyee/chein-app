import Foundation

/// 现在在对它做什么：转了多少弧度、转得多快、按着没有、敲中过几下、指针指哪、门开几成、桶升几成、在不在说话。
struct SRPetArtPlay: Equatable, Sendable {
    var turned = 0.0, speed = 0.0, isDown = false, hits = 0
    /// 两根针，弧度，顺时针为正；nil 是走真的时间。只给了分针，时针照走。
    var minute: Double?, hour: Double?
    var open = 0.0, lift = 0.0, isTalking = false

    /// 进度 0…1 摆成样子：门开几成、桶升几成。做完就是 1。别的东西做没做完长得一样，和网页一样。
    static func progress(_ value: Double, isDone: Bool = false) -> SRPetArtPlay {
        let u = isDone ? 1 : value.isFinite ? min(1, max(0, value)) : 0
        var out = SRPetArtPlay(); out.open = u; out.lift = u
        return out
    }
}

/// 松了手还在动的：钟摆荡回来、章落下去、门震一下、眼睛慢慢暗。数字照小程序 move.js 的 step()。
struct SRPetArtMotion: Equatable, Sendable {
    var isDown = false, hits = 0
    var swing = 0.0, press = 0.0, knock = 0.0, eyes = 0.0, beam = 0.0, open = 0.0

    /// 门和桶一上来就在该在的地方，不从零慢慢开。
    static func settled(_ play: SRPetArtPlay) -> SRPetArtMotion { var m = SRPetArtMotion(); m.isDown = play.isDown; m.hits = play.hits; m.open = min(1, max(0, play.open)); return m }

    mutating func step(_ play: SRPetArtPlay, _ dt: Double) {
        guard dt.isFinite, dt > 0 else { return }
        let v = abs(play.speed)
        if play.isDown && !isDown || play.hits > hits { swing = 1; press = 1; knock = 1 }
        isDown = play.isDown; hits = play.hits
        swing = Self.fade(swing, dt, 1.4, 0.004); press = Self.fade(press, dt, 6, 0.004); knock = Self.fade(knock, dt, 12, 0.01)
        if isDown || play.isTalking { eyes = 1; beam = 0.34 } else {
            eyes = Self.follow(eyes, max(min(1, v / 7), play.open > 0 ? 1 : 0), dt, 6, 0.01)
            beam = Self.follow(beam, max(min(1, v / 8) * 0.34, play.open > 0 ? 0.3 : 0), dt, 5, 0.005)
        }
        open = Self.follow(open, play.open, dt, 9, 0.002)
    }
    private static func fade(_ v: Double, _ dt: Double, _ rate: Double, _ end: Double) -> Double { let next = v * exp(-dt * rate); return next < end ? 0 : next }
    private static func follow(_ v: Double, _ to: Double, _ dt: Double, _ rate: Double, _ end: Double) -> Double { let next = v + (to - v) * (1 - exp(-dt * rate)); return next < end ? 0 : next }
}

/// 一层现在挪到哪、转多少、压多扁、多透。挪多少按整张图的宽、高算；角度顺时针为正，往下为正，和屏幕一样。
struct SRPetArtPose: Equatable, Sendable {
    var angle = 0.0, dx = 0.0, dy = 0.0, scaleX = 1.0, scaleY = 1.0, alpha = 1.0
}

/// 东西怎么动。图是斜着二十度拍的，绕竖轴、横轴转的用压扁来表现；算法照小程序 move.js 的 HOW。
enum SRPetArtMove {
    static let yaw = 0.35
    private static let side = sin(yaw), front = cos(yaw)

    struct Input: Sendable {
        var motion: SRPetArtMotion, play: SRPetArtPlay, time: Double, minute: Double, hour: Double, still: Bool
        var width: Double, height: Double
        /// 减弱动态：不自己动，敲中、转起来也不晃；门开、桶升、按下去这些结果照样看得见。hours 是今天过了几个小时。
        init(motion: SRPetArtMotion, play: SRPetArtPlay, time: Double, hours: Double, still: Bool, picture: SRPetArtThing.Picture) {
            var m = motion, p = play
            if still { m.swing = 0; m.press = 0; m.knock = 0; p.turned = 0; p.speed = 0 }
            p.speed = abs(p.speed)
            self.motion = m; self.play = p; self.time = still ? 0 : time; self.still = still
            let clock = SRPetArtMove.hands(hours)
            minute = play.minute ?? clock.minute; hour = play.hour ?? clock.hour
            width = picture.width; height = picture.height
        }
    }

    /// 几点几分，两根针各指哪。
    static func hands(_ hours: Double) -> (minute: Double, hour: Double) {
        guard hours.isFinite else { return (0, 0) }
        let h = hours.truncatingRemainder(dividingBy: 12), whole = h.rounded(.down)
        return ((h - whole) * 2 * .pi, h * .pi / 6)
    }

    /// 整件绕着脚底歪多少、缩多少。
    static func whole(_ thing: String, _ q: Input) -> (angle: Double, scale: Double) {
        let scale = thing == "gate" ? 1 - q.motion.knock * 0.02 : 1
        if q.still { return (0, scale) }
        switch thing {
        case "boat": return (sin(q.time * 1.1) * 0.02, scale)
        case "doll": return (-sin(q.time * 1.3) * 0.025, scale)
        default: return (0, scale)
        }
    }

    /// 这一层画几份、各是什么样。空的就是这会儿看不见。
    static func poses(_ thing: String, _ layer: String, _ q: Input) -> [SRPetArtPose] {
        var p = SRPetArtPose()
        let turned = q.play.turned, speed = q.play.speed
        switch (thing, layer) {
        case ("gramo", "arm"), ("well", "arm"):
            p.angle = atan2(-side * sin(turned), cos(turned)); p.scaleY = hypot(side * sin(turned), cos(turned))
        case ("gramo", "grip"), ("well", "grip"):
            let r = thing == "well" ? 1.6 : 1.42
            p.dx = side * r * sin(turned) / q.width; p.dy = r * (cos(turned) - 1) / q.height
        case ("gramo", "horn"):
            p.scaleX = 1 + sin(q.time / 0.07) * 0.012 * min(2, speed / 4); p.scaleY = p.scaleX
        case ("gramo", "shine"):
            let f = -turned * 0.7
            p.dx = 1.6 * sin(f) / q.width; p.dy = 0.16 * (cos(f) - 1) / q.height
        case ("telegraph", "lever"): p.angle = q.motion.isDown ? 0.125 : 0
        case ("telegraph", "lamp"): p.alpha = q.motion.isDown ? 1 : 0
        case ("clock", "hour"): p.angle = q.hour
        case ("clock", "min"): p.angle = q.minute
        case ("clock", "bell"): p.angle = sin(q.time * 9) * 0.55 * q.motion.swing
        case ("sign", "a"), ("sign", "b"):
            let c = cos(turned - yaw), isFront = layer == "a"
            guard isFront == (c >= 0) else { return [] }
            p.scaleX = max(0.04, abs(c))
        case ("gate", "left"): p.scaleX = cos(yaw + q.motion.open * 1.3) / front
        case ("gate", "right"): p.scaleX = cos(yaw - q.motion.open * 1.3) / front
        case ("tree", "crown"): p.angle = -sin(q.time * 0.9) * 0.012
        case ("safe", "dial"): p.angle = turned
        case ("safe", "wheel"): p.angle = -turned * 0.3
        case ("well", "bucket"): p.dy = -min(1, q.play.lift) * 4.4 / q.height
        case ("well", "rope"): p.scaleY = max(0.02, 1 - min(1, q.play.lift) * 4.4 / 5.1)
        case ("meter", "knob"), ("radio", "knob"): p.angle = turned
        case ("meter", "mark"):
            let c = cos(turned - yaw)
            guard c > 0.05 else { return [] }
            p.dx = 1.75 * (sin(turned - yaw) + side) / q.width; p.scaleX = c / front
        case ("radio", "needle"):
            let x = -1.7 * sin(turned * 0.5) * front
            p.dx = x / q.width; p.dy = x * 0.07 / q.height
        case ("radio", "horn"):
            p.scaleX = q.motion.isDown ? 1.1 : 1 + sin(q.time / 0.06) * 0.03 * min(1, speed / 4); p.scaleY = p.scaleX
        case ("boat", "smoke"): return smoke(q)
        case ("seal", "stamp"): p.dy = -sin(q.motion.press * .pi) * 3.4 / q.height
        case ("robot", _): return robot(layer, q)
        case ("projector", "reel"), ("projector", "reel2"): p.angle = turned
        case ("projector", "beam"): p.alpha = q.motion.beam
        default: break
        }
        return p.alpha > 0.01 ? [p] : []
    }

    /// 三团烟轮着往上飘，越飘越大、越淡。
    private static func smoke(_ q: Input) -> [SRPetArtPose] {
        (0..<3).compactMap { i in
            let n = Double(i), u = (q.time * 0.3 + n / 3).truncatingRemainder(dividingBy: 1), s = (0.4 + u) * (0.7 + n * 0.3)
            let p = SRPetArtPose(dx: -u * 2.6 / q.width, dy: -u * 3.6 / q.height, scaleX: s, scaleY: s, alpha: 0.55 * (1 - u))
            return p.alpha > 0.01 ? p : nil
        }
    }

    /// 铁皮机器人：上劲越快，手臂甩得越开、头转得越多。头拍了五个朝向，挑最近的那张。
    private static func robot(_ layer: String, _ q: Input) -> [SRPetArtPose] {
        let u = min(1, q.play.speed / 7), look = sin(q.time / 0.42) * u * 0.4
        let pick = Int((look / 0.2 + 0.5).rounded(.down)) + 2, y = Double(pick - 2) * 0.2 - yaw
        var p = SRPetArtPose()
        switch layer {
        case "key": p.scaleY = max(0.18, abs(cos(q.play.turned)))
        case "left": p.scaleY = cos(sin(q.time / 0.16) * u * 0.7)
        case "right": p.scaleY = cos(sin(q.time / 0.16 + .pi) * u * 0.7)
        case "eye":
            guard q.motion.eyes > 0.02 else { return [] }
            let from = -front - 1.85 * side
            return [-1.0, 1.0].map { s in
                SRPetArtPose(dx: (s * cos(y) + 1.85 * sin(y) - from) / q.width, scaleX: cos(y), alpha: q.motion.eyes * 0.8)
            }.filter { $0.alpha > 0.01 }
        default: guard layer == "head\(pick)" else { return [] }
        }
        return [p]
    }
}
