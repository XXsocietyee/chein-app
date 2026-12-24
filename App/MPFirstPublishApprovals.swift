import Foundation
#if canImport(QuestifyCore)
import QuestifyCore
#endif

/// fix-1128-publish (audit P0-7, P1-27, P1-29). Owner MP-first rule for the 发布 writes the mini-program already sends:
/// - 互动 template authoring (MP `pages/publish/temp` → `api/template/draft` / `api/template/publish`), sent once through the
///   r3 original-request envelope `api/template/author-requests/submit|read` (ApiAppGapsOriginalRequestController).
/// - Topic-editor media (MP `uploadOSS`: story image, story audio, node photo) and the owned-cover author sheet
///   (`api/topic/cover/*`, ApiAppGapsTopicController), the same origins the working cover / gallery field accepts.
/// - The 我的项目 → 模板 shelf read (MP `pages/publishkit` my-list).
/// - 发布活动: the event cover upload (MP `uploadOSS`, `bizType` image_16_9); the template cover and question picture use it too.
/// - publish-topic (ui2 1222): the professional cover / gallery upload and the 发布者实名 status read and registration.
/// Built only for a reviewed China deployment with player writes on. The server still checks the account and role.
/// No pay, refund, payout or pricing route is admitted here.
@MainActor enum MPFirstPublishApprovals {
    /// The envelope read path; the reader never submits.
    static let templateAuthoringReadPaths: Set<String> = [TemplateAuthoringRequestReceipt.readPath]
    /// The envelope submit path plus the two original writes it may carry (`canSubmit(path:)` checks both).
    static let templateAuthoringSubmitPaths: Set<String> = [
        TemplateAuthoringRequestReceipt.submitPath, "api/template/draft", "api/template/publish"
    ]
    /// The owned-cover sheet: read the current cover, read its asset, upload, select and read the selection status.
    static let ownedCoverOperations: Set<OwnedTopicCoverOperation> = [.readCurrent, .readAsset, .upload, .select, .status]
    /// One shelf lease lasts at most a day (TemplateShelfReadApproval limit); a fresh one is issued after it lapses.
    static let shelfLeaseDuration: TimeInterval = 12 * 60 * 60

    private static var nodeImageApprovals: [String: ProjectNodeImageUploadApproval] = [:]
    private static var topicImageApprovals: [String: ProjectTopicImageUploadApproval] = [:]
    private static var activityCoverApprovals: [String: ActivityCoverApproval] = [:]
    private static var identityGrants: [String: PublisherIdentityRegistrationGrants] = [:]
    private static var shelfApprovals: [String: TemplateShelfReadApproval] = [:]

    /// Reviewed China deployment with player writes on (same switch as the MP-first club writes).
    static func enabled(_ deployment: AppCompositionRoot.DeploymentState) -> Bool {
        guard case .reviewed(let reviewed) = deployment else { return false }
        return reviewed.productionGatesEnabled && reviewed.playerWritesEnabled && reviewed.regional.market == .china
    }

    /// AppCompositionRoot glue (kept here for the root's size ratchet): an injected approval always wins; otherwise the
    /// MP-first issuer runs only when `enabled(deployment)`. Fixtures and unconfigured builds keep their nil default.
    static func fallback<Approval>(_ injected: @escaping @MainActor (RuntimeDependencyContext) -> Approval?,
                                   _ deployment: AppCompositionRoot.DeploymentState,
                                   _ issue: @escaping @MainActor (RuntimeDependencyContext) -> Approval?) -> @MainActor (RuntimeDependencyContext) -> Approval? {
        let on = enabled(deployment)
        return { context in injected(context) ?? (on ? issue(context) : nil) }
    }

    static func templateAuthoringRead(_ context: RuntimeDependencyContext) -> OperationEndpointApproval? {
        endpoint(context, paths: templateAuthoringReadPaths)
    }

    static func templateAuthoringSubmit(_ context: RuntimeDependencyContext) -> OperationEndpointApproval? {
        endpoint(context, paths: templateAuthoringSubmitPaths)
    }

