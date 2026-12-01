import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// MP wave2 (pages/topic/index/index.js `toggleAllComments`): 查看全部 N 条评价 reads
/// `POST /api/comment/list {owner_type: 1, owner_id, pageNum: 1, pageSize: 50}` and shows the same enriched rows
/// as the detail preview. Read-only; no write or author route.
public struct TopicReviewListClient {
    public static let path = "api/comment/list"
    public static let pageSize = 50
    public enum Outcome: Equatable {
        case loaded([TopicReview])
        /// 全部评价暂未加载: the reply was not a review list.
        case unavailable
        /// 网络异常，稍后再试
        case network
    }
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
    }
    public static func fields(topicID: Int) -> [String: String] {
        ["owner_type": "1", "owner_id": String(topicID), "pageNum": "1", "pageSize": String(pageSize)]
    }
    public func all(topicID: Int, token: String?) async -> Outcome {
        guard topicID > 0 else { return .unavailable }
        let credential = token.flatMap { AuthRequestBuilder.isValidToken($0) ? $0 : nil }
        guard let request = try? AuthRequestBuilder.makeFormRequest(url: configuration.baseURL.appendingPathComponent(Self.path),
                                                                    fields: Self.fields(topicID: topicID), token: credential) else { return .unavailable }
        let data: Data, status: Int
        do { (data, status) = try await transport.send(request) } catch { return .network }
        guard (200..<300).contains(status) else { return .unavailable }
        return Self.decode(data)
    }
    public static func decode(_ data: Data) -> Outcome {
        struct Envelope: Decodable {
            let code: Int
            let rows: [TopicReview]?
            enum Keys: String, CodingKey { case code, data }
            enum Table: String, CodingKey { case rows }
            init(from decoder: Decoder) throws {
                let c = try decoder.container(keyedBy: Keys.self)
                code = try c.decode(Int.self, forKey: .code)
                if let list = try? c.decode([TopicReview].self, forKey: .data) { rows = list; return }
                let table = try? c.nestedContainer(keyedBy: Table.self, forKey: .data)
                rows = try table?.decode([TopicReview].self, forKey: .rows)
            }
        }
        guard let envelope = try? JSONDecoder().decode(Envelope.self, from: data), envelope.code == 200, let rows = envelope.rows else { return .unavailable }
        return .loaded(rows)
    }
}
