import Foundation

/// 走路时地往后退。退多少只看脚迈了几帧，不看表，所以掉帧、变速都不会打滑。
public struct SRGroundScroll: Equatable, Sendable {
    /// 一步 1.35 个单位（网页每 1.35 留一个脚印）；一轮动作 16 帧正好两步。
    public static let step = 1.35, framesPerCycle = 16.0, stepsPerCycle = 2.0, clipRate = 20.0
    public static let unitsPerFrame = step * stepsPerCycle / framesPerCycle
    public static let printLimit = 30

    public struct Print: Equatable, Sendable {
        /// at 是踩下去那一刻的总路程，born 是那一刻的秒数。
        public var x: Double, at: Double, born: Double
        public init(x: Double, at: Double, born: Double) { self.x = x; self.at = at; self.born = born }
    }

    /// 一共走了多远。
    public private(set) var offset: Double
    /// 最近三十个脚印，从旧到新。
    public private(set) var prints: [Print] = []
    private var steps = 0, carry = 0.0

    public init(offset: Double = 0) { self.offset = offset }

    /// 脚迈了几帧（可以是小数），地就退几帧的路。spot 是宠物站的地方。
    public mutating func walk(frames: Double, spot: DGGround, now: Double) {
        guard frames > 0, frames.isFinite else { return }
        let from = offset, moved = frames * Self.unitsPerFrame
        offset += moved
        // 切到后台很久才回来：中间的脚印反正看不见，只补最后这些。
        let total = carry + moved, count = (total / Self.step).rounded(.down)
        let skipped = max(0, count - Double(Self.printLimit))
        var index = skipped + 1
        while index <= count {
            let at = from + index * Self.step - carry
            let left = (steps + Int(index)) % 2 == 1
            prints.append(Print(x: spot.x + (left ? -0.7 : 0.7), at: spot.distance + at, born: now))
            index += 1
        }
        steps = (steps + Int(count.truncatingRemainder(dividingBy: 2))) % 2
        carry = total - count * Self.step
        if prints.count > Self.printLimit { prints.removeFirst(prints.count - Self.printLimit) }
    }

    /// 按动作本来的速度走 dt 秒。
    public mutating func walk(seconds dt: Double, rate: Double = 1, spot: DGGround, now: Double) {
        walk(frames: max(0, dt) * Self.clipRate * max(0, rate), spot: spot, now: now)
    }

    /// 走到这么远，脚该在第几帧。身子和地用同一个数，就不会各走各的。
    public static func frame(at offset: Double) -> Double {
        let f = (offset / unitsPerFrame).truncatingRemainder(dividingBy: framesPerCycle)
        return f < 0 ? f + framesPerCycle : f
    }
    /// 想走这么快（单位每秒），动作要放几倍速。
    public static func rate(forSpeed speed: Double) -> Double { max(0, speed) / (unitsPerFrame * clipRate) }

    /// 地上一处东西，现在离镜头多远。
    public func distance(of base: Double) -> Double { base - offset }

    /// 脚印还剩多少：雪上留 14 秒，别处 6 秒；星尘里不是脚印，是一圈慢慢散开的光。
    public static func fade(_ print: Print, now: Double, tone: SRGroundTone) -> (size: Double, alpha: Double) {
        let age = max(0, now - print.born), left = min(1, max(0, 1 - age / (tone.snow > 0 ? 14 : 6)))
        let star = tone.look == .stardust
        return (left * (star ? 1 + age * 1.4 : 1), star ? 0.5 : tone.snow > 0 ? 0.3 : 0.16)
    }
}
