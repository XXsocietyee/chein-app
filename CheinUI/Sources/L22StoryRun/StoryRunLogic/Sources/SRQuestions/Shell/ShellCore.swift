import Foundation
import SRCore

/// 主机把一份答案交给服务器以后的回话。
public enum QZSubmitResult: Equatable, Sendable {
    case verdict(QZVerdict)
    /// 断网、超时、不知道收没收到。
    case offline
    /// 服务器明确没收，不是答错。`retryAt`：什么时候能再交（1970 年起的秒），随时能交就给 0。
    case refused(retryAt: Double)
}

/// 做完一道题交还给故事页的东西。
public struct QZFinished: Equatable, Sendable {
    public var questionID: String, verdict: QZVerdict
    /// 成品照它画：连线、分类是全部认下的，其他是最后交的那一份。读回来就是做完的题，可能没有。
    public var answer: QZPayload?
    public var firstTry: Bool, hints: Int
    /// 剧情选择一段一段选了什么。
    public var path: [QZStoryChoice]
    public init(questionID: String, verdict: QZVerdict, answer: QZPayload?, firstTry: Bool, hints: Int, path: [QZStoryChoice] = []) {
        self.questionID = questionID; self.verdict = verdict; self.answer = answer; self.firstTry = firstTry; self.hints = hints; self.path = path
    }
}

/// 杀掉重进以前选的那几段是从字迹里接回来的，那里只记了字：`stepID` 和 `option.id` 是空的。
public struct QZStoryChoice: Equatable, Sendable {
    public var stepID: String, option: QZItem
    public init(stepID: String, option: QZItem) { self.stepID = stepID; self.option = option }

    /// 把杀掉以前写过的接到前面。`written` 是本机记着的从头到尾每一句（`QZStoryRecord` 的 said 加 pending）。
    /// 最后几句和这次选的对不上（换了手机、记的是别的一局），就只留这次的。
    public static func whole(_ path: [QZStoryChoice], written: [String]) -> [QZStoryChoice] {
        guard !path.isEmpty, written.count > path.count, Array(written.suffix(path.count)) == path.map(\.option.text) else { return path }
        return written.dropLast(path.count).map { QZStoryChoice(stepID: "", option: QZItem(id: "", text: $0)) } + path
    }
}

/// 外壳的全部状态。纯值：时间和提交编号由外面传进来；要做的事以 `Effect` 交给界面那边去做。
public struct QZShell: Equatable, Sendable {
    public enum Stage: Equatable, Sendable {
        /// 故事的字正在变成题。
        case entering
        case live
        /// 做完了：成品停在上面，看回应，等「继续」。
        case reading
        /// 成品正飞回故事。
        case landing
        case closed
    }

    public struct Message: Equatable, Sendable {
        /// 这句是什么：答错的回应、判对一步的回应、提示、剧情选择接下来的话（没有对错）。写成字的颜色照它取。
        public enum Tone: Equatable, Sendable { case wrong, right, hint, plain }
        public var text: String, tone: Tone, showAt: Double
        public var isWrong: Bool { tone == .wrong }
    }

    public enum Effect: Equatable, Sendable {
        /// 先存，再交。顺序不能反：交到一半被杀掉，也要找得回来。
        case save(QZSavedRequest)
        case send(QZSession.Request)
        case erase(requestID: String)
        case askHint
        case feel(FeelCue)
        /// 正在拖：锁住左边缘返回。
        case lockBack(Bool)
        case announce(String)
        /// 答错了：掉心。`misses` 是这一次打开以后第几次。
        case missed(misses: Int)
        case petWrong(misses: Int)
        /// 停到上面看回应了：宠物来；一次答对再得一颗星。
        case petRight(first: Bool)
        case star
        /// 这么多秒以后题的画面还没说演完，就当它演完了。
        case watchSettle
        case land
        case finished(QZFinished)
    }

