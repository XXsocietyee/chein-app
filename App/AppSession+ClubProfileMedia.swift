import Foundation

/// cloud-1209 strings-roam-clubs (MP pages/club/create + edit → `api/common/uploadOSS`, bizType `image_1_1` logo /
/// `image_16_9` cover): club logo and cover uploads through the media-receipt flow (`ClubProfileMediaService` mints a
/// `ClubProfileMediaReceipt`; the club save carries only that receipt's reference). Composed like the profile avatar
/// (`AppSession+ProfileAvatar.swift`): the player write grant already admits `api/common/uploadOSS`, and this issues
/// the exact-path approval the service requires from it. No grant, no service: the workspace keeps its
/// "uploads unavailable" row. Media review reads (`api/media/asset/{id}`) stay off (`assetRead: false`): a held
/// upload reports "under review" and is not attached.
@MainActor final class ReviewedClubProfileMediaDispatch: ClubProfileMediaDispatching {
    var isConfigured: Bool { true }
    private let sendRequest: (URLRequest) async throws -> (Data, Int)
    init(sendRequest: @escaping (URLRequest) async throws -> (Data, Int)) { self.sendRequest = sendRequest }
    func send(_ request: URLRequest, authorization: ClubProfileMediaDispatchAuthorization) async throws -> (Data, Int) {
        try authorization.forward(request) {}
        return try await sendRequest(request)
    }
}

/// One approval per viewer context, cached so the service's revision fence (`approval.revision == scope.approvalID`)
/// holds for the life of that context.
@MainActor enum ClubProfileMediaApprovalCache {
    static var byContext: [String: ClubProfileMediaApproval] = [:]
}

extension AppSession {
    /// The club logo / cover upload service for `ClubOperationsSessionAccess`. Nil without an API configuration.
    func makeClubProfileMediaService() -> ClubProfileMediaService? {
        guard let configuration = regionalConfiguration?.apiConfiguration else { return nil }
        let wire = runtimeHTTPTransport
        let dispatch = ReviewedClubProfileMediaDispatch { try await wire.send($0) }
        let runtime = ClubProfileMediaRuntime(upload: dispatch, save: dispatch,
            journal: OperationDefaultsJournal(defaults: composition.storage.defaults),
            approval: { [weak self] in self?.clubProfileMediaApproval() })
        return ClubProfileMediaService(configuration: configuration, runtime: runtime,
            session: { [weak self] in self?.currentClubOperationsSession },
            revision: { [weak self] in self?.compositionViewerRevision ?? 0 })
    }

    /// Issued only while the player write grant covers `api/common/uploadOSS`, with the avatar upload's OSS/CDN origins.
    func clubProfileMediaApproval() -> ClubProfileMediaApproval? {
        guard let context = currentRuntimeDependencyContext, context.market == .china,
              let grant = composition.playerWriteGrant(context),
              grant.profile.paths.contains(ClubProfileMediaService.path) else { return nil }
        let key = "\(context.baseURL.absoluteString)|\(context.session.namespace)|\(context.session.accountID)|\(context.session.epoch)|\(context.role)"
        if let cached = ClubProfileMediaApprovalCache.byContext[key] { return cached }
        guard let endpoint = try? OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace,
                                                           accountID: context.session.accountID, paths: [ClubProfileMediaService.path]),
              let issued = try? ClubProfileMediaApproval(endpoint: endpoint, revision: UUID(),
                                                         approvedOrigins: grant.avatar.approvedOrigins,
                                                         album: grant.avatar.nativePicker, camera: grant.avatar.nativePicker) else { return nil }
        ClubProfileMediaApprovalCache.byContext[key] = issued
        return issued
    }
}
