import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Defense in depth over the scoped runtime transport: registration/create is shared by
/// activity signup, but this adapter only permits the audited topic ownerType=1 body.
@MainActor public final class TopicSelfPlayRuntimeTransport: HTTPTransport {
    private let baseURL: URL
    private let transport: any HTTPTransport
    public init(baseURL: URL, transport: any HTTPTransport) { self.baseURL = baseURL; self.transport = transport }
    public func send(_ request: URLRequest) async throws -> (Data, Int) {
        guard Self.validates(request, baseURL: baseURL) else { throw APIError.invalidRequest }
        return try await transport.send(request)
    }
    public static func validates(_ request: URLRequest, baseURL: URL) -> Bool {
        guard request.httpMethod == "POST", let url = request.url, url.query == nil, url.fragment == nil, let data = request.httpBody else { return false }
        let forms = ["api/topic/info-to-user", "api/registration/info", "api/registration/pay/app"]
        if forms.contains(where: { url == baseURL.appendingPathComponent($0) }) {
            return isIDForm(request, url: url, body: data)
        }
        guard request.value(forHTTPHeaderField: "Content-Type")?.lowercased().hasPrefix("application/json") == true,
              let body = try? JSONDecoder().decode([String: ProjectEditJSON].self, from: data) else { return false }
        if url == baseURL.appendingPathComponent("api/registration/create") {
            if body["contactless"] != nil { return TopicSelfPlayStartIntent.validates(body) }
            // `TopicSelfPlayIntent` names a pay channel only for a paid order, and the source of the visit when there is one.
            let required: Set<String> = ["ownerType", "ownerId", "realName", "phone", "isUsePoint", "requestId"]
            let optional: Set<String> = ["payChannel", "sourceClubId", "sourceChannelCode"], keys = Set(body.keys)
            guard required.isSubset(of: keys), keys.subtracting(required).isSubset(of: optional),
                  body["sourceClubId"] == nil || (body["sourceClubId"]?.integer ?? 0) > 0,
                  body["sourceChannelCode"] == nil || body["sourceChannelCode"]?.text?.isEmpty == false,
                  body["ownerType"]?.integer == 1, body["isUsePoint"]?.integer == 0, body["payChannel"] == nil || body["payChannel"]?.text == "APP",
                  let id = body["ownerId"]?.integer.flatMap(SelfPlayTopicID.init(rawValue:)),
                  let name = body["realName"]?.text, let phone = body["phone"]?.text, let key = body["requestId"]?.text else { return false }
            return (try? TopicSelfPlayIntent(topic: id, realName: name, phone: phone, requestID: key, sourceChannelCode: body["sourceChannelCode"]?.text)) != nil
        }
        guard body["docType"]?.text == "activity_host_data_sharing", body["scene"]?.text == "activity_signup" else { return false }
        if url == baseURL.appendingPathComponent("api/compliance/consents/latest") { return Set(body.keys) == ["docType", "scene"] }
        if url == baseURL.appendingPathComponent("api/compliance/consents") {
            return Set(body.keys) == ["docType", "scene", "eventType", "requestId"] && body["eventType"]?.text == "AGREE" && body["requestId"]?.text?.isEmpty == false
        }
        return false
    }
    /// The one form the services send (`AuthRequestBuilder.makeFormRequest`, multipart): exactly `id`, a positive number.
    private static func isIDForm(_ request: URLRequest, url: URL, body: Data) -> Bool {
        let prefix = "multipart/form-data; boundary="
        guard request.httpBodyStream == nil, body.count <= 1024,
              let type = request.value(forHTTPHeaderField: "Content-Type"), type.hasPrefix(prefix),
              let text = String(data: body, encoding: .utf8) else { return false }
        let boundary = String(type.dropFirst(prefix.count))
        guard let start = text.range(of: "name=\"id\"\r\n\r\n"),
              let end = text[start.upperBound...].range(of: "\r\n") else { return false }
        let raw = String(text[start.upperBound..<end.lowerBound])
        guard let id = Int(raw), id > 0, raw == String(id),
              let sent = try? AuthRequestBuilder.makeFormRequest(url: url, fields: ["id": raw], token: nil, boundary: boundary) else { return false }
        return sent.httpBody == body
    }
}
