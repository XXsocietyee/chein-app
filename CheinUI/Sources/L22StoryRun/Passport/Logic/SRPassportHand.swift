import Foundation

/// 停住以后手来翻：每张纸现在几度、弯多少，手指碰到哪。照 book-hand.js。
/// 从第一站一直翻到清点。第 i 张纸后面是第 i+1 个跨页；最后还有一张，翻到头时只掀起一点。
struct SRPassportHand {
    typealias E = SRPassportEase
    struct Sheet {
        var turn = 0.0, speed = 0.0, bend = 0.0, twist = 0.0, goal = 0.0, isHeld = false
        /// 自己翻过去的那一下：走了多久、从几度起、往哪边。
        var run: (at: Double, from: Double, way: Double, long: Double)?
        var isMoving: Bool { isHeld || run != nil || turn != goal }
    }
    /// 一根手指。sheet 是捏着的那张；lead 是外沿往哪边走在前面；grip 是捏在离中缝多远。
    private struct Finger {
        var startY: Double, sheetY: Double, y: Double, x: Double, startX: Double, at: Double, speed = 0.0
        var sheet: Int?, lead = 0.0, twist = 0.0, grip = 0.0, offset = 0.0, gain = 1.0
        var hasMoved = false, isSideways = false, holdsBook = false, caught = 0.0
        /// 手指带着纸走到的那一处。
        var reach: Double { sheetY + (y - sheetY) * gain }
    }
    static let top = SRPassportCamera.top, slop = 8.0, fast = 380.0

    /// 每一页是哪个跨页。
    let spreads: [Int]
    let camera: SRPassportCamera, isStiff: Bool
    /// 要合上了，从这一页连着后面的几张一把翻到最后；平时没有。
    private var skip: Int?
    private(set) var sheets: [Sheet]
    /// 第一页还往前翻：没有纸可翻，整本上片掀起来一点再落回去。
    private(set) var book = 0.0
    private var bookSpeed = 0.0, bookGoal = 0.0
    private var finger: Finger?
    /// 这一格里落平了几张、多重（0～1），看过就清。
    private(set) var landings: [Double] = []

    /// page 不给就停在最后一页。
    init(camera: SRPassportCamera, isStiff: Bool, spreads: [Int] = [0, SRPassportScript.last], page start: Int? = nil) {
        let page = start ?? spreads.count - 1
        self.camera = camera; self.isStiff = isStiff; self.spreads = spreads
        sheets = spreads.indices.map { i in Sheet(turn: i < page ? Self.top : 0, goal: i < page ? Self.top : 0) }
    }

    private var end: Int { sheets.count - 1 }
    /// 现在（或者正要去）第几页。
    var page: Int { sheets[..<end].filter { $0.goal > 0 }.count }
    var isBusy: Bool { sheets.contains(where: \.isMoving) || book != 0 || bookSpeed != 0 || finger?.holdsBook == true }
    mutating func takeLandings() -> [Double] { defer { landings = [] }; return landings }

    // MARK: 给画面

    private func leaf(_ i: Int) -> SRPassportLeaf {
        let q = sheets[i], isDone = q.turn >= Self.top - 1e-3 && !q.isMoving
        return SRPassportLeaf(front: spreads[i], back: i < end ? spreads[skip == i ? end : i + 1] : spreads[i], turn: q.turn, bend: isStiff ? 0 : SRPassportLeaf.bend(q.bend, turn: q.turn), twist: q.twist, isResting: isDone)
    }
    private func isUp(_ q: Sheet) -> Bool { q.isMoving && q.turn > 0.02 }
    var shown: [SRPassportLeaf] {
        let up = sheets.indices.filter { isUp(sheets[$0]) }
        var all: [SRPassportLeaf] = []
        if let done = sheets[..<(skip ?? end)].indices.last(where: { sheets[$0].turn >= Self.top - 1e-3 && !sheets[$0].isMoving }) { all = [leaf(done)] }
        all += up.filter { sheets[$0].turn >= 90 }.map(leaf)
        all += up.filter { sheets[$0].turn < 90 }.reversed().map(leaf)
        return all
    }
    /// 底下露着的是哪个跨页。
    var low: Int { spreads[sheets.firstIndex { $0.turn <= 0.02 && !isUp($0) } ?? end] }

    // MARK: 手指

    private func height(_ i: Int, turn: Double, at v: Double, x: Double) -> Double {
        var l = leaf(i); l.turn = turn
        l.bend = isStiff ? 0 : SRPassportLeaf.bend(sheets[i].bend, turn: turn)
        return camera.onScreen(l.point(v, x: x, page: (camera.width, camera.height))).y
    }
    /// 手指在 y：这张纸该翻到几度，捏着的那一点才正好在手指底下。快落平时纸比手指先到头，剩下的一小段慢慢压平。
    private func solve(_ i: Int, y: Double, v: Double, x: Double) -> Double {
        var low = 0.0, high = 0.0, best = Double.infinity
        for n in 0...36 { let m = Self.top * Double(n) / 36, z = height(i, turn: m, at: v, x: x); if z < best { best = z; high = m } }
        if y <= best { return E.mix(high, Self.top, E.clamp((best - y) / (camera.height * 0.3)) * 0.9) }
        if y >= height(i, turn: 0, at: v, x: x) { return 0 }
        for _ in 0..<16 { let m = (low + high) / 2; if height(i, turn: m, at: v, x: x) > y { low = m } else { high = m } }
        return (low + high) / 2
    }

