import Foundation
import SRCore

/// 圆形句号的画面和外壳之间：把手和圆的动静换成 `QZEvent`，把外壳的 `phase` 换回给圆的回执。
/// 对错只从 `phase` 来，这里不比对。
public struct QZChoiceDotDesk: Equatable, Sendable {
    /// 选错过的一项，和当时的回应。
    public struct Miss: Equatable, Sendable { public var index: Int, reply: String }
    /// 服务器没给回应时用的话（原型 `d.no`）。瘪掉的圆总要有一句话的末尾可以落。
    public static let plainReply = "再看一眼。"

    public private(set) var ring: QZChoiceDotRing
    public private(set) var layout: QZChoiceDotLayout
    public private(set) var misses: [Miss] = []
    /// 交上去、还没有回执的是第几个；多选是其中最前面的那个。
    public private(set) var pending: Int?
    public private(set) var isUnsent = false
    /// 每个圆里的字。坏掉的那个不在新的一圈里了，字还要跟着它瘪下去，所以留着。
    public private(set) var labels: [Int: QZChoiceDotLayout.Block]
    /// 整屏震多大（点）。
    public private(set) var shake = 0.0
    /// 什么都没在动：可以少画几帧。
    public private(set) var isQuiet = false
    public private(set) var context: QZContext
    /// 选定那一刻就排好：胀破以后的海报、留下来的那件。每一帧现排太慢。
    public private(set) var poster: QZChoiceDotLayout.Poster?, seal: QZChoiceDotLayout.Seal?
    private let ids: [String]
    private var sawSending = false, sentAt = 0.0, refusals: Int, last: QZSession.Phase?, wasDragging = false, still = 0.0, hint = "", hintAsked = false, verdictReply = ""

    /// `confirmed`：重进时已经做完的那一项。`many`：多选才给，上次亮着的是哪几颗。
    public init(options: [QZItem], confirmed: Int? = nil, many: [Int]? = nil, layout: QZChoiceDotLayout, context: QZContext) {
        ids = options.map(\.id); self.layout = layout; self.context = context; refusals = context.refusals
        ring = QZChoiceDotRing(options: options.count, confirmed: confirmed, many: many.map { QZChoiceDotMany(options: options.count, on: $0) }, layout: layout, look: context.look, reduced: context.reduced)
        labels = ring.ring.labels
        if let i = confirmed { poster = layout.poster(i); seal = layout.seal(i) }
    }

    public var isOver: Bool { ring.stage == .hit || ring.stage == .seal || ring.stage == .settled }
    /// 没做对就结束了，或者收尾演完了：画面停住。
    public var isStopped: Bool { ring.isStopped }
    /// 没拖着、没在等、没在演：这时候重新排版不会丢东西。
    public var isCalm: Bool { pending == nil && !ring.isDragging && (ring.stage == .enter || ring.stage == .play) && (ring.many.map { $0.state == .idle } ?? true) }
    /// 多选：亮着的是哪几颗。
    public var picks: [Int] { ring.many?.picks ?? [] }
    /// 多选：按钮上的字，空就是没有按钮。
    public func button(_ phase: QZSession.Phase) -> String {
        guard let many = ring.many, phase.canTouch, pending == nil, ring.stage == .play, many.state == .idle, !many.picks.isEmpty else { return "" }
        return many.isLost ? "重试" : "提交"
    }
    /// 多选：按了按钮。
    public mutating func submit(phase: QZSession.Phase) -> [QZEvent] {
        guard !button(phase).isEmpty else { return [] }
        ring.submit()
        return touched(phase) + drain()
    }
    /// 多选杀掉重进：交过的那几颗直接绷着等，不再交一遍。
    public mutating func putBack(phase: QZSession.Phase, refusals: Int) -> [QZEvent] {
        guard phase.waitsForPick, pending == nil, let first = picks.first else { return sync(phase: phase, refusals: refusals) }
        ring.putBack(); pending = first; sentAt = ring.time; prepare(picks)
        _ = sync(phase: .sending, refusals: refusals)
        return sync(phase: phase, refusals: refusals)
    }
    private mutating func prepare(_ list: [Int]) {
        let text = list.map { layout.options[$0] }.joined(separator: "、")
        poster = layout.poster(text: text); seal = layout.seal(text: text)
    }

    // MARK: 手

