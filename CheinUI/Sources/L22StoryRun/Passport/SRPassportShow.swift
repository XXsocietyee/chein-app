#if canImport(UIKit)
import SRCore
import SwiftUI
import UIKit

/// 护照这一场：钟、手、图。画面问它此刻是什么样子，界面问它现在能不能翻。
@MainActor final class SRPassportShow: ObservableObject {
    struct Heading: Equatable { var words: [String], opacity: Double }
    /// 点开来看的一样：从页上的哪里揭起来。
    struct Lens: Equatable {
        var index: Int, name: String, note: String, picture: CGImage, x: Double, y: Double, width: Double, height: Double, turn: Double
        static func == (a: Self, b: Self) -> Bool { a.index == b.index }
    }

    private(set) var content: SRPassportContent
    let look: Look
    /// 几站在前面、怎么排，开场就定了，迟到的图不改它。
    let book: SRPassportBook
    @Published private(set) var isReady = false
    @Published private(set) var heading = Heading(words: [], opacity: 0)
    /// 停稳了，归手翻。
    @Published private(set) var isResting = false
    @Published private(set) var page: Int
    /// 照片落定以后停不停，玩家按了没有。
    @Published private(set) var gate: SRPassportGate
    @Published var lens: Lens? { didSet { if let lens { lifted = lens.index } } }

    private(set) var script: SRPassportScript?, store: SRPassportStore?, pose = SRPassportPose(), clock = 0.0
    /// 揭起来的那一样，页上先藏掉，放回去才再画。
    var lifted: Int? { didSet { redraw(); if lifted == nil, isStill, fresh != nil { refresh() } } }
    weak var surface: SRPassportSurface?
    weak var feel: DGFeelSink?
    /// 减弱动态：直接是翻开的样子，等按了「盖章」换成盖好的，钟不走。
    @Published var isStill = false
    var onDone: () -> Void = {}

    /// 给了就停在这一刻，不走。
    private let fixed: Double?
    private var tally: SRPassportTally
    /// 这本走完过：不重演，进来就是翻开、盖好章的，归手翻。
    let isSeen: Bool
    private var ms = 0.0, hand: SRPassportHand?, fresh: SRPassportContent?, scale: CGFloat = 1, link: CADisplayLink?, last = 0.0, beats = 0, isLeaving = false, isOver = false, asked = -1, felt = -1.0
    /// 前后那几面还没备好时点的一下，备好了就翻。
    private var queued: Double?

    init(content: SRPassportContent, look: Look, fixed: Double? = nil) {
        self.content = content; self.look = look; self.fixed = fixed
        book = content.book; _page = Published(initialValue: content.book.turns.count - 1)
        tally = SRPassportTally(stops: content.stops.count, clues: content.clues, items: content.items.count, dice: content.dice.count)
        isSeen = fixed == nil && SRPassportSeals().has(content.key)
        _gate = Published(initialValue: SRPassportGate(isSealed: isSeen))
    }

    // MARK: 进来和离开