    public private(set) var session: QZSession
    public private(set) var stage: Stage
    public private(set) var message: Message?
    public private(set) var hints = 0
    public private(set) var askingHint = false
    public private(set) var isDragging = false
    /// 杀掉重进时从本机找回来的那一份，题的画面里没有玩家摆过的东西，所以外壳用成品的样子把它摆出来。
    public private(set) var isRestored = false
    /// 找回来的那一份选的是第几项。又交了新的、服务器没收，就不算了。
    public private(set) var lastPick: Int?
    /// 同上，多选的那几项。
    public private(set) var lastPicks: [String] = []
    public private(set) var path: [QZStoryChoice] = []
    /// 冷却一共多长，画那条越来越短的线用。
    public private(set) var cooldownTotal: Double = 0
    /// 做完时用来画成品的题面：剧情选择是最后交的那一段，别的就是现在这份。
    public private(set) var answered: QZQuestion
    public private(set) var answer: QZPayload?
    /// 逐项全对以后补交整份：交着，还是没送到。交成之前「继续」不能用。
    public enum FinalState: Equatable, Sendable { case none, sending, unsent }
    public private(set) var finalState = FinalState.none
    /// 交上来没收的次数，题的画面据此放开。
    public private(set) var refusals = 0
    /// 剧情选择走到头：最后一段的字已经由画面接在写过的几句下面了，外壳不再写一遍。
    public private(set) var isEndingWritten = false
    /// 哪套主题：答错以后隔多久说话，每种材料不一样。
    public var look = Look.stardust
    /// 限时到哪一刻；没开始走、不限都是 nil。
    public private(set) var deadline: Double?
    /// 到点以后「继续」先不亮，到这一刻才亮。服务器到点后还收五秒，这中间回到故事再点开，还能接着答。
    public private(set) var heldUntil: Double?
    /// 到点以后等多久，和小程序一样。
    public static let lateHold = 7.0
    private let scope: String
    /// 交着的那一刻网通了：这一份要是没送到，再替玩家交一次。
    private var isOwed = false

    /// - endingWritten: 打开时就做完了的剧情选择，成品里已经带着最后一段的字。
    /// - passed: 进来之前服务器就说做完了（来晚的回执、换了手机），直接看回应。
    /// - judge: 逐项判的题，服务器已经判到哪了（`run.judge`）。
    /// - saved: 本机存着的那一份，没有就给 nil。
    public init(question: QZQuestion, scope: String, missedBefore: Bool = false, passed: QZVerdict? = nil, answer: QZPayload? = nil,
                judge: QZJudge? = nil, saved: QZSavedRequest? = nil, entrance: Bool = true, endingWritten: Bool = false) {
        self.scope = scope
        session = QZSession(question: question, missedBefore: missedBefore, passed: passed)
        if let judge { session.restore(judge) }
        let question = session.question
        answered = question
        self.answer = answer ?? question.confirmed
        stage = session.phase.isOver ? .reading : entrance ? .entering : .live
        isEndingWritten = endingWritten && session.phase.isOver && question.body.kind == .story
        if stage == .live { session.entered() }
        guard !session.phase.isOver, let saved, QZShell.standing(saved, question: question, scope: scope, seq: session.seq) == .waiting, let payload = saved.payload else { return }
        // 借现成的口子摆回「没送到」：同一个编号、同一份答案，不自动重发。
        session.entered()
        if session.submit(payload, now: 0, id: saved.requestID) != nil {
            session.offline(saved.requestID)
            self.answer = payload.added(to: question.confirmed)
            isRestored = true
            if case let .pick(index, _) = payload { lastPick = index }
            if case let .picks(ids) = payload { lastPicks = ids }
            stage = .live
        }
    }

    /// 本机存的那一份现在算什么。
    public enum Standing: Equatable, Sendable {
        /// 还没送到，等玩家点一下重交。
        case waiting
        /// 服务器已经收到了（做完了、认下了、走到下一段了），可以删。
        case delivered
        /// 对不上现在这道题。不摆出来，也不删。
        case unknown
    }

    public static func standing(_ saved: QZSavedRequest, question: QZQuestion, scope: String, passed: Bool = false, seq: Int = 0) -> Standing {
        guard saved.scope == scope, saved.questionID == question.id, let payload = saved.payload else { return .unknown }
        if passed { return .delivered }
        if let old = saved.seq, seq > old { return .delivered }
        if case let .story(step) = question.body, let old = saved.stepID, old != step.id { return .delivered }
        switch (payload, question.confirmed) {
        case let (.pairs(new), .pairs(old)?) where new.allSatisfy({ old.contains($0) }): return .delivered
        case let (.placement(new), .placement(old)?) where new.allSatisfy({ old[$0.key] == $0.value }): return .delivered
        default: break
        }
        return QZSession.fits(payload, question) ? .waiting : .unknown
    }

    // MARK: 看得见的样子

