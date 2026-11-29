import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/workshop/creator/{pending-packages,public-theme-use}/*`
/// (receipt `docs/release/receipts/k60-contracts-d-r3.md`). Each test drives the real Core service through a
/// recording transport with its own default-absent deployment grant, pins method, path and exact JSON body keys,
/// and decodes a realistic fixture with the real model type. Writes go through the dedicated mutation seam of the
/// recording transport only; nothing is sent and no switch changes.
@MainActor final class K60WorkshopCreatorContractTests: XCTestCase {
    typealias Pending = WorkshopCreatorPendingCoreTests
    typealias Consent = WorkshopCreatorConsentTests

    @MainActor private final class K60CreatorRecorder: HTTPTransport, WorkshopCreatorPendingMutationTransport, WorkshopCreatorConsentMutationTransport {
        let context: RuntimeDependencyContext
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        init(_ context: RuntimeDependencyContext) { self.context = context }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { return (Data("{\"code\":500}".utf8), 200) }
            return replies.removeFirst()
        }
        func sendWorkshopCreatorPendingAuthor(_ request: URLRequest, authorization: WorkshopCreatorPendingAuthorization) async throws -> (Data, Int) {
            try authorization.consume(request, context: context, revision: authorization.revision)
            return try await send(request)
        }
        func sendWorkshopCreatorConsent(_ request: URLRequest, authorization: WorkshopCreatorConsentDispatchAuthorization) async throws -> (Data, Int) {
            try authorization.consume(request, context: context, revision: authorization.revision)
            return try await send(request)
        }
    }

    private func k60CreatorContext() throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://creator-k60.test/native")!, role: "player",
                                 session: try .init(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic-test-7", role: "player"))
    }

    private func k60CreatorBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func k60AssertCreatorPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Pragma"), "no-cache")
    }

    private func k60PendingService(_ recorder: K60CreatorRecorder, context: RuntimeDependencyContext) throws -> WorkshopCreatorPendingService {
        let author = try WorkshopCreatorPendingAuthorApproval(context: context, expiresAt: .distantFuture)
        let list = try WorkshopCreatorPendingListApproval(context: context, expiresAt: .distantFuture)
        let detail = try WorkshopCreatorPendingDetailApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        return WorkshopCreatorPendingService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                             author: author, list: list, detail: detail,
                                             currentAuthor: { author }, currentList: { list }, currentDetail: { detail },
                                             now: { Pending.now })
    }

    private func k60ConsentService(_ recorder: K60CreatorRecorder, context: RuntimeDependencyContext) throws -> WorkshopCreatorConsentService {
        let read = try WorkshopCreatorConsentReadApproval(context: context, expiresAt: .distantFuture)
        let write = try WorkshopCreatorConsentWriteApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        return WorkshopCreatorConsentService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                             read: read, write: write, currentRead: { read }, currentWrite: { write })
    }

    private func k60Envelope(_ value: [String: Any]) throws -> (Data, Int) {
        (try JSONSerialization.data(withJSONObject: ["code": 200, "data": value], options: .sortedKeys), 200)
    }

    // MARK: api/workshop/creator/pending-packages/{author,list,detail}

    func testPendingAuthorIsJSONPostWithTwentyOneCommandFieldsThroughMutationSeam() async throws {
        let context = try k60CreatorContext()
        let recorder = K60CreatorRecorder(context)
        recorder.replies = [try k60Envelope(try Pending.metadataJSON())]
        let service = try k60PendingService(recorder, context: context)
        let command = try Pending.command()
        let confirmation = WorkshopCreatorPendingConfirmation(command: command, lifetime: WorkshopCreatorConsentLifetime(current: { true }))
        let metadata = try await service.author(confirmation)

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        k60AssertCreatorPost(request, path: "api/workshop/creator/pending-packages/author")
        XCTAssertEqual(request.httpBody, try command.data())
        let body = try k60CreatorBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "sourceTemplateId", "expectedTemplateHash", "expectedPackageContentHash", "termsDocument",
                                        "commercialUse", "adaptation", "translation", "allowedRegions", "buyerKinds", "themeLimit", "merchantLimit",
                                        "runLimit", "priceMinor", "currency", "expiresAt", "useDuration", "updates", "redistribution",
                                        "copyrightOwnership", "acquisition"])
        XCTAssertEqual(body["requestId"] as? String, Pending.requestId)
        XCTAssertEqual(body["sourceTemplateId"] as? Int, 91)
        XCTAssertEqual(body["currency"] as? String, "CNY")
        XCTAssertEqual(metadata.targetId, Pending.targetId)
        XCTAssertEqual(metadata.revision, Pending.revision)
        XCTAssertEqual(metadata.sourceTemplateId, 91)
        XCTAssertEqual(metadata.moduleId, "member-template:91")
        XCTAssertEqual(metadata.termsVersion, "creator-terms:\(Pending.targetId)")
        XCTAssertEqual(metadata.createdAt, "2026-10-06T11:59:00.123456Z")
    }

    func testPendingListIsJSONPostWithSourceTemplateAndCursorAndDecodesProposals() async throws {
        let context = try k60CreatorContext()
        let recorder = K60CreatorRecorder(context)
        let page: [String: Any] = ["schema": "w18-creator-pending-package-list-v1", "sourceTemplateId": 91,
                                   "items": [try Pending.metadataJSON()], "hasMore": false, "nextCursor": NSNull()]
        recorder.replies = [try k60Envelope(page)]
        let service = try k60PendingService(recorder, context: context)
        let value = try await service.list(sourceTemplateId: 91, afterTargetId: nil, lifetime: WorkshopCreatorConsentLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertCreatorPost(request, path: "api/workshop/creator/pending-packages/list")
        let body = try k60CreatorBody(request)
        XCTAssertEqual(Set(body.keys).isSubset(of: ["sourceTemplateId", "afterTargetId"]), true)
        XCTAssertEqual(body["sourceTemplateId"] as? Int, 91)
        XCTAssertEqual(value.sourceTemplateId, 91)
        XCTAssertFalse(value.hasMore)
        XCTAssertNil(value.nextCursor)
        let item = try XCTUnwrap(value.items.first)
        XCTAssertEqual(item.targetId, Pending.targetId)
        XCTAssertEqual(item.versionId, "creator-package:\(Pending.targetId):\(Pending.revision)")
        XCTAssertEqual(item.offerVersion, "creator-offer:\(Pending.targetId):\(Pending.revision)")
        XCTAssertTrue(item.isUnexpired(now: Pending.now))
    }

    func testPendingDetailIsJSONPostWithTargetAndRevisionAndDecodesOfferTerms() async throws {
        let context = try k60CreatorContext()
        let recorder = K60CreatorRecorder(context)
        recorder.replies = [try k60Envelope(try Pending.detailJSON())]
        let service = try k60PendingService(recorder, context: context)
        let value = try await service.detail(sourceTemplateId: 91, targetId: Pending.targetId, expectedRevision: Pending.revision,
                                             lifetime: WorkshopCreatorConsentLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertCreatorPost(request, path: "api/workshop/creator/pending-packages/detail")
        let body = try k60CreatorBody(request)
        XCTAssertEqual(Set(body.keys), ["sourceTemplateId", "targetId", "expectedRevision"])
        XCTAssertEqual(body["targetId"] as? String, Pending.targetId)
        XCTAssertEqual(body["expectedRevision"] as? String, Pending.revision)
        XCTAssertEqual(value.metadata.targetId, Pending.targetId)
        XCTAssertEqual(value.termsDocument, Pending.document)
        XCTAssertEqual(value.omittedPlanningMetadata, ["players"])
        XCTAssertEqual(value.textFields["title"], "Synthetic original")
        XCTAssertEqual(value.proposedOffer.seller.kind, "INDIVIDUAL")
        XCTAssertEqual(value.proposedOffer.seller.entityId, 7)
    }

    // MARK: api/workshop/creator/public-theme-use/{preview,status,declare}

    func testConsentPreviewIsJSONPostWithSourceTemplateIDOnlyAndDecodesPackageText() async throws {
        let context = try k60CreatorContext()
        let recorder = K60CreatorRecorder(context)
        recorder.replies = [try k60Envelope(try Consent.previewJSON())]
        let service = try k60ConsentService(recorder, context: context)
        let value = try await service.preview(sourceTemplateId: 91, lifetime: WorkshopCreatorConsentLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        k60AssertCreatorPost(request, path: "api/workshop/creator/public-theme-use/preview")
        XCTAssertEqual(request.httpBody, Data("{\"sourceTemplateId\":91}".utf8))
        XCTAssertEqual(value.sourceTemplateId, 91)
        XCTAssertEqual(value.templateHash, String(repeating: "a", count: 64))
        XCTAssertEqual(value.disclosureVersion, WorkshopCreatorDisclosure.version)
        XCTAssertEqual(value.omittedPlanningMetadata, ["categoryId", "players"])
        XCTAssertEqual(value.textFields["merchantGuide"], "逐字保留\n第二行")
        XCTAssertEqual(value.textFields["questionAnswer"], "Answer")
    }

    func testConsentStatusIsJSONPostWithRequestIDOnlyAndDecodesRecordedReceipt() async throws {
        let context = try k60CreatorContext()
        let recorder = K60CreatorRecorder(context)
        let command = try WorkshopCreatorDeclarationCommand(preview: Consent.preview(), target: Consent.target(),
                                                            requestId: "00000000-0000-4000-8000-0000000000aa")
        recorder.replies = [try k60Envelope(Consent.receipt(command))]
        let service = try k60ConsentService(recorder, context: context)
        let value = try await service.status(command: command, lifetime: WorkshopCreatorConsentLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertCreatorPost(request, path: "api/workshop/creator/public-theme-use/status")
        XCTAssertEqual(request.httpBody, Data("{\"requestId\":\"00000000-0000-4000-8000-0000000000aa\"}".utf8))
        guard case .recorded(let receipt) = value else { return XCTFail("Expected a recorded receipt") }
        XCTAssertEqual(receipt.sourceTemplateId, 91)
        XCTAssertEqual(receipt.offerVersion, "offer-v1")
        XCTAssertEqual(receipt.termsVersion, "terms-v1")
        XCTAssertEqual(receipt.declaredAt, "2026-10-06T12:00:00.123456Z")
        XCTAssertEqual(receipt.consentReference.scope, "BUYER_OWN_PUBLISHED_THEMES")
        XCTAssertEqual(receipt.consentReference.creatorMemberId, 7)
        XCTAssertEqual(receipt.consentReference.moduleId, "synthetic-package")
    }

    func testConsentDeclareIsJSONPostWithThirteenFieldsAndThreeAcknowledgementsThroughMutationSeam() async throws {
        let context = try k60CreatorContext()
        let recorder = K60CreatorRecorder(context)
        let command = try WorkshopCreatorDeclarationCommand(preview: Consent.preview(), target: Consent.target(),
                                                            requestId: "00000000-0000-4000-8000-0000000000ab")
        recorder.replies = [try k60Envelope(Consent.receipt(command))]
        let service = try k60ConsentService(recorder, context: context)
        let confirmation = WorkshopCreatorConsentConfirmation(command: command, lifetime: WorkshopCreatorConsentLifetime(current: { true }))
        let receipt = try await service.declare(confirmation)

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        k60AssertCreatorPost(request, path: "api/workshop/creator/public-theme-use/declare")
        XCTAssertEqual(request.httpBody, try command.data())
        let body = try k60CreatorBody(request)
        XCTAssertEqual(Set(body.keys), ["requestId", "sourceTemplateId", "expectedTemplateHash", "expectedPackageContentHash", "moduleId",
                                        "versionId", "offerVersion", "termsVersion", "termsDocumentHash", "displayedScopeHash",
                                        "acknowledgeExactTextPackage", "allowUseInBuyersOwnPublishedThemes", "prohibitPackageResaleAndRedistribution"])
        XCTAssertEqual(body["acknowledgeExactTextPackage"] as? Bool, true)
        XCTAssertEqual(body["prohibitPackageResaleAndRedistribution"] as? Bool, true)
        XCTAssertEqual(receipt.consentReference.consentId, "00000000-0000-4000-8000-000000000001")
        XCTAssertEqual(receipt.disclosureHash, WorkshopCreatorDisclosure.hash)
    }
}
