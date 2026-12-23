import Foundation
import SRCore

/// 中间层要网络那边给的四件事，由主机（app-base）实现。
///
/// - 都把回应交给 `QZStepReply.read(status:body:)` 分类，不自己判断对错，不自动重发。断网、超时给 `.offline`。
/// - `check`、`state` 带 `nodeId`，不带 `stop`；另外照旧带 `topicId`、`activityId`。回应里 `enabled` 是 false 也要原样交回来，
///   不能因为没有 `run` 就不发或者丢掉。
/// - 哪几种错退回整份交由 `QZStepRun` 定（HTTP 404、`DR_OFF`、`DR_BAD_REQUEST`），网络层只管如实说。
public protocol QZStepWire: Sendable {
    /// 现有接口 `/api/play/advanced/start`。
    func start(nodeId: String) async -> QZStepReply
    /// `QZStepCall.check` 是写好的路径和表单。
    func check(nodeId: String, seq: Int, payload: JSONValue) async -> QZStepReply
    /// 现有接口交整份，`request.payload` 是拼好的整份。同一个 `request.id` 再来一次就是重发，拿它当幂等编号。
    func whole(nodeId: String, request: QZSession.Request, _ write: QZKit.Write) async -> QZStepReply
    /// `QZStepCall.state` 是写好的路径和表单。
    func state(nodeId: String) async -> QZStepReply
}

/// 一道题从打开到做完，把 `QZStepRun` 和网络接起来。故事页一题一个，`submit` 直接接外壳的 `send`。
public actor QZStepDesk {
    public private(set) var run: QZStepRun
    private let wire: any QZStepWire
    private let clock: @Sendable () -> Double
    /// 画面数的次数和服务器差几。中途接过来才不是 0。
    private var shift = 0
    private var going: [String: Task<QZSubmitResult, Never>] = [:]

    public init(kit: QZKit, nodeId: String, isStarted: Bool = false, wire: any QZStepWire,
                clock: @escaping @Sendable () -> Double = { Date().timeIntervalSince1970 }) {
        run = QZStepRun(kit: kit, nodeId: nodeId, isStarted: isStarted)
        self.wire = wire; self.clock = clock
    }

    /// 打开之前叫一次。
    public func open() async -> QZStepOpening {
        guard run.isStepwise, !run.isDone else { return run.open(nil) }
        let reply = await wire.state(nodeId: run.nodeId)
        return run.open(reply)
    }

    /// 画面已经做到第 `seq` 次才接过来（掷骰的局做到一半急停）：先问服务器数到几。没问到回 false，下次再问。
    public func join(at seq: Int) async -> Bool {
        let reply = await wire.state(nodeId: run.nodeId)
        if reply == .offline { return false }
        _ = run.open(reply)
        shift = (run.judge?.seq ?? 0) - seq
        return true
    }

    /// 同一份还在路上时又来一次，等的是同一个结果，不多发。
    public func submit(_ request: QZSession.Request) async -> QZSubmitResult {
        if let old = going[request.id] { return await old.value }
        var mine = request
        mine.seq = request.seq.map { $0 + shift }
        let task = Task { await self.walk(mine) }
        going[request.id] = task
        var result = await task.value
        going[request.id] = nil
        if case var .verdict(v) = result, let n = v.seq { v.seq = n - shift; result = .verdict(v) }
        return result
    }

    /// 重新来过。没有可清的回 nil。
    public func again() async -> QZStepAgain? {
        guard case let .check(nodeId, seq, payload)? = run.again() else { return nil }
        let reply = await wire.check(nodeId: nodeId, seq: seq, payload: payload)
        return run.takeAgain(reply, now: clock())
    }

    private func walk(_ request: QZSession.Request) async -> QZSubmitResult {
        var step = run.ask(request)
        while true {
            let reply: QZStepReply
            switch step {
            case let .done(result): return result
            case .start: reply = await wire.start(nodeId: run.nodeId)
            case let .check(nodeId, seq, payload): reply = await wire.check(nodeId: nodeId, seq: seq, payload: payload)
            case let .whole(write, all):
                var whole = request
                whole.payload = all; whole.seq = nil
                reply = await wire.whole(nodeId: run.nodeId, request: whole, write)
            }
            guard let next = run.take(reply, for: request.id, now: clock()) else { return .offline }
            step = next
        }
    }
}
