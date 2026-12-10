import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Independent endpoint grants. A read grant cannot authorize any consequence.
public struct PublisherLifecycleGrants {
    public let reads: OperationEndpointApproval?
    public let pricing: OperationEndpointApproval?
    public let cancellationRefunds: OperationEndpointApproval?
    public let ownership: OperationEndpointApproval?
    public let graduation: OperationEndpointApproval?
    public let creatorApplication: OperationEndpointApproval?
    public init(reads: OperationEndpointApproval? = nil, pricing: OperationEndpointApproval? = nil,
                cancellationRefunds: OperationEndpointApproval? = nil, ownership: OperationEndpointApproval? = nil,
                graduation: OperationEndpointApproval? = nil, creatorApplication: OperationEndpointApproval? = nil) {
        self.reads = reads; self.pricing = pricing; self.cancellationRefunds = cancellationRefunds
        self.ownership = ownership; self.graduation = graduation; self.creatorApplication = creatorApplication
    }
    public static var dormant: Self { .init() }
}
@MainActor public final class PublisherLifecycleHTTP {
    let configuration: APIConfiguration
    let transport: any HTTPTransport
    let credentials: () -> PublishingCredentials?
    let grants: PublisherLifecycleGrants
    private let merchantPartnerReader: (any PublicMerchantHomeReading)?
    public init(configuration: APIConfiguration, transport: any HTTPTransport, grants: PublisherLifecycleGrants = .dormant,
                merchantPartnerReader: (any PublicMerchantHomeReading)? = nil, credentials: @escaping () -> PublishingCredentials?) {
        self.configuration = configuration; self.transport = transport; self.grants = grants; self.credentials = credentials
        self.merchantPartnerReader = merchantPartnerReader
    }
    public var session: PublishingSession? { credentials()?.session }
    func check(_ captured: PublishingCredentials) throws {
        try Task.checkCancellation()
        guard credentials() == captured else { throw PublisherLifecycleError.stale }
    }
    func permits(_ path: String, grant: OperationEndpointApproval?, credential: PublishingCredentials) -> Bool {
        grant?.allows(configuration: configuration, namespace: credential.session.namespace, accountID: credential.session.accountID, path: path) == true
    }
    func authenticated(_ request: URLRequest, credential: PublishingCredentials) -> URLRequest {
        var copy = request
        copy.setValue(credential.token, forHTTPHeaderField: "Authorization")
        return copy
    }
    func request(path: String, fields: [String: ProjectEditJSON], json: Bool, credential: PublishingCredentials) throws -> URLRequest {
        if json { return try OperationAdapterHTTP.json(configuration: configuration, path: path, body: JSONEncoder().encode(fields), token: credential.token) }
        var form: [String: String] = [:]
        for (key, value) in fields { guard let text = PublisherValue.raw(value) else { throw PublisherLifecycleError.incomplete }; form[key] = text }
        // Source uses Dio FormData, i.e. multipart, not URL encoding.
        let boundary = "Publisher-" + UUID().uuidString
        var request = try AuthRequestBuilder.makeFormRequest(url: configuration.baseURL.appendingPathComponent(path), fields: [:], token: credential.token, includesBody: false)
        request.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        var body = Data()
        for key in form.keys.sorted() {
            body.append(Data("--\(boundary)\r\nContent-Disposition: form-data; name=\"\(key)\"\r\n\r\n\(form[key]!)\r\n".utf8))
        }
        body.append(Data("--\(boundary)--\r\n".utf8)); request.httpBody = body
        return request
    }
    func send(_ request: URLRequest, credential: PublishingCredentials) async throws -> [String: ProjectEditJSON] {
        try check(credential)
        let (data, status) = try await transport.send(request)
        try check(credential)
        if status == 401 { throw APIError.unauthorized }
        let envelope = try OperationAdapterHTTP.envelope(data)
        if envelope["code"]?.integer == 401 { throw APIError.unauthorized }
        guard (200..<300).contains(status) else { throw APIError.httpStatus(status) }
        guard let code = envelope["code"]?.integer else { throw APIError.malformedResponse }
        guard code == 200 else { throw PublisherLifecycleError.rejected(envelope["msg"]?.text ?? "") }
        return envelope
    }
    func read(_ path: String, fields: [String: ProjectEditJSON], json: Bool = false) async throws -> ProjectEditJSON {
        let paths: Set<String> = ["api/topic/pricing/preview", "api/topic/cancel_preview", "api/activity/cancel_preview", "api/topic/xp-budget", "api/club/detail", "api/merchant/public-detail"]
        guard paths.contains(path), let credential = credentials(), permits(path, grant: grants.reads, credential: credential) else { throw PublisherLifecycleError.unavailable }
        return try await send(request(path: path, fields: fields, json: json, credential: credential), credential: credential)["data"] ?? .null
    }
    public func pricing(_ input: PublisherPricingInput) async throws -> PublisherPricingPreview {
        try PublisherPricingPreview(await read("api/topic/pricing/preview", fields: input.fields, json: true))
    }
    public func paidPlayers(_ resource: PublishedResource, scope: String? = nil) async throws -> Int {
        let route = try PublisherCancelRoute(resource.kind)
        var fields: [String: ProjectEditJSON] = ["id": .string(String(resource.value))]
        if let scope, !scope.isEmpty { fields["scope"] = .string(scope) }
        let data = try await read(route.previewPath, fields: fields)
        guard let number = PublisherValue.integer(data.object?["paidPlayers"]), number >= 0 else { throw PublisherLifecycleError.incomplete }
        return number
    }
    public func budget(topicID: Int) async throws -> PublisherXPBudget {
        guard topicID > 0 else { throw PublisherLifecycleError.incomplete }
        return try PublisherXPBudget(await read("api/topic/xp-budget", fields: ["topic_id": .string(String(topicID))]))
    }
    public func partner(topicID: Int, type: String, id: Int) async throws -> PublisherPartnerInspection {
        let termsFallback = "合作条款加载失败，请重试。"
        guard ["club", "merchant"].contains(type), id > 0, let captured = credentials() else { throw PublisherLifecycleError.rejected(termsFallback) }
        let preview: PublisherPricingPreview
        do { preview = try await pricing(PublisherPricingInput(topicID: topicID, subtype: .selfPlay)) }
        catch { throw partnerLoadError(error, fallback: termsFallback) }
        try check(captured)
        let matches = preview.lineup.filter { $0.type == type && $0.partnerID == id }
        guard matches.count == 1, let row = matches.first else {
            throw PublisherLifecycleError.rejected("该合作方不在当前主题的生效阵容中，条款无法展示")
        }
        guard row.validTerms else { throw PublisherLifecycleError.rejected("合作条款信息不完整，请稍后重试") }
        let isClub = type == "club"
        let profileFallback = isClub ? "未能读取合作俱乐部资料，请稍后重试。" : "未能读取承接商家资料，请稍后重试。"
        let missingName = isClub ? "合作俱乐部资料缺少名称，请稍后重试。" : "承接商家资料缺少名称，请稍后重试。"
        let profile: ProjectEditJSON
        if isClub {
            // Pinned controller requires @RequestBody Club, not legacy multipart.
            do { profile = try await read("api/club/detail", fields: ["id": .number(Decimal(id))], json: true) }
            catch { throw partnerLoadError(error, fallback: profileFallback) }
            try check(captured)
            guard profile.object?["id"]?.integer == id else { throw PublisherLifecycleError.rejected(profileFallback) }
        } else {
            // Cooperation order toId is the merchant OWNER MEMBER, never merchant row id.
            // The legacy public-detail grant cannot authorize public-home or resolve this identity.
            guard let reader = merchantPartnerReader, reader.isConfigured,
                  let owner = PublicMerchantOwnerID(id) else { throw PublisherLifecycleError.rejected(profileFallback) }
            let scope = reader.scope
            let home: PublicMerchantHome
            do { home = try await reader.home(.ownerMemberID(owner)) }
            catch {
                try check(captured)
                guard reader.isConfigured, reader.scope == scope else { throw PublisherLifecycleError.stale }
                throw partnerLoadError(error, fallback: profileFallback)
            }
            try check(captured)
            guard reader.isConfigured, reader.scope == scope, home.memberId == id,
                  let merchantID = home.id, merchantID > 0 else { throw PublisherLifecycleError.rejected(profileFallback) }
            profile = TopicPricingXcx.merchantPartnerProfile(home, ownerMemberID: id)
        }
        try check(captured)
        guard let name = profile.object?["name"]?.text, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw PublisherLifecycleError.rejected(missingName)
        }
        return PublisherPartnerInspection(terms: row, profile: profile)
    }
    /// A partner read keeps the server sentence. A missing sentence uses the page's fallback, not incomplete or unavailable.
    /// A credential change stays stale. Sign-in failure stays unauthorized.
    private func partnerLoadError(_ error: Error, fallback: String) -> Error {
        if error is CancellationError { return error }
        if case PublisherLifecycleError.stale = error { return error }
        if case APIError.unauthorized = error { return error }
        if case PublisherLifecycleError.rejected(let message) = error {
            let trimmed = message.trimmingCharacters(in: .whitespacesAndNewlines)
            return PublisherLifecycleError.rejected(trimmed.isEmpty ? fallback : trimmed)
        }
        return PublisherLifecycleError.rejected(fallback)
    }
    /// Source pricing lineup row name (one read per row, no terms re-check): club `api/club/detail`,
    /// merchant through the approved public merchant home read keyed by owner member id.
    public func partnerName(type: String, id: Int) async throws -> String {
        guard ["club", "merchant"].contains(type), id > 0, let captured = credentials() else { throw PublisherLifecycleError.incomplete }
        let name: String?
        if type == "club" {
            let profile = try await read("api/club/detail", fields: ["id": .number(Decimal(id))], json: true)
            try check(captured)
            guard profile.object?["id"]?.integer == id else { throw PublisherLifecycleError.incomplete }
            name = profile.object?["name"]?.text
        } else {
            guard let reader = merchantPartnerReader, reader.isConfigured, let owner = PublicMerchantOwnerID(id) else { throw PublisherLifecycleError.unavailable }
            let scope = reader.scope
            let home = try await reader.home(.ownerMemberID(owner))
            try check(captured)
            guard reader.scope == scope, home.memberId == id else { throw PublisherLifecycleError.stale }
            name = home.name
        }
        guard let name, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { throw PublisherLifecycleError.incomplete }
        return name
    }
}

