import Observation
import SRCore
import SRQuestions
import Foundation
#if canImport(SwiftUI)
import SwiftUI
#endif

/// 外壳要主机做的事。外壳自己不联网、不震动、不管返回。
public struct QZQuestionHost {
    /// 把这一份交给服务器。同一个 `request.id` 会再来一次，服务器要认得是同一次。
    public var submit: (QZSession.Request) async -> QZSubmitResult
    public var hint: () async -> String?
    public var feel: (FeelCue) -> Void
    /// true：正在拖，锁住左边缘返回。
    public var lockBack: (Bool) -> Void
    /// 故事里的字先藏哪些：它们正在外壳里变成题，或者正收回去。
    public var hideStory: (QZStoryVeil) -> Void
    /// 点了「继续」：故事在底下先换成做完的样子，记号才量得到。
    public var kept: (QZPayload) -> Void
    /// 接着问：做完的那颗记号在屏幕哪里。故事先停稳再答；没有就原地淡出。
    public var slot: () async -> CGRect?
    /// 按了返回，字都收回去了。
    public var returned: () -> Void
    public var finished: (QZFinished) -> Void
    /// 整屏的底换了颜色：返回按钮用 `ink`，状态栏看 `flipsStatusBar`。nil 是换回主题自己的。
    public var barColors: (QZBarColors?) -> Void
    /// 题的画面 3 秒还没准备好，只叫一次。主机收掉这一层，换现有的画面；没送到的那份还在本机。
    public var failed: () -> Void

    public init(submit: @escaping (QZSession.Request) async -> QZSubmitResult, hint: @escaping () async -> String? = { nil },
                feel: @escaping (FeelCue) -> Void = { _ in }, lockBack: @escaping (Bool) -> Void = { _ in },
                hideStory: @escaping (QZStoryVeil) -> Void = { _ in }, kept: @escaping (QZPayload) -> Void = { _ in }, slot: @escaping () async -> CGRect? = { nil }, returned: @escaping () -> Void = {},
                finished: @escaping (QZFinished) -> Void = { _ in },
                barColors: @escaping (QZBarColors?) -> Void = { _ in }, failed: @escaping () -> Void = {}) {
        self.submit = submit; self.hint = hint; self.feel = feel; self.lockBack = lockBack
        self.hideStory = hideStory; self.kept = kept; self.slot = slot; self.returned = returned; self.finished = finished
        self.barColors = barColors; self.failed = failed
    }
}

/// 看得见的后果，画由 app-dice 组的 `SRFeelOverlay` 负责。
public enum QZShellFeel: Equatable, Sendable {
    /// 答错：掉一颗心。扣不扣、剩几颗以服务器为准。
    case missed(misses: Int)
    /// 一次答对：得一颗星。
    case star
}

@MainActor @Observable
final class QZQuestionModel {
    private(set) var shell: QZShell
    private(set) var board: QZArrangement
    private(set) var now = Date().timeIntervalSince1970
    private(set) var feelNow: QZShellFeel?
    private(set) var notice = ""
    @ObservationIgnored var host: QZQuestionHost
    @ObservationIgnored private let outbox: any QZOutbox
    @ObservationIgnored private let scope: String
    @ObservationIgnored private var begun = false
    @ObservationIgnored private var visible = false

    init(question: QZQuestion, scope: String, missedBefore: Bool, passed: QZVerdict?, answer: QZPayload?, judge: QZJudge?, outbox: any QZOutbox, host: QZQuestionHost) {
        self.scope = scope
        self.outbox = outbox
        self.host = host
        let saved = outbox.load(scope: scope, questionID: question.id)
        var outcome = passed
        if outcome == nil, let judge, judge.left == 0, judge.result != "solved", judge.kind == question.body.kind {
            var ended = judge.verdict(for: question.body) ?? QZVerdict(.ended)
            ended.outcome = .ended
            outcome = ended
        }
        let current = QZShell(question: question, scope: scope, missedBefore: missedBefore, passed: outcome,
                              answer: answer, judge: judge, saved: saved, entrance: false, writesEnding: false)
        shell = current
        let draft = (outbox as? QZFileOutbox)?.draft(scope: scope, question: current.question, seq: current.session.seq)
        board = current.phase.isOver ? QZArrangement(current.question, showing: current.answer)
            : draft ?? QZArrangement(current.question, showing: current.answer)
        if let saved, current.session.final?.id != saved.requestID,
           QZShell.standing(saved, question: current.question, scope: scope, passed: current.phase.isOver, seq: current.session.seq) == .delivered {
            outbox.remove(scope: scope, questionID: question.id, requestID: saved.requestID)
        }
    }

