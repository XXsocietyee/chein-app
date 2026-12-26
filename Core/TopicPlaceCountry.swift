import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// publish-topic (ui2 1222): the route's country before publishing, the call the mini-program's topic template page
/// sends: `POST api/template/topic-template/place-country` with the form fields `topicId` and `placeCountryCode`
/// (two capital letters; an empty value clears it). Setting the same value again is harmless, so a retry resends it.
/// `placeTimezone` (the first stop's IANA zone, server draft feat/route-timezone) goes with it only while the server's
/// `clubEventTimezone` switch is on: a server with that draft refuses the field while the switch is off.
public enum TopicPlaceCountry {
    public static let path = "api/template/topic-template/place-country"

    public enum Outcome: Equatable {
        case saved
        case unauthorized
        /// The server answered and refused; its message when it sent one.
        case rejected(String?)
        /// No readable answer (transport failure, non-2xx, malformed body).
        case unconfirmed
    }

    /// `nil` when the value is neither empty nor two letters A–Z (lower case is raised).
    public static func normalized(_ code: String) -> String? {
        let text = code.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if text.isEmpty { return "" }
        guard text.utf8.count == 2, text.utf8.allSatisfy({ (65...90).contains($0) }) else { return nil }
        return text
    }

    /// A new route sends the country only when one other than CN is chosen (CN is the server's default for a new
    /// route). An existing route sends whatever the draft carries, including an empty value that clears it.
    public static func shouldSend(_ code: String?, newRoute: Bool) -> Bool {
        guard let code, let value = normalized(code) else { return false }
        return newRoute ? !value.isEmpty && value != "CN" : true
    }

    /// An IANA region name the phone knows (`America/Los_Angeles`), like the server's `ClubEventZone.stored`: offsets
    /// (`+08:00`, `GMT+8`, `Etc/GMT-8`) and bare abbreviations are refused. Nil otherwise.
    public static func zone(_ raw: String?) -> String? {
        guard let text = raw?.trimmingCharacters(in: .whitespacesAndNewlines), text.count <= 64, text.contains("/"),
              !text.hasPrefix("Etc/"), !text.contains("+"), TimeZone.knownTimeZoneIdentifiers.contains(text) else { return nil }
        return text
    }

    /// The form fields. `timezone` nil: the two fields as before; else `placeTimezone` too (nil when it is not a zone).
    /// An empty code clears the country and the zone, so it never carries one.
    public static func fields(topicID: Int, code: String, timezone: String? = nil) -> [String: String]? {
        guard topicID > 0, let value = normalized(code) else { return nil }
        var fields: [String: String] = ["topicId": String(topicID), "placeCountryCode": value]
        if let timezone, !value.isEmpty {
            guard let name = Self.zone(timezone) else { return nil }
            fields["placeTimezone"] = name
        }
        return fields
    }

    public static func request(baseURL: URL, topicID: Int, code: String, timezone: String? = nil, token: String,
                               boundary: String = "TopicPlaceCountry-" + UUID().uuidString) throws -> URLRequest {
        guard let fields = fields(topicID: topicID, code: code, timezone: timezone) else { throw APIError.invalidRequest }
        var request = try AuthRequestBuilder.makeFormRequest(url: baseURL.appendingPathComponent(path), fields: fields,
                                                             token: token, boundary: boundary)
        request.httpShouldHandleCookies = false
        return request
    }

    /// The composition boundary admits only the exact two-field form this file builds, or the three-field form with
    /// `placeTimezone`.
    public static func accepts(_ request: URLRequest, baseURL: URL) -> Bool {
        let typePrefix = "multipart/form-data; boundary="
        guard request.httpMethod == "POST", request.httpBodyStream == nil, let url = request.url,
              url.query == nil, url.fragment == nil, url == baseURL.appendingPathComponent(path),
              let body = request.httpBody, body.count <= 1024,
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(typePrefix),
              let text = String(data: body, encoding: .utf8) else { return false }
        let boundary = String(type.dropFirst(typePrefix.count))
        let head = "--\(boundary)\r\nContent-Disposition: form-data; name=\"placeCountryCode\"\r\n\r\n"
        let zoneMark = "\r\n--\(boundary)\r\nContent-Disposition: form-data; name=\"placeTimezone\"\r\n\r\n"
        let middle = "\r\n--\(boundary)\r\nContent-Disposition: form-data; name=\"topicId\"\r\n\r\n"
        let tail = "\r\n--\(boundary)--\r\n"
        guard text.hasPrefix(head), text.hasSuffix(tail), text.count >= head.count + tail.count else { return false }
        let pieces = text.dropFirst(head.count).dropLast(tail.count).components(separatedBy: middle)
        guard pieces.count == 2 else { return false }
        let first: [String] = pieces[0].components(separatedBy: zoneMark)
        guard first.count == 1 || first.count == 2 else { return false }
        let sentZone: String? = first.count == 2 ? first[1] : nil
        guard let id = Int(pieces[1]), id > 0, String(id) == pieces[1],
              let expected = fields(topicID: id, code: first[0], timezone: sentZone), expected["placeCountryCode"] == first[0],
              expected["placeTimezone"] == sentZone,
              let canonical = try? AuthRequestBuilder.makeFormRequest(url: url, fields: expected, token: nil, boundary: boundary) else { return false }
        return canonical.httpBody == body
    }

    public static func decode(_ data: Data, status: Int) -> Outcome {
        if status == 401 { return .unauthorized }
        guard (200..<300).contains(status), let envelope = try? OperationAdapterHTTP.envelope(data),
              let code = envelope["code"]?.integer else { return .unconfirmed }
        if code == 200 { return .saved }
        if code == 401 { return .unauthorized }
        let message = envelope["msg"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines)
        return .rejected(message?.isEmpty == false ? message : nil)
    }
}
