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

public struct QZStoryChoice: Equatable, Sendable {
    public var stepID: String, option: QZItem
    public init(stepID: String, option: QZItem) { self.stepID = stepID; self.option = option }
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
    private let scope: String

    /// - passed: 进来之前服务器就说做完了（来晚的回执、换了手机），直接看回应。
    /// - judge: 逐项判的题，服务器已经判到哪了（`run.judge`）。
    /// - saved: 本机存着的那一份，没有就给 nil。
    public init(question: QZQuestion, scope: String, missedBefore: Bool = false, passed: QZVerdict? = nil, answer: QZPayload? = nil,
                judge: QZJudge? = nil, saved: QZSavedRequest? = nil, entrance: Bool = true) {
        self.scope = scope
        session = QZSession(question: question, missedBefore: missedBefore, passed: passed)
        if let judge { session.restore(judge) }
        let question = session.question
        answered = question
        self.answer = answer ?? question.confirmed
        stage = session.phase.isOver ? .reading : entrance ? .entering : .live
        if stage == .live { session.entered() }
        guard !session.phase.isOver, let saved, QZShell.standing(saved, question: question, scope: scope, seq: session.seq) == .waiting, let payload = saved.payload else { return }
        // 借现成的口子摆回「没送到」：同一个编号、同一份答案，不自动重发。
        session.entered()
        if session.submit(payload, now: 0, id: saved.requestID) != nil {
            session.offline(saved.requestID)
            self.answer = payload.added(to: question.confirmed)
            isRestored = true
            if case let .pick(index, _) = payload { lastPick = index }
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
        return QZSession.fits(payload, question.body) ? .waiting : .unknown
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

    /// 做完以后念给玩家看的话。剧情选择走到头、服务器没给回应时，用最后一段的正文，不空着一屏。
    public var closing: String {
        let reply = verdict?.reply ?? ""
        guard QZShellTime.replyLines(reply).isEmpty, session.phase.isOver, case let .story(step) = session.question.body else { return reply }
        return step.text
    }

    public var canContinue: Bool { stage == .reading && session.canContinue }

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
        answered = asked; answer = payload; message = nil; isRestored = false; lastPick = nil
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

    public mutating func receive(_ result: QZSubmitResult, for id: String, now: Double) -> [Effect] {
        if session.final?.id == id { return receiveFinal(result, id) }
        guard session.pending?.id == id else { return [] }
        switch result {
        case .offline:
            guard session.phase == .sending else { return [] }
            session.offline(id)
            return [.announce("没送到。点一下再交一次")]
        case let .refused(retryAt):
            session.refused(id, retryAt: retryAt)
            isRestored = false; lastPick = nil; refusals += 1
            cooldownTotal = max(0, retryAt - now)
            return [.erase(requestID: id), .announce("这次没有交上，可以再交")]
        case let .verdict(verdict): return receive(verdict, for: id, now: now)
        }
    }

    /// 整份的回执。逐项已经全对，这里只有收到和没收到，不会再判错。
    private mutating func receiveFinal(_ result: QZSubmitResult, _ id: String) -> [Effect] {
        guard finalState == .sending else { return [] }
        if case let .verdict(v) = result, v.outcome != .wrong {
            finalState = .none; session.finalAccepted(id, reply: v.reply)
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
            message = verdict.reply.isEmpty ? nil : Message(text: verdict.reply, tone: .wrong, showAt: now + QZShellTime.wrongReplyDelay)
            effects += [.missed(misses: session.misses), .petWrong(misses: session.misses), .announce("不对。" + verdict.reply)]
        case .step:
            answer = session.question.confirmed
            message = verdict.reply.isEmpty ? nil : Message(text: verdict.reply, tone: .right, showAt: now)
            effects.append(.announce("这一步对了。" + verdict.reply))
        case .right, .ended, .next:
            if session.phase.isOver {
                message = nil
                if answered.body.kind != .story { answered = session.question; answer = session.question.confirmed ?? answer }
                effects.append(.announce((verdict.outcome == .right ? "对了。" : "") + closing))
                // 找回来的那一份：题的画面里没有东西可演，直接看回应。选择题自己摆得回去，照样演完。
                effects += sendFinal() + (restored && !QZShell.putsBack(answered.body.kind) ? settle() : [.watchSettle])
            } else {
                message = verdict.reply.isEmpty ? nil : Message(text: verdict.reply, tone: .plain, showAt: now)
            }
        }
        return effects
    }

    private mutating func settle() -> [Effect] {
        guard stage == .live, session.phase.isOver else { return [] }
        stage = .reading; message = nil
        return release() + reveal()
    }

    /// 停到上面以后谁来：宠物；有对错的题一次答对，再来一颗星。
    private func reveal() -> [Effect] {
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
        return [.finished(QZFinished(questionID: session.question.id, verdict: verdict, answer: answer, firstTry: session.firstTry, hints: hints, path: path))]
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