    public var phase: QZSession.Phase { session.phase }
    public var question: QZQuestion { session.question }
    public func cooling(_ now: Double) -> Double { stage == .live ? max(0, session.readyAt - now) : 0 }
    /// 0～1，剩多少。
    public func coolingShare(_ now: Double) -> Double { cooldownTotal > 0 ? min(1, cooling(now) / cooldownTotal) : 0 }
    /// 题现在能不能碰。
    public func canTouch(_ now: Double) -> Bool { stage == .live && session.phase.canTouch && cooling(now) <= 0 }
    public var canHint: Bool { stage == .live && session.question.canHint && session.phase.canTouch && !askingHint }
    public func messageText(_ now: Double) -> String { message.map { now >= $0.showAt ? $0.text : "" } ?? "" }
    public var verdict: QZVerdict? {
        switch session.phase {
        case let .right(v), let .ended(v), let .wrong(v): v
        default: nil
        }
    }

    /// 做完以后写在回应那里的话。剧情选择走到头、服务器没给回应时是最后一段的字（照 kind.js 的 fin()，小标题一行、正文接着）；
    /// 画面自己写过了就是空的，同一段字只出现一次。
    public var closing: String {
        if isEndingWritten { return "" }
        let reply = verdict?.reply ?? ""
        guard QZShellTime.replyLines(reply).isEmpty, session.phase.isOver, case let .story(step) = session.question.body else { return reply }
        return QZShell.words(step)
    }
    private static func words(_ step: QZStoryStep) -> String { [step.title, step.text].filter { !QZShellTime.replyLines($0).isEmpty }.joined(separator: "\n") }

    /// 题面底下那一两行现在写什么。竹简坏掉的那句里已经写着回应，这里不再写，只念（多选不说是哪几根，照样写在这里）；剧情选择没有题面，字交给画面插在正文和选项之间。
    public func feedback(_ now: Double) -> String {
        switch session.question.body.kind {
        case .story: ""
        case .choice where session.question.table != nil: messageText(now)
        case .choice where message?.tone == .wrong && !session.question.isMulti: ""
        default: messageText(now)
        }
    }
    /// 剧情选择插在正文和选项之间的那句：提示，或者上一句换来的回应。别的题是空的。
    public func storyHint(_ now: Double) -> String { session.question.body.kind == .story ? messageText(now) : "" }

    /// 没做对就结束了（次数用完）。剧情选择没有对错，不算。
    public var isLost: Bool { if case .ended = session.phase { session.question.body.kind != .story } else { false } }

    public var canContinue: Bool { stage == .reading && session.canContinue && heldUntil == nil }
    /// 还剩几秒，进一；不限时、已经收了是 nil。
    public func secondsLeft(_ now: Double) -> Int? {
        guard stage == .live, !session.phase.isOver, let deadline else { return nil }
        return Int(max(0, deadline - now).rounded(.up))
    }

    // MARK: 发生的事

    /// 打开那一刻：上次全对了、整份还没交的，接着交。
    public mutating func opened() -> [Effect] { sendFinal() }

    private mutating func sendFinal() -> [Effect] {
        guard let final = session.final, finalState != .sending else { return [] }
        finalState = .sending
        return [.send(final)]
    }

    /// 字变完了，可以动手。
    public mutating func entered() {
        guard stage == .entering else { return }
        stage = .live; session.entered()
    }

    /// 能动手了才开始走。收起来又点开接着原来的走，不重算。
    public mutating func startClock(_ now: Double) {
        guard deadline == nil, stage == .live, !session.phase.isOver, let limit = session.question.limit else { return }
        deadline = now + limit
    }

    /// 到了某一刻看一眼：到点就收题，收够时间就放开「继续」。
    public mutating func tick(_ now: Double) -> [Effect] {
        if let until = heldUntil, now >= until { heldUntil = nil }
        guard stage == .live, let deadline, now >= deadline else { return [] }
        let id = session.pending?.id
        guard session.expire(QZVerdict(.ended, reply: "时间到")) else { return [] }
        stage = .reading; message = nil; isRestored = false; lastPick = nil; lastPicks = []; answer = session.question.confirmed; heldUntil = deadline + QZShell.lateHold
        return (id.map { [.erase(requestID: $0)] } ?? []) + [.announce("时间到")] + release()
    }

