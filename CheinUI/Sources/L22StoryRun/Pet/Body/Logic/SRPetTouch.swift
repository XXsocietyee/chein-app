import Foundation

/// 手指在宠物身上，从按下到抬起：点哪儿、来回摸、拎起来、扔出去。
/// u 是离它中间多远，v 是从脚往上多高，都按身高算；x、y 是屏幕上的点；now 是外面传进来的秒数。
struct SRPetTouch: Equatable, Sendable {
    typealias Zone = SRPetShape.Part
    enum Act: Equatable, Sendable {
        /// 轻点。times 是 1.6 秒内连着的第几下，right 是点在右半边。
        case tap(Zone, times: Int, right: Bool)
        /// 开始享受、又摸下来一撮毛、摸了很久、松手。
        case rubBegan, rubbed, rubPurr, rubEnded
        case lifted
        /// 横着、往远处、往上各多快，单位每秒。
        case dropped(side: Double, away: Double, up: Double)
        /// 故事页：一把划过去，收起来或者叫出来。
        case swiped(right: Bool)
    }
    /// 住在哪儿。宠物模式里整块都是它的；故事页里竖着划是在翻页，横着划一把是收起它。
    enum Place: Equatable, Sendable { case stage, page }

    static let holdToLift = 0.33, still = 10.0, tapReach = 12.0, again = 1.6
    static let rubStart = 90.0, firstTuft = 200.0, nextTuft = 150.0, purrAt = 620.0, swipeReach = 26.0
    /// 手停住这么久才松开，就是轻轻放下，不算甩。
    static let rest = 0.1

    private struct Track: Equatable, Sendable { var x: Double, y: Double, at: Double }
    let shape: SRPetShape, place: Place
    private var began: Track?, last = Track(x: 0, y: 0, at: 0), moved = 0.0, rub = 0.0, nextRub = firstTuft, hasPurred = false
    private var trail: [Track] = [], times = 0, tappedAt = -9.0, far = 0.0, near = 0.0, hasTurned = false
    private(set) var isLifted = false, isRubbing = false
    var isDown: Bool { began != nil }
    /// 按着没动：毛往下陷，不往旁边歪。
    var isStill: Bool { moved < Self.still }
    var point: (x: Double, y: Double) { (last.x, last.y) }

    init(shape: SRPetShape, place: Place = .stage) { self.shape = shape; self.place = place }

    /// 手指还算不算在它身上。比点得到的那一块大一圈，来回摸时冲出去一点也算；瘦的按瘦的算。
    static func isInside(u: Double, v: Double, shape: SRPetShape) -> Bool {
        v > -0.05 && v < shape.tall * 1.05 && abs(u) < min(0.588, shape.half * 1.18)
    }

    mutating func down(_ x: Double, _ y: Double, now: Double) {
        guard x.isFinite, y.isFinite, now.isFinite else { return }
        let t = Track(x: x, y: y, at: now)
        began = t; last = t; moved = 0; rub = 0; nextRub = Self.firstTuft; isRubbing = false; hasPurred = false; isLifted = false; trail = [t]; far = x; near = x; hasTurned = false
    }
    mutating func move(_ x: Double, _ y: Double, inside: Bool, now: Double) -> [Act] {
        guard let b = began, x.isFinite, y.isFinite, now.isFinite else { return [] }
        let t = Track(x: x, y: y, at: now), d = hypot(x - last.x, y - last.y)
        moved = max(moved, hypot(x - b.x, y - b.y)); last = t
        trail.append(t); if trail.count > 6 { trail.removeFirst() }
        // 往回走了 6 点才算来回，手抖不算。
        far = max(far, x); near = min(near, x)
        if far > b.x + 6 && x < far - 6 || near < b.x - 6 && x > near + 6 { hasTurned = true }
        guard !isLifted, inside else { return [] }
        rub += d
        var out: [Act] = []
        if rub > Self.rubStart, !isRubbing, place == .stage || hasTurned { isRubbing = true; out.append(.rubBegan) }
        guard isRubbing else { return out }
        if rub > nextRub { nextRub = rub + Self.nextTuft; out.append(.rubbed) }
        if rub > Self.purrAt, !hasPurred { hasPurred = true; out.append(.rubPurr) }
        return out
    }
    /// 每一帧问一次：按住不动够久，就拎起来了。
    mutating func hold(now: Double) -> [Act] {
        guard let b = began, !isLifted, !isRubbing, moved < Self.still, now - b.at > Self.holdToLift else { return [] }
        isLifted = true
        return [.lifted]
    }
    /// scale：它站的地方一个单位有几个点。
    mutating func up(u: Double, v: Double, scale: Double, now: Double) -> [Act] {
        guard let b = began else { return [] }
        defer { began = nil; isLifted = false; isRubbing = false }
        if isLifted {
            guard let a = trail.first, let c = trail.last, now - c.at <= Self.rest else { return [.dropped(side: 0, away: 0, up: 0)] }
            let t = max(0.03, c.at - a.at), k = max(1, scale), side = (c.x - a.x) / t / k, up = -(c.y - a.y) / t / k
            return [.dropped(side: min(14, max(-14, side)), away: min(26, max(0, up * 0.9)), up: min(22, max(-4, up * 0.7)))]
        }
        if isRubbing { return [.rubEnded] }
        if place == .page, abs(last.x - b.x) > Self.swipeReach { return [.swiped(right: last.x > b.x)] }
        guard moved < Self.tapReach else { return [] }
        times = now - tappedAt < Self.again ? times + 1 : 1; tappedAt = now
        return [.tap(shape.part(at: v), times: times, right: u > 0)]
    }
    /// 来电话、手势被系统收走：拎着的轻轻放下，别的当没碰过。
    mutating func cancel() -> [Act] {
        let was = isLifted
        began = nil; isLifted = false; isRubbing = false
        return was ? [.dropped(side: 0, away: 0, up: 0)] : []
    }