    /// 时刻是秒。
    mutating func down(x: Double, y: Double, at time: Double) {
        guard finger == nil else { return }
        let across = E.clamp(x - camera.screen.width / 2 - camera.open.x, -camera.width / 2, camera.width / 2)
        finger = Finger(startY: y, sheetY: y, y: y, x: across, startX: x, at: time)
        // 半空中的那张，手一按就停住。
        guard let i = sheets.indices.filter({ sheets[$0].isMoving }).min(by: { abs(sheets[$0].turn - Self.top / 2) < abs(sheets[$1].turn - Self.top / 2) }) else { return }
        let way = sheets[i].goal > sheets[i].turn ? 1.0 : -1
        finger?.caught = way
        grab(i, y: y, way: way)
    }
    private mutating func grab(_ i: Int, y: Double, way: Double) {
        guard var f = finger else { return }
        sheets[i].run = nil; sheets[i].isHeld = true; sheets[i].speed = 0
        // 捏的是纸上离手指最近的那一处，太靠中缝就往外挪。
        let spots = (0...14).map { camera.height * (0.5 + 0.48 * Double($0) / 14) }, turn = sheets[i].turn
        f.sheet = i; f.lead = way; f.sheetY = y; f.y = y
        f.grip = spots.min { abs(height(i, turn: turn, at: $0, x: f.x) - y) < abs(height(i, turn: turn, at: $1, x: f.x) - y) } ?? camera.height
        f.offset = height(i, turn: turn, at: f.grip, x: f.x) - y
        f.twist = E.clamp(f.x / (camera.width / 2), -1, 1) * 0.42
        finger = f
    }

    mutating func move(x: Double, y: Double, at time: Double) {
        guard var f = finger else { return }
        let dt = max(0.001, time - f.at)
        f.speed = E.mix(f.speed, (y - f.y) / dt, 1 - exp(-dt / 0.028)); f.at = time; f.y = y
        if f.hasMoved || f.isSideways {
            if f.sheet != nil, abs(f.speed) > 40 { f.lead = f.speed < 0 ? 1 : -1 }
            if f.holdsBook { bookGoal = 15 * (1 - exp(-max(0, y - f.sheetY) / 140)) }
            finger = f
            return
        }
        let dx = x - f.startX, dy = y - f.startY
        guard hypot(dx, dy) >= Self.slop else { finger = f; return }
        if abs(dx) > abs(dy) * 1.6, f.sheet == nil { f.isSideways = true; finger = f; return }
        let way = dy < 0 ? 1.0 : -1
        f.hasMoved = true
        if let i = f.sheet {
            // 接住的那张已经快落到头了，又往同一边拖：让它自己落完，翻下一张。
            let gone = way > 0 ? sheets[i].turn / Self.top : 1 - sheets[i].turn / Self.top
            guard gone > 0.72, way == f.caught, sheets.indices.contains(i + Int(way)) else { f.lead = way; finger = f; return }
            sheets[i].isHeld = false; sheets[i].goal = way > 0 ? Self.top : 0; sheets[i].speed = way * 420; f.sheet = nil
        }
        finger = f
        guard let i = pick(way) else { finger?.holdsBook = true; finger?.sheetY = y; return }
        grab(i, y: y, way: way)
        // 从中缝另一边起手，够不着那么远，走一点算一点半。
        let middle = camera.onScreen(.zero).y
        if (way > 0 && f.startY < middle - 6) || (way < 0 && f.startY > middle + 6) { finger?.gain = 1.5 }
    }

    /// 松手。没动过就告诉外面这是点了一下。
    @discardableResult mutating func up(y: Double, at time: Double, isCancelled: Bool = false) -> Bool {
        guard let f = finger else { return false }
        finger = nil
        if f.holdsBook { bookGoal = 0; return false }
        guard let i = f.sheet else { return !f.hasMoved && !f.isSideways && !isCancelled }
        sheets[i].isHeld = false
        // 只是按住了半空的那张：接着走完。
        guard f.hasMoved else { sheets[i].goal = f.caught > 0 && i < end ? Self.top : 0; sheets[i].speed = f.caught * 60; return false }
        let speed = time - f.at > 0.07 ? 0 : f.speed
        sheets[i].speed = E.clamp(-speed / camera.height / SRPassportCamera.radian, -900, 900)
        sheets[i].goal = i < end && Self.falls(turn: sheets[i].turn, speed: isCancelled ? 0 : speed) ? Self.top : 0
        return false
    }
    /// 过半落下，不过半弹回；甩得快（每秒几点，往上是负的），往哪边甩就去哪边。
    static func falls(turn: Double, speed: Double) -> Bool { abs(speed) > fast ? speed < 0 : turn > top / 2 }

