import Foundation
import Testing
@testable import Questify

// ui2 publish-topic send: the cover / gallery upload approval and the 发布者实名 grants follow the same switch as the
// other topic-editor media (reviewed China deployment, player writes on, signed in). Offline: no transport is called.

private let topicSendBase = "https://publish-topic-send.test"

@MainActor private func topicSendDeployment(gates: Bool = true, writes: Bool = true) throws -> ReviewedAppDeployment {
    try ReviewedAppDeployment(market: .china, baseURL: topicSendBase, approvedBaseURLs: [.china: [topicSendBase]],
        verifiedCapabilities: [.domesticChinaPhone],
        bundleIdentifier: "test.questify.topicsend1222", realm: "topic-send-1222",
        productionGatesEnabled: gates, playerWritesEnabled: writes)
}

@MainActor private func topicSendContext(_ deployment: ReviewedAppDeployment, account: Int = 7, epoch: UInt64 = 1,
                                         market: RegionalMarket = .china) throws -> RuntimeDependencyContext {
    let session = try PlayExperienceSession(accountID: account, epoch: epoch, namespace: deployment.storageScope.service,
                                            token: "synthetic-topic-send-\(account)", role: "club")
    return RuntimeDependencyContext(market: market, baseURL: URL(string: topicSendBase)!, role: "club", session: session)
}

@MainActor @Test func topicImageApprovalIsIssuedForAReviewedChinaPlayerWriteBuild() throws {
    let d = try topicSendDeployment(), root = AppCompositionRoot(deployment: .reviewed(d)), ctx = try topicSendContext(d)
    let api = try APIConfiguration(baseURL: URL(string: topicSendBase)!)
    let editor = try ProjectEditSession(accountID: 7, epoch: 1, storageNamespace: ctx.session.namespace,
                                        viewerRevision: 1, configurationRevision: 0)
    let approval = try #require(root.projectTopicImageUploadApproval(ctx))
    #expect(approval.matches(configuration: api, session: editor))
    #expect(approval.fields == [.cover, .gallery])
    #expect(approval.nativePicker)
    #expect(approval.approvedOrigins.contains(topicSendBase))
    #expect(approval.policy.maximumItems == 1)
    #expect(approval.policy.kinds.count == 1)
    #expect(approval.policy.kinds.first?.mimeTypes == ["image/jpeg"])
    // The policy carries an id: the same session identity must get the same approval back.
    #expect(root.projectTopicImageUploadApproval(ctx) == approval)
    let other = try topicSendContext(d, account: 7, epoch: 2)
    #expect(root.projectTopicImageUploadApproval(other) != approval)
}

@MainActor @Test func topicImageApprovalStaysOffOutsideTheSwitch() throws {
    let off = try topicSendDeployment(writes: false)
    #expect(AppCompositionRoot(deployment: .reviewed(off)).projectTopicImageUploadApproval(try topicSendContext(off)) == nil)
    let gatesOff = try topicSendDeployment(gates: false)
    #expect(AppCompositionRoot(deployment: .reviewed(gatesOff)).projectTopicImageUploadApproval(try topicSendContext(gatesOff)) == nil)
    let d = try topicSendDeployment()
    #expect(AppCompositionRoot(deployment: .unconfigured).projectTopicImageUploadApproval(try topicSendContext(d)) == nil)
    #expect(MPFirstPublishApprovals.topicImage(try topicSendContext(d, market: .unitedStates)) == nil)
}

@MainActor @Test func injectedTopicImageApprovalWins() throws {
    let d = try topicSendDeployment(), ctx = try topicSendContext(d)
    let injected = try #require(MPFirstPublishApprovals.topicImage(try topicSendContext(d, account: 9)))
    let root = AppCompositionRoot(deployment: .reviewed(d), projectTopicImageUploadApproval: { _ in injected })
    #expect(root.projectTopicImageUploadApproval(ctx) == injected)
}

