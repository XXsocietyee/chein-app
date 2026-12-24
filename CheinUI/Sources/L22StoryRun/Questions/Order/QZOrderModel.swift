import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 把手势、一帧一帧的时间和外壳的状态接到 `QZOrderBoard` 上。对错只从 `phase` 来，这里不判。
@MainActor @Observable
final class QZOrderModel {
    private(set) var board: QZOrderBoard
    private(set) var trace: QZOrderTrace
    private(set) var bits = QZOrderBits()
    private(set) var layout: QZOrderLayout
    private(set) var word: Path
    /// 现在这一排的条，和 `board.strips` 的 index 对得上。
    private(set) var items: [QZItem]
    /// 画出来的工具在哪：等回执时它不越过捋到的地方。
    private(set) var toolY: Double
    private(set) var jolt = 0.0
    private(set) var hit = 0.0
    private(set) var stageAt = 0.0
    private(set) var isUnsent = false
    private(set) var context: QZContext

    @ObservationIgnored var send: (QZEvent) -> Void = { _ in }
    @ObservationIgnored private var letters: QZOrderWord
    @ObservationIgnored private let given: String?
    @ObservationIgnored private var spokeRight = false
    // @Observable 的宏一行只认一个变量，所以分开写
    @ObservationIgnored private var phase: QZSession.Phase
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var down = false
    @ObservationIgnored private var wasDragging = false
    @ObservationIgnored private var askedAt: Double?
    @ObservationIgnored private var pendingFit: QZContext?
    /// 手按下去的地方是哪一条。
    @ObservationIgnored private var under: Int?
    @ObservationIgnored private var pressed = (x: 0.0, y: 0.0)

    init(items: [QZItem], word given: String?, peek: QZPeek?, confirmed: [String]?, hasWord: Bool, phase: QZSession.Phase, context: QZContext) {
        let layout = QZOrderFace.layout(items.map(\.text), context, hasWord: hasWord)
        let board = QZOrderBoard(items: items, confirmed: confirmed, peek: peek, word: given, layout: layout, look: context.look, reduced: context.reduced)
        let letters = QZOrderWord(board.word)
        self.items = items; self.given = given; self.board = board; self.letters = letters; self.layout = layout; self.context = context; self.phase = phase
        trace = QZOrderTrace(strips: items.count, row: layout.row)
        word = QZOrderFace.word(letters, layout, context.look)
        toolY = layout.top + 30
    }

    var count: Int { items.count }
    var isStill: Bool { board.isDone }
    /// 交了，还不知道结果。
    var isAnswering: Bool { board.isLocked }
    var isWaiting: Bool { board.isWaiting }
    /// 工具正在干活。
    var isWorking: Bool { board.stage == .show || (board.stage == .play && (isAnswering || board.isWiping || (board.isDragging && held == nil))) }
    private(set) var held: Int?
    /// 裂开以后最下面那条掉了多少。
    var sag: Double { board.strips.map(\.dropY).max() ?? 0 }
    var brokenSlots: [Int] { board.cracks.keys.sorted() }

    // MARK: 外壳

    func update(_ phase: QZSession.Phase) {
        let was = self.phase
        self.phase = phase
        switch phase {
        case let .right(verdict):
            // 已经在演对了：这一次多半是词晚到
            guard board.isWaiting else { board.supply(verdict.word); spell(); return }
            isUnsent = false
            board.receive(verdict); spell()
        case let .wrong(verdict):
            guard board.isWaiting else { return }
            isUnsent = false
            board.receive(verdict); spell()
        case .unsent:
            isUnsent = true; board.setUnsent(true)
        case .sending:
            if isUnsent { isUnsent = false; board.setUnsent(false) }
        case .playing:
            // 服务器明确没收：退回可以再改
            if was == .sending || was == .unsent { isUnsent = false; letGo() }
        case let .ended(verdict):
            // 没做对就结束：照答错演，演完停住
            isUnsent = false
            if board.isWaiting { board.receive(verdict); spell() } else { board.end() }
        case .entering: break
        }
    }