    /// 往 way 那边翻的是哪一张：往后是还没翻过去的最上面那张，往前是最后翻过去的那张。
    private func pick(_ way: Double) -> Int? { way > 0 ? page : page > 0 ? page - 1 : nil }

    /// 点一下翻一页。翻到头了只掀起一点再落回去。
    mutating func go(_ way: Double, long: Double = SRPassportTimes.tap) {
        guard let i = pick(way) else { bookSpeed = 130; return }
        if i == end { sheets[i] = Sheet(turn: 0.4, speed: 105, bend: 0.3); return }
        let goal = way > 0 ? Self.top : 0
        if sheets[i].run != nil, sheets[i].goal == goal { return }
        sheets[i].goal = goal; sheets[i].run = (0, sheets[i].turn, way, long)
    }
    /// 不翻，直接换过去（减弱动态）。
    mutating func jump(_ way: Double) {
        guard let i = pick(way), i < end else { return }
        sheets[i] = Sheet(turn: way > 0 ? Self.top : 0, goal: way > 0 ? Self.top : 0)
    }
    /// 要合上了：从停着的这一页一把翻到最后一页，和翻一张一样久。
    mutating func finish(long: Double) {
        let i = page
        guard i < end, !isBusy else { return }
        for k in i..<end { sheets[k] = Sheet(turn: k == i ? 0 : Self.top, goal: Self.top) }
        sheets[i].run = (0, 0, 1, long); skip = i
    }
    /// 手指还按着。
    var isTouched: Bool { finger != nil }
    /// 要合上了：手里的放下，半空的落完。
    mutating func release() { if finger != nil { up(y: 0, at: .infinity, isCancelled: true) } }

    // MARK: 一格一格往前走

    /// dt 是秒。
    mutating func step(_ dt: Double) {
        for i in sheets.indices where sheets[i].isMoving { step(i, dt) }
        guard book != 0 || bookSpeed != 0 || bookGoal != 0 else { return }
        if finger?.holdsBook == true { book = bookGoal; return }
        bookGoal = 0
        let n = max(1, (dt / 0.004).rounded(.up)), h = dt / n
        for _ in 0..<Int(n) { bookSpeed += (-book * 190 - bookSpeed * 17) * h; book += bookSpeed * h }
        if abs(book) < 0.03, abs(bookSpeed) < 0.5 { book = 0; bookSpeed = 0 }
    }

    private mutating func step(_ i: Int, _ dt: Double) {
        var q = sheets[i]
        let from = q.turn
        defer { sheets[i] = q }
        if q.isHeld, let f = finger {
            let want = f.lead * 1.05 * sin(.pi * E.clamp(q.turn / Self.top)) + f.lead * 0.16
            q.bend += (want - q.bend) * (1 - exp(-dt * 16)); q.twist += (f.twist - q.twist) * (1 - exp(-dt * 12))
            sheets[i] = q
            q.turn = i == end ? 24 * (1 - exp(-max(0, f.sheetY - f.reach) / 150)) : solve(i, y: f.reach + f.offset, v: f.grip, x: f.x)
            q.speed = E.mix(q.speed, (q.turn - from) / dt, 1 - exp(-dt * 30))
            return
        }
        if var run = q.run {
            run.at += dt * 1000; q.run = run
            let u = E.clamp(run.at / run.long)
            q.turn = E.mix(run.from, q.goal, E.lift(u)); q.speed = (q.turn - from) / max(dt, 0.001)
            q.bend = 1.15 * sin(2 * .pi * pow(u, 0.9)) * run.way
            if u >= 1 { land(&q, i) }
            return
        }
        // 松手：弹簧接着手指的速度往该去的那边收；外沿跟在后面，落下去的那一下压平。
        let n = max(1, (dt / 0.004).rounded(.up)), h = dt / n
        for _ in 0..<Int(n) {
            q.speed += ((q.goal - q.turn) * 105 - q.speed * 14.5) * h
            let next = q.turn + q.speed * h
            if (q.goal - next) * (q.goal - q.turn) <= 0 || (abs(q.goal - next) < 0.25 && abs(q.speed) < 12) { land(&q, i); return }
            q.turn = next
        }
        q.bend += (E.clamp(-q.speed * 0.0019, -1, 1) - q.bend) * (1 - exp(-dt * 11)); q.twist *= exp(-dt * 7)
    }
    private mutating func land(_ q: inout Sheet, _ i: Int) {
        if i < end { landings.append(E.clamp(abs(q.speed) / 700)) }
        q = Sheet(turn: q.goal, goal: q.goal)
        if skip == i { skip = nil }
    }
}