    func show(_ host: QZQuestionHost, look: Look) {
        self.host = host
        visible = true
        host.hideStory(.all)
        shell.look = look
        tick()
        guard !begun else { return }
        begun = true
        shell.startClock(now)
        tick()
        run(shell.opened())
    }

    func leave() {
        visible = false
        run(shell.left())
        host.hideStory(.none)
    }

    func tick() {
        now = Date().timeIntervalSince1970
        run(shell.tick(now))
    }

    var canConfirm: Bool {
        shell.canTouch(now) && shell.phase == .playing && !shell.askingHint && board.next(shell.question) != nil
    }

    func edit(_ change: (inout QZArrangement) -> Void) {
        guard shell.stage == .live, shell.phase.canTouch else { return }
        let before = board
        change(&board)
        guard board != before else { return }
        notice = ""
        run(shell.handle(.touched, now: now, id: ""))
        host.feel(.tick)
        persist()
    }

    private func persist() {
        guard let files = outbox as? QZFileOutbox else { return }
        if shell.phase.isOver {
            files.clearDraft(scope: scope, id: shell.question.id)
        } else {
            do { try files.storeDraft(QZDraft(board, scope: scope, question: shell.question, seq: shell.session.seq)) }
            catch { notice = "未能保存进度" }
        }
    }

    func confirm() {
        tick()
        guard visible, canConfirm, let next = board.next(shell.question) else { return }
        notice = ""
        run(shell.handle(.submit(next), now: now, id: UUID().uuidString))
    }

    func resend() {
        guard visible else { return }
        tick()
        notice = ""
        if let pending = shell.session.pending {
            if let saved = outbox.load(scope: scope, questionID: pending.questionID), saved.requestID != pending.id {
                notice = "提交状态已更新"
                return
            }
            var step: String?
            if case let .story(value) = shell.question.body { step = value.id }
            guard outbox.save(QZSavedRequest(pending, scope: scope, stepID: step)) else {
                notice = "未能保存提交"
                return
            }
        }
        run(shell.resend())
    }
    func hint() { run(shell.handle(.hint, now: now, id: "")) }
    func proceed() { run(shell.proceed()) }

    private func run(_ effects: [QZShell.Effect]) {
        for effect in effects {
            switch effect {
            case let .save(value):
                guard outbox.save(value) else {
                    run(shell.receive(.offline, for: value.requestID, now: now))
                    notice = "未能保存提交"
                    return
                }
            case let .send(request): send(request)
            case let .erase(id): outbox.remove(scope: scope, questionID: shell.question.id, requestID: id)
            case .askHint:
                notice = ""
                Task {
                    let text = await host.hint()
                    tick()
                    run(shell.hinted(text, now: now))
                    if text?.isEmpty != false && shell.phase.canTouch { notice = "暂时没有提示" }
                }
            case let .feel(cue): host.feel(cue)
            case let .lockBack(on): host.lockBack(on)
            case let .announce(text):
                #if canImport(SwiftUI)
                if visible { AccessibilityNotification.Announcement(text).post() }
                #else
                _ = text
                #endif
            case let .missed(misses):
                feelNow = .missed(misses: misses)
                if visible { host.feel(.wrong) }
            case .petRight:
                if visible && shell.question.body.kind != .story { host.feel(.right) }
            case .petWrong: break
            case .star: feelNow = .star
            case .watchSettle: run(shell.handle(.settled, now: now, id: ""))
            case .land:
                if let value = shell.answer { host.kept(value) }
                host.hideStory(.none)
                run(shell.landed())
            case let .finished(value): host.finished(value)
            }
        }
    }

    private func send(_ request: QZSession.Request) {
        Task {
            // Keep the request alive if the page closes. Only its own receipt can release it.
            let result = await host.submit(request)
            now = Date().timeIntervalSince1970
            let pending = shell.session.pending?.id == request.id
            guard pending || shell.session.final?.id == request.id else { return }
            let previous = shell.question.body
            run(shell.receive(result, for: request.id, now: now))
            if previous.kind == .story, previous != shell.question.body {
                board = QZArrangement(shell.question)
            }
            if case .refused = result { notice = "这次没有交上" }
            if pending { persist() }
            tick()
            if visible, let next = board.continuation(after: request, result: result, shell: shell) {
                run(shell.handle(.submit(next), now: now, id: UUID().uuidString))
            }
        }
    }
}
