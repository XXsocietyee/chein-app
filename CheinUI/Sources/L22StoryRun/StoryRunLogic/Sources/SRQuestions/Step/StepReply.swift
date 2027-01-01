import Foundation
import SRCore

/// 服务器回了什么，已经分好类。三个接口（开题、逐项判、整份交）和 `GET state` 都用它。
public enum QZStepReply: Equatable, Sendable {
    /// 收下了，里面是 `data` 原样。
    case data(JSONValue)
    /// 明确没收：合同里的 errorCode；`wait` 是 `data.wait`，还要等几秒。
    case refused(code: String, wait: Double? = nil)
    /// 限流。
    case limited(wait: Double? = nil)
    /// 没有这个接口（老后端，HTTP 404）。
    case missing
    /// 没连上、超时、看不懂：不知道收没收到。
    case offline
    /// 交整份那一次主机已经自己读好了。
    case settled(QZSubmitResult)

    /// 回应的原文 → 分类。`DR_NOT_YOURS` 也可能用 404 回，所以先看 errorCode。
    public static func read(status: Int, body: Data) -> QZStepReply {
        let root = (try? JSONDecoder().decode(JSONValue.self, from: body)) ?? .null
        let number = root["code"].whole, wait = root["data"]["wait"].seconds
        if status == 429 || number == 429 { return .limited(wait: wait) }
        if let name = root["errorCode"].text, !name.isEmpty { return .refused(code: name, wait: wait) }
        if status == 404 || number == 404 { return .missing }
        if status >= 500 { return .offline }
        guard let code = number else { return .offline }
        return code == 200 && status < 400 ? .data(root["data"]) : .refused(code: "HTTP_\(code == 200 ? status : code)", wait: wait)
    }
}

/// 逐项判要发的请求。`topicId`、`activityId`、登录头由主机补上；不传 `stop`。
public struct QZStepCall: Equatable, Sendable {
    public var method: String, path: String, form: [String: String]

    public static func check(nodeId: String, seq: Int, payload: JSONValue) -> QZStepCall {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let text = (try? encoder.encode(payload)).map { String(decoding: $0, as: UTF8.self) } ?? "{}"
        return QZStepCall(method: "POST", path: "/api/play/check/run/check", form: ["nodeId": nodeId, "seq": "\(seq)", "payload": text])
    }
    public static func state(nodeId: String) -> QZStepCall {
        QZStepCall(method: "GET", path: "/api/play/check/run/state", form: ["nodeId": nodeId])
    }
}

extension QZJudge {
    /// `judges[nodeId]` 那一份。没有、认不出题型都回 nil；多出来的字段写坏了不影响别的。
    init?(json v: JSONValue) {
        guard let kind = QZKind(rawValue: v["kind"].text ?? ""), let seq = v["seq"].whole else { return nil }
        var text: String?
        if case let .string(s) = v["text"] { text = s }
        self.init(stop: v["stop"].whole, kind: kind, seq: seq, result: v["result"].text ?? "", bad: v["bad"].list, done: v["done"],
                  peek: v["peek"].isFilled ? v["peek"] : nil, left: v["left"].whole, text: text)
    }
}

private extension JSONValue {
    var seconds: Double? { if case let .number(n) = self, n.isFinite { max(0, n) } else { nil } }
}