    public mutating func handle(_ event: QZEvent, now: Double, id: String) -> [Effect] {
        switch event {
        case let .feel(cue): return stage == .live ? [.feel(cue)] : []
        case let .dragging(on):
            guard stage == .live || !on, on != isDragging else { return [] }
            isDragging = on
            return [.lockBack(on)]
        case .touched:
            guard stage == .live else { return [] }
            session.touched(); message = nil
            return []
        case .hint:
            guard canHint else { return [] }
            askingHint = true
            return [.askHint]
        case let .submit(payload): return submit(payload, now: now, id: id)
        case .settled: return settle()
        }
    }

    private mutating func submit(_ payload: QZPayload, now: Double, id: String) -> [Effect] {
        guard stage == .live else { return [] }
        let asked = session.question
        guard let request = session.submit(payload, now: now, id: id) else {
            let left = cooling(now)
            if session.phase.canTouch { refusals += 1 }
            return left > 0 && session.phase.canTouch ? [.announce("还要等 \(Int(left.rounded(.up))) 秒")] : []
        }
        answered = asked; answer = payload; message = nil; isRestored = false; lastPick = nil; lastPicks = []
        var step: String?
        if case let .story(s) = asked.body { step = s.id }
        return release() + [.save(QZSavedRequest(request, scope: scope, stepID: step)), .send(request), .announce("交上去了")]
    }

    /// 没送到时点一下：同一个编号，同一份答案。
    public mutating func resend() -> [Effect] {
        if finalState == .unsent { return sendFinal() + [.announce("再交一次")] }
        guard stage == .live, let request = session.resend() else { return [] }
        return [.send(request), .announce("再交一次")]
    }

    /// 正停在「没送到」，等人点「再交一次」。
    public var isUnsent: Bool { finalState == .unsent || stage == .live && session.phase == .unsent }

    /// 网从断到通了。停在「没送到」就用原来的编号和答案交一次；正交着就记下，那一份没送到再交。
    /// 玩家同时点了「再交一次」：先来的那个已经交着，后来的不再交。
    public mutating func netBack() -> [Effect] {
        if isUnsent { return resend() }
        isOwed = finalState == .sending || session.phase == .sending
        return []
    }

    public mutating func receive(_ result: QZSubmitResult, for id: String, now: Double) -> [Effect] {
        let isCurrent = session.final?.id == id || session.pending?.id == id, owed = isOwed && isCurrent
        if isCurrent { isOwed = false }
        let effects = take(result, for: id, now: now)
        return owed && result == .offline && isUnsent ? resend() : effects
    }

    private mutating func take(_ result: QZSubmitResult, for id: String, now: Double) -> [Effect] {
        if session.final?.id == id { return receiveFinal(result, id) }
        guard session.pending?.id == id else { return [] }
        switch result {
        case .offline:
            guard session.phase == .sending else { return [] }
            session.offline(id)
            return [.announce("没送到。点一下再交一次")]
        case let .refused(retryAt):
            session.refused(id, retryAt: retryAt)
            isRestored = false; lastPick = nil; lastPicks = []; refusals += 1
            cooldownTotal = max(0, retryAt - now)
            return [.erase(requestID: id), .announce("这次没有交上，可以再交")]
        case let .verdict(verdict): return receive(verdict, for: id, now: now)
        }
    }

    /// 整份的回执。逐项已经全对，这里只有收到和没收到，不会再判错。
    private mutating func receiveFinal(_ result: QZSubmitResult, _ id: String) -> [Effect] {
        guard finalState == .sending else { return [] }
        if case let .verdict(v) = result, v.outcome != .wrong {
            finalState = .none; session.finalAccepted(id, reply: v.reply, word: v.word)
            // 普通主题的大词跟着这一份来，成品上也要有
            if answered.body.kind == .order { answered = session.question }
            return v.reply.isEmpty ? [] : [.announce(v.reply)]
        }
        finalState = .unsent
        return [.announce("没送到。点一下再交一次")]
    }