    /// Upload-result origins: the API origin plus the deployment's `CYStampImageOrigins` (cover / gallery use the same set).
    static func uploadOrigins(_ context: RuntimeDependencyContext) -> Set<String> {
        RetainedImageOrigin.configured(apiBase: context.baseURL,
            extra: Bundle.main.object(forInfoDictionaryKey: "CYStampImageOrigins") as? String)
    }

    static func storyImage(_ context: RuntimeDependencyContext) -> ProjectStoryImageUploadApproval? {
        guard isSignedInChina(context) else { return nil }
        return try? ProjectStoryImageUploadApproval(baseURL: context.baseURL, namespace: context.session.namespace,
            accountID: context.session.accountID, approvedOrigins: uploadOrigins(context), nativePicker: true)
    }

    static func storyAudio(_ context: RuntimeDependencyContext) -> ProjectStoryAudioUploadApproval? {
        guard isSignedInChina(context) else { return nil }
        return try? ProjectStoryAudioUploadApproval(baseURL: context.baseURL, namespace: context.session.namespace,
            accountID: context.session.accountID, approvedOrigins: uploadOrigins(context), nativePicker: true)
    }

    /// The node photo is a 4:3 JPEG within the retained-image limits. One approval per session identity so the client's
    /// `currentApproval() == approval` check stays true for the whole editor session (the approval carries an id).
    static func nodeImage(_ context: RuntimeDependencyContext) -> ProjectNodeImageUploadApproval? {
        guard isSignedInChina(context) else { return nil }
        let key = identityKey(context)
        if let cached = nodeImageApprovals[key] { return cached }
        guard let policy = try? ProjectNodeImageMediaPolicy(maximumJPEGBytes: RetainedSelectedImage.maximumBytes,
                                                             maximumDimension: RetainedSelectedImage.maximumDimension,
                                                             maximumReferenceBytes: 8192),
              let approval = try? ProjectNodeImageUploadApproval(baseURL: context.baseURL, namespace: context.session.namespace,
                  accountID: context.session.accountID, approvedOrigins: uploadOrigins(context), policy: policy, nativePicker: true)
        else { return nil }
        nodeImageApprovals[key] = approval
        return approval
    }

    /// The professional topic's 竖版封面 (3:4) and 横版封面 gallery (16:9) through `api/common/uploadOSS`, the MP
    /// `uploadOSS` with `bizType` image_3_4 / image_16_9. One JPEG per upload within the retained-image limits. The
    /// policy carries an id, so one approval per session identity keeps the client's `currentApproval() == approval`
    /// check true for the whole editor session.
    static func topicImage(_ context: RuntimeDependencyContext) -> ProjectTopicImageUploadApproval? {
        guard isSignedInChina(context) else { return nil }
        let key = identityKey(context)
        if let cached = topicImageApprovals[key] { return cached }
        let side = UInt64(RetainedSelectedImage.maximumDimension), bytes = UInt64(RetainedSelectedImage.maximumBytes)
        guard let limit = try? ProjectTopicMediaPolicy.KindLimit(kind: .image, mimeTypes: ["image/jpeg"], maximumBytes: bytes,
                                                                maximumWidth: side, maximumHeight: side, maximumPixels: side * side,
                                                                maximumDurationMilliseconds: nil),
              let policy = try? ProjectTopicMediaPolicy(id: UUID(), revision: 1, maximumItems: 1, maximumTotalBytes: bytes,
                                                         mixing: .singleKind, kinds: [limit]),
              let approval = try? ProjectTopicImageUploadApproval(baseURL: context.baseURL, namespace: context.session.namespace,
                  accountID: context.session.accountID, fields: [.cover, .gallery], approvedOrigins: uploadOrigins(context),
                  policy: policy, nativePicker: true)
        else { return nil }
        topicImageApprovals[key] = approval
        return approval
    }