    public mutating func down(x: Double, y: Double, phase: QZSession.Phase) -> [QZEvent] {
        guard phase.canTouch, pending == nil, !ring.isDragging else { return [] }
        ring.down(x: x, y: y)
        guard ring.isDragging else { return [] }
        return touched(phase) + drain()
    }
    public mutating func move(x: Double, y: Double) -> [QZEvent] { ring.move(x: x, y: y); return drain() }
    public mutating func up(cancelled: Bool = false) -> [QZEvent] { ring.up(cancelled: cancelled); return drain() }
    /// 旁白：直接选这一个。
    public mutating func choose(_ i: Int, phase: QZSession.Phase) -> [QZEvent] {
        guard phase.canTouch, pending == nil, ring.stage == .play, ring.alive.contains(i) else { return [] }
        ring.choose(i)
        return touched(phase) + drain()
    }
    private func touched(_ phase: QZSession.Phase) -> [QZEvent] { if case .wrong = phase { return [.touched] }; return [] }

    // MARK: 外壳

    public mutating func sync(phase: QZSession.Phase, refusals count: Int) -> [QZEvent] {
        let before = last
        last = phase
        if QZChoiceAgain.clears(from: before, to: phase) { startOver() }
        if count != refusals {
            refusals = count
            if pending != nil { letGo() }
        }
        guard pending != nil else { return drain() }
        switch phase {
        case let .right(v), let .ended(v): answer(v)
        case let .wrong(v): if sawSending || !Self.isWrong(before) { answer(v) }
        case .sending: sawSending = true; if ring.many != nil { ring.resent() }; setUnsent(false)
        case .unsent: sawSending = true; setUnsent(true)
        case .playing: if sawSending { letGo() }
        case .entering: break
        }
        return drain()
    }
    /// 「重新来过」：坏掉的都复原，从开场再来。
    private mutating func startOver() {
        ring = QZChoiceDotRing(options: ids.count, many: ring.many.map { _ in QZChoiceDotMany(options: ids.count) }, layout: layout, look: context.look, reduced: context.reduced)
        labels = ring.ring.labels; misses = []; pending = nil; isUnsent = false; poster = nil; seal = nil
        shake = 0; still = 0; isQuiet = false; wasDragging = false; sawSending = false; hint = ""; hintAsked = false; verdictReply = ""
    }
    private static func isWrong(_ phase: QZSession.Phase?) -> Bool { if case .wrong? = phase { return true }; return false }
    private mutating func answer(_ v: QZVerdict) {
        var said = v
        if said.outcome == .wrong || said.outcome == .ended, said.reply.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { said.reply = ring.many == nil ? Self.plainReply : QZKit.multiReply }
        verdictReply = said.reply; isUnsent = false; still = 0; isQuiet = false; ring.setUnsent(false); ring.receive(said)
    }
    /// 没收：放气，不算错。
    private mutating func letGo() { guard ring.isWaiting else { return }; pending = nil; isUnsent = false; ring.release() }
    private mutating func setUnsent(_ on: Bool) { if on != isUnsent { still = 0; isQuiet = false }; isUnsent = on; ring.setUnsent(on) }

    /// 提示：题目让小，话写在下面。空的不理，上一句留着（原型 step() 里也是）。
    public mutating func say(_ text: String) { if text != hint { hint = text; hintAsked = !text.isEmpty } }

    // MARK: 每一帧

    public mutating func tick(_ dt: Double) -> [QZEvent] {
        if hintAsked, ring.stage == .play, ring.many == nil || isCalm { hintAsked = false; ring.say(hint); if ring.many != nil { labels = ring.ring.labels } }
        let turn = ring.turn, scale = ring.headScale
        guard ring.step(dt) else { isQuiet = true; shake = 0; return drain() }
        shake = shake < 0.3 ? 0 : shake * exp(-dt * 9)
        // 外壳没接这一份（没变成等回执）：半秒后放开，不让它一直胀着。
        if pending != nil, ring.isWaiting, !sawSending, ring.time - sentAt > 0.5 { letGo() }
        let events = drain()
        var busy = ring.stage != .play || ring.isDragging || ring.demo != nil || shake > 0
        // 减弱动态、没送到：胀着，但不动。
        if ring.stage == .swell, pending != nil, context.reduced || isUnsent, ring.stageTime > 1.5 { busy = false }
        if abs(ring.turn - turn) > 0.0002 || abs(ring.headScale - scale) > 0.0002 || ring.time - ring.headAt < 1 { busy = true }
        if let many = ring.many {
            if many.isBusy { busy = true }
            // 减弱动态、没送到：亮着等，但不动
            if many.state == .hold, context.reduced || isUnsent { busy = false }
        }
        for q in ring.circles where !q.isDead && ring.stage == .play && abs(q.squash - 1) > 0.001 { busy = true }
        still = busy ? 0 : still + dt; isQuiet = still > 0.3
        return events
    }

