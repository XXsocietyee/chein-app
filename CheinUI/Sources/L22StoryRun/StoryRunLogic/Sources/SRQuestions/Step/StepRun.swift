import Foundation
import SRCore

/// 普通主题（没有掷骰的局、组队局、急停的局）的一道题：把画面的一次提交变成该调的接口，再把回应变回画面认得的样子。
/// 纯值，不发网络。合同：`contract/dice-run/README.md` 第 9 节。
///
/// 连线、分类、排序、选字先一步一判（`check`），全对以后画面会再要一次整份（`request.seq` 是 nil），两次都成了 `isDone` 才是 true。
/// 选择、选图、剧情选择直接交整份。
public struct QZStepRun: Equatable, Sendable {
    /// 下一步该做什么。
    public enum Step: Equatable, Sendable {
        /// 照现有接口 `/api/play/advanced/start` 把题开起来。
        case start
        case check(nodeId: String, seq: Int, payload: JSONValue)
        /// 照现有接口交整份。
        case whole(QZKit.Write, QZPayload)
        /// 这一次走完了，把它交给画面。
        case done(QZSubmitResult)
    }

    /// 限流没说等几秒时等多久：合同是每 10 秒 60 次。
    static let limitWait = 10.0

    public private(set) var kit: QZKit
    public let nodeId: String
    public private(set) var isStarted: Bool
    /// 逐项判还走不走得通。退回「整份交」以后一直是 false。
    public private(set) var isStepwise: Bool
    /// 服务器没有逐项判，而这道题的画面又攒不出整份（连线一次只交一对）：主机换现有的画面做这一站。
    public private(set) var needsOldScreen = false
    /// 服务器最近一次判的。
    public private(set) var judge: QZJudge?
    /// 排序答对以后的大词。
    public private(set) var word: String?
    public private(set) var isDone = false

    private struct Walk: Equatable, Sendable {
        enum Stage: Equatable, Sendable { case idle, starting, checking, whole }
        var request: QZSession.Request
        var stage = Stage.idle
        /// 第几次。重发用同一个，服务器回同一份。
        var seq: Int?
        var hasRestarted = false
        /// 这一次真正交出去的整份。
        var sent: QZPayload?, write: QZKit.Write?
    }
    private var walk: Walk?
    private var accepted: QZVerdict?
    private var isClearing = false

    /// - isStarted: 主机已经用现有接口把这道题开起来了，就不再开。
    public init(kit: QZKit, nodeId: String, isStarted: Bool = false) {
        self.kit = kit; self.nodeId = nodeId; self.isStarted = isStarted
        isStepwise = kit.question.body.kind.isStepwise
        if let passed = kit.passed, passed.outcome == .right { isDone = true; accepted = passed }
    }

    // MARK: 交一次

    /// 画面交上来一份。没送到以后重交的是同一个 `request`，`seq` 也不变，所以不会判两次。
    public mutating func ask(_ request: QZSession.Request) -> Step {
        proceed(Walk(request: request, seq: request.seq))
    }

    /// 回应来了。不是正在等的那一次（来晚了、别的题的）回 nil，不理它。
    public mutating func take(_ reply: QZStepReply, for id: String, now: Double) -> Step? {
        guard var w = walk, w.request.id == id else { return nil }
        switch reply {
        case .offline: return finish(.offline)
        case let .settled(result): return settled(result, w)
        case let .limited(wait): return finish(.refused(retryAt: now + (wait ?? Self.limitWait)))
        case .missing:
            return w.stage == .checking ? fallBack(w) : finish(.refused(retryAt: 0))
        case let .refused(code, wait):
            switch code {
            case "DR_WAIT": return finish(.refused(retryAt: now + (wait ?? 0)))
            case "DR_ENDED": return finish(.verdict(QZVerdict(.ended, reply: QZKit.said(judge?.text))))
            case "DR_ORDER" where w.stage != .starting && !w.hasRestarted:
                w.hasRestarted = true; isStarted = false
                return proceed(w)
            case "DR_OFF" where w.stage == .checking, "DR_BAD_REQUEST" where w.stage == .checking: return fallBack(w)
            default: return finish(.refused(retryAt: 0))
            }
        case let .data(data):
            switch w.stage {
            case .idle: return nil
            case .starting: isStarted = true; return proceed(w)
            case .checking: return checked(data, w)
            case .whole: return handedIn(data, w)
            }
        }
    }

