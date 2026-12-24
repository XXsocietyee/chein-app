import Foundation

/// 地上的一粒：尘、雪的闪光，或者空中飘的。depth 在一段 period 里循环，走多远都接得上。
public struct SRGroundMark: Equatable, Sendable {
    public enum Kind: Int, Sendable { case dust = 0, sparkle = 1, air = 2, star = 5 }
    public var kind: Kind
    public var x: Double, depth: Double, radius: Double, phase: Double
    /// 灯光有多亮它才出现；亮起来多亮；闪多快（空中的是落多快）；空中的有多高。
    public var threshold: Double, weight: Double, speed: Double, height: Double, period: Double
}

/// 一道车辙：x 随远近慢慢弯。
public struct SRGroundRut: Equatable, Sendable {
    public var x: Double, half: Double, sway: Double, bend: Double, phase: Double
    public func center(at depth: Double) -> Double { x + sway * sin(depth * bend + phase) }
}

/// 湿地上灯牌拖下来的一条。x、half 是屏幕横向的视角（离中线多少个焦距）。second 用第二种强调色。
public struct SRGroundStreak: Equatable, Sendable { public var x: Double, half: Double, strength: Double, second: Bool }

/// 一根纤维，画在 410 × 864 的一张纸上。
public struct SRGroundFibre: Equatable, Sendable {
    public var x: Double, y: Double, midX: Double, midY: Double, endX: Double, endY: Double, width: Double, alpha: Double, pale: Bool
}

/// 纸上的一点：树皮渣、金箔、霉斑。
public struct SRGroundFleck: Equatable, Sendable {
    public enum Kind: Int, Sendable { case bark, gold, fox }
    public var kind: Kind, x: Double, y: Double, radius: Double, alpha: Double, turn: Double
}

/// 摆到屏幕上以后的一粒。
public struct SRGroundSpot: Equatable, Sendable { public var x: Double, y: Double, radius: Double, alpha: Double }

public struct SRGroundTexture: Equatable, Sendable {
    public static let near = 6.0, sheetWidth = 410.0, sheetHeight = 864.0
    /// 离地平线这么多点以内慢慢化掉，所以多亮都没有硬边。
    public static let melt = 170.0
    /// 纸铺到折纸城脚下，近了才化。
    public static let paperMelt = 34.0

    public var look: DGLook, seed: UInt64
    public var marks: [SRGroundMark] = [], ruts: [SRGroundRut] = [], streaks: [SRGroundStreak] = []
    public var fibres: [SRGroundFibre] = [], flecks: [SRGroundFleck] = []
    /// 纸的格线：竖着几条（红格信笺）；横着的折痕隔多远一道。
    public var rules: [Double] = [], crease = 0.0
    /// 纸厚薄不匀的云，三层，每层一格一个数。
    public var clouds: [[Double]] = []

    public static func make(look: DGLook, palette: DGPalette, seed: UInt64) -> SRGroundTexture {
        make(tone: .make(look: look, palette: palette), seed: seed)
    }

    public static func make(tone: SRGroundTone, seed: UInt64) -> SRGroundTexture {
        var t = SRGroundTexture(look: tone.look, seed: seed), r = DGRandom(seed: seed)
        if let road = tone.road {
            if road.kind == .space { t.sky(SRGroundRoad.stars, &r) }
            t.float(road.dust, size: road.dustSize, fall: road.dustFall, &r)
            return t
        }
        switch tone.look {
        case .stardust:
            t.scatter(.dust, depth: 88, perUnit: 0.067, radius: 0.0682, threshold: 0.55, weight: 0.9, speed: 1.1, &r)
            t.scatter(.dust, depth: 80, perUnit: 0.40, radius: 0.0435, threshold: 0.75, weight: 0.62, speed: 0.7, &r)
            t.scatter(.dust, depth: 44, perUnit: 2.6, radius: 0.0277, threshold: 0.9, weight: 0.38, speed: 0.4, &r)
            t.float(36, size: 0.35, fall: 0.5, &r)
        case .paper:
            if let sheet = tone.sheet { t.weave(sheet, &r) }
            t.crease = 21
            t.float(40, size: 0.5, fall: -0.6, &r)
        case .survival:
            if tone.snow > 0 {
                t.scatter(.sparkle, depth: 36, perUnit: 1.73, radius: 0.0226, threshold: 0, weight: 1, speed: 2, &r)
                t.float(170, size: 0.75, fall: -4.2, &r)
            }
            let middle = r.srGround(-1.2, 1.2), sway = r.srGround(0.5, 1.1), bend = r.srGround(0.035, 0.06), phase = r.srGround(0, 6.28)
            for side in [-1.0, 1.0] { t.ruts.append(SRGroundRut(x: middle + side * 3.1, half: r.srGround(0.5, 0.65), sway: sway, bend: bend, phase: phase)) }
        case .cyber:
            for second in [false, true] {
                for i in 0..<7 {
                    let x = -0.36 + (Double(i) + r.srGround(0.15, 0.85)) * 0.72 / 7
                    t.streaks.append(SRGroundStreak(x: x, half: r.srGround(0.008, 0.02), strength: pow(r.srGround(0.55, 1), 3), second: second))
                }
            }
        }
        return t
    }