    private mutating func drain() -> [QZEvent] {
        var events: [QZEvent] = []
        if ring.isDragging != wasDragging { wasDragging = ring.isDragging; events.append(.dragging(wasDragging)) }
        for cue in ring.takeCues() {
            switch cue {
            case .press: events.append(.feel(.grab))
            case .tick: events.append(.feel(.tick))
            case .bottom: events.append(.feel(.snap))
            case let .submit(i):
                pending = i; sawSending = false; sentAt = ring.time; isUnsent = false
                poster = layout.poster(i); seal = layout.seal(i)
                events += [.feel(.pick), .submit(.pick(index: i, optionID: ids[i]))]
            case let .send(list):
                pending = list.first; sawSending = false; sentAt = ring.time; isUnsent = false
                prepare(list)
                events += [.feel(.snap), .submit(.picks(list.map { ids[$0] }))]
            case .burst: pending = nil; events.append(.feel(.right))
            case .refused:
                if let i = pending, ring.many == nil { misses.append(Miss(index: i, reply: verdictReply)) }
                pending = nil
                for (i, block) in ring.ring.labels { labels[i] = block }
                shake = context.reduced ? 0 : context.look == .survival ? 9 : 4
                events.append(.feel(.wrong))
            case .right:
                shake = context.reduced || context.look != .survival ? 0 : 5
                events.append(.feel(.drop))
            case .settled: events.append(.settled)
            }
        }
        if !events.isEmpty { still = 0; isQuiet = false }
        return events
    }

    // MARK: 重新排版

    /// 换了屏幕宽、题面高度：重新围一圈，坏掉的还是坏的，进场走到哪还接着走。要先看 `isCalm`。
    public mutating func refit(_ next: QZChoiceDotLayout, context: QZContext) {
        guard isCalm else { return }
        let entering = ring.stage == .enter && !context.reduced, passed = ring.time
        layout = next; self.context = context
        let many = ring.many.map { QZChoiceDotMany(options: ids.count, on: $0.picks, isLost: $0.isLost) }
        var fresh = QZChoiceDotRing(options: ids.count, many: many, layout: next, look: context.look, reduced: context.reduced)
        labels = fresh.ring.labels
        if entering {
            fresh.step(min(passed, QZChoiceDotRing.enterTime - 0.001))
        } else if many != nil {
            while fresh.stage == .enter { fresh.step(0.1) }
            if !ring.said.isEmpty { fresh.say(ring.said); labels = fresh.ring.labels }
            for _ in 0..<14 { fresh.step(0.05) }
        } else {
            while fresh.stage == .enter { fresh.step(0.1) }
            for miss in misses {
                fresh.choose(miss.index); fresh.receive(QZVerdict(.wrong, reply: miss.reply))
                for _ in 0..<200 { fresh.step(0.05); if fresh.stage == .play { break } }
                for (i, block) in fresh.ring.labels { labels[i] = block }
            }
            if !hint.isEmpty, !hintAsked, misses.isEmpty { fresh.say(hint) }
            for _ in 0..<14 { fresh.step(0.05) }
        }
        _ = fresh.takeCues()
        ring = fresh; still = 0; isQuiet = false
    }
    /// 只换了颜色、宠物、没收的次数：不用重排。
    public mutating func recolor(_ context: QZContext) { self.context = context }

    // MARK: 画的时候要用

    /// 第 i 个圆画在哪。坏掉的那个瘪下去时，也要像胀着的时候一样往圈心让，不然会跳一下。
    public func spot(_ i: Int) -> QZChoiceDotLayout.Disc {
        var o = ring.place(i)
        let q = ring.circles[i]
        guard q.isDead, ring.stage == .bad, q.swell != 0 else { return o }
        let share = q.swell * 0.35 * (1 - QZChoiceDotPace.ease(QZChoiceDotPace.part(ring.stageTime, 0.46, 0.98)))
        o.x += (layout.width / 2 - o.x) * share; o.y += (ring.ring.centerY - o.y) * share
        return o
    }
}
