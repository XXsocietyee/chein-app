import Observation
import SRCore
import SRQuestions
import SRSkins
import SwiftUI

/// 把手势、一帧一帧的时间和外壳的状态接到 `QZSortingBoard` 上。对错只从外壳来，这里不判。
@MainActor @Observable
final class QZSortingModel {
    private(set) var board: QZSortingBoard
    private(set) var dot = 0.0
    /// 刚划走的那一张，正往左边退。
    private(set) var leaving: QZSortingPicture?
    private(set) var leftAt = 0.0
    /// 做完以后停下来的那一张；三类以上是分条图，慢慢显出来。
    private(set) var ending: QZSortingPicture?
    private(set) var endingAt = 0.0
    private(set) var isDone = false
    private(set) var isUnsent = false
    private(set) var context: QZContext
    private(set) var time = 0.0

    @ObservationIgnored var send: (QZEvent) -> Void = { _ in }
    @ObservationIgnored private var question: QZQuestion
    @ObservationIgnored private var phase: QZSession.Phase
    @ObservationIgnored private let bins: [QZItem]
    @ObservationIgnored private let items: [QZItem]
    @ObservationIgnored private var traces: [[Double]] = []
    @ObservationIgnored private var last: Date?
    @ObservationIgnored private var hand = QZSortingHand()
    @ObservationIgnored private var wasDragging = false
    @ObservationIgnored private var askedAt: Double?
    @ObservationIgnored private var pendingFit: QZContext?

    static let leaveTime = 0.42
    static let showTime = 0.4
    static let showWait = 0.75

    init(question: QZQuestion, bins: [QZItem], items: [QZItem], phase: QZSession.Phase, context: QZContext) {
        self.question = question; self.bins = bins; self.items = items; self.phase = phase; self.context = context
        let done = Self.confirmed(question)
        board = QZSortingBoard(bins: bins, items: items, confirmed: done, rounds: question.rounds, context: context.sortingDesk, measure: QZSortingFace.measure(context.look))
        traces = [[Double]](repeating: [], count: max(1, bins.count - 1))
        if phase.isOver { isDone = true }
        if case .right = phase { ending = QZSortingMemory.picture(question, done, context) }
    }

    private static func confirmed(_ q: QZQuestion) -> [String: String] { if case let .placement(map)? = q.confirmed { map } else { [:] } }

    var isStill: Bool { isDone }
    var isWaiting: Bool { board.isWaiting }
    var round: Int { board.round }
    var isPullable: Bool { board.stage == .pull && !board.isWaiting }
    var isMoving: Bool { board.isDragging }
    var allBins: [QZItem] { bins }

    /// 这一帧。等回执时两半绷着，一紧一松；没送到就停住。
    var picture: QZSortingPicture {
        let tense = board.isWaiting && !isUnsent && !context.reduced
        var p = QZSortingPicture(board, dot: dot, wait: tense ? 6 * sin(time * 5) : 0)
        if tense {
            let pull = 1.5 + 1.5 * sin(time * 5)
            if context.look == .paper || context.look == .survival { p.half = (p.half.left - pull, p.half.right + pull) }
        }
        return p
    }

    // MARK: 外壳

    func update(_ phase: QZSession.Phase, _ question: QZQuestion) {
        let was = self.phase, before = self.question
        self.phase = phase; self.question = question
        switch phase {
        case let .right(verdict): accept(verdict)
        case let .wrong(verdict):
            guard board.isWaiting else { return }
            resume()
            board.receive(verdict)
        case .unsent:
            isUnsent = true; board.setUnsent(true)
        case .sending: resume()
        case .playing:
            guard was == .sending || was == .unsent else { return }
            // 服务器多认下一轮，就是这一轮对了；没多，就是没收
            if question.rounds > before.rounds || question.confirmed != before.confirmed {
                accept(QZVerdict(.step))
            } else { letGo() }
        case let .ended(verdict):
            // 没做对就结束：照答错演，拽住以后停住
            resume()
            if board.isWaiting { board.receive(verdict) } else { board.end() }
        case .entering: break
        }
    }

