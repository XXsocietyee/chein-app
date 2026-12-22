import Foundation

/// Mini-program subpackageRoam official routes (GET /api/preset/route/list, then POST /api/topic/list, and GET /route/info).
/// Port of subpackageRoam/utils/official-route.js: distance is km, durations are minutes.
public struct OfficialRoute: Equatable, Identifiable {
    /// Preset rows open the official-route page. Platform city topics open the topic page.
    public enum Kind: Equatable, Sendable { case preset, topic }
    public let id: String
    public let name: String
    public let city: String
    public let previewImage: String
    /// Mini-program `metaText` pieces: city, distance, duration (empty parts dropped). A topic's meta is the city name.
    public let distanceKm: Double
    public let totalMinutes: Int
    public let kind: Kind
    public init(id: String, name: String, city: String, previewImage: String, distanceKm: Double, totalMinutes: Int, kind: Kind = .preset) {
        self.id = id
        self.name = name
        self.city = city
        self.previewImage = previewImage
        self.distanceKm = distanceKm
        self.totalMinutes = totalMinutes
        self.kind = kind
    }
}

public struct OfficialRouteNode: Equatable, Identifiable {
    public var id: String { key }
    public let key: String
    public let order: Int
    public let name: String
    public let address: String
    public let imageURL: String
    public let stayMinutes: Int
    public let latitude: Double?
    public let longitude: Double?
}

public struct OfficialRouteDetail: Equatable {
    public let route: OfficialRoute
    public let nodes: [OfficialRouteNode]
}