    /// The 16:9 cover of 发布活动 (also a template's cover and question picture) through `api/common/uploadOSS`. The
    /// approval carries an id and is compared with `==`, so one per session identity.
    static func activityCover(_ context: RuntimeDependencyContext) -> ActivityCoverApproval? {
        guard isSignedInChina(context) else { return nil }
        let key = identityKey(context)
        if let cached = activityCoverApprovals[key] { return cached }
        guard let upload = endpoint(context, paths: [ActivityCoverService.path]),
              let approval = try? ActivityCoverApproval(endpoint: upload, revision: UUID(), approvedOrigins: uploadOrigins(context),
                                                       nativePicker: true)
        else { return nil }
        activityCoverApprovals[key] = approval
        return approval
    }

    /// For `AppCompositionRoot.makeSession()`: the session's service and its transport both read this one closure.
    static func activityCoverIssuer(_ deployment: AppCompositionRoot.DeploymentState) -> (RuntimeDependencyContext) -> ActivityCoverApproval? {
        let on = enabled(deployment)
        return { context in on ? activityCover(context) : nil }
    }

    /// 发布者实名登记 for a priced topic (MP fabu step3 `publisherIdentity`): read the status, then register with name,
    /// ID number and consent. Same switch as the topic media above. An injected grant always wins. One stable grant
    /// value per session identity: the gate and the transport compare `current == grants` (the grant carries an id).
    /// The server still checks the account and its role; this build's gate opens it for China accounts only.
    static func publisherIdentity(_ injected: @escaping (RuntimeDependencyContext) -> PublisherIdentityRegistrationGrants,
                                  _ deployment: AppCompositionRoot.DeploymentState) -> (RuntimeDependencyContext) -> PublisherIdentityRegistrationGrants {
        let on = enabled(deployment)
        return { context in
            let given = injected(context)
            guard given.revision == nil, on else { return given }
            return publisherIdentityGrants(context)
        }
    }

    static func publisherIdentityGrants(_ context: RuntimeDependencyContext) -> PublisherIdentityRegistrationGrants {
        guard isSignedInChina(context) else { return .init() }
        let key = identityKey(context)
        if let cached = identityGrants[key] { return cached }
        guard let read = try? OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace,
                  accountID: context.session.accountID, paths: [PublisherIdentityRegistrationWire.statusPath]),
              let register = try? OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace,
                  accountID: context.session.accountID, paths: [PublisherIdentityRegistrationWire.registerPath]) else { return .init() }
        let grants = PublisherIdentityRegistrationGrants(read: read, register: register)
        identityGrants[key] = grants
        return grants
    }

    static func ownedCover(_ context: RuntimeDependencyContext) -> OwnedTopicCoverApproval? {
        guard isSignedInChina(context) else { return nil }
        return try? OwnedTopicCoverApproval(baseURL: context.baseURL, namespace: context.session.namespace,
            accountID: context.session.accountID, operations: ownedCoverOperations, nativePicker: true)
    }

    /// 我的项目 → 模板. Reuses the live lease for the same session; a lapsed or revoked one is replaced.
    static func templateShelf(_ context: RuntimeDependencyContext, now: Date = Date()) -> TemplateShelfReadApproval? {
        guard isSignedInChina(context) else { return nil }
        let key = identityKey(context)
        if let cached = shelfApprovals[key], cached.matches(context, now: now) { return cached }
        shelfApprovals[key]?.revoke()
        guard let fresh = try? TemplateShelfReadApproval(context: context, expiresAt: now.addingTimeInterval(shelfLeaseDuration)) else {
            shelfApprovals[key] = nil
            return nil
        }
        shelfApprovals[key] = fresh
        return fresh
    }

    private static func isSignedInChina(_ context: RuntimeDependencyContext) -> Bool {
        context.market == .china && context.session.accountID > 0 && !context.session.namespace.isEmpty
    }

    private static func identityKey(_ context: RuntimeDependencyContext) -> String {
        "\(context.baseURL.absoluteString)|\(context.session.namespace)|\(context.session.accountID)|\(context.session.epoch)|\(context.role)"
    }

    private static func endpoint(_ context: RuntimeDependencyContext, paths: Set<String>) -> OperationEndpointApproval? {
        guard isSignedInChina(context) else { return nil }
        return try? OperationEndpointApproval(baseURL: context.baseURL, namespace: context.session.namespace,
                                              accountID: context.session.accountID, paths: paths)
    }
}