    /// 该说哪一类话。肚子：第一下、第二三下、再戳就不理你。
    static func topic(_ zone: Zone, times: Int) -> SRPetTopic {
        switch zone { case .head: .head; case .foot: .foot; case .belly: times <= 1 ? .poke : times < 4 ? .again : .lots }
    }
}

/// 故事页里，在它身上按下的手指归谁：横着摸、按住不动归它，竖着快划归页面。定了就不改。
enum SRPetClaim: Equatable, Sendable {
    case waiting, pet, page
    /// 比滚动视图自己认手势（10 点）早一点定，才不会抢起来。
    static let reach = 8.0, quick = 120.0

    /// dx、dy 是离按下那一点多远，elapsed 是过了几秒。
    static func of(dx: Double, dy: Double, elapsed: Double, place: SRPetTouch.Place) -> SRPetClaim {
        if place == .stage { return .pet }
        let d = hypot(dx, dy)
        if d < reach { return elapsed > SRPetTouch.holdToLift ? .pet : .waiting }
        if abs(dx) >= abs(dy) { return .pet }
        return d / max(0.001, elapsed) >= quick ? .page : .pet
    }
}

/// 碰它的时候它为了什么开口。名字和宠物模式那张话题表一样。
enum SRPetTopic: String, CaseIterable, Sendable { case wake, poke, again, lots, head, foot, rub, lift, drop, fly, land }

/// 被碰到时说的话，照网页，轮着来。
struct SRPetTouchTalk: Equatable, Sendable {
    private var turns: [SRPetTopic: Int] = [:], saidAt = -9.0

    static func lines(_ topic: SRPetTopic) -> [String] {
        switch topic {
        case .wake: ["我没睡。", "到了吗？"]
        case .poke: ["痒！", "别戳，刚梳好的毛。", "肚子那块最软。"]
        case .again: ["还来！", "再戳我就掉毛了。", "你手好凉。"]
        case .lots: ["不理你了。", "……好吧，再摸一下。"]
        case .head: ["嘿，别压角。", "头发乱了！"]
        case .foot: ["别挠脚！", "痒痒痒！"]
        case .rub: ["左边一点……", "别停。", "就这儿，舒服。"]
        case .lift: ["飞起来了！", "高一点！"]
        case .drop: ["哎哟！", "轻点放。"]
        case .fly: ["再来一次！", "我自己跑回来了。"]
        case .land: ["落地！", "站稳了。"]
        }
    }
    /// 刚说完 0.7 秒内不抢话，只有被拎起来那一声例外。
    mutating func line(_ topic: SRPetTopic, pet: DGPet, now: Double) -> String? {
        guard now - saidAt >= 0.7 || topic == .lift else { return nil }
        let all = Self.lines(topic), n = turns[topic, default: 0]
        turns[topic] = n + 1; saidAt = now
        return SRPetWords.line(all[n % all.count], pet: pet)
    }
    /// 气泡留几秒，按字数。
    static func seconds(_ line: String) -> Double { 1.7 + Double(line.count) * 0.09 }
}
