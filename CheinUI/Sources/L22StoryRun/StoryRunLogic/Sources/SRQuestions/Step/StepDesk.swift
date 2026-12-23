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
    /// 现有接口交整份。同一个 `id` 再来一次就是重发，拿它当幂等编号。
    func whole(nodeId: String, id: String, _ write: QZKit.Write) async -> QZStepReply
    /// `QZStepCall.state` 是写好的路径和表单。
    func state(nodeId: String) async -> QZStepReply
}

/// 一道题从打开到做完，把 `QZStepRun` 和网络接起来。故事页一题一个，`submit` 直接接外壳的 `send`。
public actor QZStepDesk {
    public private(set) var run: QZStepRun
    private let wire: any QZStepWire
    private let clock: @Sendable () -> Double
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

    /// 同一份还在路上时又来一次，等的是同一个结果，不多发。
    public func submit(_ request: QZSession.Request) async -> QZSubmitResult {
        if let old = going[request.id] { return await old.value }
        let task = Task { await self.walk(request) }
        going[request.id] = task
        let result = await task.value
        going[request.id] = nil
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
            case let .whole(write): reply = await wire.whole(nodeId: run.nodeId, id: request.id, write)
            }
            guard let next = run.take(reply, for: request.id, now: clock()) else { return .offline }
            step = next
        }
    }
}