    private mutating func receive(_ verdict: QZVerdict, for id: String, now: Double) -> [Effect] {
        guard let sent = session.pending?.payload, session.receive(verdict, for: id, now: now) else { return [] }
        var effects: [Effect] = [.erase(requestID: id)]
        let restored = isRestored
        isRestored = false
        if case let .branch(index, _) = sent, verdict.outcome != .wrong, case let .story(step) = answered.body, step.options.indices.contains(index) {
            path.append(QZStoryChoice(stepID: step.id, option: step.options[index]))
        }
        switch verdict.outcome {
        case .wrong:
            cooldownTotal = max(0, verdict.cooldown)
            let delay = session.question.table != nil ? QZTableBoard.wrongTime : session.question.isMulti ? QZChoiceBambooMulti.crushTime : QZShellTime.wrongReplyDelay(session.question.body.kind, look)
            message = verdict.reply.isEmpty ? nil : Message(text: verdict.reply, tone: .wrong, showAt: now + delay)
            effects += [.missed(misses: session.misses), .petWrong(misses: session.misses), .announce("不对。" + verdict.reply)]
        case .step:
            answer = session.question.confirmed
            message = verdict.reply.isEmpty ? nil : Message(text: verdict.reply, tone: .right, showAt: now)
            effects.append(.announce("这一步对了。" + verdict.reply))
        case .right, .ended, .next:
            if session.phase.isOver {
                message = nil
                if answered.body.kind != .story { answered = session.question; answer = session.question.confirmed ?? answer }
                // 画面还在（不是找回来的那一份），又没有回应：最后一段由它接着写，也由它念
                if case let .next(step) = verdict.outcome, !restored, QZShellTime.replyLines(verdict.reply).isEmpty { isEndingWritten = !QZShell.words(step).isEmpty }
                let said = (verdict.outcome == .right ? "对了。" : "") + closing
                if !said.isEmpty { effects.append(.announce(said)) }
                // 找回来的那一份：题的画面里没有东西可演，直接看回应。选择题自己摆得回去，照样演完。
                effects += sendFinal() + (restored && !QZShell.putsBack(answered.body.kind) ? settle() : [.watchSettle])
            } else {
                message = verdict.reply.isEmpty ? nil : Message(text: verdict.reply, tone: .plain, showAt: now)
                if !verdict.reply.isEmpty { effects.append(.announce(verdict.reply)) }
            }
        }
        return effects
    }

    /// 等了太久，题的画面一直没说演完：外壳自己往下走。最后一段多半没写成，改由外壳写。
    public mutating func overdue() -> [Effect] {
        guard stage == .live, session.phase.isOver else { return [] }
        guard isEndingWritten else { return settle() }
        isEndingWritten = false
        return [.announce(closing)] + settle()
    }

    private mutating func settle() -> [Effect] {
        guard stage == .live, session.phase.isOver else { return [] }
        stage = .reading; message = nil
        return release() + reveal()
    }

    /// 停到上面以后谁来：宠物；有对错的题一次答对，再来一颗星。没做对就结束的，都不来。
    private func reveal() -> [Effect] {
        if isLost { return [] }
        guard session.question.body.kind != .story else { return [.petRight(first: false)] }
        return session.firstTry ? [.petRight(first: true), .star] : [.petRight(first: false)]
    }

    public mutating func hinted(_ text: String?, now: Double) -> [Effect] {
        guard askingHint else { return [] }
        askingHint = false
        guard stage == .live, let text, !text.isEmpty else { return [] }
        hints += 1
        message = Message(text: text, tone: .hint, showAt: now)
        return [.announce(text)]
    }

    /// 点「继续」。
    public mutating func proceed() -> [Effect] {
        guard canContinue else { return [] }
        stage = .landing
        return [.feel(.tap), .land]
    }

    public mutating func landed() -> [Effect] {
        guard stage == .landing, let verdict else { return [] }
        stage = .closed
        return [.finished(QZFinished(questionID: session.question.id, verdict: verdict, answer: answer, firstTry: session.firstTry && !isLost, hints: hints, path: path))]
    }

    /// 离开：题没做完也能走，摆好的、交了一半的都不动，只把边缘返回还回去。
    public mutating func left() -> [Effect] { release() }

    private mutating func release() -> [Effect] {
        guard isDragging else { return [] }
        isDragging = false
        return [.lockBack(false)]
    }
}

public extension QZPayload {
    /// 逐项判的题：这一份加上已经认下的，画成品用。
    func added(to confirmed: QZPayload?) -> QZPayload {
        switch (self, confirmed) {
        case let (.pairs(new), .pairs(old)?): return .pairs(old + new)
        case let (.round(bin, _, inside), old):
            var map = Dictionary(uniqueKeysWithValues: inside.map { ($0, bin) })
            if case let .placement(done)? = old { map.merge(done) { n, _ in n } }
            return .placement(map)
        default: return self
        }
    }
}
