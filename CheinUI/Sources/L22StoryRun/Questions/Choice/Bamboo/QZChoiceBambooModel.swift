import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 旁白念的一句。
struct QZChoiceBambooVoiceItem: Identifiable, Equatable {
    let id: String, index: Int, label: String, value: String, canChoose: Bool, isSelected: Bool, top: Double, height: Double
}

/// 把手势、一帧一帧的时间和外壳的状态接到 `QZChoiceBambooStack` 上。对错只从 `phase` 来，这里不判。
@MainActor @Observable
final class QZChoiceBambooModel {
    /// 换了这些才要重新摆。没收的次数、配色、宠物不算。
    struct Key: Equatable {
        let look: Look, reduced: Bool, width: Double, top: Double, bottom: Double, hintLines: Int
        init(_ c: QZContext, hintLines: Int) {
            self.hintLines = hintLines; look = c.look; reduced = c.reduced; width = c.width; top = c.top; bottom = c.bottom
        }
    }
    /// 摆好的一叠：这几样总是一起换。
    struct Bench {
        var stack: QZChoiceBambooStack, frame: QZChoiceBambooFrame
        let layout: QZChoiceBambooLayout, art: QZChoiceBambooArt, reduced: Bool
    }

    private(set) var bench: Bench?
    /// 和 `bench` 里那份一样，单拿出来：它不是每一帧都变，外层的画面只看它。
    private(set) var map: QZChoiceBambooMap?
    private(set) var voices: [QZChoiceBambooVoiceItem] = []
    private(set) var isUnsent = false
    /// 停着没动：画慢一点，省电。
    private(set) var isQuiet = false
    private(set) var isStill = false

    @ObservationIgnored var send: (QZEvent) -> Void = { _ in }
    @ObservationIgnored let question: QZQuestion
    @ObservationIgnored private let items: [QZItem]
    @ObservationIgnored private var phase: QZSession.Phase
    @ObservationIgnored private var refusals: Int
    @ObservationIgnored private var made: Key?
    @ObservationIgnored private var waiting: QZContext?
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var fingers: [Int: Double] = [:]
    @ObservationIgnored private var edged: Set<Int> = []
    @ObservationIgnored private var isDragging = false
    @ObservationIgnored private var hasTouched = false
    @ObservationIgnored private var askedAt: Double?
    @ObservationIgnored private var toldSettled = false
    /// 压着的是杀掉重进找回来的那一句，还没有回执。
    @ObservationIgnored private var isPutBack = false

    init(question: QZQuestion, items: [QZItem], phase: QZSession.Phase, context: QZContext) {
        self.question = question; self.items = items; self.phase = phase; refusals = context.refusals
    }

    // MARK: 摆

    private var isBusy: Bool {
        guard let stack = bench?.stack else { return false }
        // 找回来的那一句只是压着等，题面量好高度照样重新摆
        if isPutBack { return false }
        return !fingers.isEmpty || !stack.canTouch
    }

    /// 题面量好高度、换了屏幕宽、换了主题：重新摆一叠，已经坏了的还坏着。手里正推着、等着结果的时候先不换。
    func prepare(_ context: QZContext) async {
        let texts = items.map(\.text), hintLines = QZChoiceBambooFace.hintLines(question, texts), key = Key(context, hintLines: hintLines)
        guard key != made else { waiting = nil; return }
        if isBusy { waiting = context; return }
        waiting = nil
        let layout = QZChoiceBambooFace.layout(texts, context, hintLines: hintLines), map = QZChoiceBambooMap(layout: layout, context: context, density: QZChoiceBambooArt.density)
        guard let art = await QZChoiceBambooArt.load(map, context.look), !Task.isCancelled else { return }
        if isBusy { waiting = context; return }
        var stack = QZChoiceBambooStack(layout: layout, look: context.look, reduced: context.reduced)
        stack.isDice = context.isDice
        var isFresh = true
        if let last = context.lastPick, bench == nil || isPutBack, stack.pickUp(last, phase: phase) {
            // 杀掉重进：上次选的那一句先压回去，回执来了就在它身上演
            isPutBack = true; isFresh = false; isUnsent = phase == .unsent
        } else if let old = bench?.stack {
            isFresh = old.time < 0.4 && !hasTouched
            let broken = old.slats.indices.filter { old.slats[$0].isBroken }.map { (index: $0, reply: old.slats[$0].reply) }
            if !isFresh { stack.restore(broken: broken) }
        }
        var frame = QZChoiceBambooFrame(stack: stack)
        if !isFresh { frame.touched() }
        bench = Bench(stack: stack, frame: frame, layout: layout, art: art, reduced: context.reduced)
        self.map = map
        made = key; last = nil; askedAt = nil
        refresh()
        // 打开时已经做完了：没有收尾可演
        if phase.isOver, !toldSettled { toldSettled = true; send(.settled) }
    }

    // MARK: 外壳

    func update(_ next: QZSession.Phase) {
        let was = phase
        phase = next
        if QZChoiceAgain.clears(from: was, to: next) { startOver() }
        if next != .unsent, next != .sending { isPutBack = false }
        switch next {
        case let .right(verdict), let .wrong(verdict), let .ended(verdict):
            isUnsent = false; askedAt = nil
            bench?.stack.setUnsent(false)
            bench?.stack.receive(verdict)
        case .unsent: setUnsent(true)
        case .sending: setUnsent(false)
        case .playing:
            // 服务器明确没收：放开，不算坏
            if was == .sending || was == .unsent { letGo() }
        case .entering: break
        }
        refresh()
    }

