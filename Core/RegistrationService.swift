import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// An HTTP failure remains distinct from an AjaxResult business failure, without losing
/// a supplied server code/message. In particular, HTTP 401 is not a retry instruction.
public struct RegistrationHTTPFailure: Error, Equatable {
    public let statusCode: Int
    public let response: RegistrationResponseFailure?
}

/// A narrow readback of `/api/registration/info`, not an order-detail or payment verdict.
/// Missing statuses remain unknown; future/unknown numeric values are preserved.
public struct RegistrationStatusSnapshot: Decodable, Equatable {
    public let registrationID: Int
    public let registrationNo: String?
    public let registrationStatus: Int?
    public let paymentStatus: Int?
    public let verificationStatus: Int?

    private enum CodingKeys: String, CodingKey {
        case id, registrationNo, registrationStatus, paymentStatus, verificationStatus
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        registrationID = try c.decode(Int.self, forKey: .id)
        guard registrationID > 0 else { throw APIError.malformedResponse }
        registrationNo = try c.decodeIfPresent(String.self, forKey: .registrationNo)
        registrationStatus = try c.decodeIfPresent(Int.self, forKey: .registrationStatus)
        paymentStatus = try c.decodeIfPresent(Int.self, forKey: .paymentStatus)
        verificationStatus = try c.decodeIfPresent(Int.self, forKey: .verificationStatus)
    }
}

/// Source-aligned activity registration operations. Each method sends at most one request.
/// This layer does not obtain consent, refresh credentials, execute payment, poll, retry,
/// create replacement intents, or interpret a create response as completed registration.
/// Use the existing no-redirect URLSessionTransport for real requests; injected transports
/// must also avoid redirects and retries. There is deliberately no default configuration.
public struct RegistrationService {
    private let configuration: APIConfiguration
    private let transport: any HTTPTransport

    public init(configuration: APIConfiguration, transport: any HTTPTransport) {
        self.configuration = configuration
        self.transport = transport
    }

    public func quote(_ selection: RegistrationQuoteRequest, token: String) async throws -> RegistrationQuote {
        let request = try jsonRequest("api/registration/quote", value: selection, token: token)
        return try await execute(request)
    }

    /// The caller must retain the exact intent across uncertain outcomes. Calling this
    /// method does not re-quote, alter its signature, or generate another request ID.
    /// A transport failure can leave an order created on the server; it is not proof of failure.
    public func create(_ intent: RegistrationCreateIntent, token: String) async throws -> RegistrationCreateResult {
        let request = try jsonRequest("api/registration/create", value: intent, token: token)
        return try await execute(request)
    }