    /// 条上切着的字换了，才重新做一遍字形。
    private func spell() {
        let next = QZOrderWord(board.word)
        guard next != letters else { return }
        letters = next
        word = QZOrderFace.word(next, layout, context.look)
    }

    private func letGo() { board.release(); askedAt = nil }

    /// 题面量好高度、换了屏幕宽、换了主题：重新排一遍，玩家摆好的次序不丢。
    func fit(_ context: QZContext) {
        guard context != self.context else { return }
        // 交上来没收：只放开，不重排
        if context.refusals != self.context.refusals { self.context.refusals = context.refusals; isUnsent = false; letGo() }
        guard context != self.context else { return }
        pendingFit = context
        refit()
    }
    private func refit() {
        guard let next = pendingFit else { return }
        let free = board.stage == .enter || board.stage == .show || (board.stage == .play && !board.isAsked && !board.isDragging) || board.stage == .settled
        guard free else { return }
        pendingFit = nil
        let settled = board.stage == .settled, order = board.order, fresh = board.time < 0.4
        let sorted = order.compactMap { id in items.first { $0.id == id } }
        items = sorted; context = next
        layout = QZOrderFace.layout(sorted.map(\.text), next, hasWord: layout.hasWord)
        word = QZOrderFace.word(letters, layout, next.look)
        board = QZOrderBoard(items: sorted, confirmed: settled ? order : nil, peek: board.peek, word: settled ? board.word : given, layout: layout, look: next.look, reduced: next.reduced)
        trace = QZOrderTrace(strips: sorted.count, row: layout.row)
        toolY = layout.top + 30; stageAt = 0; held = nil
        if !fresh { while board.stage == .enter { board.step(0.05) } }
    }

    // MARK: 手

    private var canTouch: Bool { phase.canTouch || phase == .sending }

    func touch(_ start: CGPoint, _ now: CGPoint) {
        if !down {
            down = true
            guard canTouch else { return }
            announceTouch()
            // 掉到屏幕底边的工具画得比它真正的位置高一点，手碰到画的那个就算
            let x = Double(start.x), y = Double(start.y), reach = layout.column / 2 + 10
            let over = board.stage == .fallen && abs(x - board.toolX) < reach && y > toolY - 70 && y < toolY + 24
            pressed = (x, y)
            under = board.strips.first { y >= $0.y && y < $0.y + layout.row }?.index
            board.down(x: x, y: over ? board.toolY : y)
        }
        board.move(x: Double(now.x), y: Double(now.y))
        drain()
    }
    func release() {
        guard down else { return }
        down = false
        board.up()
        drain()
    }
    /// 答错以后玩家又动手了。还在捋着看结果的时候不算。
    private func announceTouch() { if case .wrong = phase, !isAnswering { send(.touched) } }

    func place(_ index: Int, at slot: Int) {
        guard phase.canTouch, items.indices.contains(index), slot >= 0, slot < count, !isAnswering else { return }
        announceTouch()
        board.place(index, at: slot)
        say(QZOrderVoice.moved(items[index].text, to: slot))
        drain()
    }
    func wipeAll() {
        guard phase.canTouch, !isAnswering else { return }
        announceTouch()
        board.wipeAll()
        drain()
    }

    // MARK: 每一帧