public enum OfficialRouteFormat {
    /// `1.5 km` / `3 km`; empty when not positive.
    public static func distance(_ km: Double) -> String {
        guard km.isFinite, km > 0 else { return "" }
        return km == km.rounded() ? "\(Int(km)) km" : String(format: "%.1f km", km)
    }
    /// Locale-aware duration: `45 分钟`/`45 min`, `1 小时 20 分`/`1 h 20 min`.
    public static func duration(_ minutes: Int, chinese: Bool) -> String {
        guard minutes > 0 else { return "" }
        if minutes < 60 { return chinese ? "\(minutes) 分钟" : "\(minutes) min" }
        let h = minutes / 60, m = minutes % 60
        if chinese { return m > 0 ? "\(h) 小时 \(m) 分" : "\(h) 小时" }
        return m > 0 ? "\(h) h \(m) min" : "\(h) h"
    }
    public static func meta(_ route: OfficialRoute, chinese: Bool) -> String {
        [route.city, distance(route.distanceKm), duration(route.totalMinutes, chinese: chinese)]
            .filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

enum OfficialRouteDecoding {
    private struct Flex: Decodable {
        let text: String
        let number: Double?
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if let s = try? c.decode(String.self) { text = s.trimmingCharacters(in: .whitespacesAndNewlines); number = Double(text) }
            else if let i = try? c.decode(Int64.self) { text = String(i); number = Double(i) }
            else if let d = try? c.decode(Double.self) { text = String(d); number = d }
            else { text = ""; number = nil }
        }
    }
    private struct RawNode: Decodable {
        let id: Flex?, name: Flex?, address: Flex?, imgUrl: Flex?, nodeTime: Flex?, latitude: Flex?, longitude: Flex?
    }
    private struct RawRoute: Decodable {
        let id: Flex?, name: Flex?, city: Flex?, previewImg: Flex?, totalDistance: Flex?, totalTime: Flex?
        let nodes: [RawNode]?
    }
    private struct ListEnvelope: Decodable { let data: [RawRoute]? }
    private struct DetailEnvelope: Decodable { let data: RawRoute? }

    private static func positive(_ f: Flex?) -> Double { (f?.number).flatMap { $0.isFinite && $0 > 0 ? $0 : nil } ?? 0 }
    private static func route(_ r: RawRoute) -> OfficialRoute? {
        let id = r.id?.text ?? "", name = r.name?.text ?? ""
        guard !id.isEmpty, !name.isEmpty else { return nil }
        return OfficialRoute(id: id, name: name, city: r.city?.text ?? "", previewImage: r.previewImg?.text ?? "",
                             distanceKm: positive(r.totalDistance), totalMinutes: Int(positive(r.totalTime).rounded()))
    }
    static func list(_ data: Data) throws -> [OfficialRoute] {
        guard let rows = (try? JSONDecoder().decode(ListEnvelope.self, from: data))?.data else { throw APIError.malformedResponse }
        return rows.compactMap(route)
    }
    /// One `POST /api/topic/list` page. Nil when `data.rows` is not an array (that page failed).
    struct TopicPage {
        let routes: [OfficialRoute]
        /// Unfiltered `rows.length`, including rows the platform filter drops.
        let rawCount: Int
        /// `Number(data.total) || 0`.
        let total: Double
    }
    static func topicPage(_ data: Data) -> TopicPage? {
        guard let body = (try? JSONDecoder().decode(TopicListEnvelope.self, from: data))?.data, let rows = body.rows else { return nil }
        let total = body.total?.number
        let finite = (total?.isFinite == true) ? total! : 0
        return TopicPage(routes: rows.compactMap { $0.topic.flatMap(platformTopic) }, rawCount: rows.count, total: finite)
    }
    private struct TopicListEnvelope: Decodable { let data: TopicListBody? }
    private struct TopicListBody: Decodable {
        let total: Flex?
        let rows: [TopicSlot]?
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: FlexKey.self)
            let key = FlexKey("rows")
            guard c.contains(key), (try? c.decodeNil(forKey: key)) != true else { rows = nil; total = nil; return }
            rows = try? c.decode([TopicSlot].self, forKey: key)
            total = try? c.decode(Flex.self, forKey: FlexKey("total"))
        }
    }
    /// Null and non-object rows stay in `rows.length` and are dropped by the platform filter.
    private struct TopicSlot: Decodable {
        let topic: RawTopic?
        init(from decoder: Decoder) throws {
            if (try? decoder.singleValueContainer().decodeNil()) == true { topic = nil; return }
            topic = try? RawTopic(from: decoder)
        }
    }
    private struct RawTopic: Decodable {
        let id: Flex?
        let name: Flex?
        let contentPublisherType: String?
        let productType: Flex?
        let cityName: Flex?
        let imgArr: ImageField?
        let imgUrl: ImageField?
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: FlexKey.self)
            id = try? c.decode(Flex.self, forKey: FlexKey("id"))
            name = try? c.decode(Flex.self, forKey: FlexKey("name"))
            contentPublisherType = try? c.decode(String.self, forKey: FlexKey("contentPublisherType"))
            productType = try? c.decode(Flex.self, forKey: FlexKey("productType"))
            cityName = try? c.decode(Flex.self, forKey: FlexKey("cityName"))
            imgArr = try? c.decode(ImageField.self, forKey: FlexKey("imgArr"))
            imgUrl = try? c.decode(ImageField.self, forKey: FlexKey("imgUrl"))
        }
    }
    /// `imgArr` / `imgUrl`: a string, or an array stringified the way `String(array)` joins with commas.
    private struct ImageField: Decodable {
        let text: String
        init(from decoder: Decoder) throws {
            let c = try decoder.singleValueContainer()
            if c.decodeNil() { text = ""; return }
            if let s = try? c.decode(String.self) { text = s; return }
            if let list = try? c.decode([Flex].self) { text = list.map(\.text).joined(separator: ","); return }
            text = ""
        }
    }
    private struct FlexKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(_ value: String) { stringValue = value }
        init?(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { return nil }
    }
    /// `contentPublisherType === 'PLATFORM'` (no trim) and `Number(productType) === 1`. Cover is the first image. Meta is the city.
    private static func platformTopic(_ raw: RawTopic) -> OfficialRoute? {
        guard raw.contentPublisherType == "PLATFORM", raw.productType?.number == 1.0 else { return nil }
        let id = raw.id?.text ?? "", name = raw.name?.text ?? ""
        guard !id.isEmpty, !name.isEmpty else { return nil }
        let city = raw.cityName?.text ?? ""
        let fromArr = firstImage(raw.imgArr?.text ?? "")
        let cover = fromArr.isEmpty ? firstImage(raw.imgUrl?.text ?? "") : fromArr
        return OfficialRoute(id: id, name: name, city: city, previewImage: cover, distanceKm: 0, totalMinutes: 0, kind: .topic)
    }
    private static func firstImage(_ raw: String) -> String {
        raw.split { $0 == "," || $0 == ";" }.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty } ?? ""
    }
    static func detail(_ data: Data) throws -> OfficialRouteDetail {
        guard let raw = (try? JSONDecoder().decode(DetailEnvelope.self, from: data))?.data, let base = route(raw) else { throw APIError.malformedResponse }
        var order = 0
        let nodes: [OfficialRouteNode] = (raw.nodes ?? []).enumerated().compactMap { index, n in
            guard let name = n.name?.text, !name.isEmpty else { return nil }
            order += 1
            let lat = n.latitude, lng = n.longitude
            let hasPoint = !(lat?.text ?? "").isEmpty && !(lng?.text ?? "").isEmpty
                && lat?.number.map({ abs($0) <= 90 }) == true && lng?.number.map({ abs($0) <= 180 }) == true
            let nid = n.id?.text ?? ""
            return OfficialRouteNode(key: nid.isEmpty ? "n\(index)" : nid, order: order, name: name,
                address: n.address?.text ?? "", imageURL: n.imgUrl?.text ?? "", stayMinutes: Int(positive(n.nodeTime).rounded()),
                latitude: hasPoint ? lat?.number : nil, longitude: hasPoint ? lng?.number : nil)
        }
        return OfficialRouteDetail(route: base, nodes: nodes)
    }
}