    /// 知道屏幕多大了才摆得了；转屏、分屏变了大小就重来一遍摆，时刻不动。
    func appear(size: CGSize, scale: CGFloat) {
        let camera = SRPassportCamera(width: size.width, height: size.height)
        guard let kit = SRPassportKit.shared, camera != script?.camera else { return }
        let script = SRPassportScript(look: DGLook(look), camera: camera), store = SRPassportStore(kit: kit, book: book)
        self.script = script; self.store = store; self.scale = scale; asked = -1
        if isStill {
            ms = gate.step(to: SRPassportGate.at)
            if !gate.isHeld { isResting = true; page = book.sealPage }
        } else if isSeen, ms == 0 {
            ms = SRPassportTimes.rests; isResting = true; page = book.sealPage
        }
        if isResting { hand = grip(at: page, camera, script) }
        store.start(content, look: look, camera: camera, scale: scale) { [weak self] in MainActor.assumeIsolated { self?.loaded() } }
    }
    private func grip(at page: Int, _ camera: SRPassportCamera, _ script: SRPassportScript) -> SRPassportHand {
        SRPassportHand(camera: camera, isStiff: script.isStiff, spreads: book.turns, page: page)
    }
    /// 迟到的图。还没翻开就直接用；翻开了等停着的时候换，手里没有纸、也没有揭起来看的那一样才换。
    func renew(_ content: SRPassportContent) {
        guard content.late != self.content.late, content.stops.count == self.content.stops.count else { return }
        fresh = content
        refresh()
    }
    private func refresh() {
        guard let next = fresh else { return }
        guard let store, let camera = script?.camera else { take(next); return }
        let isParked = isResting ? hand?.isBusy != true && !isLeaving : gate.isHeld || (!isStill && fixed == nil && ms < Self.early)
        guard store.isReady, isParked, lens == nil, lifted == nil else { return }
        take(next)
        store.renew(next, look: look, camera: camera, scale: scale)
        asked = -1; ask()
    }
    /// 书还合着落下来的头一小段，换了也来得及备。
    private static let early = 800.0
    private func take(_ next: SRPassportContent) {
        content = next; fresh = nil
        tally = SRPassportTally(stops: next.stops.count, clues: next.clues, items: next.items.count, dice: next.dice.count)
    }
    private func loaded() {
        guard let store, store.isReady else { return }
        if isResting || gate.isHeld { asked = -1 }
        ask()
        guard store.has(faces(pose(at: fixed ?? ms))) || (fixed == nil && !isStill) else { return }
        if !isReady { isReady = true }
        if fixed != nil || isStill { settle(); redraw() }
    }
    func start() {
        guard link == nil, fixed == nil, !isStill, !isOver else { return }
        last = 0
        let l = CADisplayLink(target: SRPassportTick(self), selector: #selector(SRPassportTick.tick(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 60)
        l.add(to: .main, forMode: .common); link = l
    }
    /// 切到后台：停在这一刻，手里的放下，回来接着走。
    func pause() { link?.invalidate(); link = nil; hand?.release() }

    // MARK: 一帧

    fileprivate func tick(_ now: Double) {
        let dt = last == 0 ? 1 / 60.0 : min(0.034, max(0.001, now - last))
        last = now; beats += 1
        if store?.isReady == true { SRSharpness.frame(at: now) }
        if fresh != nil { refresh() }
        guard let store, store.isReady else { return }
        if isResting, let way = queued, canTurn { queued = nil; if !isLeaving, lens == nil { hand?.go(way) } }
        if isResting, var h = hand {
            clock += dt * 1000
            let isBusy = h.isBusy
            h.step(dt)
            for _ in h.takeLandings() { feel?.buzz(.healWall) }
            hand = h
            if page != h.page { page = h.page; asked = -1 }
            if isBusy != h.isBusy { asked = -1 }
            ask()
            if isLeaving, !h.isBusy { leaveNow(); return }
            guard isBusy || beats % 3 == 0 else { return }   // 没人翻的时候背景慢一点也看不出来，省电
        } else if gate.isHeld {
            // 停着等「盖章」：时刻不动，背景照走。
            clock += dt * 1000
            ask()
            guard beats % 3 == 0, store.has(faces(pose(at: ms))) else { return }
        } else {
            var ahead = gate
            let next = ahead.step(to: ms + dt * 1000)
            ask(next)
            // 要露出来的那一页还没画好，就在原地等一格，不闪一张空的。
            guard store.has(faces(pose(at: next))) else { return }
            ms = next; clock += dt * 1000
            if ahead.isHeld { gate = ahead }
            cue()
            if !isLeaving, ms >= SRPassportTimes.rests { rest() }
            if ms >= SRPassportTimes.ends { ms = SRPassportTimes.ends; isOver = true; link?.invalidate(); link = nil }
        }
        settle(); redraw()
        if isOver { onDone() }
    }
    private func rest() {
        guard let script else { return }
        SRPassportSeals().add(content.key)
        ms = SRPassportTimes.rests; page = book.turns.count - 1; asked = -1
        hand = grip(at: page, script.camera, script); isResting = true
        ask()
    }
    private func leaveNow() {
        // 要合上的那两页先备好；不在最后一页就先一把翻到最后，再合上
        guard let store, store.has(closing) else { asked = -1; ask(); return }
        if page < book.turns.count - 1 { hand?.finish(long: SRPassportTimes.settle); return }
        isResting = false; hand = nil; asked = -1
        ms = SRPassportTimes.rests
    }

    private func pose(at ms: Double) -> SRPassportPose {
        guard let script else { return .init() }
        if let hand, isResting { return script.held(hand) }
        return script.pose(ms)
    }
    private func settle() {
        if let fixed { ms = fixed; clock = fixed }
        pose = pose(at: ms)
        let now = Heading(words: words, opacity: pose.heading)
        if now != heading { heading = now }
    }
    private func redraw() { surface?.draw() }

    // MARK: 图

    /// 这一刻看得见哪几面。
    private func faces(_ p: SRPassportPose) -> [Int] {
        // 有一张翻平了的压在上面，底下那面就看不见，不用备
        let isCovered = p.leaves.contains(where: \.isResting)
        var all = isCovered ? [book.face(p.low, low: true)] : [book.face(p.top, low: false), book.face(p.low, low: true)]
        for l in p.leaves {
            if !l.isResting { all.append(book.face(l.front, low: true)) }
            all.append(book.face(l.back, low: false))
        }
        return all
    }
    /// 合上那一段看得见的几面。
    private var closing: [Int] { [0, SRPassportScript.last].flatMap { [book.face($0, low: false), book.face($0, low: true)] } }
    /// 停着的这一页，连着前后各一页：下一下翻得到的都在这里。
    private var near: [Int] {
        let turns = book.turns
        return [page, page + 1, page - 1].filter(turns.indices.contains).flatMap { [book.face(turns[$0], low: false), book.face(turns[$0], low: true)] }
    }
    /// 前后都备好了才接着翻，不翻出一张没画好的。
    private var canTurn: Bool { store?.has(near) == true }
    /// 眼前的和一秒半以内要翻到的。停稳以后是这一页和前后各一页。
    private func ask(_ at: Double? = nil) {
        guard let store, store.isReady else { return }
        let now = fixed ?? at ?? ms
        guard asked != Int(now / 100) else { return }
        asked = Int(now / 100)
        var ids: [Int] = []
        func add(_ p: SRPassportPose) { for id in faces(p) where !ids.contains(id) { ids.append(id) } }
        if isResting {
            add(pose(at: now))
            for id in isLeaving ? closing : near where !ids.contains(id) { ids.append(id) }
        } else if isStill {
            add(pose(at: now))
            for id in near + closing where !ids.contains(id) { ids.append(id) }
        } else if fixed != nil {
            add(pose(at: now))
        } else {
            for step in 0...15 { add(pose(at: now + Double(step) * 100)) }
        }
        let isOpening = !isResting && !isStill && fixed == nil && now < SRPassportTimes.Pass.flipped
        store.want(ids, rough: isOpening ? Set(ids.filter(book.isRough)) : [])
    }

    // MARK: 标题和震动

    /// 地点和日期；清点的时候一样样数过去。
    private var words: [String] {
        let day = content.date.split { !$0.isNumber }.compactMap { Int($0) }
        let place = [content.city, day.count >= 3 ? "\(day[1])月\(day[2])日" : ""].filter { !$0.isEmpty }
        let (part, t) = SRPassportTimes.part(ms)
        guard part == .tally, !isResting, let now = tally.now(t - SRPassportTimes.Tally.turn.to) else { return place }
        return [SRPassportWords.tally(now.kind, now.count, look: DGLook(look), stops: content.stops.count, kilometres: content.kilometres)]
    }
    private func cue() {
        let hit = SRPassportTimes.Pass.long + SRPassportTimes.Press.hit(DGLook(look))
        let all: [(at: Double, buzz: SRFeelBuzz)] = [(SRPassportTimes.Pass.land, .clueGive), (hit, .settle), (SRPassportTimes.rests + SRPassportTimes.Home.shut, .sideOpen)]
        for one in all where felt < one.at && ms >= one.at { feel?.buzz(one.buzz) }
        felt = ms
    }

    // MARK: 手

    private func seconds(_ time: Date) -> Double { time.timeIntervalSinceReferenceDate }
    func touch(_ value: DragGesture.Value) {
        guard isResting, !isStill, !isLeaving, lens == nil, lifted == nil, value.startLocation.x >= 22, var h = hand, h.isTouched || canTurn else { return }
        h.down(x: value.startLocation.x, y: value.startLocation.y, at: seconds(value.time))   // 已经按着就不算
        h.move(x: value.location.x, y: value.location.y, at: seconds(value.time))
        hand = h
    }
    func release(_ value: DragGesture.Value) {
        guard isResting, !isLeaving, lens == nil, lifted == nil, value.startLocation.x >= 22, var h = hand else { return }
        let far = hypot(value.translation.width, value.translation.height)
        if isStill {
            if far < SRPassportHand.slop { tap(value.location) } else if abs(value.translation.height) > 40 { turn(value.translation.height < 0 ? 1 : -1) }
            return
        }
        h.move(x: value.location.x, y: value.location.y, at: seconds(value.time))
        let isTap = h.up(y: value.location.y, at: seconds(value.time))
        hand = h
        if isTap { tap(value.location) }
    }
    /// 被系统打断。
    func cancel() { hand?.release() }

    private func tap(_ at: CGPoint) {
        if let i = thing(at: at) { open(i); return }
        guard let camera = script?.camera else { return }
        let middle = camera.onScreen(.zero).y, bottom = camera.onScreen(.init(0, camera.height, 0)).y + 14
        let top = camera.onScreen(SRPassportCamera.fold(0, camera.height * 1.12, 0, SRPassportCamera.tilt * SRPassportCamera.radian)).y
        if at.y > top, at.y < bottom { turn(at.y > middle ? 1 : -1) }
    }
    func turn(_ way: Double) {
        guard isResting, !isLeaving, lens == nil else { return }
        guard canTurn else { if !isStill { queued = way }; asked = -1; ask(); return }
        guard isStill else { hand?.go(way); return }
        fade { hand?.jump(way); page = hand?.page ?? page }
        asked = -1; ask()
    }
    /// 减弱动态：不翻，换过去，旧的那页淡掉。
    private func fade(_ change: () -> Void) {
        let old = surface?.snapshotView(afterScreenUpdates: false)
        change()
        settle(); redraw()
        guard let old, let surface else { return }
        surface.addSubview(old)
        UIView.animate(withDuration: 0.2, delay: 0, options: .curveLinear) { old.alpha = 0 } completion: { _ in old.removeFromSuperview() }
    }
    /// 按了「盖章」：章落下来，接着走。连点只算一下。
    func stamp() {
        var next = gate
        guard next.press(at: CACurrentMediaTime()) else { return }
        gate = next; feel?.buzz(.arrive)
        guard isStill, let script else { return }
        SRPassportSeals().add(content.key)
        fade {
            page = book.sealPage; hand = grip(at: page, script.camera, script); isResting = true
        }
        asked = -1; ask()
    }
    /// 刚按完「盖章」的第二下，不当成「回到票夹」。
    var mayLeave: Bool { gate.mayLeave(at: CACurrentMediaTime()) }
    func leave() {
        guard isResting, !isLeaving else { return }
        feel?.buzz(.arrive); isLeaving = true; lens = nil; lifted = nil
        hand?.release()
    }

    // MARK: 点开看

    /// 停着的这一页上有哪几样。
    var here: [Int] {
        guard isResting, let store, let spread = book.turns.indices.contains(page) ? book.turns[page] : nil else { return [] }
        return store.things.indices.filter { store.things[$0].place.spread == spread }
    }
    func name(_ i: Int) -> String { store.flatMap { $0.things.indices.contains(i) ? $0.things[i].name : nil } ?? "" }
    /// 手指碰得到的地方至少 44 见方；挨着的几样，归中心最近的那一样，贴纸在照片上面。
    private func thing(at p: CGPoint) -> Int? {
        guard let camera = script?.camera, let store else { return nil }
        var best: (far: Double, index: Int)?
        for i in here {
            let place = store.things[i].place, b = place.box(camera), t = -b.turn * SRPassportCamera.radian, dx = p.x - b.x, dy = p.y - b.y
            let u = abs(dx * cos(t) - dy * sin(t)) / max(22, b.width / 2), v = abs(dx * sin(t) + dy * cos(t)) / max(22, b.height / 2)
            let far = max(u, v) - (place.kind == .sticker ? 18 : 0)
            if u <= 1, v <= 1, far < best?.far ?? .infinity { best = (far, i) }
        }
        return best?.index
    }
    func open(_ i: Int) {
        guard isResting, !isLeaving, lens == nil, lifted == nil, hand?.isBusy != true, let camera = script?.camera, let store, store.things.indices.contains(i) else { return }
        let one = store.things[i], b = one.place.box(camera)
        lens = Lens(index: i, name: one.name, note: one.note, picture: one.picture, x: b.x, y: b.y, width: b.width, height: b.height, turn: b.turn)
    }
}

/// 钟只轻轻拿着这一场，界面没了它自己停。
private final class SRPassportTick: NSObject {
    private weak var show: SRPassportShow?
    init(_ show: SRPassportShow) { self.show = show }
    @MainActor @objc func tick(_ link: CADisplayLink) { if let show { show.tick(link.timestamp) } else { link.invalidate() } }
}
#endif
