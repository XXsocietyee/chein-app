import Foundation
import SRCore

/// 什么时候读到这一段，决定写得多快。
public enum StoryTextPace: Equatable, Sendable {
    case hold      // 封面还盖着，先不演
    case opening   // 一章的第一段，当着人写
    case reading   // 往下读时陆续出现的

    public func speed(look: Look, count: Int) -> Double {
        guard self == .reading else { return count > 90 ? 1.8 : 1 }
        switch look {
        case .paper: return 2.4
        case .survival: return 1.4
        case .stardust: return 1.6
        case .cyber: return 1.8
        }
    }
}

/// CSS 的 cubic-bezier。
struct StoryBezier: Sendable {
    let x1: Double, y1: Double, x2: Double, y2: Double
    static let focus = StoryBezier(x1: 0.2, y1: 0.8, x2: 0.2, y2: 1)
    static let stroke = StoryBezier(x1: 0.35, y1: 0.05, x2: 0.45, y2: 1)
    static let dry = StoryBezier(x1: 0.3, y1: 0.6, x2: 0.3, y2: 1)
    static let easeOut = StoryBezier(x1: 0, y1: 0, x2: 0.58, y2: 1)

    func callAsFunction(_ x: Double) -> Double {
        if x <= 0 { return 0 }
        if x >= 1 { return 1 }
        func at(_ t: Double, _ a: Double, _ b: Double) -> Double { let s = 1 - t; return 3 * s * s * t * a + 3 * s * t * t * b + t * t * t }
        var lo = 0.0, hi = 1.0
        for _ in 0..<30 { let m = (lo + hi) / 2; if at(m, x1, x2) < x { lo = m } else { hi = m } }
        return at((lo + hi) / 2, y1, y2)
    }
}

/// 手写和打字的快慢不齐。同一段每次都一样，重画不会抖。
struct StoryUneven: Sendable {
    private var state: UInt32
    init(_ chars: [Character]) {
        let head = chars.first?.unicodeScalars.first?.value ?? 7
        state = UInt32(truncatingIfNeeded: chars.count &* 131) &+ head
    }
    mutating func next() -> Double {
        state = state &+ 0x6D2B79F5
        var t = (state ^ (state >> 15)) &* (state | 1)
        t = (t &+ ((t ^ (t >> 7)) &* (t | 61))) ^ t
        return Double(t ^ (t >> 14)) / 4294967296
    }
}

/// 一段字怎么出来，时间都是秒。四套主题各有各的办法：
/// 星尘一行一行对上焦；纸本一支笔一行一行写，标点处停一停，墨先湿后干；
/// 末世的字散着凝出来；城市一个字一个字敲出来。
public struct StoryTextTimeline: Equatable, Sendable {
    struct Step: Equatable, Sendable { var at: Double, reach: Double }

    public let look: Look
    /// 从头到尾要多久。0 就是直接完整出现。
    public let total: Double
    /// 纸本：笔空出来的时刻，下一段从这里接着写。墨还要再干一会儿。
    public let penUp: Double
    private let lineStart: [Double]
    private let charStart: [Double]
    private let pen: [[Step]]

    public static let focusBlur = 10.0, dryTime = 0.7
    /// 笔抬起来以后，这一段还算在写多久（网页在写完后 0.76 秒收尾）。
    public static let penRest = 0.76
    static let focusTime = 0.9, beadTime = 0.7