    func tick(_ now: Date) {
        let slices = QZOrderPace.slices(last.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        last = now
        refit()
        for dt in slices where !board.isDone { advance(dt) }
    }
    private func advance(_ dt: Double) {
        let before = board.front, stage = board.stage
        board.step(dt); spell()
        if board.stage != stage {
            stageAt = board.time
            if board.stage == .fuse {
                send(.feel(.right))
                speakRight()
                if context.look == .stardust { ring(layout.left + layout.columnX, layout.top + layout.height / 2, 1.6) }
            }
        }
        if board.front < before { trace.reset() } else if board.front > before, board.trace >= 1 { swept(from: before, to: board.front, dt) }
        jolt *= exp(-dt * 20); hit *= exp(-dt * 16)
        bits.step(dt, time: board.time)
        moveTool(dt)
        drain()
        // 交上去了外壳却没接（冷却没完之类）：别一直等下去
        if let askedAt, board.isWaiting, phase.canTouch, board.time - askedAt > 0.6 { letGo() }
    }

    private func moveTool(_ dt: Double) {
        // 手到哪工具到哪，墨在后面追
        let goal = min(board.toolY, context.bottom + 62)
        toolY = context.reduced || (board.isDragging && held == nil) ? goal : toolY + max(-2200 * dt, min(2200 * dt, goal - toolY))
    }

    private func swept(from: Double, to: Double, _ dt: Double) {
        let pats = trace.advance(from: from, to: to, toolX: board.toolX, time: board.time, strips: board.strips, layout: layout, look: context.look)
        if pats > 0 { hit = 1; send(.feel(.tick)) }
        guard !context.reduced else { return }
        if context.look == .stardust, bits.random() < dt * 9 { ring(board.toolX + (bits.random() - 0.5) * layout.column, to, 0.45) }
        if context.look == .cyber, bits.random() < dt * 26 { bits.spark(x: board.toolX, y: to, count: 2) }
    }

    private func ring(_ x: Double, _ y: Double, _ strength: Double) { if !context.reduced { bits.ring(x: x, y: y, strength: strength, time: board.time) } }
    private func dust(_ x: Double, _ y: Double, _ count: Int, _ width: Double, _ height: Double = 4) {
        if !context.reduced { bits.dust(x: x, y: y, count: count, width: width, height: height) }
    }

    /// 把 board 攒下的事报出去。
    private func drain() {
        let look = context.look, middle = layout.left + layout.width / 2
        for cue in board.takeCues() {
            switch cue {
            case .grab:
                held = under
                if look == .stardust { ring(pressed.x, pressed.y, 0.6) }
                send(.feel(.grab))
            case .moved:
                send(.feel(look == .survival ? .snap : .tick))
                if look == .survival { jolt = 1 }
                let at = layout.top + (Double(heldSlot ?? 0) + 0.5) * layout.row
                if look == .survival { dust(middle, at, 7, layout.width * 0.8) }
                if look == .stardust { ring(middle, at, 0.5) }
            case .wipe:
                askedAt = nil
                let x = layout.left + layout.columnX, long = max(4, board.front - layout.top)
                if look == .survival { dust(x, layout.top + min(layout.height, long) / 2, 26, layout.column, long) }
                if look == .stardust { ring(x, board.front, 1) }
            case let .submit(order):
                askedAt = board.time
                send(.submit(.order(order)))
            case let .cracked(slot):
                send(.feel(.snap))
                let y = layout.top + Double(slot) * layout.row + (board.strips.first { $0.slot == slot }?.dropY ?? 0), x = layout.left + layout.columnX
                if look == .survival { dust(middle, y, 34, layout.width); jolt = 1.6 }
                if look == .cyber, !context.reduced { bits.spark(x: board.toolX, y: y, count: 22); bits.spark(x: x - layout.column * 0.3, y: y, count: 10) }
                if look == .stardust { ring(board.toolX, y, 1.2); ring(layout.left + layout.width * 0.4, y, 0.8) }
            case .refused:
                askedAt = nil
                send(.feel(.wrong))
                follow(QZOrderVoice.wrong(brokenSlots))
            case .right:
                askedAt = nil
                // 词还没到：等到长合时再念
                if board.wordAt >= 0 { speakRight() }
            case .settled: send(.settled)
            }
        }
        if board.isDragging != wasDragging { wasDragging = board.isDragging; send(.dragging(wasDragging)) }
        if !board.isDragging { held = nil }
    }
    private func speakRight() {
        guard !spokeRight else { return }
        spokeRight = true
        follow(QZOrderVoice.spelled(board.word))
    }
    private var heldSlot: Int? { held.flatMap { i in board.strips.first { $0.index == i }?.slot } }

    private func say(_ text: String) { AccessibilityNotification.Announcement(text).post() }
    /// 「交上去了」「对了。」「不对。」「没送到」归外壳念；这一句排在它后面，不打断。
    private func follow(_ text: String) {
        guard !text.isEmpty else { return }
        var line = AttributedString(text)
        line.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(line).post()
    }
}
