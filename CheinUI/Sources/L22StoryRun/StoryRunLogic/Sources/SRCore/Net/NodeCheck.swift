import Foundation

// 没有掷骰的局（老主题、普通主题、组队局、急停的局）也能逐项判：同一个 `check`，用 `nodeId` 认题。合同第 9 节。

/// `judges[nodeId]`。站号没有意义，`judge.stop` 是 0。
public struct NodeJudge: Decodable, Equatable, Sendable {
    public var judge: RunJudge
    /// 题目还剩几次，不限是 nil。
    public var left: Int?
    /// 排对了才有的大词。
    public var word: String?

    private enum Key: String, CodingKey { case kind, seq, result, bad, done, peek, left, text }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: Key.self)
        judge = RunJudge(stop: 0, kind: try c.decode(QuestionKind.self, forKey: .kind), seq: try c.decode(Int.self, forKey: .seq), result: try c.decode(RunJudge.Result.self, forKey: .result),
                         bad: try c.decodeIfPresent([JSONValue].self, forKey: .bad) ?? [], done: try c.decodeIfPresent(JSONValue.self, forKey: .done) ?? .null)
        judge.peek = try c.decodeIfPresent(JSONValue.self, forKey: .peek)
        judge.text = try c.decodeIfPresent(String.self, forKey: .text)
        left = try c.decodeIfPresent(Int.self, forKey: .left)
    }
}

public enum NodeReply: Equatable, Sendable {
    case judged(NodeJudge)
    /// 还没判过。
    case fresh
    /// 老后端没有这个接口、这种题不能逐项判：退回整份交。
    case whole
    case wait(seconds: Double)
    /// 次数用完、过时、已经结束。
    case over(String)
    case refused(code: String, message: String)
    case offline
}

public protocol NodeCheckService: Sendable {
    /// 进来先看判到哪了。
    func judged(node: String) async -> NodeReply
    /// 同一个 `seq` 重发不多算。
    func check(node: String, seq: Int, payload: JSONValue) async -> NodeReply
}

public extension NodeCheckService {
    /// 判对的全拿掉，从头做；`seq` 接着数。
    func again(node: String, seq: Int) async -> NodeReply { await check(node: node, seq: seq, payload: .object(["again": .bool(true)])) }
}

extension NodeReply {
    static func read(_ body: Data, node: String) -> NodeReply {
        struct Word: Decodable { var nodeId: String?, text: String }
        struct Node: Decodable { var judges: [String: NodeJudge]?, words: [Word]? }
        struct Wait: Decodable { struct Box: Decodable { var wait: Double? }; var data: Box? }
        struct Reply: Decodable { var data: Node }
        /// `status` 是老后端没有这个地址时框架自己回的那种。
        struct Head: Decodable { var code: Int?, status: Int?, msg: String?, errorCode: String? }
        let decoder = JSONDecoder()
        guard let head = try? decoder.decode(Head.self, from: body) else { return .offline }
        let message = head.msg ?? ""
        guard head.code == 200 else {
            switch head.errorCode {
            case "DR_OFF", "DR_BAD_REQUEST": return .whole
            case "DR_WAIT": return .wait(seconds: (try? decoder.decode(Wait.self, from: body))?.data?.wait ?? 0)
            case "DR_ENDED": return .over(message)
            case let code?: return .refused(code: code, message: message)
            case nil: return (head.code ?? head.status) == 404 ? .whole : .refused(code: head.code == 401 ? "DR_LOGIN" : "HTTP_\(head.code ?? head.status ?? 0)", message: message)
            }
        }
        guard let data = (try? decoder.decode(Reply.self, from: body))?.data else { return .offline }
        guard var one = data.judges?[node] else { return .fresh }
        one.word = data.words?.first { $0.nodeId == node }?.text
        return .judged(one)
    }
}
