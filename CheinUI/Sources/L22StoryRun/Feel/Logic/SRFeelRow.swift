import Foundation

/// 一件事：哪个数从几变到几，照抄服务器前后两份。from 和 to 一样是已经满了。
struct SRFeelEvent: Equatable, Sendable {
    var stat: DGStat, from: Int, to: Int
    var isLoss: Bool { to < from }
}

/// 一件事怎么演：哪一刻换成几，一共多久。一次变几点就一点接一点，每次快一点。
struct SRFeelPlan: Equatable, Sendable {
    struct Step: Equatable, Sendable { var at: Double, n: Int }
    let steps: [Step], duration: Double, hold: Double, isLast: Bool

    init(_ e: SRFeelEvent, reduced: Bool = false) {
        let count = abs(e.from - e.to), each = (e.isLoss ? SRFeelBeat.lose.seconds : SRFeelBeat.gain.seconds) / Double(max(1, count)).squareRoot(), way = e.isLoss ? -1 : 1
        steps = (0..<max(1, count)).map { i in Step(at: reduced ? 0 : SRFeelBeat.lead + Double(i) * each, n: count == 0 ? e.to : e.from + way * (i + 1)) }
        duration = reduced ? 0 : SRFeelBeat.lead + Double(max(1, count)) * each
        hold = e.isLoss ? SRFeelBeat.holdLose : SRFeelBeat.holdGain
        isLast = e.stat == .hp && e.to == 1
    }
}

/// 顶上那一颗：只在变的那一刻出来，一次只演一件，后来的排队。只剩 1 时留着一直跳，直到这道题做完。
/// 不碰时钟，now 由外面传；`step` 回这一刻要震什么、念什么。
struct SRFeelRow: Equatable, Sendable {
    enum Cue: Equatable, Sendable { case say(SRFeelEvent), loss, crack, gain, last }
    private struct Playing: Equatable, Sendable { var event: SRFeelEvent, plan: SRFeelPlan, start: Double, next = 0 }

    private(set) var meter: SRFeelMeter?
    /// 剩下的那 1 点正留着。
    private(set) var isLast = false
    private var waiting: [SRFeelEvent] = [], playing: Playing?, shownAt = 0.0, readyAt = -Double.infinity, leavesAt: Double?, isOver = false
    var reduced = false
    /// 各最多几点，以服务器给的为准。
    var caps: [DGStat: Int] = [:]

    private func cap(_ stat: DGStat) -> Int { caps[stat] ?? stat.cap }

    mutating func push(_ e: SRFeelEvent) {
        func inside(_ n: Int) -> Int { min(cap(e.stat), max(0, n)) }
        waiting.append(SRFeelEvent(stat: e.stat, from: inside(e.from), to: inside(e.to)))
    }

    /// 走到 now，把到点的事做掉。
    mutating func step(_ now: Double) -> [Cue] {
        var cues: [Cue] = []
        while true {
            if var one = playing {
                let plan = reduced ? SRFeelPlan(one.event, reduced: true) : one.plan
                while one.next < plan.steps.count, now >= one.start + plan.steps[one.next].at {
                    meter?.turn(to: plan.steps[one.next].n, now: one.start + plan.steps[one.next].at)
                    cues.append(one.event.isLoss ? .crack : .gain); one.next += 1
                }
                playing = one
                let end = one.start + plan.duration
                guard one.next >= plan.steps.count, now >= end else { break }
                playing = nil; readyAt = reduced ? now + SRFeelBeat.between : end
                if plan.isLast, !isOver { isLast = true; leavesAt = nil; cues.append(.last) } else { leavesAt = end + plan.hold }
            } else if !waiting.isEmpty, now >= readyAt {
                let e = waiting.removeFirst()
                show(e.stat, e.from, now)
                playing = Playing(event: e, plan: SRFeelPlan(e), start: now)
                cues.append(.say(e))
                if e.isLoss { cues.append(.loss) }
            } else { break }
        }
        if let at = leavesAt, playing == nil, now >= at + SRFeelBeat.bye { meter = nil; leavesAt = nil }
        return cues
    }

    /// 打开一道题时 HP 本来就只剩 1：直接摆出来，一直跳。
    mutating func open(hp: Int?, now: Double) -> [Cue] {
        isOver = false
        if var m = meter { m.isCalm = false; meter = m }
        guard hp == 1, playing == nil, waiting.isEmpty else { return [] }
        show(.hp, 1, now); isLast = true
        return [.last]
    }
    /// 这道题做完了：不再催，过一会儿收走。
    mutating func finish(now: Double) {
        isOver = true; meter?.isCalm = true
        if isLast { isLast = false; leavesAt = now + SRFeelBeat.calm }
    }
    mutating func close() { let old = self; self = SRFeelRow(); reduced = old.reduced; caps = old.caps }

    private mutating func show(_ stat: DGStat, _ n: Int, _ now: Double) {
        if meter == nil { shownAt = now }
        if meter?.stat != stat || meter?.n != n || meter?.most != cap(stat) { meter = SRFeelMeter(stat, n, most: cap(stat), now: now) }
        meter?.isCalm = isOver; isLast = false; leavesAt = nil
    }

    /// 刚出来的 0.2 秒从上面 10 个点落下来，一边变浓；走的时候淡掉。
    func place(now: Double) -> (rise: Double, alpha: Double) {
        guard meter != nil else { return (0, 0) }
        let come = reduced ? 1 : SRFeelCurve.easeOut.at((now - shownAt) / SRFeelBeat.enter)
        let gone = playing == nil ? leavesAt.map { SRFeelCurve.ease.at((now - $0) / SRFeelBeat.fade) } ?? 0 : 0
        return (-10 * (1 - come), come * (1 - gone))
    }

    /// 下一次有事是什么时候；nil 是没有事了。
    func due(now: Double) -> Double? {
        if let one = playing {
            guard !reduced else { return now }
            return one.start + (one.next < one.plan.steps.count ? one.plan.steps[one.next].at : one.plan.duration)
        }
        return waiting.isEmpty ? leavesAt.map { $0 + SRFeelBeat.bye } : max(now, readyAt)
    }
}

/// 能停的钟：切到后台就停在那一刻，回来接着走。
struct SRFeelClock: Equatable, Sendable {
    private var lost = 0.0, stoppedAt: Double?
    var isStopped: Bool { stoppedAt != nil }
    func now(_ raw: Double) -> Double { (stoppedAt ?? raw) - lost }
    mutating func stop(_ raw: Double) { if stoppedAt == nil { stoppedAt = raw } }
    mutating func go(_ raw: Double) { if let at = stoppedAt { lost += max(0, raw - at); stoppedAt = nil } }
}