    private mutating func scatter(_ kind: SRGroundMark.Kind, depth: Double, perUnit: Double, radius: Double, threshold: Double, weight: Double, speed: Double, _ r: inout DGRandom) {
        let half = 0.4 * (depth + Self.near) + 4, count = Int(depth * half * 2 * perUnit)
        marks.reserveCapacity(marks.count + count)
        for _ in 0..<count {
            let x = r.srGround(-half, half), d = Self.near + r.srGround(0, depth), phase = r.srGround(0, 90)
            marks.append(SRGroundMark(kind: kind, x: x, depth: d, radius: radius, phase: phase, threshold: r.srGround(0, 1) / threshold.srGroundOrOne, weight: weight, speed: speed, height: 0, period: depth))
        }
    }

    private mutating func float(_ count: Int, size: Double, fall: Double, _ r: inout DGRandom) {
        for _ in 0..<count {
            let x = r.srGround(-25, 25), h = r.srGround(0, 24), d = Self.near + r.srGround(0, 60), phase = r.srGround(0, 6.3)
            marks.append(SRGroundMark(kind: .air, x: x, depth: d, radius: size / 2, phase: phase, threshold: 0, weight: 0.8, speed: fall, height: h, period: 60))
        }
    }

    /// 四面八方的星，围着镜头一圈。x 是朝哪边，height 是高低 -1…1，depth 是多远，weight 是多亮，threshold 是偏冷还是偏暖。
    private mutating func sky(_ count: Int, _ r: inout DGRandom) {
        for _ in 0..<count {
            let up = r.srGround(-1, 1), side = r.srGround(0, 2 * .pi), away = r.srGround(260, 420), bright = 0.3 + pow(r.srGround(0, 1), 3) * 0.9
            marks.append(SRGroundMark(kind: .star, x: side, depth: away, radius: 1.7, phase: 0, threshold: r.srGround(0, 1), weight: bright, speed: 0, height: up, period: 0))
        }
    }