    /// `wait`：前一段还没写完，这一段等多久（只有纸本用）。`still`：减弱动态。
    public init(look: Look, plan: StoryTextPlan, speed: Double, still: Bool = false, wait: Double = 0) {
        self.look = look
        let n = plan.chars.count, v = max(0.1, speed)
        guard !still, n > 0, !plan.lines.isEmpty else {
            total = 0; penUp = 0; lineStart = []; charStart = []; pen = []
            return
        }
        var uneven = StoryUneven(plan.chars), lines: [Double] = [], chars = [Double](repeating: 0, count: n), strokes: [[Step]] = []
        var end = 0.0, up = 0.0
        switch look {
        case .stardust:
            var t = 0.0
            for line in plan.lines {
                lines.append(t)
                for i in line.range { chars[i] = t }
                end = t + Self.focusTime
                t += max(0.14, Double(line.range.count) * 0.014 / v)
            }
        case .paper:
            let pace = max(0.5, speed).squareRoot(), per = 0.05 / pace
            var t = max(0, wait)
            for line in plan.lines {
                lines.append(t)
                var at = 0.0, steps = [Step(at: 0, reach: 0)]
                for (k, i) in line.range.enumerated() {
                    let c = plan.chars[i], mark = Self.marks.contains(c)
                    chars[i] = t + at
                    at += per * (mark ? 0.45 : 0.78 + uneven.next() * 0.5)
                    let reach = line.width > 0 ? min(1, line.edges[k + 1] / line.width) : 1
                    steps.append(Step(at: at, reach: reach))
                    if mark {
                        at += (Self.stops.contains(c) ? 0.23 : 0.12) / pace
                        steps.append(Step(at: at, reach: reach))
                    }
                }
                strokes.append(steps)
                end = t + at + Self.dryTime
                t += at + 0.06 + uneven.next() * 0.05
            }
            up = t
        case .survival:
            let span = min(1.4, 0.5 + Double(n) * 0.009) / v
            for i in 0..<n { chars[i] = Double(i) / Double(n) * span * 0.45 + uneven.next() * span * 0.55 }
            end = span + Self.beadTime
        case .cyber:
            var t = 0.0
            for i in 0..<n {
                chars[i] = t
                t += ("，。、；：！？".contains(plan.chars[i]) ? 0.12 : 0.018 + uneven.next() * 0.034) / v
            }
            end = t
        }
        total = end; penUp = up; lineStart = lines; charStart = chars; pen = strokes
    }

    static let marks = Set("，、；：。！？…,.;:!?”」』）"), stops = Set("。！？…!?")

    public func finished(at t: Double) -> Bool { t >= total }

    /// 星尘：这一行对上焦没有，0 到 1。不透明度就是它，模糊是 `focusBlur × (1 − 它)`。
    public func focus(line: Int, at t: Double) -> Double {
        guard total > 0, look == .stardust, line < lineStart.count else { return 1 }
        return StoryBezier.focus((t - lineStart[line]) / Self.focusTime)
    }

    /// 纸本：笔走到这一行的几分之几。每个字里面先快后慢，标点处停着。
    public func written(line: Int, at t: Double) -> Double {
        guard total > 0, look == .paper, line < pen.count else { return 1 }
        let local = t - lineStart[line], steps = pen[line]
        guard local > 0 else { return 0 }
        guard let i = steps.firstIndex(where: { $0.at >= local }), i > 0 else { return 1 }
        let a = steps[i - 1], b = steps[i], d = b.at - a.at
        return a.reach + (b.reach - a.reach) * (d > 0 ? StoryBezier.stroke((local - a.at) / d) : 1)
    }

    /// 纸本：墨还有多湿，1 刚落笔，0 干了。
    public func wet(char: Int, at t: Double) -> Double {
        guard total > 0, look == .paper, char < charStart.count else { return 0 }
        return 1 - StoryBezier.dry((t - charStart[char]) / Self.dryTime)
    }

    /// 末世和城市：这个字出来多少。
    public func shown(char: Int, at t: Double) -> Double {
        guard total > 0, char < charStart.count else { return 1 }
        switch look {
        case .survival: return StoryBezier.easeOut((t - charStart[char]) / Self.beadTime)
        case .cyber: return t >= charStart[char] ? 1 : 0
        case .stardust, .paper: return 1
        }
    }

    /// 末世整段还有多糊：一直是 0。网页写了从糊 5 到清，但被 `.ln` 的 `filter:none!important` 盖掉，逐帧量到的都是不糊。
    public func mist(at t: Double) -> Double { 0 }
}

/// 哪几段演过了；纸本只有一支笔，后一段等前一段写完。
public struct StoryTextMemory: Equatable, Sendable {
    private var played: Set<String> = []
    private var penFree: Double = 0, dryAt: Double = 0
    public init() {}

    public func hasPlayed(_ key: String) -> Bool { played.contains(key) }

    /// 演一次并记下。已经演过返回 false。
    public mutating func play(_ key: String) -> Bool { played.insert(key).inserted }

    /// 前一段还没写完或墨没干，就排在它后面，隔 0.12 秒，最多等 2.5 秒。
    public func wait(now: Double) -> Double { max(penFree, dryAt) > now ? min(2.5, max(0, penFree - now) + 0.12) : 0 }
    /// `drying`：笔抬起来以后墨还要干多久。
    public mutating func write(until end: Double, drying: Double = 0) { penFree = max(penFree, end); dryAt = max(dryAt, end + drying) }
    public mutating func liftPen() { penFree = 0; dryAt = 0 }
}
