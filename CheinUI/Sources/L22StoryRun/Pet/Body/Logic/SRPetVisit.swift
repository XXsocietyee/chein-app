import Foundation

/// 做题时宠物不在场，有了结果才来。对和错是两种来法，收起来的不会自己出来。
struct SRPetVisit: Equatable, Sendable {
    /// ok 从右边进来，站到「继续」上面；bad 从底下探出半个身子。
    enum Side: String, Sendable { case ok, bad }
    struct Pose: Equatable, Sendable {
        var side: Side?, isIn = false, clip = DGPetClip.idle, line: String?
        /// 点它就给提示。
        var offersHint = false
        /// 这一刻正跳到多高（点）。
        var hop = 0.0
        /// 跳之外多做的那一下。
        var flourish = SRPetFlourish()
        /// 走进来要几秒。
        var arrive = 0.62
    }
    /// 每种题可以有自己的话和等多久，不给就用通用的。
    struct Words: Equatable, Sendable {
        var ok = ["我就知道你行。", "你动脑，我带路。", "今天的你好厉害。"], again = ["这下对了。", "对，就是这个。"], bad = ["换一个试试？", "我刚才也想选那个。"]
        var waitOK = 0.64, waitBad = 0.52
        /// 给了就照网页：waitOK 以后进来，走到了先站着，从进来那一刻算到这么久才欢呼、说话。不给就是一到就欢呼。
        var cheerAt: Double?
        /// 这种题自己的动作。
        var right = SRPetFlourish.Kind.hops, wrong = SRPetFlourish.Kind.none
        static let last = "HP 只剩 1 了，慢慢来。", hint = "我闻到一条线索"
    }
    private enum Scene: Equatable, Sendable { case none, good(first: Bool, line: String), bad(line: String, hint: Bool, last: Bool), quiet }

    /// 收起来了。
    var isTucked = false { didSet { if isTucked { scene = .none } } }
    private(set) var misses = 0
    private var scene = Scene.none, startedAt = 0.0, tappedAt: Double?, lookedAt: Double?, words = Words(), counts = [0, 0, 0]

    /// 换了一道题。
    mutating func open(words: Words = Words()) { self.words = words; misses = 0; scene = .none; tappedAt = nil }
    /// 离开这道题。
    mutating func close() { scene = .none; tappedAt = nil }

    /// 答对了。first：一次就对。
    mutating func solved(firstTry first: Bool, now: Double) {
        guard !isTucked else { return }
        startedAt = now; tappedAt = nil
        scene = .good(first: first, line: first ? turn(0, words.ok) : turn(1, words.again))
    }
    /// 答错了。连着错两下只来一次，按后一下来。一颗心都不剩时不来，摇球那一场里见。
    mutating func missed(livesLeft: Int, hasHint: Bool, now: Double) {
        misses += 1
        guard !isTucked, livesLeft >= 1 else { return }
        startedAt = now; tappedAt = nil; lookedAt = nil
        let hint = misses > 1 && hasHint
        scene = .bad(line: hint ? Words.hint : livesLeft == 1 ? Words.last : turn(2, words.bad), hint: hint, last: livesLeft == 1)
    }
    /// 剧情选择没有对错：慢慢走进来，闻闻刚写的字，陪着看，不说话。
    mutating func keepCompany(now: Double) { guard !isTucked else { return }; startedAt = now; tappedAt = nil; scene = .quiet }
    /// 玩家又动手了（排序把工具拿起来）：不垂头了，抬起来看着。
    mutating func lookUp(now: Double) { if case .bad = scene, tappedAt == nil, lookedAt == nil, pose(now: now).isIn { lookedAt = now } }
    /// 点它。返回 true 就把提示打开；只给一次。
    mutating func tap(now: Double) -> Bool {
        guard pose(now: now).offersHint else { return false }
        tappedAt = now
        return true
    }
    private mutating func turn(_ i: Int, _ lines: [String]) -> String { defer { counts[i] += 1 }; return lines.isEmpty ? "" : lines[counts[i] % lines.count] }

    func pose(now: Double, reduced: Bool = false) -> Pose {
        switch scene {
        case .none: return Pose()
        case .good(let first, let line):
            // 等「继续」出来，再走进来，站定了才说话。
            let t = now - startedAt - (reduced ? 0 : words.waitOK)
            guard t >= 0 else { return Pose() }
            var p = Pose(side: .ok, isIn: true, clip: reduced ? .idle : .walk)
            let s = t - (reduced ? 0 : cheer)
            guard s >= 0 else { if t > 0.7 { p.clip = .idle }; return p }
            p.clip = s < (first ? 2.6 : 1.7) ? (first ? .cheer : .talk) : .idle
            p.line = s < (first ? 2.6 : 2.2) ? line : nil
            guard !reduced else { return p }
            p.flourish = SRPetFlourish.at(s, words.right, first: first)
            if let clip = p.flourish.clip { p.clip = clip } else if first, case .spin = words.right, s > SRPetFlourish.turnAfter { p.clip = .idle }
            if first { p.hop = (words.right == .press ? p.flourish.y : Self.hop(s, 34)) + Self.hop(s - 0.62, 20) }
            return p
        case .quiet:
            let t = now - startedAt
            return Pose(side: .ok, isIn: true, clip: reduced ? .idle : t < 1.15 ? .walk : t < 2.75 ? .sniff : .idle, arrive: 1.15)
        case .bad(let line, let hint, let last):
            let t = now - startedAt - (reduced ? 0 : words.waitBad), hold = hint ? 7.0 : 2.7
            guard t >= 0 else { return Pose() }
            var p = Pose(side: .bad, isIn: t < hold, clip: .sad)
            if let tappedAt { p.clip = .sniff; p.isIn = p.isIn && now - tappedAt < 1.3; return p }
            if lookedAt != nil { p.clip = .idle }
            if !reduced, !hint, !last { p.flourish = SRPetFlourish.at(t, words.wrong, first: false) }
            p.line = t < hold - (hint ? 0.3 : 0.5) ? line : nil
            p.offersHint = hint && p.isIn && p.line != nil
            return p
        }
    }
    /// 不用再看表了：没人来，已经缩回去，或者站在「继续」上面话也说完了。
    func isSettled(now: Double) -> Bool {
        switch scene {
        case .none: return true
        case .good(let first, _): return now - startedAt > words.waitOK + cheer + max(2.7, SRPetFlourish.length(words.right, first: first) + 0.1)
        case .quiet: return now - startedAt > 2.85
        case .bad: return now - startedAt > words.waitBad + 0.1 && !pose(now: now).isIn
        }
    }
    private var cheer: Double { max(0.62, words.cheerAt ?? 0.62) }
    /// 0.52 秒跳一下。
    private static func hop(_ t: Double, _ height: Double) -> Double { t > 0 && t < 0.52 ? sin(t / 0.52 * .pi) * height : 0 }
}