@MainActor @Test func activityCoverApprovalIsIssuedOncePerSessionForTheUploadOnly() throws {
    let d = try topicSendDeployment(), ctx = try topicSendContext(d)
    let api = try APIConfiguration(baseURL: URL(string: topicSendBase)!)
    let issue = MPFirstPublishApprovals.activityCoverIssuer(.reviewed(d))
    let approval = try #require(issue(ctx))
    #expect(approval.nativePicker)
    #expect(approval.approvedOrigins.contains(topicSendBase))
    #expect(approval.endpoint.paths == ["api/common/uploadOSS"])
    #expect(approval.endpoint.allows(configuration: api, namespace: ctx.session.namespace, accountID: 7, path: ActivityCoverService.path))
    // The approval carries an id and is compared with ==: the same session identity must get the same one back.
    #expect(issue(ctx) == approval)
    #expect(issue(try topicSendContext(d, epoch: 2)) != approval)
}

@MainActor @Test func activityCoverApprovalStaysOffOutsideTheSwitch() throws {
    let off = try topicSendDeployment(writes: false)
    #expect(MPFirstPublishApprovals.activityCoverIssuer(.reviewed(off))(try topicSendContext(off)) == nil)
    let gatesOff = try topicSendDeployment(gates: false)
    #expect(MPFirstPublishApprovals.activityCoverIssuer(.reviewed(gatesOff))(try topicSendContext(gatesOff)) == nil)
    let d = try topicSendDeployment()
    #expect(MPFirstPublishApprovals.activityCoverIssuer(.unconfigured)(try topicSendContext(d)) == nil)
    #expect(MPFirstPublishApprovals.activityCoverIssuer(.reviewed(d))(try topicSendContext(d, market: .unitedStates)) == nil)
}

@MainActor @Test func publisherIdentityGrantsOpenTheStatusReadAndTheRegistrationOnly() throws {
    let d = try topicSendDeployment(), ctx = try topicSendContext(d)
    let api = try APIConfiguration(baseURL: URL(string: topicSendBase)!)
    let issue = MPFirstPublishApprovals.publisherIdentity({ _ in .init() }, .reviewed(d))
    let grants = issue(ctx)
    #expect(grants.revision != nil)
    let read = try #require(grants.read), register = try #require(grants.register)
    #expect(read.allows(configuration: api, namespace: ctx.session.namespace, accountID: 7, path: PublisherIdentityRegistrationWire.statusPath))
    #expect(!read.allows(configuration: api, namespace: ctx.session.namespace, accountID: 7, path: PublisherIdentityRegistrationWire.registerPath))
    #expect(register.allows(configuration: api, namespace: ctx.session.namespace, accountID: 7, path: PublisherIdentityRegistrationWire.registerPath))
    #expect(!register.allows(configuration: api, namespace: ctx.session.namespace, accountID: 8, path: PublisherIdentityRegistrationWire.registerPath))
    // Stable per session identity (the gate compares `current == grants`); a new epoch gets its own grant.
    #expect(issue(ctx) == grants)
    #expect(issue(try topicSendContext(d, epoch: 3)) != grants)
}

@MainActor @Test func publisherIdentityGrantsStayEmptyOutsideTheSwitch() throws {
    let off = try topicSendDeployment(writes: false)
    #expect(MPFirstPublishApprovals.publisherIdentity({ _ in .init() }, .reviewed(off))(try topicSendContext(off)).revision == nil)
    let d = try topicSendDeployment()
    #expect(MPFirstPublishApprovals.publisherIdentity({ _ in .init() }, .unconfigured)(try topicSendContext(d)).revision == nil)
    let us = try topicSendContext(d, market: .unitedStates)
    #expect(MPFirstPublishApprovals.publisherIdentity({ _ in .init() }, .reviewed(d))(us).revision == nil)
}

@MainActor @Test func injectedPublisherIdentityGrantsWin() throws {
    let d = try topicSendDeployment(), ctx = try topicSendContext(d)
    let injected = MPFirstPublishApprovals.publisherIdentityGrants(try topicSendContext(d, account: 21))
    let issue = MPFirstPublishApprovals.publisherIdentity({ _ in injected }, .reviewed(d))
    #expect(issue(ctx) == injected)
}