    /// 「重新来过」：坏掉的几句都复原，从开场再来。
    private func startOver() {
        guard let old = bench else { return }
        var stack = QZChoiceBambooStack(layout: old.layout, look: old.art.look, reduced: old.reduced)
        stack.isDice = old.stack.isDice
        fingers = [:]; edged = []; isDragging = false; hasTouched = false; isPutBack = false; toldSettled = false; askedAt = nil; last = nil
        isUnsent = false; isStill = false; isQuiet = false
        bench = Bench(stack: stack, frame: QZChoiceBambooFrame(stack: stack), layout: old.layout, art: old.art, reduced: old.reduced)
    }

    /// 交上来没收（冷却没完之类）。
    func refused(_ count: Int) {
        guard count != refusals else { return }
        refusals = count
        letGo()
        refresh()
    }

    private func setUnsent(_ on: Bool) { isUnsent = on; bench?.stack.setUnsent(on) }
    private func letGo() { isPutBack = false; setUnsent(false); askedAt = nil; bench?.stack.release() }

    // MARK: 手

    private var canTouch: Bool { phase.canTouch && (bench?.stack.canTouch ?? false) }

    /// 答错以后玩家又动手了。
    private func announceTouch() {
        hasTouched = true
        if case .wrong = phase { send(.touched) }
    }

    func down(_ id: Int, x: Double, y: Double) {
        guard canTouch, fingers.count < 2, fingers[id] == nil else { return }
        announceTouch()
        fingers[id] = y
        // 左边缘 24 以内是「返回」：句子不跟着动，点一下照样算
        if x < 24 { edged.insert(id) }
        isQuiet = false
        bench?.frame.touched()
        bench?.frame.ripple(x: x, y: y, strength: 0.5)
        bench?.stack.down(id, y: y)
    }

    func move(_ id: Int, y: Double) {
        guard let start = fingers[id], !edged.contains(id) else { return }
        bench?.stack.move(id, y: y)
        if abs(y - start) >= 5, !isDragging { isDragging = true; send(.dragging(true)) }
        drain()
    }

    /// `cancelled`：系统把手势收走了，不算选。
    func up(_ id: Int, cancelled: Bool) {
        guard fingers.removeValue(forKey: id) != nil else { return }
        edged.remove(id)
        bench?.stack.up(id, cancelled: cancelled)
        if fingers.isEmpty, isDragging { isDragging = false; send(.dragging(false)) }
        drain()
        refresh()
    }
    func letAllGo() { for id in Array(fingers.keys) { up(id, cancelled: true) } }

    /// 旁白里直接选这一句，走和手一样的路。
    func choose(_ index: Int) {
        guard canTouch, let slats = bench?.stack.slats, slats.indices.contains(index), !slats[index].isBroken else { return }
        announceTouch()
        isQuiet = false
        bench?.frame.touched()
        bench?.stack.choose(index)
        drain()
        refresh()
    }

    // MARK: 每一帧

    func tick(_ now: Date) {
        guard var next = bench else { return }
        let dt = last.map { min(0.12, max(0.001, now.timeIntervalSince($0))) } ?? 1.0 / 60
        last = now
        let isMoving = next.stack.step(dt)
        next.frame.follow(next.stack, dt: dt, isUnsent: isUnsent)
        bench = next
        drain()
        // 交上去了外壳却没接：别一直等下去
        if let askedAt, phase.canTouch, next.stack.time - askedAt > 0.6 { letGo() }
        // 城市的灯一直在微微地闪
        let quiet = !isMoving && fingers.isEmpty && next.frame.drops.isEmpty && next.frame.shown >= 1 && (next.art.look != .cyber || next.reduced)
        if quiet != isQuiet { isQuiet = quiet }
        let still = next.stack.isStopped
        if still != isStill { isStill = still }
        refresh()
        if let context = waiting, !isBusy { waiting = nil; Task { await self.prepare(context) } }
    }

    /// 把这一叠攒下的事报出去。
    private func drain() {
        guard let cues = bench?.stack.takeCues(), !cues.isEmpty, let stack = bench?.stack, let layout = bench?.layout, let art = bench?.art else { return }
        let middle = art.map.width / 2
        for cue in cues {
            switch cue {
            case .notch:
                send(.feel(art.look == .survival ? .snap : .tick))
                bench?.frame.ripple(x: middle, y: stack.jaws.upper, strength: 0.8)
            case .landed:
                send(.feel(.drop))
                bench?.frame.ripple(x: middle, y: stack.jaws.upper, strength: 1)
                bench?.frame.ripple(x: middle, y: stack.jaws.lower, strength: 1)
            case let .submit(index):
                guard items.indices.contains(index) else { continue }
                askedAt = stack.time
                send(.submit(.pick(index: index, optionID: items[index].id)))
            case .crushed:
                send(.feel(.wrong))
                if let index = stack.chosen { bench?.frame.ripple(x: middle, y: layout.slats[index].top + layout.slats[index].extent / 2, strength: 1) }
            case .won: send(.feel(.right))
            case .settled:
                if !toldSettled { toldSettled = true; send(.settled) }
            }
        }
    }

    /// 旁白那几样只在变了的时候写，不然每一帧都要重来。
    private func refresh() {
        guard let bench else { return }
        let stack = bench.stack
        let next = items.indices.map { i -> QZChoiceBambooVoiceItem in
            let slat = bench.layout.slats[i]
            return QZChoiceBambooVoiceItem(id: items[i].id, index: i, label: items[i].text, value: QZChoiceBambooVoice.state(i, stack, isUnsent: isUnsent),
                                           canChoose: stack.canTouch && !stack.slats[i].isBroken, isSelected: stack.chosen == i, top: slat.top, height: slat.extent)
        }
        if next != voices { voices = next }
    }
}
