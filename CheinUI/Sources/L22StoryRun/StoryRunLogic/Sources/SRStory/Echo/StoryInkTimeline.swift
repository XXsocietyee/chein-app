import Foundation
import SRCore

/// 当着玩家的面再写一遍：快慢照当时的停顿来，停过的地方还会停。照原型 echo.js 的 `live`。
public struct StoryInkTimeline: Equatable, Sendable {
    public static let shortest = 1.5, longest = 5.2, bin = 4.0
    /// 写完以后墨干透要多久。
    public static let drying = 1.8

    public let duration: Double, end: Double
    private let marks: [Double]      // 写到第几格时花掉的时间
    private let pauses: [Double]     // 每一格停了多久，0...1

    /// `cut` 时照整句的快慢写，写到断的地方就停，所以比整句短。
    public init(length: Double, count: Int, dwell: [Int], cut: Double? = nil) {
        end = max(0, min(length, cut ?? length))
        let all = max(1, Int((max(0, length) / Self.bin).rounded(.up)) + 2)
        let pauses = (0..<all).map { i -> Double in
            guard !dwell.isEmpty else { return 0.08 }
            let d = dwell[min(dwell.count - 1, i * dwell.count / all)]
            return max(0.03, Double(min(9, max(0, d))) / 9)
        }
        self.pauses = pauses
        let used = max(1, Int((end / Self.bin).rounded(.up))), whole = max(used, Int((max(0, length) / Self.bin).rounded(.up)))
        var sum = 0.0, marks = [0.0]
        for i in 0..<used {
            let d = pauses[min(i, all - 1)], last = i == used - 1
            let share = last && end > 0 ? min(1, (end - Double(i) * Self.bin) / Self.bin) : 1 // 最后一格可能只写一截
            sum += (0.5 + 3.2 * d * d) * share
            marks.append(sum)
        }
        let left = (used..<max(used, whole)).reduce(0.0) { $0 + 0.5 + 3.2 * pauses[min($1, all - 1)] * pauses[min($1, all - 1)] }
        let total = max(sum + (cut == nil ? 0 : left), .ulpOfOne), span = Self.duration(count: count)
        self.marks = marks.map { $0 / total * span }
        duration = self.marks.last ?? span
    }

    /// 整句写多久只看字数。
    public static func duration(count: Int) -> Double { min(longest, max(shortest, Double(count) * 0.19)) }

    /// 开写后第 t 秒写到哪里。
    public func front(at t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= duration { return end }
        var low = 0, high = marks.count - 1
        while high - low > 1 { let mid = (low + high) / 2; if marks[mid] <= t { low = mid } else { high = mid } }
        let part = (t - marks[low]) / max(.ulpOfOne, marks[high] - marks[low])
        return min(end, (Double(low) + part) * Self.bin)
    }

    /// 写到这个位置是第几秒；没写到的是 nil。
    public func time(at place: Double) -> Double? {
        guard place <= end else { return nil }
        let p = max(0, place) / Self.bin, i = min(marks.count - 2, Int(p))
        let whole = i == marks.count - 2 ? max(.ulpOfOne, end / Self.bin - Double(i)) : 1
        return marks[i] + min(1, (p - Double(i)) / whole) * (marks[i + 1] - marks[i])
    }

    /// 在这个位置停了多久，0...1。
    public func pause(at place: Double) -> Double { pauses[min(pauses.count - 1, max(0, Int(place / Self.bin)))] }

    public func isDry(at t: Double) -> Bool { t >= duration + Self.drying }
}

/// 一个字此刻的样子。四种材料吃同一份进度，各有各的反应。
public struct StoryInkLook: Equatable, Sendable {
    public var body: Double     // 字本身有多实
    public var blur: Double     // 糊开几点
    public var halo: Double     // 停过的地方留下的一圈
    public var wet: Double      // 还没干的程度

    /// 笔尖前后多宽是过渡，照 kind.js 的 SOFT；多久干，照 WET。
    public static func soft(_ look: Look) -> Double { switch look { case .stardust: 13; case .paper: 9; case .survival, .cyber: 4 } }
    public static func drying(_ look: Look) -> Double { switch look { case .stardust: 1.1; case .paper: 1.5; case .survival: 0.2; case .cyber: 0.3 } }

    /// `age`：写上去多少秒了；nil 是早就写好的。
    public init(_ look: Look, age: Double?, pause: Double) {
        let wet = age.map { exp(-max(0, $0) / Self.drying(look)) } ?? 0
        self.wet = wet
        switch look {
        case .stardust: // 先是一片水光，字慢慢浮出来；停久了过曝
            body = 1 - wet * 0.96; blur = wet * 5; halo = Self.ramp(0.10, 0.9, pause) * (1 - wet)
        case .paper:    // 墨先落下，再慢慢洇
            body = 1 - wet * 0.12; blur = 0; halo = Self.ramp(0.12, 0.6, pause) * (1 - wet * 0.55)
        case .survival: // 手过之处立刻留下；停得久拓得深
            body = 1; blur = 0; halo = 0.76 + 0.24 * pause
        case .cyber:    // 刚亮的时候闪几下；停久了烧白
            let tick = age.map { Int($0 * 26) } ?? 0
            let shake = [0.35, 1, 0.55, 0.2, 1, 0.7, 1][min(6, tick)]
            body = age == nil ? 1 : 1 - (1 - shake) * wet; blur = 0; halo = 0.5 + 0.5 * Self.ramp(0.45, 1, pause)
        }
    }

    static func ramp(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}