    private func accept(_ verdict: QZVerdict) {
        guard board.isWaiting else { return }
        resume()
        board.receive(verdict)
        // 手已经拉到绷住了，回执一到就断开，不用再拉一次
        board.pullApart()
    }
    private func resume() { if isUnsent { isUnsent = false; board.setUnsent(false) } }
    private func letGo() { resume(); board.release(); askedAt = nil }

    /// 题面量好高度、换了屏幕宽、换了主题：重新排一遍，画到哪还在哪。
    func fit(_ context: QZContext) {
        guard context != self.context else { return }
        if context.refusals != self.context.refusals { self.context.refusals = context.refusals; letGo() }
        guard context != self.context else { return }
        pendingFit = context
        refit()
    }
    private func refit() {
        guard let next = pendingFit else { return }
        if isDone {
            pendingFit = nil; context = next
            if case .right = phase { ending = QZSortingMemory.picture(question, Self.confirmed(question), next) }
            return
        }
        guard board.stage == .draw || board.stage == .pull, !board.isDragging, !board.isWaiting, ending == nil else { return }
        pendingFit = nil
        let sides = board.isDemonstrating ? [] : board.rows.map(\.side), round = board.round, done = board.placement, fresh = board.time < 0.4
        context = next
        board = QZSortingBoard(bins: bins, items: items, confirmed: done, rounds: round, context: next.sortingDesk, measure: QZSortingFace.measure(next.look))
        for (i, side) in sides.enumerated() where side != 0 && board.rows.indices.contains(i) {
            board.flip(i)
            if side < 0 { board.flip(i) }
        }
        if !fresh { for _ in 0..<12 { board.step(0.05) } }
        _ = board.takeCues()
    }

    // MARK: 手

    var stroke: Int { hand.stroke }

    /// 这一轮手划过没有。
    @ObservationIgnored private var hasDrawn = false
    func touch(_ from: CGPoint, _ now: CGPoint) {
        // 回执到了、还在演的时候不收手
        guard leaving == nil else { return }
        hasDrawn = true
        let isOpen = (phase.canTouch || phase == .sending) && (askedAt == nil || board.isWaiting)
        if hand.touch(from: (Double(from.x), Double(from.y)), now: (Double(now.x), Double(now.y)), isOpen: isOpen, board: &board) { announceTouch() }
        drain()
    }

    /// `stroke`：晚到的「抬起」只收它自己那一笔。
    func release(cancelled: Bool = false, stroke: Int? = nil) {
        hand.lift(cancelled: cancelled, stroke: stroke, board: &board)
        drain()
    }

    /// 答错以后玩家又动手了。
    private func announceTouch() { if case .wrong = phase { send(.touched) } }

    /// 旁白：把这一句放到左边那一类，或者右边那几类。
    func put(_ i: Int, side: Int) {
        guard phase.canTouch, askedAt == nil, board.rows.indices.contains(i), board.stage == .draw || board.stage == .pull else { return }
        announceTouch()
        for _ in 0..<2 where board.rows[i].side != side { board.flip(i) }
        say(board.rows[i].lines.joined() + "，" + QZSortingVoice.side(board.rows[i].side, bins: bins, round: board.round))
        drain()
    }
    /// 旁白聚焦到第几句（-1 是最上面那块），纸就走到那儿。放得下时不动。
    func reveal(_ i: Int) { board.reveal(i < 0 ? nil : i) }
    func toggle(_ i: Int) { if board.rows.indices.contains(i) { put(i, side: board.rows[i].side > 0 ? -1 : 1) } }
    func pullApart() {
        guard phase.canTouch, askedAt == nil, isPullable else { return }
        announceTouch()
        board.pullApart()
        drain()
    }

    // MARK: 每一帧

