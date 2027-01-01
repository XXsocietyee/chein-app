import Foundation

/// 一次请求：方法、路径、表单。怎么发出去由 App 现有的网络层定（登录头、域名都在那边）。
public struct RunRequest: Equatable, Sendable {
    public enum Method: String, Sendable { case get = "GET", post = "POST" }
    public var method: Method
    public var path: String
    public var form: [String: String]
}

public protocol RunTransport: Sendable {
    /// 回应的原文。断网、超时抛任何错误都行，会当成 `.offline`。HTTP 状态不是 200 也把原文交回来。
    func call(_ request: RunRequest) async throws -> Data
}

/// 这一局是哪个主题的。
public struct RunScope: Equatable, Sendable {
    public var topicId: String, activityId: String?, sessionId: String?
    /// 还没开局时，玩家在「我的资产」里选的那个。
    public var pet: Pet
    public init(topicId: String, activityId: String? = nil, sessionId: String? = nil, pet: Pet = .peng) {
        self.topicId = topicId; self.activityId = activityId; self.sessionId = sessionId; self.pet = pet
    }
}

extension RunRequest {
    private static let root = "/api/play/check/run/"

    public static func state(_ scope: RunScope) -> RunRequest { make(.get, "state", ["pet": scope.pet.rawValue], scope) }

    public static func send(_ act: RunAct, _ scope: RunScope) -> RunRequest {
        switch act {
        case .start(let pet): make(.post, "start", ["pet": pet.rawValue], scope)
        case .points(let s): make(.post, "points", ["hp": "\(s.hp)", "sta": "\(s.sta)", "luck": "\(s.luck)"], scope)
        case .roll(let at): make(.post, "roll", ["at": at.rawValue], scope)
        case .reroll(let at, let seq):
            make(.post, "reroll", ["at": at.rawValue, "seq": seq.map(String.init)].compactMapValues { $0 }, scope)
        case .nudge(let at, let seq, let rerolls):
            make(.post, "nudge", ["at": at.rawValue, "seq": String(seq), "rerolls": rerolls.map(String.init)].compactMapValues { $0 }, scope)
        case .accept(let at, let rerolls):
            make(.post, "accept", ["at": at.rawValue, "rerolls": rerolls.map(String.init)].compactMapValues { $0 }, scope)
        case .heal(let what, let seq, let ball):
            make(.post, "heal", ["what": what, "seq": String(seq), "ball": ball.map(String.init)].compactMapValues { $0 }, scope)
        case .takePart(let stop, _): make(.post, "take", ["stop": String(stop)], scope)
        case .deed(let stop): make(.post, "deed", ["stop": "\(stop)"], scope)
        case .side(let seq, let payload): make(.post, "side", ["seq": "\(seq)", "payload": payload.encodedPayload], scope)
        case .check(let stop, let seq, let payload): make(.post, "check", ["stop": "\(stop)", "seq": "\(seq)", "payload": payload.encodedPayload], scope)
        case .hint(let stop, let seq): make(.post, "hint", ["stop": "\(stop)", "seq": "\(seq)"], scope)
        case .item(let stop, let what, let asked, let from):
            make(.post, "item", ["stop": "\(stop)", "do": what.rawValue]
                .merging((asked ? "ask" : from).map { ["from": $0] } ?? [:]) { $1 }, scope)
        case .ask(let stop, let i): make(.post, "ask", ["stop": "\(stop)", "i": "\(i)"], scope)
        }
    }

    /// 没有掷骰的局：用 `nodeId` 认题，不传站号。
    public static func state(node: String, _ scope: RunScope) -> RunRequest { make(.get, "state", ["nodeId": node], scope) }
    public static func check(node: String, seq: Int, payload: JSONValue, _ scope: RunScope) -> RunRequest {
        make(.post, "check", ["nodeId": node, "seq": "\(seq)", "payload": payload.encodedPayload], scope)
    }

    private static func make(_ method: Method, _ name: String, _ extra: [String: String], _ scope: RunScope) -> RunRequest {
        var form = extra
        form["topicId"] = scope.topicId; form["activityId"] = scope.activityId; form["sessionId"] = scope.sessionId
        return RunRequest(method: method, path: root + name, form: form)
    }
}

extension JSONValue {
    var encodedPayload: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)).map { String(decoding: $0, as: UTF8.self) } ?? "null"
    }
}

/// 服务器的壳：code、msg、errorCode、data。
struct RunReply: Decodable {
    var code: Int, msg: String?, errorCode: String?, data: RunSnapshot?

    static func read(_ body: Data) throws -> RunSnapshot {
        struct Head: Decodable { var code: Int, msg: String?, errorCode: String? }
        let decoder = JSONDecoder()
        guard let head = try? decoder.decode(Head.self, from: body) else { throw RunFailure.unreadable }
        guard head.code == 200 else {
            throw RunFailure.refused(code: head.errorCode ?? (head.code == 401 ? "DR_LOGIN" : "HTTP_\(head.code)"), message: head.msg ?? "")
        }
        guard let snapshot = (try? decoder.decode(RunReply.self, from: body))?.data else { throw RunFailure.unreadable }
        return snapshot
    }
}

public actor RemoteRunService: RunService {
    private var scope: RunScope
    private let transport: any RunTransport
    public init(scope: RunScope, transport: any RunTransport) { self.scope = scope; self.transport = transport }

    public func state() async throws -> RunSnapshot { try await call(.state(scope)) }
    public func send(_ act: RunAct) async throws -> RunSnapshot { try await call(.send(act, scope)) }

    private func call(_ request: RunRequest) async throws -> RunSnapshot {
        let body: Data
        do { body = try await transport.call(request) } catch { throw RunFailure.offline }
        let snapshot = try RunReply.read(body)
        if let id = snapshot.run?.sessionId { scope.sessionId = id }
        return snapshot
    }
}

extension RemoteRunService: NodeCheckService {
    public func judged(node: String) async -> NodeReply { await ask(.state(node: node, scope), node) }
    public func check(node: String, seq: Int, payload: JSONValue) async -> NodeReply { await ask(.check(node: node, seq: seq, payload: payload, scope), node) }

    private func ask(_ request: RunRequest, _ node: String) async -> NodeReply {
        guard let body = try? await transport.call(request) else { return .offline }
        return .read(body, node: node)
    }
}
