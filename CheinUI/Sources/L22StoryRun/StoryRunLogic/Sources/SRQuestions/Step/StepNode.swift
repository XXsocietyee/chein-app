import Foundation
import SRCore

/// 没有掷骰的局：`SRCore` 的 `NodeCheckService` 接到 `QZStepDesk`。开题和交整份走主机现有的接口。
public struct QZStepNode: QZStepWire {
    public typealias Submit = @Sendable (QZSession.Request) async -> QZSubmitResult
    private let service: any NodeCheckService, begin: @Sendable () async -> Bool, submit: Submit

    /// - begin: 现有接口把这道题开起来；没开成回 false。
    public init(_ service: any NodeCheckService, begin: @escaping @Sendable () async -> Bool, submit: @escaping Submit) {
        self.service = service; self.begin = begin; self.submit = submit
    }

    public func start(nodeId: String) async -> QZStepReply { await begin() ? .data(.object([:])) : .offline }
    public func check(nodeId: String, seq: Int, payload: JSONValue) async -> QZStepReply {
        QZStepReply(await service.check(node: nodeId, seq: seq, payload: payload), node: nodeId)
    }
    public func state(nodeId: String) async -> QZStepReply { QZStepReply(await service.judged(node: nodeId), node: nodeId) }
    public func whole(nodeId: String, request: QZSession.Request, _ write: QZKit.Write) async -> QZStepReply { .settled(await submit(request)) }
}

extension QZStepReply {
    init(_ reply: NodeReply, node: String) {
        switch reply {
        case let .judged(now):
            let j = now.judge
            var one: [String: JSONValue] = ["kind": .string(j.kind.rawValue), "seq": .number(Double(j.seq)), "result": .string(j.result.rawValue), "bad": .array(j.bad), "done": j.done]
            one["peek"] = j.peek
            one["left"] = now.left.map { .number(Double($0)) }
            var data: [String: JSONValue] = ["judges": .object([node: .object(one)])]
            if let word = now.word { data["words"] = .array([.object(["nodeId": .string(node), "text": .string(word)])]) }
            self = .data(.object(data))
        case .fresh: self = .data(.object([:]))
        case .whole: self = .missing
        case let .wait(seconds): self = .refused(code: "DR_WAIT", wait: seconds)
        case .over: self = .refused(code: "DR_ENDED")
        case .refused("HTTP_429", _): self = .limited()
        case let .refused(code, _): self = .refused(code: code)
        case .offline: self = .offline
        }
    }
}