    private mutating func weave(_ sheet: SRGroundSheet, _ r: inout DGRandom) {
        let w = Self.sheetWidth, h = Self.sheetHeight, area = w * h / (390 * 844)
        for cell in [150.0, 52, 18] {
            let count = max(2, Int((w / cell).rounded(.up))) * max(2, Int((h / cell).rounded(.up)))
            clouds.append((0..<count).map { _ in r.srGround(-1, 1) })
        }
        for _ in 0..<Int(Double(sheet.fibres) * area) {
            let x = r.srGround(0, w), y = r.srGround(0, h), length = sheet.shortest + pow(r.srGround(0, 1), 1.6) * (sheet.longest - sheet.shortest)
            let turn = r.srGround(0, 6.28), bend = (r.srGround(0, 1) - 0.5) * (sheet.long ? 0.5 : 0.7)
            let alpha = r.srGround(sheet.faint, sheet.strong), pale = r.srGround(0, 1) >= 0.55, width = 0.5 + r.srGround(0, 1) * (sheet.long ? 0.5 : 0.6)
            func inside(_ v: Double, _ top: Double) -> Double { min(top, max(0, v)) }
            fibres.append(SRGroundFibre(x: x, y: y, midX: inside(x + cos(turn + bend) * length / 2, w), midY: inside(y + sin(turn + bend) * length / 2, h),
                                        endX: inside(x + cos(turn) * length, w), endY: inside(y + sin(turn) * length, h), width: width, alpha: alpha, pale: pale))
        }
        for _ in 0..<Int(Double(sheet.specks) * area) {
            flecks.append(SRGroundFleck(kind: .bark, x: r.srGround(0, w), y: r.srGround(0, h), radius: r.srGround(0.2, 0.65), alpha: r.srGround(0.12, 0.32), turn: 0))
        }
        if sheet.aged { // 霉斑只长在左右两边，写字的地方是干净的
            for _ in 0..<Int(46 * area) {
                let left = r.srGround(0, 1) < 0.5, d = pow(r.srGround(0, 1), 1.8) * 26
                flecks.append(SRGroundFleck(kind: .fox, x: left ? d : w - d, y: r.srGround(0, h), radius: 1.2 + pow(r.srGround(0, 1), 3) * 10, alpha: r.srGround(0.1, 0.24), turn: 0))
            }
        }
        for _ in 0..<Int(Double(sheet.gold) * area) {
            flecks.append(SRGroundFleck(kind: .gold, x: r.srGround(0, w), y: r.srGround(0, h), radius: 0.5 + pow(r.srGround(0, 1), 5) * 4.5, alpha: r.srGround(0.35, 0.8), turn: r.srGround(0, 6.28)))
        }
        if sheet.ruled { rules = [24, 28, w - 28, w - 24] }
    }

    /// 灯牌的倒影横着排开的样子，-0.4…0.4 分成 count 格；0 号是第一种强调色，1 号是第二种。
    public func streakProfile(count: Int) -> [[Double]] {
        guard count > 1 else { return [[], []] }
        return [false, true].map { second in
            (0..<count).map { i in
                let x = -0.4 + 0.8 * Double(i) / Double(count - 1)
                var sum = 0.0
                for streak in streaks where streak.second == second {
                    let away = (x - streak.x) / streak.half
                    sum += streak.strength * exp(-away * away)
                }
                return min(1, sum)
            }
        }
    }

    /// 地平线附近化掉多少：0 全化进背景，1 完整。
    public static func fade(atScreenY y: Double, camera: DGCamera) -> Double { srGroundSmooth(0, melt, y - camera.horizon) }

    /// 循环以后这一粒现在离镜头多远。
    public static func depth(of mark: SRGroundMark, scroll: Double) -> Double {
        let m = (mark.depth - near - scroll).truncatingRemainder(dividingBy: mark.period)
        return near + (m < 0 ? m + mark.period : m)
    }

    /// 摆到屏幕上，出了画的不要。light 是那一处的灯光 0…1。
    public func visible(camera: DGCamera, scroll: Double = 0, light: Double = 1) -> [SRGroundSpot] {
        marks.compactMap { mark in
            guard mark.kind != .air, mark.threshold <= light else { return nil }
            let d = Self.depth(of: mark, scroll: scroll)
            guard d - camera.push > 0.5 else { return nil }
            let p = camera.project(DGGround(distance: d, x: mark.x)), radius = max(0.8, mark.radius * p.scale)
            guard p.x >= 0, p.x <= camera.width, p.y >= camera.horizon, p.y <= camera.height else { return nil }
            let thin = min(1, pow(mark.radius * p.scale / radius, 2) * 3), end = 1 - srGroundSmooth(0.8, 1, (d - Self.near) / mark.period)
            return SRGroundSpot(x: p.x, y: p.y, radius: radius, alpha: mark.weight * thin * end * Self.fade(atScreenY: p.y, camera: camera))
        }
    }
}

extension DGRandom {
    mutating func srGround(_ a: Double, _ b: Double) -> Double { a + (b - a) * Double(next() >> 11) * 0x1p-53 }
}
private extension Double { var srGroundOrOne: Double { self == 0 ? 1 : self } }
