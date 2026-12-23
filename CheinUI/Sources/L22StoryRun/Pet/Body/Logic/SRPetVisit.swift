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
    }
    /// 每种题可以有自己的话和等多久，不给就用通用的。
    struct Words: Equatable, Sendable {
        var ok = ["我就知道你行。", "你动脑，我带路。", "今天的你好厉害。"], again = ["这下对了。", "对，就是这个。"], bad = ["换一个试试？", "我刚才也想选那个。"]
        var waitOK = 0.64, waitBad = 0.52
        static let last = "只剩一颗心了，慢慢来。", hint = "我闻到一条线索"
    }
    private enum Scene: Equatable, Sendable { case none, good(first: Bool, line: String), bad(line: String, hint: Bool) }

    /// 收起来了。
    var isTucked = false { didSet { if isTucked { scene = .none } } }
    private(set) var misses = 0
    private var scene = Scene.none, startedAt = 0.0, tappedAt: Double?, words = Words(), counts = [0, 0, 0]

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
        startedAt = now; tappedAt = nil
        let hint = misses > 1 && hasHint
        scene = .bad(line: hint ? Words.hint : livesLeft == 1 ? Words.last : turn(2, words.bad), hint: hint)
    }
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
            let s = t - (reduced ? 0 : 0.62)
            guard s >= 0 else { return p }
            p.clip = s < (first ? 2.6 : 1.7) ? (first ? .cheer : .talk) : .idle
            p.line = s < (first ? 2.6 : 2.2) ? line : nil
            if first, !reduced { p.hop = Self.hop(s, 34) + Self.hop(s - 0.62, 20) }
            return p
        case .bad(let line, let hint):
            let t = now - startedAt - (reduced ? 0 : words.waitBad), hold = hint ? 7.0 : 2.7
            guard t >= 0 else { return Pose() }
            var p = Pose(side: .bad, isIn: t < hold, clip: .sad)
            if let tappedAt { p.clip = .sniff; p.isIn = p.isIn && now - tappedAt < 1.3; return p }
            p.line = t < hold - (hint ? 0.3 : 0.5) ? line : nil
            p.offersHint = hint && p.isIn && p.line != nil
            return p
        }
    }
    /// 不用再看表了：没人来，已经缩回去，或者站在「继续」上面话也说完了。
    func isSettled(now: Double) -> Bool {
        switch scene {
        case .none: return true
        case .good: return now - startedAt > words.waitOK + 0.62 + 2.7
        case .bad: return now - startedAt > words.waitBad + 0.1 && !pose(now: now).isIn
        }
    }
    /// 0.52 秒跳一下。
    private static func hop(_ t: Double, _ height: Double) -> Double { t > 0 && t < 0.52 ? sin(t / 0.52 * .pi) * height : 0 }
}
