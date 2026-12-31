import Foundation

/// 一道题从打开到做完的状态。七种题共用，外壳持有，题的画面只读 `phase`。
/// 只有组长改。纯值类型：时间由外面传进来，好测。
public struct QZSession: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        /// 进场，还不能动手。
        case entering
        case playing
        /// 交上去了，等回执。
        case sending
        /// 没送到。答案还在，等玩家点一下重交；不自动重发。
        case unsent
        case wrong(QZVerdict)
        case right(QZVerdict)
        /// 剧情选择走到头。
        case ended(QZVerdict)
        public var canTouch: Bool { switch self { case .playing, .wrong: true; default: false } }
        public var isOver: Bool { switch self { case .right, .ended: true; default: false } }
    }
    /// 一次提交。重交用同一个 id，服务器据此认得是同一次。
    public struct Request: Equatable, Sendable {
        public let id: String, questionID: String, payload: QZPayload
        /// 逐项判的第几次，重交不变；nil 就走现有接口。
        public var seq: Int?
        public init(id: String, questionID: String, payload: QZPayload, seq: Int? = nil) { self.id = id; self.questionID = questionID; self.payload = payload; self.seq = seq }
    }

    public private(set) var question: QZQuestion
    public private(set) var phase: Phase
    public private(set) var pending: Request?
    /// 这一次打开以后答错过几次；`missedBefore` 是以前就错过。
    public private(set) var misses = 0
    public private(set) var missedBefore: Bool
    public private(set) var readyAt: Double = 0
    /// 服务器判到第几次。重进时从 `run.judge` 接上。
    public private(set) var seq = 0
    /// 逐项全对以后，还要照现有接口把整份交上去，这一站才算完。没交成就一直留着，「继续」不能亮。
    public private(set) var final: Request?
    public var canContinue: Bool { phase.isOver && final == nil }

    public init(question: QZQuestion, missedBefore: Bool = false, passed: QZVerdict? = nil) {
        self.question = question; self.missedBefore = missedBefore
        phase = passed.map { $0.outcome == .ended ? .ended($0) : .right($0) } ?? .entering
    }

    /// 重进、换手机：照服务器已经判到的样子接着做。全对了但整份还没交的，`final` 会带着要补交的那份。
    public mutating func restore(_ judge: QZJudge, id: String = UUID().uuidString) {
        guard phase == .entering, judge.kind == question.body.kind else { return }
        // 「重新来过」以后还没判过：判对的都拿掉了，次数和错过没有照样接着
        seq = judge.seq
        if judge.slips(for: question.body) > 0 { missedBefore = true }
        guard let v = judge.verdict(for: question.body) else { return }
        question.confirmed = v.confirmed; question.rounds = v.rounds ?? 0
        keep(v)
        if v.outcome == .wrong { missedBefore = true }
        if v.outcome == .right { finish(v, id: id) }
    }

    public var firstTry: Bool { misses == 0 && !missedBefore }

    public mutating func entered() { if phase == .entering { phase = .playing } }

    /// 答错以后玩家一动手，就回到可以再答。
    public mutating func touched() { if case .wrong = phase { phase = .playing } }

    /// 返回 nil 就是现在不能交：等回执、没送到、已经过了、冷却没完、题型不符。
    public mutating func submit(_ payload: QZPayload, now: Double, id: String = UUID().uuidString) -> Request? {
        guard phase.canTouch, now >= readyAt, Self.fits(payload, question), !overlaps(payload) else { return nil }
        let request = Request(id: id, questionID: question.id, payload: payload, seq: question.checkSteps && question.body.kind.isStepwise ? seq : nil)
        pending = request; phase = .sending
        return request
    }

    /// 重交上一次没送到的：同一个 id，同一份答案。
    public mutating func resend() -> Request? {
        guard phase == .unsent, let pending else { return nil }
        phase = .sending
        return pending
    }

    /// 没连上，或者不知道服务器收没收到。答案留着。
    public mutating func offline(_ id: String) { if phase == .sending, pending?.id == id { phase = .unsent } }

    /// 服务器明确没收（不是答错）：退回可以再改，不算错。
    public mutating func refused(_ id: String, retryAt: Double = 0) {
        guard pending?.id == id, phase == .sending || phase == .unsent else { return }
        pending = nil; phase = .playing; readyAt = max(readyAt, retryAt)
    }

    /// 限时到了：摆到一半的、没送到的都不算，收题。交出去还在等回执的先等回执。
    @discardableResult public mutating func expire(_ verdict: QZVerdict) -> Bool {
        guard !phase.isOver, phase != .sending else { return false }
        pending = nil; misses += 1; phase = .ended(verdict)
        return true
    }

    /// 收到回执。不是这一次的、来晚了的、重复的都不理，返回 false。
    @discardableResult public mutating func receive(_ verdict: QZVerdict, for id: String, now: Double) -> Bool {
        guard let request = pending, request.id == id, phase == .sending || phase == .unsent else { return false }
        let sent = request.payload
        pending = nil
        if let n = verdict.seq { seq = n }
        if let all = verdict.confirmed { question.confirmed = all }
        if case .round = sent, verdict.outcome != .wrong { question.rounds = max(question.rounds + 1, verdict.rounds ?? 0) } else if let n = verdict.rounds { question.rounds = max(question.rounds, n) }
        keep(verdict)
        switch verdict.outcome {
        case .right:
            if verdict.confirmed == nil { confirm(sent) }
            if request.seq == nil { phase = .right(verdict) } else { finish(verdict, id: id + "-all") }
        case .step: if verdict.confirmed == nil { confirm(sent) }; phase = .playing
        case .ended:
            // 没做对就结束（次数用完、过时）也是错过一次；剧情选择没有对错
            if question.body.kind != .story { misses += 1 }
            phase = .ended(verdict)
        case .wrong:
            misses += 1; readyAt = now + max(0, verdict.cooldown); phase = .wrong(verdict)
        case let .next(step):
            // 只有剧情选择有下一段。别的题收到了，题面不动，放开让玩家再交
            guard question.body.kind == .story else { phase = .playing; break }
            question.body = .story(step); phase = step.terminal ? .ended(verdict) : .playing
        }
        return true
    }

    /// 整份交成了（或者服务器说这一站早就过了）。逐项判不带回应，回应在这一份的回执里；普通主题的大词也在。
    public mutating func finalAccepted(_ id: String, reply: String = "", word: String? = nil) {
        guard final?.id == id else { return }
        final = nil
        guard case var .right(v) = phase else { return }
        if !reply.isEmpty { v.reply = reply }
        if let word { v.word = word }
        keep(v); phase = .right(v)
    }

    /// 逐项全对了，整份交上去却判错（理论上不会）：照答错算，回到可以再答，认下的都不算。次数用完就是结束。
    public mutating func finalRejected(_ id: String, _ verdict: QZVerdict, now: Double) {
        guard final?.id == id, verdict.outcome == .wrong || verdict.outcome == .ended else { return }
        final = nil; question.confirmed = nil; question.rounds = 0
        misses += 1; readyAt = now + max(0, verdict.cooldown)
        phase = verdict.outcome == .ended ? .ended(verdict) : .wrong(verdict)
    }

    /// 排序：露的字和大词记在题面上，重进、画成品都用得到。
    private mutating func keep(_ verdict: QZVerdict) {
        guard case let .order(items, _) = question.body else { return }
        if let peek = verdict.peek { question.peek = peek }
        if verdict.outcome == .right, let word = verdict.word, !word.allSatisfy(\.isWhitespace) { question.body = .order(items, word: word) }
    }

    private mutating func finish(_ verdict: QZVerdict, id: String) {
        phase = .right(verdict)
        final = question.confirmed.map { Request(id: id, questionID: question.id, payload: $0) }
    }

    /// 已经认下的不能再交一遍。
    private func overlaps(_ payload: QZPayload) -> Bool {
        switch (payload, question.confirmed) {
        case let (.pairs(new), .pairs(old)?): new.contains { p in old.contains { $0.left == p.left || $0.right == p.right } }
        case let (.placement(new), .placement(old)?): new.keys.contains { old[$0] != nil }
        case let (.round(_, rows, _), .placement(old)?): rows.contains { old[$0] != nil }
        default: false
        }
    }

    private mutating func confirm(_ payload: QZPayload) {
        switch (payload, question.confirmed) {
        case let (.pairs(new), .pairs(old)?): question.confirmed = .pairs(old + new)
        case let (.placement(new), .placement(old)?): question.confirmed = .placement(old.merging(new) { _, n in n })
        case let (.round(bin, _, inside), old):
            question.confirmed = QZPayload.round(bin: bin, rows: [], inside: inside).added(to: old)
        case (.pairs, _), (.placement, _), (.order, _), (.slots, _): question.confirmed = payload
        default: break
        }
    }

    /// 连同是不是多选一起看：多选只收几项，单选只收一项。
    static func fits(_ payload: QZPayload, _ question: QZQuestion) -> Bool {
        if question.body.kind == .choice || question.body.kind == .image {
            if case .picks = payload { return question.isMulti && fits(payload, question.body) }
            return !question.isMulti && fits(payload, question.body)
        }
        return fits(payload, question.body)
    }
    static func fits(_ payload: QZPayload, _ body: QZBody) -> Bool {
        switch (payload, body) {
        case let (.pick(i, id), .choice(items)), let (.pick(i, id), .image(items)):
            return items.indices.contains(i) && items[i].id == id
        case let (.picks(ids), .choice(items)), let (.picks(ids), .image(items)):
            return !ids.isEmpty && Set(ids).count == ids.count && Set(ids).isSubset(of: Set(items.map(\.id)))
        case let (.slots(map), .spell(slots, _)):
            let open = Set(slots.filter(\.isFillable).map(\.index))
            return !map.isEmpty && map.allSatisfy { open.contains($0.key) && !$0.value.isEmpty }
        case let (.order(ids), .order(items, _)):
            return ids.count == items.count && Set(ids) == Set(items.map(\.id))
        case let (.round(bin, rows, inside), .sorting(bins, items)):
            let all = Set(items.map(\.id)), r = Set(rows)
            // 前面几类已经把句子分完了：剩下这一轮是空的，也要交，服务器才往下走
            return bins.contains { $0.id == bin } && r.count == rows.count && r.isSubset(of: all)
                && Set(inside).count == inside.count && Set(inside).isSubset(of: r)
        case let (.pairs(list), .match(left, right)):
            let l = Set(left.map(\.id)), r = Set(right.map(\.id))
            return !list.isEmpty && Set(list.map(\.left)).count == list.count && Set(list.map(\.right)).count == list.count
                && list.allSatisfy { l.contains($0.left) && r.contains($0.right) }
        case let (.placement(map), .sorting(bins, items)):
            let b = Set(bins.map(\.id))
            return !map.isEmpty && Set(map.keys).isSubset(of: Set(items.map(\.id))) && map.values.allSatisfy(b.contains)
        case let (.branch(i, id), .story(step)):
            return step.options.indices.contains(i) && step.options[i].id == id
        default: return false
        }
    }
}
