import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Seven verified reads; no location acquisition, presence, check-in, completion, commerce or writes.
/// POST map/nearby and nearby-runners are reads in the retained Flutter contract.
public struct RoamService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    private let reads = InFlightReadCoalescer<InFlightHTTPBody>()
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration; self.transport = transport
    }
    public func places(area: RoamSearchArea, radiusM: Int = 3000, token: String) async throws -> [RoamPlace] {
        let data = try await get("api/roam/pois", query: areaQuery(area, radiusM), token: token)
        return try decode(RoamArrayEnvelope<RoamPlace>.self, data).rows.filter(\.isSupported)
    }
    public func routeNodes(area: RoamSearchArea, radiusM: Int = 2000, limit: Int = 50, token: String) async throws -> [RoamRouteNode] {
        try validate(radiusM: radiusM)
        guard (1...100).contains(limit) else { throw APIError.invalidRequest }
        let data = try await post("api/map/nearby", fields: ["latitude": String(area.coordinate.latitude),
            "longitude": String(area.coordinate.longitude), "radius": String(radiusM), "limit": String(limit)], token: token)
        return try decode(RoamArrayEnvelope<RoamRouteNode>.self, data).rows.filter { $0.id > 0 }
    }
    public func events(area: RoamSearchArea, radiusM: Int = 3000, token: String) async throws -> RoamEvents {
        let data = try await get("api/roam/hangout/nearby", query: areaQuery(area, radiusM), token: token)
        // Source substitutes {} for null; its items collection is then empty.
        return try decode(RoamEventsEnvelope.self, data).value
    }
    public func players(area: RoamSearchArea, radiusM: Int = 3000, token: String) async throws -> [RoamPlayer] {
        let data = try await post("api/roam/nearby-runners", fields: areaQuery(area, radiusM), token: token)
        return try decode(RoamArrayEnvelope<RoamPlayer>.self, data).rows.filter(\.isDisplayable)
    }
    public func exploreDay(area: RoamSearchArea, token: String) async throws -> RoamExploreDay? {
        let data = try await get("api/roam/nearby-exploreday", query: ["lat": String(area.coordinate.latitude), "lng": String(area.coordinate.longitude)], token: token)
        let value = try decode(RoamOptionalEnvelope<RoamExploreDay>.self, data).data
        return value?.isDisplayable == true ? value : nil
    }
    public func nodeDetail(id: Int, token: String) async throws -> RoamNodeDetail {
        guard id > 0 else { throw APIError.invalidRequest }
        let data = try await get("api/city/nodes/\(id)", token: token, nodeDetail: true)
        let result = try decode(RoamValueEnvelope<RoamNodeDetail>.self, data).data
        guard result.id == id else { throw APIError.malformedResponse }
        return result
    }
    public func merchantDetail(id: Int, token: String? = nil) async throws -> RoamMerchantDetail {
        guard id > 0 else { throw APIError.invalidRequest }
        let body = try JSONSerialization.data(withJSONObject: ["id": id])
        let key = InFlightReadKey.bytes(method: "POST", path: "api/merchant/public-detail", body: body, token: token)
        try Task.checkCancellation()
        let response = try await reads.join(key) {
            var request = try self.request("api/merchant/public-detail", token: token)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
            let (data, status) = try await self.transport.send(request)
            return InFlightHTTPBody(data: data, status: status)
        }
        try Task.checkCancellation()
        let data = try checked(response)
        let result = try decode(RoamMerchantDetail.self, data)
        guard result.merchant.id == id else { throw APIError.malformedResponse }
        return result
    }
    /// Mini-program `toggleFavorite`: POST api/city/nodes/{id}/favorite, receipt `data.favorited` must be a Bool.
    public func toggleFavorite(poiID: Int, token: String) async throws -> Bool {
        let data = try await writeMutation(.toggleFavorite(poiID: poiID), token: token)
        guard let favorited = try decode(RoamActionEnvelope<RoamFavoriteReceipt>.self, data).data?.favorited else { throw APIError.malformedResponse }
        return favorited
    }
    /// Mini-program `completeNode`: POST api/city/nodes/{id}/complete with the GCJ-02 fix.
    /// A business rejection (code 500 + msg) is surfaced as `RoamActionFailure.rejected` so the UI can show the server's reason.
    public func completeNode(poiID: Int, fix: RoamDeviceFix, answer: String = "", photoURL: String = "", code: String = "", token: String) async throws -> RoamNodeCompletion {
        let data = try await writeMutation(.completeNode(poiID: poiID, fix: fix, answer: answer, photoURL: photoURL, code: code), token: token)
        guard let receipt = try decode(RoamActionEnvelope<RoamNodeCompletion>.self, data).data else { throw APIError.malformedResponse }
        if let id = receipt.poiID ?? receipt.id, id != poiID { throw APIError.malformedResponse }
        return receipt
    }
    /// Mini-program `exchange` step after a successful create. The server treats `givenStampId` as idempotent, so retry is safe.
    public func exchangeStamp(givenStampID: Int, token: String) async throws -> RoamStampExchangeReceipt {
        let data = try await writeMutation(.exchangeStamp(givenStampID: givenStampID), token: token)
        guard let receipt = try decode(RoamActionEnvelope<RoamStampExchangeReceipt>.self, data).data else { throw APIError.malformedResponse }
        return receipt
    }
    /// Live write through the same authenticated transport as the reads. The mutation descriptor builds the request;
    /// a post-send failure is `RoamActionFailure.unknownOutcome` (the server may or may not have applied it).
    func writeMutation(_ mutation: RoamExperienceMutation, token: String) async throws -> Data {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        let request = try mutation.request(configuration: configuration, token: token)
        try Task.checkCancellation()
        let data: Data, status: Int
        do { (data, status) = try await transport.send(request) }
        catch is CancellationError { throw CancellationError() }
        catch { throw RoamActionFailure.unknownOutcome }
        if status == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let envelope = try decode(RoamStatusEnvelope.self, data)
        if envelope.code == 401 { throw APIError.unauthorized }
        guard envelope.code == 200 else {
            if let msg = envelope.msg, !msg.isEmpty { throw RoamActionFailure.rejected(msg) }
            throw APIError.businessCode(envelope.code)
        }
        return data
    }
    /// QA-216: the preset-route reads are `permitAll` on the backend (MP official-route pages read them signed out), so a
    /// guest sends them with no Authorization header (`token == nil`).
    func presetRead(_ path: String, query: [String: String], token: String?) async throws -> Data { try await get(path, query: query, token: token) }
    /// One page of the official-routes platform list. MP `POST /api/topic/list` `{pageNum, pageSize:50, product_type:CLASSIC}`.
    func officialRouteTopicPage(_ page: Int, token: String?) async throws -> Data {
        guard (1...4).contains(page) else { throw APIError.invalidRequest }
        return try await post("api/topic/list", fields: ["pageNum": String(page), "pageSize": "50", "product_type": "CLASSIC"], token: token)
    }
    private func validate(radiusM: Int) throws {
        guard (1...20000).contains(radiusM) else { throw APIError.invalidRequest }
    }
    private func areaQuery(_ area: RoamSearchArea, _ radiusM: Int) throws -> [String: String] {
        try validate(radiusM: radiusM)
        return ["lat": String(area.coordinate.latitude), "lng": String(area.coordinate.longitude), "radius": String(radiusM)]
    }
    private func request(_ path: String, token: String?) throws -> URLRequest {
        if let token, !AuthRequestBuilder.isValidToken(token) { throw APIError.invalidRequest }
        var result = URLRequest(url: configuration.baseURL.appendingPathComponent(path))
        result.httpMethod = "GET"; result.timeoutInterval = 20
        result.cachePolicy = .reloadIgnoringLocalCacheData
        result.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token { result.setValue(token, forHTTPHeaderField: "Authorization") }
        return result
    }
    private func get(_ path: String, query: [String: String] = [:], token: String?, nodeDetail: Bool = false) async throws -> Data {
        let items = query.keys.sorted().map { URLQueryItem(name: $0, value: query[$0]) }
        let key = InFlightReadKey.query(path: path, items: items, token: token ?? "")
        try Task.checkCancellation()
        let response = try await reads.join(key) {
            var value = try self.request(path, token: token)
            if !query.isEmpty {
                guard let requestURL = value.url, var url = URLComponents(url: requestURL, resolvingAgainstBaseURL: false) else { throw APIError.invalidRequest }
                url.queryItems = query.keys.sorted().map { URLQueryItem(name: $0, value: query[$0]) }
                guard let result = url.url else { throw APIError.invalidRequest }; value.url = result
            }
            let (data, status) = try await self.transport.send(value)
            return InFlightHTTPBody(data: data, status: status)
        }
        try Task.checkCancellation()
        return try checked(response, nodeDetail: nodeDetail)
    }
    private func post(_ path: String, fields: [String: String], token: String?) async throws -> Data {
        let key = InFlightReadKey.fields(method: "POST", path: path, fields: fields, token: token)
        try Task.checkCancellation()
        let response = try await reads.join(key) {
            let value = try AuthRequestBuilder.makeFormRequest(url: self.configuration.baseURL.appendingPathComponent(path), fields: fields, token: token)
            let (data, status) = try await self.transport.send(value)
            return InFlightHTTPBody(data: data, status: status)
        }
        try Task.checkCancellation()
        return try checked(response)
    }
    /// Status stays outside the join. Writes stay on `writeMutation` and are not joined.
    private func checked(_ response: InFlightHTTPBody, nodeDetail: Bool = false) throws -> Data {
        let (data, status) = (response.data, response.status)
        if status == 401 { throw APIError.unauthorized }
        if nodeDetail, status == 410 { throw RoamReadFailure.nodeUnavailable }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let envelope = try decode(RoamStatusEnvelope.self, data)
        if envelope.code == 401 { throw APIError.unauthorized }
        guard envelope.code == 200 else {
            if nodeDetail, envelope.msg?.contains("节点不存在") == true || envelope.msg?.contains("据点不存在") == true {
                throw RoamReadFailure.nodeNotFound
            }
            if nodeDetail, envelope.code == 410 { throw RoamReadFailure.nodeUnavailable }
            throw APIError.businessCode(envelope.code)
        }
        return data
    }
    private func decode<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        do { return try JSONDecoder().decode(type, from: data) }
        catch let error as APIError { throw error }
        catch { throw APIError.malformedResponse }
    }
}
private struct RoamStatusEnvelope: Decodable {
    let code: Int; let msg: String?
    enum CodingKeys: String, CodingKey { case code, msg }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        code = try c.decode(Int.self, forKey: .code)
        msg = try? c.decode(String.self, forKey: .msg)
    }
}
private struct RoamArrayEnvelope<T: Decodable>: Decodable {
    let rows: [T]
    enum CodingKeys: String, CodingKey { case data }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        rows = try c.decodeIfPresent(RoamRows<T>.self, forKey: .data)?.values ?? []
    }
}
private struct RoamEventsEnvelope: Decodable {
    let value: RoamEvents
    enum CodingKeys: String, CodingKey { case data }
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        value = try c.decodeIfPresent(RoamEvents.self, forKey: .data) ?? JSONDecoder().decode(RoamEvents.self, from: Data("{}".utf8))
    }
}
private struct RoamValueEnvelope<T: Decodable>: Decodable { let data: T }
private struct RoamOptionalEnvelope<T: Decodable>: Decodable { let data: T? }

private struct RoamActionEnvelope<T: Decodable>: Decodable { let data: T? }
private struct RoamFavoriteReceipt: Decodable { let favorited: Bool? }
public enum RoamActionFailure: Error, Equatable {
    case rejected(String)
    /// The request may have reached the server; re-running is safe because the server is idempotent per node.
    case unknownOutcome
    case locationDenied
    case locationUnavailable
}
public struct RoamNodeCompletion: Decodable, Equatable {
    public let needRedeem: Bool
    public let alreadyClaimed: Bool
    public let poiID: Int?
    public let id: Int?
    enum CodingKeys: String, CodingKey { case needRedeem, alreadyClaimed, poiId, id }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let need = try c.decodeIfPresent(Bool.self, forKey: .needRedeem) else { throw APIError.malformedResponse }
        needRedeem = need
        alreadyClaimed = try c.decodeIfPresent(Bool.self, forKey: .alreadyClaimed) ?? false
        poiID = try c.decodeIfPresent(Int.self, forKey: .poiId); id = try c.decodeIfPresent(Int.self, forKey: .id)
    }
}