    private mutating func proceed(_ old: Walk) -> Step {
        var w = old
        if isDone, let accepted { return finish(.verdict(accepted)) }
        guard isStarted else { w.stage = .starting; walk = w; return .start }
        let body = kit.question.body, isFinal = body.kind.isStepwise && w.request.seq == nil
        if isStepwise, let seq = w.seq, let payload = w.request.payload.check(for: body) {
            w.stage = .checking; walk = w
            return .check(nodeId: nodeId, seq: seq, payload: payload)
        }
        let all = isFinal ? solved ?? w.request.payload : filled(w.request.payload)
        guard let write = kit.whole(all) else {
            if !isStepwise, body.kind.isStepwise { needsOldScreen = true }
            return finish(.refused(retryAt: 0))
        }
        w.stage = .whole; w.sent = all; w.write = write; walk = w
        return .whole(write, all)
    }

    /// 只有三种错退回整份交：没有这个接口、`DR_OFF`、`DR_BAD_REQUEST`。
    private mutating func fallBack(_ w: Walk) -> Step { isStepwise = false; return proceed(w) }

    private mutating func finish(_ result: QZSubmitResult) -> Step { walk = nil; return .done(result) }

    private mutating func settled(_ result: QZSubmitResult, _ w: Walk) -> Step {
        if case var .verdict(v) = result, v.outcome == .right {
            if kit.question.body.kind.isStepwise { v.confirmed = v.confirmed ?? w.sent }
            isDone = true; accepted = v
            return finish(.verdict(v))
        }
        return finish(result)
    }

    private mutating func checked(_ data: JSONValue, _ old: Walk) -> Step {
        var w = old
        let body = kit.question.body
        guard adopt(data), let judge else { return finish(.offline) }
        // 别处「重新来过」了：手上这一份还没判，用新的次数再问
        if judge.result.isEmpty, let seq = w.seq, judge.seq > seq { w.seq = judge.seq; return proceed(w) }
        var tried: [String]?
        if case let .order(ids) = w.request.payload { tried = ids }
        guard let verdict = judge.verdict(for: body, word: word, tried: tried) else { return finish(.offline) }
        return finish(.verdict(verdict))
    }

    private mutating func handedIn(_ data: JSONValue, _ w: Walk) -> Step {
        guard let write = w.write else { return finish(.offline) }
        let part = Self.part(data, write.action), isStory = kit.question.body.kind == .story
        if let text = Self.word(data, nodeId) { word = text }
        var verdict = isStory ? QZKit.next(part) : QZKit.verdict(part)
        // 逐字猜词答错不给次数
        if verdict == nil, write.action == "SUBMIT_HANGMAN", part.isFilled { verdict = QZVerdict(.wrong, reply: QZKit.said(part["lastFeedback"].text)) }
        guard var v = verdict else { return finish(.offline) }
        switch v.outcome {
        case let .next(step): kit.question.body = .story(step)
        case .right:
            if kit.question.body.kind.isStepwise { v.confirmed = w.sent }
            if kit.question.body.kind == .order { v.word = word }
            isDone = true; accepted = v
        case .ended: if isStory { isDone = true; accepted = v }
        case .wrong, .step: break
        }
        return finish(.verdict(v))
    }

    // MARK: 杀掉重进

    /// `GET state` 带 `nodeId` 回来的那份（不逐项判的题给 nil）→ 画面怎么摆。读不到也能开：次数从 0 交起，服务器会回它记着的那一份。
    public mutating func open(_ state: QZStepReply?) -> QZStepOpening {
        switch state {
        case let .data(data)?: if adopt(data) { isStarted = true }
        case .missing?, .refused("DR_OFF", _)?, .refused("DR_BAD_REQUEST", _)?: isStepwise = false
        default: break
        }
        var question = kit.question
        let body = question.body
        if !isDone, !isStepwise {
            switch body {
            case .match: needsOldScreen = true
            case let .sorting(bins, _): needsOldScreen = bins.count > 2
            default: break
            }
        }
        if case let .order(items, _) = body, let word, isDone || solved != nil { question.body = .order(items, word: word) }
        var passed = kit.passed
        if passed == nil, let judge, judge.kind == body.kind, judge.left == 0, judge.result != "solved" { passed = QZVerdict(.ended, reply: QZKit.said(judge.text)) }
        return QZStepOpening(question: question, judge: judge, passed: passed, missedBefore: kit.missedBefore || (judge?.slips(for: body) ?? 0) > 0,
                             answer: kit.answer ?? (passed == nil ? nil : judge?.confirmed(for: body)), needsOldScreen: needsOldScreen)
    }