/// Injected by the host; nil closures mean the read is not configured.
public struct OfficialRouteReader {
    public enum Failure: Error { case notFound }
    public var list: () async throws -> [OfficialRoute]
    public var detail: (String) async throws -> OfficialRouteDetail
    public init(list: @escaping () async throws -> [OfficialRoute], detail: @escaping (String) async throws -> OfficialRouteDetail) {
        self.list = list; self.detail = detail
    }
    /// Mini-program id rule: 1-18 ASCII digits.
    public static func isValidID(_ id: String) -> Bool { (1...18).contains(id.count) && id.allSatisfy { $0.isASCII && $0.isNumber } }
}

extension RoamService {
    /// Preset rows, then platform city topics. The list fails only when both reads fail.
    /// QA-216: `token == nil` is a guest; both reads are public on the backend and go out without Authorization.
    public func officialRoutes(token: String?) async throws -> [OfficialRoute] {
        let presets = await OfficialRouteSource.capture {
            try OfficialRouteDecoding.list(try await presetRead("api/preset/route/list", query: [:], token: token))
        }
        if case .failed(let error) = presets, error is CancellationError { throw error }
        let topics = await OfficialRouteSource.capture { try await platformCityTopics(token: token) }
        if case .failed(let error) = topics, error is CancellationError { throw error }
        switch (presets, topics) {
        case (.rows(let presetRows), .rows(let topicRows)): return presetRows + topicRows
        case (.rows(let presetRows), .failed): return presetRows
        case (.failed, .rows(let topicRows)): return topicRows
        case (.failed(let presetError), .failed(let topicError)):
            if let url = presetError as? URLError, Self.routeListOffline(url) { throw url }
            if let url = topicError as? URLError, Self.routeListOffline(url) { throw url }
            throw presetError
        }
    }
    /// Pages of 50, at most 4. A later page that fails keeps the pages already accepted.
    private func platformCityTopics(token: String?) async throws -> [OfficialRoute] {
        var accumulated: [OfficialRoute] = []
        var page = 1
        while page <= 4 {
            let parsed: OfficialRouteDecoding.TopicPage?
            do {
                parsed = OfficialRouteDecoding.topicPage(try await officialRouteTopicPage(page, token: token))
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                if accumulated.isEmpty { throw error }
                return accumulated
            }
            guard let parsed else {
                if accumulated.isEmpty { throw APIError.malformedResponse }
                return accumulated
            }
            accumulated.append(contentsOf: parsed.routes)
            if page >= 4 || Double(page * 50) >= parsed.total || parsed.rawCount == 0 { return accumulated }
            page += 1
        }
        return accumulated
    }
    private static func routeListOffline(_ error: URLError) -> Bool {
        error.code == .notConnectedToInternet || error.code == .networkConnectionLost
    }
}

private enum OfficialRouteSource {
    case rows([OfficialRoute])
    case failed(Error)
    static func capture(_ body: () async throws -> [OfficialRoute]) async -> OfficialRouteSource {
        do { return .rows(try await body()) }
        catch { return .failed(error) }
    }
}

extension RoamService {
    public func officialRoute(id: String, token: String?) async throws -> OfficialRouteDetail {
        guard OfficialRouteReader.isValidID(id) else { throw OfficialRouteReader.Failure.notFound }
        do { return try OfficialRouteDecoding.detail(try await presetRead("api/preset/route/info", query: ["id": id], token: token)) }
        // Mini-program: backend business failure on info (missing / delisted) = not found.
        catch APIError.businessCode { throw OfficialRouteReader.Failure.notFound }
    }
}
