import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// pages/merchant/verify-records 「今天」 (index.js loadToday, view-model.js todayView): today's valid redemptions at this
/// store, grouped by topic and then by session, read from `POST api/merchant/desk/arrivals/today` (no body).
/// Read-only; a payload without a `redeemed` array is untrusted and renders the block's own failure state.
public struct MerchantDeskTodayArrivals: Equatable {
    public struct Item: Equatable, Identifiable {
        public let id: String
        /// Chapter name; nil renders 本店站点.
        public let name: String?
        /// HH:mm in China time, or nil.
        public let time: String?
    }
    public struct Session: Equatable, Identifiable {
        public let id: String
        /// Activity (场次) name; nil hides the session head.
        public let title: String?
        public var items: [Item]
        public var count: Int { items.count }
    }
    public struct Topic: Equatable, Identifiable {
        public let id: String
        /// Topic name; nil renders 自由探索.
        public let title: String?
        public var sessions: [Session]
        public var count: Int { sessions.reduce(0) { $0 + $1.count } }
    }
    public let total: Int
    public let topics: [Topic]

    public static let path = MerchantCoopLaneBContract.arrivalsTodayPath

    public static func parse(envelope: [String: Any]) -> MerchantDeskTodayArrivals? {
        let code = envelope["code"]
        let ok = (code as? Int) == 200 || (code as? String) == "200" || (code as? NSNumber)?.intValue == 200
        guard ok else { return nil }
        return parse(data: envelope["data"])
    }

    public static func parse(data: Any?) -> MerchantDeskTodayArrivals? {
        guard let object = data as? [String: Any], let redeemed = object["redeemed"] as? [Any] else { return nil }
        var topics: [Topic] = []
        var total = 0
        for raw in redeemed {
            guard let row = raw as? [String: Any], let id = text(row["redemptionId"]) else { continue }
            total += 1
            let topicKey = text(row["topicId"]) ?? "unknown"
            let sessionKey = text(row["activityId"]) ?? "none"
            let item = Item(id: id, name: text(row["chapterName"]), time: chinaClock(row["redeemedAt"]))
            let topicIndex: Int
            if let existing = topics.firstIndex(where: { $0.id == topicKey }) {
                topicIndex = existing
            } else {
                topics.append(Topic(id: topicKey, title: text(row["topicName"]), sessions: []))
                topicIndex = topics.count - 1
            }
            let sessionID = topicKey + ":" + sessionKey
            if let sessionIndex = topics[topicIndex].sessions.firstIndex(where: { $0.id == sessionID }) {
                topics[topicIndex].sessions[sessionIndex].items.append(item)
            } else {
                topics[topicIndex].sessions.append(Session(id: sessionID, title: text(row["activityName"]), items: [item]))
            }
        }
        return MerchantDeskTodayArrivals(total: total, topics: topics)
    }

    static func text(_ value: Any?) -> String? {
        if let number = value as? NSNumber {
            return number.stringValue
        }
        guard let string = value as? String else { return nil }
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// utils/datetime.js chinaParts: a zone-less "yyyy-MM-dd HH:mm[:ss]" is already China time; an ISO time with a zone,
    /// or epoch milliseconds, is converted to Asia/Shanghai.
    static func chinaClock(_ value: Any?) -> String? {
        let china = TimeZone(identifier: "Asia/Shanghai") ?? TimeZone(secondsFromGMT: 8 * 3600)!
        func format(_ date: Date) -> String {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = china
            let parts = calendar.dateComponents([.hour, .minute], from: date)
            return String(format: "%02d:%02d", parts.hour ?? 0, parts.minute ?? 0)
        }
        if let number = value as? NSNumber {
            return format(Date(timeIntervalSince1970: number.doubleValue / 1000))
        }
        guard let raw = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        if raw.range(of: #"^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}(:\d{2}(\.\d+)?)?$"#, options: .regularExpression) != nil {
            return String(raw.dropFirst(11).prefix(5))
        }
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: raw) { return format(date) }
        iso.formatOptions = [.withInternetDateTime]
        if let date = iso.date(from: raw) { return format(date) }
        return nil
    }
}

public struct MerchantDeskTodayArrivalsClient {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport
    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration
        self.transport = transport
    }
    public func read(token: String) async throws -> MerchantDeskTodayArrivals {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent(MerchantDeskTodayArrivals.path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.httpShouldHandleCookies = false
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        let (data, status) = try await transport.send(request)
        guard (200..<300).contains(status),
              let envelope = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let arrivals = MerchantDeskTodayArrivals.parse(envelope: envelope) else { throw MerchantBusinessFailure.malformed }
        return arrivals
    }
}