    // MARK: 重新来过

    /// 判对的全拿掉，从头做。还没判过、已经全对了就没有这回事，回 nil。
    public mutating func again() -> Step? {
        guard isStepwise, !isDone, let judge, judge.result != "solved" else { return nil }
        isClearing = true
        return .check(nodeId: nodeId, seq: judge.seq, payload: .object(["again": .bool(true)]))
    }

    public mutating func takeAgain(_ reply: QZStepReply, now: Double) -> QZStepAgain? {
        guard isClearing else { return nil }
        isClearing = false
        switch reply {
        case let .data(data):
            guard adopt(data), let judge else { return .offline }
            // 次数对不上（别处刚交过）：先记下新的，再点一次
            return judge.result.isEmpty ? .cleared(judge) : .refused(retryAt: 0)
        case .offline: return .offline
        case let .limited(wait): return .refused(retryAt: now + (wait ?? Self.limitWait))
        case let .refused("DR_WAIT", wait): return .refused(retryAt: now + (wait ?? 0))
        case .refused("DR_ENDED", _): return .ended
        case .refused, .missing, .settled: return .refused(retryAt: 0)
        }
    }

    // MARK: 读

    /// 有没有这道题的那一份。`enabled` 是 false 也收。
    private mutating func adopt(_ data: JSONValue) -> Bool {
        if let text = Self.word(data, nodeId) { word = text }
        guard let new = QZJudge(json: data["judges"][nodeId]), new.kind == kit.question.body.kind else { return false }
        judge = new
        return true
    }

    /// 逐项全对以后服务器记着的整份。
    private var solved: QZPayload? { judge?.result == "solved" ? judge?.confirmed(for: kit.question.body) : nil }

    /// 退回整份交时，把已经认下的和手上这一份拼起来。分类的最后两类一次分完，没划过去的都归最后一类。
    private func filled(_ payload: QZPayload) -> QZPayload {
        let body = kit.question.body, all = payload.added(to: judge?.confirmed(for: body))
        guard case let .round(bin, rows, inside) = payload, case var .placement(map) = all, case let .sorting(bins, _) = body,
              let last = bins.last, bins.count > 1, bins[bins.count - 2].id == bin else { return all }
        for id in rows where !inside.contains(id) { map[id] = last.id }
        return .placement(map)
    }

    /// 现有接口回的整份里这道题的那一段；主机只给了那一段也认。
    private static func part(_ data: JSONValue, _ action: String) -> JSONValue {
        let names = ["SUBMIT_QA": "qa", "SUBMIT_HANGMAN": "hangman", "SUBMIT_SORT": "sort", "SUBMIT_MATCH": "match", "SUBMIT_CLASSIFY": "classify", "CHOOSE": "branch"]
        guard let name = names[action] else { return data }
        if data["playKit"][name].isFilled { return data["playKit"][name] }
        return data[name].isFilled ? data[name] : data
    }

    private static func word(_ data: JSONValue, _ nodeId: String) -> String? {
        data["words"].list.first { $0["nodeId"].text == nodeId }?["text"].text
    }
}

/// 打开这道题时交给外壳的东西，对着 `QZShell.init` 的参数。
public struct QZStepOpening: Equatable, Sendable {
    public var question: QZQuestion
    /// 判到哪了。全对但整份没交成的，外壳一打开就会接着交。
    public var judge: QZJudge?
    public var passed: QZVerdict?, missedBefore: Bool, answer: QZPayload?
    /// 是 true 就别打开新画面。
    public var needsOldScreen: Bool
}

/// 「重新来过」的结果。`cleared` 以后用里面这一份重新建外壳。
public enum QZStepAgain: Equatable, Sendable {
    case cleared(QZJudge)
    case refused(retryAt: Double)
    case ended
    case offline
}