    /// One explicit read for a known registration ID. This cannot reconcile an unknown ID
    /// after a create timeout; no lookup-by-requestId contract has been established here.
    /// Records activity sign-up consent. The server stamps the document version.
    /// The body is the sorted JSON the composition route admits. No payment field is sent.
    public func agreeToActivitySignup(requestID: String, token: String) async throws {
        let trimmed = requestID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard AuthRequestBuilder.isValidToken(token), !trimmed.isEmpty, trimmed.utf16.count <= 64 else {
            throw APIError.invalidRequest
        }
        let fields: [String: Any] = [
            "docType": "activity_host_data_sharing",
            "eventType": "AGREE",
            "requestId": trimmed,
            "scene": "activity_signup"
        ]
        let body = try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys)
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent("api/compliance/consents"))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        request.httpBody = body
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let parsed = try JSONSerialization.jsonObject(with: data)
        guard let object = parsed as? [String: Any] else { throw APIError.malformedResponse }
        let code = object["code"]
        let numeric: Int?
        if let number = code as? NSNumber {
            numeric = number.intValue
        } else if let number = code as? Int {
            numeric = number
        } else {
            numeric = nil
        }
        guard let numeric else { throw APIError.malformedResponse }
        // QA-1226 F5: a refusal keeps the server's code and sentence, as `execute` does.
        guard numeric == 200 else {
            throw RegistrationResponseFailure(code: numeric, message: object["msg"] as? String,
                                              errorCode: object["errorCode"] as? String)
        }
    }

    public func readStatus(registrationID: Int, token: String) async throws -> RegistrationStatusSnapshot {
        guard registrationID > 0, AuthRequestBuilder.isValidToken(token) else {
            throw APIError.invalidRequest
        }
        let request = try AuthRequestBuilder.makeFormRequest(
            url: configuration.baseURL.appendingPathComponent("api/registration/info"),
            fields: ["id": String(registrationID)], token: token
        )
        let snapshot: RegistrationStatusSnapshot = try await execute(request)
        guard snapshot.registrationID == registrationID else { throw APIError.malformedResponse }
        return snapshot
    }

    /// QA-533 receipt read after a refused create: the player's own orders (`api/registration/list`, `owner_type=3`, the
    /// same form as the order list; server `RegistrationQueryApplication.myRegistrationList` returns every status, unpaged,
    /// with `requestId`). Returns the order this request wrote, or nil when the complete list has none. Any doubt throws.
    public func ownRegistrationID(requestID: String, activityID: Int, accountID: Int, token: String) async throws -> Int? {
        let wanted = requestID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !wanted.isEmpty, activityID > 0, accountID > 0, AuthRequestBuilder.isValidToken(token) else {
            throw APIError.invalidRequest
        }
        let request = try AuthRequestBuilder.makeFormRequest(
            url: configuration.baseURL.appendingPathComponent("api/registration/list"),
            fields: ["owner_type": "3"], token: token
        )
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        let table: OwnRegistrationTable
        do { table = try JSONDecoder().decode(OwnRegistrationTable.self, from: data) } catch { throw APIError.malformedResponse }
        guard table.code == 200, let rows = table.rows, table.total == rows.count,
              rows.allSatisfy({ $0.memberId == accountID }) else { throw APIError.malformedResponse }
        // Review 12-26: a row of this event without a request id cannot be told apart from this request's own order: doubt.
        // Not doubtful: a closed order (cancelled or expired holds no place) and one made days before (`isEarlier`).
        guard rows.allSatisfy({ (row: OwnRegistrationRow) -> Bool in
            guard row.ownerType == 2, row.ownerId == activityID else { return true }
            if row.registrationStatus == 3 || row.registrationStatus == 4 || Self.isEarlier(row.createTime) { return true }
            return row.requestId?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
        }) else { throw APIError.malformedResponse }
        let matches: [OwnRegistrationRow] = rows.filter { $0.requestId?.trimmingCharacters(in: .whitespacesAndNewlines) == wanted }
        guard matches.allSatisfy({ $0.id > 0 && $0.ownerType == 2 && $0.ownerId == activityID }) else {
            throw APIError.malformedResponse
        }
        return matches.map(\.id).min()
    }

    private struct OwnRegistrationTable: Decodable {
        let code: Int
        let total: Int?
        let rows: [OwnRegistrationRow]?
    }
    private struct OwnRegistrationRow: Decodable {
        let id: Int
        let memberId: Int?
        let ownerType: Int?
        let ownerId: Int?
        let requestId: String?
        let registrationStatus: Int?
        let createTime: String?
    }

    /// The server's create time (China time) is two days or more back. A refused create is read back at once or by 核对 in
    /// the same app session, so such a row is an older order; a missing or unreadable time stays doubtful.
    static func isEarlier(_ createTime: String?, now: Date = Date()) -> Bool {
        guard let raw = createTime?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return false }
        let format = DateFormatter()
        format.locale = Locale(identifier: "en_US_POSIX")
        format.timeZone = TimeZone(secondsFromGMT: 8 * 3600)
        format.dateFormat = "yyyy-MM-dd HH:mm:ss"
        guard let made = format.date(from: raw) else { return false }
        return now.timeIntervalSince(made) >= 48 * 3600
    }

    private func jsonRequest<Value: Encodable>(_ path: String, value: Value, token: String) throws -> URLRequest {
        guard AuthRequestBuilder.isValidToken(token) else { throw APIError.invalidRequest }
        var request = URLRequest(url: configuration.baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(token, forHTTPHeaderField: "Authorization")
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        request.httpBody = try encoder.encode(value)
        return request
    }

    private func execute<Value: Decodable>(_ request: URLRequest) async throws -> Value {
        try Task.checkCancellation()
        let (data, status) = try await transport.send(request)
        try Task.checkCancellation()
        guard (200..<300).contains(status) else {
            let envelope = try? JSONDecoder().decode(HTTPFailureEnvelope.self, from: data)
            throw RegistrationHTTPFailure(statusCode: status, response: envelope?.failure)
        }
        do {
            return try JSONDecoder().decode(RegistrationResponse<Value>.self, from: data).data
        } catch let failure as RegistrationResponseFailure {
            throw failure
        } catch let error as APIError {
            throw error
        } catch {
            throw APIError.malformedResponse
        }
    }

    /// Do not attempt to decode success data from a non-2xx response or discard its
    /// envelope because its data is malformed. Unknown/absent code and message stay nil.
    private struct HTTPFailureEnvelope: Decodable {
        let failure: RegistrationResponseFailure?
        private enum CodingKeys: String, CodingKey { case code, msg }
        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            let numericCode = try? c.decode(Int.self, forKey: .code)
            let stringCode = try? c.decode(String.self, forKey: .code)
            let code = numericCode ?? stringCode.flatMap(Int.init)
            let message = try? c.decode(String.self, forKey: .msg)
            failure = code != nil || message != nil
                ? RegistrationResponseFailure(code: code, message: message) : nil
        }
    }
}