    func tick(_ now: Date) {
        let slices = QZSortingPace.slices(last.map { now.timeIntervalSince($0) } ?? 1.0 / 60)
        last = now
        for dt in slices where !isDone { advance(dt) }
    }
    private func advance(_ dt: Double) {
        time += dt
        refit()
        if ending != nil {
            // 分条图显出来，停一下，再交给外壳
            if time - endingAt >= Self.showWait { finish() }
            return
        }
        // 划走的那张先退干净，再来下一轮
        if leaving != nil {
            guard time - leftAt > Self.leaveTime else { return }
            leaving = nil
        }
        let shown = board.stage == .parted ? picture : nil
        board.step(dt)
        let idle = board.stage == .draw && !board.isDragging
        let goal = QZSortingDot.goal(board.stage, isDragging: board.isDragging)
        // 动过手就不再一呼一吸，停在 8
        dot = idle && !context.reduced && !hasDrawn ? QZSortingDot.pulse(time) : context.reduced ? goal : dot + (goal - dot) * (1 - exp(-dt * 9))
        drain(shown)
        // 交上去了外壳却没接（冷却没完之类）：别一直等下去
        if let askedAt, board.isWaiting, phase.canTouch, time - askedAt > 0.6 { letGo() }
    }

    private func finish() { isDone = true; leaving = nil; refit(); send(.settled) }

    /// 把 board 攒下的事报出去。
    private func drain(_ shown: QZSortingPicture? = nil) {
        for cue in board.takeCues() {
            switch cue {
            case .turned: send(.feel(.tick))
            case .passed: send(.feel(.snap))
            case let .submit(payload):
                askedAt = time
                send(.submit(payload))
            case .stuck:
                askedAt = nil
                send(.feel(.wrong))
                var held: String?
                let named: [String]? = switch phase { case let .wrong(v), let .ended(v): v.wrongIDs; default: nil }
                if let id = named?.first { held = items.first { $0.id == id }?.text }
                follow(QZSortingVoice.wrong(held))
            case .parted:
                askedAt = nil
                if traces.indices.contains(board.round) { traces[board.round] = QZSortingStrips.trace(board.path, top: board.sheet.top, bottom: board.sheet.bottom) }
                send(.feel(.right))
            case .nextRound:
                // 服务器说全对了，后面就没有要划的了
                if phase.isOver { close(shown); break }
                if !context.reduced { leaving = shown; leftAt = time }
                dot = 0; hasDrawn = false
                follow(QZSortingVoice.task(bins, board.round))
            case .settled: if board.stage == .over { finish() } else { close(shown) }
            }
        }
        if board.isDragging != wasDragging { wasDragging = board.isDragging; send(.dragging(wasDragging)) }
    }

    private func close(_ shown: QZSortingPicture?) {
        guard ending == nil else { return }
        let placement = board.placement.merging(Self.confirmed(question)) { _, server in server }
        // 两类的，成品就是这张纸；纸比屏幕长的留不下，和三类以上一样收成一屏的分条图
        if bins.count == 2, !board.roll.isOn {
            var p = shown ?? picture
            p.finish()
            QZSortingMemory.keep(p, placement, question)
            ending = p
            finish()
            return
        }
        // 重进以后只有后几轮的线：前面几轮照归类补上
        let measure = QZSortingFace.measure(context.look)
        let drawn = QZSortingStrips.replay(bins: bins, items: items, placement: placement, context: context.sortingDesk, measure: measure).traces
        let lines = traces.indices.map { traces[$0].isEmpty && drawn.indices.contains($0) ? drawn[$0] : traces[$0] }
        let p = QZSortingStrips.picture(bins: bins, items: items, placement: placement, traces: lines, context: context.sortingDesk, measure: measure)
        QZSortingMemory.keep(p, placement, question)
        ending = p; endingAt = time
        if context.reduced { finish() } else { leaving = shown; leftAt = time }
    }

    private func say(_ text: String) { AccessibilityNotification.Announcement(text).post() }
    /// 「交上去了」「对了。」「不对。」「没送到」归外壳念；这一句排在它后面，不打断。
    private func follow(_ text: String) {
        guard !text.isEmpty else { return }
        var line = AttributedString(text)
        line.accessibilitySpeechAnnouncementPriority = .low
        AccessibilityNotification.Announcement(line).post()
    }
}
