import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/workshop/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Each test drives the real Core service through a recording transport with its separate deployment
/// approval, pins the method, path and exact body field names, and decodes a realistic fixture with the
/// real model type. Approvals stay default-off in the app; nothing here changes a switch.
@MainActor final class K60WorkshopContractTests: XCTestCase {
    typealias PF = WorkshopProfessionalFixture

    @MainActor private final class K60WorkshopRecorder: HTTPTransport, WorkshopPaidProfessionalMutationTransport, WorkshopPaidInstallMutationTransport {
        let context: RuntimeDependencyContext
        var requests: [URLRequest] = []
        var replies: [(Data, Int)] = []
        init(_ context: RuntimeDependencyContext) { self.context = context }
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            guard !replies.isEmpty else { return (Data("{\"code\":500}".utf8), 200) }
            return replies.removeFirst()
        }
        func sendWorkshopPaidProfessional(_ request: URLRequest, authorization: WorkshopPaidProfessionalDispatchAuthorization) async throws -> (Data, Int) {
            try authorization.consume(request, context: context, revision: authorization.approvalRevision)
            return try await send(request)
        }
        func sendWorkshopPaidInstall(_ request: URLRequest, authorization: WorkshopPaidInstallDispatchAuthorization) async throws -> (Data, Int) {
            try authorization.consume(request, context: context, revision: authorization.approvalRevision)
            return try await send(request)
        }
    }

    private func k60Envelope(_ value: [String: Any]) throws -> (Data, Int) {
        (try JSONSerialization.data(withJSONObject: ["code": 200, "data": value], options: .sortedKeys), 200)
    }

    private func k60JSONBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func k60FormBody(_ request: URLRequest) throws -> [String] {
        let body = try XCTUnwrap(request.httpBody)
        let text = try XCTUnwrap(String(data: body, encoding: .utf8))
        return text.split(separator: "&").map { String($0.split(separator: "=").first ?? "") }
    }

    private func k60PaidContext() throws -> RuntimeDependencyContext {
        RuntimeDependencyContext(market: .china, baseURL: URL(string: "https://workshop-k60.test/native")!, role: "player",
                                 session: try .init(accountID: 7, epoch: 1, namespace: "synthetic", token: "synthetic-test-7", role: "player"))
    }

    // MARK: api/workshop/owned/package

    func testOwnedPackageIsFormPostWithClaimIDAndDecodesFrozenTerms() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        recorder.replies = [try WorkshopOwnedTestData.response(WorkshopPackageTestData.object())]
        let approval = try WorkshopOwnedPackageReadApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        let service = WorkshopOwnedPackageService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                                  approval: approval, currentApproval: { approval })
        let value = try await service.read(claimId: "synthetic-claim", lifetime: WorkshopOwnedReadLifetime())

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path.hasSuffix("api/workshop/owned/package"), true)
        XCTAssertEqual(request.url?.path, "/native/api/workshop/owned/package")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(try k60FormBody(request), ["claim_id"])
        XCTAssertEqual(request.httpBody, Data("claim_id=synthetic-claim".utf8))

        XCTAssertEqual(value.claimId, "synthetic-claim")
        XCTAssertEqual(value.availability, .metadataOnly)
        XCTAssertEqual(value.checkedAt, "2026-10-05T00:00:00Z")
        let info = try XCTUnwrap(value.packageInfo)
        XCTAssertEqual(info.versionLabel, "fixture-v1")
        XCTAssertEqual(info.validUntil, "2026-11-04T00:00:00Z")
        XCTAssertEqual(info.termsVersion, "terms-1")
        XCTAssertEqual(info.commercialUse, .prohibited)
        XCTAssertEqual(info.adaptation, .bindResourcesOnly)
        XCTAssertEqual(info.translation, .allowed)
        XCTAssertEqual(info.allowedRegions, ["fixture-region"])
        XCTAssertEqual(info.themeLimit.maximum, 1)
        XCTAssertEqual(info.merchantLimit.maximum, 0)
        XCTAssertEqual(info.runLimit.unlimited, true)
        XCTAssertEqual(info.requiredBindingCount, 0)
    }

    // MARK: api/workshop/owned/list, api/workshop/owned/detail

    private func k60OwnedService(_ recorder: K60WorkshopRecorder, context: RuntimeDependencyContext) throws -> WorkshopOwnedService {
        let approval = try WorkshopOwnedReadApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        return WorkshopOwnedService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                    approval: approval, currentApproval: { approval })
    }

    func testOwnedListIsFormPostWithEmptyBodyAndDecodesClaims() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        recorder.replies = [try WorkshopOwnedTestData.response(WorkshopOwnedTestData.page())]
        let page = try await k60OwnedService(recorder, context: context).list(lifetime: WorkshopOwnedReadLifetime())
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path.hasSuffix("api/workshop/owned/list"), true)
        XCTAssertEqual(request.url?.path, "/native/api/workshop/owned/list")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.httpBody?.count ?? 0, 0)
        XCTAssertEqual(page.metadata.availability, .freeClaimsOnly)
        XCTAssertEqual(page.hasMore, false)
        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.claimId, "synthetic-claim")
        XCTAssertEqual(first.acquiredAt, "2026-10-04T00:00:00Z")
        XCTAssertEqual(first.validUntil, "2026-11-04T00:00:00.123456Z")
        XCTAssertEqual(first.storedStatus, .active)
        XCTAssertEqual(first.status, .active)
        XCTAssertEqual(first.publicationStatus, .listed)
    }

    func testOwnedDetailIsFormPostWithClaimIDAndDecodesItem() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        recorder.replies = [try WorkshopOwnedTestData.response(WorkshopOwnedTestData.detail(item: WorkshopOwnedTestData.item(publication: "RETIRED")))]
        let detail = try await k60OwnedService(recorder, context: context).detail(claimId: "synthetic-claim", lifetime: WorkshopOwnedReadLifetime())
        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/workshop/owned/detail")
        XCTAssertEqual(try k60FormBody(request), ["claim_id"])
        XCTAssertEqual(request.httpBody, Data("claim_id=synthetic-claim".utf8))
        XCTAssertEqual(detail.metadata.checkedAt, "2026-10-05T00:00:00.123456789Z")
        XCTAssertEqual(detail.item?.claimId, "synthetic-claim")
        XCTAssertEqual(detail.item?.publicationStatus, .retired)
    }

    // MARK: api/workshop/v2/purchased/installed-text/detail

    func testInstalledTextDetailIsFormPostWithLicenseAndRequestIDAndDecodesMemberText() async throws {
        let context = try k60PaidContext()
        let recorder = K60WorkshopRecorder(context)
        recorder.replies = [(try WorkshopPaidTextFixture.envelope(), 200)]
        let approval = try WorkshopPaidInstalledTextApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        let service = WorkshopPaidInstalledTextService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                                       approval: approval, currentApproval: { approval })
        let reference = try WorkshopPaidTextFixture.reference()
        let text = try await service.detail(reference, lifetime: WorkshopPaidInstalledTextLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path.hasSuffix("api/workshop/v2/purchased/installed-text/detail"), true)
        XCTAssertEqual(request.url?.path, "/native/api/workshop/v2/purchased/installed-text/detail")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(try k60FormBody(request), ["license_id", "request_id"])
        XCTAssertEqual(request.httpBody, Data("license_id=WKO_0000000000000000000000000000000b&request_id=\(WorkshopPaidTextFixture.requestID)".utf8))

        XCTAssertTrue(text.matches(reference))
        XCTAssertEqual(text.licenseID, "WKO_0000000000000000000000000000000b")
        XCTAssertEqual(text.installedFields["title"], " 原文🙂 ")
        XCTAssertEqual(text.installedFields["questionName"], " Q? ")
        XCTAssertEqual(text.installedFields["questionAnswer"], " A ")
        XCTAssertEqual(text.installedFields["hint1"], "一")
        XCTAssertEqual(text.installedFields["hint2"], "二")
        XCTAssertEqual(text.installedFields["answerReveal"], "答案")
    }

    // MARK: api/workshop/purchased/professional-*

    private struct K60ProfessionalHarness {
        let recorder: K60WorkshopRecorder
        let service: WorkshopPaidProfessionalService
    }

    private func k60Professional() throws -> K60ProfessionalHarness {
        let context = try k60PaidContext()
        let recorder = K60WorkshopRecorder(context)
        let read = try WorkshopPaidProfessionalReadApproval(context: context, expiresAt: .distantFuture)
        let write = try WorkshopPaidProfessionalWriteApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        let service = WorkshopPaidProfessionalService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                                      readApproval: read, currentReadApproval: { read },
                                                      writeApproval: write, currentWriteApproval: { write })
        return K60ProfessionalHarness(recorder: recorder, service: service)
    }

    private func k60AssertProfessionalPost(_ request: URLRequest, path: String, keys: Set<String>,
                                           file: StaticString = #filePath, line: UInt = #line) throws {
        XCTAssertEqual(request.httpMethod, "POST", file: file, line: line)
        XCTAssertEqual(request.url?.path, "/native/" + path, file: file, line: line)
        XCTAssertNil(request.url?.query, file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=utf-8", file: file, line: line)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-test-7", file: file, line: line)
        let body = try k60JSONBody(request)
        XCTAssertEqual(Set(body.keys), keys, file: file, line: line)
    }

    private let k60License = "WKO_0000000000000000000000000000000b"

    func testProfessionalTargetsListIsJSONPostWithLicenseAndDecodesTargets() async throws {
        let h = try k60Professional()
        h.recorder.replies = [try k60Envelope(["schema": "w18-owned-professional-topic-targets-v1",
                                               "scope": "INDIVIDUAL_CONTENT_OWNER_AND_PUBLISHER_METADATA_ONLY",
                                               "licenseId": k60License, "checkedAt": PF.instant, "items": [PF.target],
                                               "hasMore": false, "nextBeforeTopicId": NSNull()])]
        let page = try await h.service.targets(licenseId: k60License, before: 900, lifetime: WorkshopPaidProfessionalLifetime(current: { true }))
        let request = try XCTUnwrap(h.recorder.requests.first)
        try k60AssertProfessionalPost(request, path: "api/workshop/purchased/professional-targets/list", keys: ["licenseId", "beforeTopicId"])
        let body = try k60JSONBody(request)
        XCTAssertEqual(body["beforeTopicId"] as? Int, 900)
        XCTAssertEqual(page.licenseId, k60License)
        XCTAssertEqual(page.checkedAt, PF.instant)
        XCTAssertEqual(page.hasMore, false)
        XCTAssertNil(page.nextBeforeTopicId)
        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.topicId, 501)
        XCTAssertEqual(first.name, "Synthetic city target")
        XCTAssertEqual(first.productType, 1)
        XCTAssertEqual(first.routeConfigVersion, 4)
        XCTAssertEqual(first.mode, .city)
        XCTAssertEqual(first.ownerModeFingerprint, String(repeating: "d", count: 64))
    }

    func testProfessionalTargetDetailIsJSONPostWithLicenseAndTopicAndDecodesTarget() async throws {
        let h = try k60Professional()
        h.recorder.replies = [try k60Envelope(PF.target)]
        let target = try await h.service.target(licenseId: k60License, topicId: 501, lifetime: WorkshopPaidProfessionalLifetime(current: { true }))
        let request = try XCTUnwrap(h.recorder.requests.first)
        try k60AssertProfessionalPost(request, path: "api/workshop/purchased/professional-targets/detail", keys: ["licenseId", "topicId"])
        let body = try k60JSONBody(request)
        XCTAssertEqual(body["topicId"] as? Int, 501)
        XCTAssertEqual(body["licenseId"] as? String, k60License)
        XCTAssertEqual(target.topicId, 501)
        XCTAssertEqual(target.mode, .city)
        XCTAssertEqual(target.routeConfigVersion, 4)
    }

    func testProfessionalOperationStatusIsJSONPostWithRequestIDOnlyAndDecodesCreation() async throws {
        let h = try k60Professional()
        let command = try PF.command()
        h.recorder.replies = [try k60Envelope(PF.operation(command, state: "CREATED"))]
        let operation = try await h.service.history(command: command, lifetime: WorkshopPaidProfessionalLifetime(current: { true }))
        let request = try XCTUnwrap(h.recorder.requests.first)
        try k60AssertProfessionalPost(request, path: "api/workshop/purchased/professional-operations/status", keys: ["requestId"])
        let body = try k60JSONBody(request)
        XCTAssertEqual(body["requestId"] as? String, command.requestId)
        XCTAssertEqual(operation.requestId, command.requestId)
        XCTAssertEqual(operation.state, .created)
        XCTAssertEqual(operation.safeToReplace, false)
        XCTAssertEqual(operation.commandHash, command.commandHash)
        XCTAssertEqual(operation.createdAt, PF.instant)
        XCTAssertNil(operation.rejectionCode)
        XCTAssertEqual(operation.creation?.templateId, 700)
        XCTAssertEqual(operation.creation?.targetTopicId, command.targetTopicId)
        XCTAssertEqual(operation.creation?.state, .committed)
    }

    func testProfessionalOperationHistoryIsJSONPostWithLicenseAndCursorAndDecodesReferences() async throws {
        let h = try k60Professional()
        let command = try PF.command()
        let cursor = String(repeating: "c", count: 64)
        h.recorder.replies = [try k60Envelope(["schema": "w18-paid-professional-operation-history-v1",
                                               "scope": "OWNER_OPERATION_INTENT_REFERENCES_ONLY",
                                               "licenseId": k60License, "items": [try PF.record(command)],
                                               "scannedCount": 1, "hasMore": false, "nextBeforeOperationKey": NSNull()])]
        let page = try await h.service.operations(licenseId: k60License, before: cursor, lifetime: WorkshopPaidProfessionalLifetime(current: { true }))
        let request = try XCTUnwrap(h.recorder.requests.first)
        try k60AssertProfessionalPost(request, path: "api/workshop/purchased/professional-operations/history", keys: ["licenseId", "beforeOperationKey"])
        let body = try k60JSONBody(request)
        XCTAssertEqual(body["beforeOperationKey"] as? String, cursor)
        XCTAssertEqual(page.licenseId, k60License)
        XCTAssertEqual(page.scannedCount, 1)
        XCTAssertEqual(page.hasMore, false)
        XCTAssertNil(page.nextBeforeOperationKey)
        let first = try XCTUnwrap(page.items.first)
        XCTAssertEqual(first.operationKey, String(repeating: "a", count: 64))
        XCTAssertEqual(first.commandHash, command.commandHash)
        XCTAssertEqual(first.command, command)
    }

    func testProfessionalOperationSubmitIsJSONPostWithFullCommandThroughMutationTransport() async throws {
        let h = try k60Professional()
        let command = try PF.command()
        h.recorder.replies = [try k60Envelope(PF.operation(command, state: "CREATED"))]
        let confirmation = WorkshopPaidProfessionalConfirmation(command: command, lifetime: WorkshopPaidProfessionalLifetime(current: { true }), purpose: .create)
        let operation = try await h.service.submit(confirmation)
        let request = try XCTUnwrap(h.recorder.requests.first)
        try k60AssertProfessionalPost(request, path: "api/workshop/purchased/professional-operations/submit",
                                      keys: ["schema", "requestId", "installationRequestId", "licenseId", "moduleId", "purchasedVersionId",
                                             "contentHash", "termsHash", "componentHash", "ownedDraftId", "currentDraftRevision",
                                             "currentDraftPayloadHash", "targetTopicId", "targetOwnerModeFingerprint", "confirmedMode"])
        XCTAssertEqual(request.httpBody, try command.wireData())
        let body = try k60JSONBody(request)
        XCTAssertEqual(body["confirmedMode"] as? String, "CITY_ORIENTATION")
        XCTAssertEqual(operation.state, .created)
        XCTAssertEqual(operation.creation?.templateId, 700)
    }

    func testProfessionalOperationCancelIsJSONPostWithSameCommandAndDecodesCancelled() async throws {
        let h = try k60Professional()
        let command = try PF.command()
        h.recorder.replies = [try k60Envelope(PF.operation(command, state: "CANCELLED"))]
        let confirmation = WorkshopPaidProfessionalConfirmation(command: command, lifetime: WorkshopPaidProfessionalLifetime(current: { true }), purpose: .cancel)
        let operation = try await h.service.cancel(confirmation)
        let request = try XCTUnwrap(h.recorder.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/workshop/purchased/professional-operations/cancel")
        XCTAssertEqual(request.httpBody, try command.wireData())
        XCTAssertEqual(operation.state, .cancelled)
        XCTAssertEqual(operation.safeToReplace, true)
        XCTAssertNil(operation.creation)
    }

    // MARK: api/workshop/v2/purchased/{list,detail}

    private static let k60LicenseID = "WKO_0000000000000000000000000000000b"

    private func k60PurchasedService(_ recorder: K60WorkshopRecorder, context: RuntimeDependencyContext) throws -> WorkshopPurchasedService {
        let approval = try WorkshopPurchasedReadApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        return WorkshopPurchasedService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                        approval: approval, currentApproval: { approval })
    }

    private func k60AssertPurchasedFormPost(_ request: URLRequest, path: String) {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/" + path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/x-www-form-urlencoded; charset=utf-8")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Cache-Control"), "no-store")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Pragma"), "no-cache")
    }

    func testPurchasedV2ListIsFormPostWithOptionalCursorAndDecodesLicenseTerms() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        recorder.replies = [try k60Envelope(WorkshopPurchasedTestData.page()), try k60Envelope(WorkshopPurchasedTestData.page())]
        let service = try k60PurchasedService(recorder, context: context)
        let first = try await service.list(before: nil, lifetime: WorkshopPurchasedReadLifetime())
        let older = try await service.list(before: 900, lifetime: WorkshopPurchasedReadLifetime())

        XCTAssertEqual(recorder.requests.count, 2)
        let firstRequest = try XCTUnwrap(recorder.requests.first)
        k60AssertPurchasedFormPost(firstRequest, path: "api/workshop/v2/purchased/list")
        XCTAssertEqual(firstRequest.httpBody, Data())
        let cursorRequest = try XCTUnwrap(recorder.requests.last)
        k60AssertPurchasedFormPost(cursorRequest, path: "api/workshop/v2/purchased/list")
        XCTAssertEqual(try k60FormBody(cursorRequest), ["before_order_line_id"])
        XCTAssertEqual(cursorRequest.httpBody, Data("before_order_line_id=900".utf8))

        XCTAssertEqual(first.checkedAt, "2026-10-05T00:00:00Z")
        XCTAssertFalse(first.hasMore)
        XCTAssertNil(first.nextBeforeOrderLineId)
        XCTAssertEqual(older.items.count, 1)
        let item = try XCTUnwrap(first.items.first)
        XCTAssertEqual(item.licenseId, Self.k60LicenseID)
        XCTAssertEqual(item.moduleId, "11")
        XCTAssertEqual(item.purchasedVersionId, "synthetic-version")
        XCTAssertEqual(item.acquiredAt, "2026-10-05T00:00:00Z")
        XCTAssertEqual(item.termsVersion, "terms-1")
        XCTAssertEqual(item.status, .active)
        XCTAssertEqual(item.commercialUse, .prohibited)
        XCTAssertEqual(item.adaptation, .localAdaptation)
        XCTAssertEqual(item.translation, .prohibited)
        XCTAssertEqual(item.allowedRegions, ["110101"])
        XCTAssertEqual(item.themeLimit.maximum, 1)
        XCTAssertEqual(item.merchantLimit.maximum, 0)
        XCTAssertEqual(item.runLimit.maximum, 0)
        XCTAssertFalse(item.permitsPurchase)
    }

    func testPurchasedV2DetailIsFormPostWithLicenseIDAndDecodesItem() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        recorder.replies = [try k60Envelope(WorkshopPurchasedTestData.detail())]
        let service = try k60PurchasedService(recorder, context: context)
        let value = try await service.detail(licenseId: Self.k60LicenseID, lifetime: WorkshopPurchasedReadLifetime())

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        k60AssertPurchasedFormPost(request, path: "api/workshop/v2/purchased/detail")
        XCTAssertEqual(try k60FormBody(request), ["license_id"])
        XCTAssertEqual(request.httpBody, Data("license_id=\(Self.k60LicenseID)".utf8))
        XCTAssertEqual(value.item.licenseId, Self.k60LicenseID)
        XCTAssertEqual(value.item.contentHash, String(repeating: "a", count: 64))
        XCTAssertEqual(value.item.termsHash, String(repeating: "b", count: 64))
        XCTAssertEqual(value.checkedAt, "—")
    }

    // MARK: api/workshop/v2/purchased/install/{targets,history,status,submit}

    private static let k60InstallTarget: [String: Any] = ["targetDraftId": 91, "targetRevision": 1, "businessType": "MEMBER_TEMPLATE",
                                                          "targetPayloadHash": String(repeating: "c", count: 64), "title": "Synthetic target"]

    private func k60InstallCommand() throws -> WorkshopPaidInstallCommand {
        let item: WorkshopPurchasedItem = try WorkshopPurchasedTestData.decode(WorkshopPurchasedTestData.item)
        let targetData = try JSONSerialization.data(withJSONObject: Self.k60InstallTarget, options: .sortedKeys)
        let target = try WorkshopPaidInstallWire.decode(WorkshopPaidInstallTarget.self, data: targetData)
        return try WorkshopPaidInstallCommand(item: item, target: target, region: "110101", commercialUse: false,
                                              requestID: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!)
    }

    private func k60InstallOutcome(_ command: WorkshopPaidInstallCommand, state: String) throws -> [String: Any] {
        var value = try XCTUnwrap(try JSONSerialization.jsonObject(with: command.wireData()) as? [String: Any])
        let installed = state == "INSTALLED_PRIVATE_DRAFT"
        value["schema"] = "workshop-private-draft-install-outcome-v2"
        value["state"] = state
        value["mode"] = "PRIVATE_COPY"
        value["holdDeadline"] = "2026-10-05T00:05:00Z"
        value["ownedDraftId"] = installed ? 101 as Any : NSNull()
        value["installedAt"] = installed ? "2026-10-05T00:00:01Z" as Any : NSNull()
        value["professionalTemplateStatus"] = "MATERIALIZATION_REQUIRED"
        value["published"] = false
        value["executable"] = false
        return value
    }

    private func k60InstallService(_ recorder: K60WorkshopRecorder, context: RuntimeDependencyContext) throws -> WorkshopPaidInstallService {
        let approval = try WorkshopPaidInstallApproval(context: context, expiresAt: .distantFuture)
        let lease = ContentDraftSessionLease(context: context, current: { context })
        return WorkshopPaidInstallService(api: try APIConfiguration(baseURL: context.baseURL), transport: recorder, lease: lease,
                                          approval: approval, currentApproval: { approval })
    }

    func testInstallTargetsIsFormPostWithLicenseAndDraftCursorAndDecodesMemberTemplates() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        let page: [String: Any] = ["schema": "workshop-targets-v2", "scope": "INDIVIDUAL", "checkedAt": "2026-10-05T00:00:00Z",
                                   "items": [Self.k60InstallTarget], "hasMore": false]
        recorder.replies = [try k60Envelope(page)]
        let service = try k60InstallService(recorder, context: context)
        let value = try await service.targets(licenseId: Self.k60LicenseID, before: 120, lifetime: WorkshopPaidInstallLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        k60AssertPurchasedFormPost(request, path: "api/workshop/v2/purchased/install/targets")
        XCTAssertEqual(try k60FormBody(request), ["license_id", "before_draft_id"])
        XCTAssertEqual(request.httpBody, Data("license_id=\(Self.k60LicenseID)&before_draft_id=120".utf8))
        XCTAssertEqual(value.checkedAt, "2026-10-05T00:00:00Z")
        XCTAssertFalse(value.hasMore)
        XCTAssertNil(value.nextBeforeDraftId)
        let target = try XCTUnwrap(value.items.first)
        XCTAssertEqual(target.targetDraftId, 91)
        XCTAssertEqual(target.targetRevision, 1)
        XCTAssertEqual(target.businessType, "MEMBER_TEMPLATE")
        XCTAssertEqual(target.title, "Synthetic target")
        XCTAssertEqual(target.targetPayloadHash, String(repeating: "c", count: 64))
    }

    func testInstallHistoryIsFormPostWithLicenseAndCommandCursorAndDecodesOutcomes() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        let command = try k60InstallCommand()
        let page: [String: Any] = ["schema": "workshop-install-history-v2", "scope": "INDIVIDUAL", "checkedAt": "2026-10-05T00:00:00Z",
                                   "items": [try k60InstallOutcome(command, state: "INSTALLED_PRIVATE_DRAFT")], "hasMore": false]
        recorder.replies = [try k60Envelope(page)]
        let service = try k60InstallService(recorder, context: context)
        let value = try await service.history(licenseId: Self.k60LicenseID, before: 40, lifetime: WorkshopPaidInstallLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertPurchasedFormPost(request, path: "api/workshop/v2/purchased/install/history")
        XCTAssertEqual(try k60FormBody(request), ["license_id", "before_command_key"])
        XCTAssertEqual(request.httpBody, Data("license_id=\(Self.k60LicenseID)&before_command_key=40".utf8))
        XCTAssertEqual(value.checkedAt, "2026-10-05T00:00:00Z")
        XCTAssertNil(value.nextBeforeCommandKey)
        let outcome = try XCTUnwrap(value.items.first)
        XCTAssertEqual(outcome.requestId, "00000000-0000-4000-8000-000000000001")
        XCTAssertEqual(outcome.state, .installed)
        XCTAssertEqual(outcome.ownedDraftId, 101)
        XCTAssertEqual(outcome.installedAt, "2026-10-05T00:00:01Z")
        XCTAssertEqual(outcome.holdDeadline, "2026-10-05T00:05:00Z")
        XCTAssertEqual(outcome.command?.planningRegion, "110101")
        XCTAssertEqual(outcome.command?.targetDraftId, 91)
    }

    func testInstallStatusIsFormPostWithRequestIDOnlyAndDecodesReservedHold() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        let command = try k60InstallCommand()
        recorder.replies = [try k60Envelope(try k60InstallOutcome(command, state: "RESERVED"))]
        let service = try k60InstallService(recorder, context: context)
        let value = try await service.status(command: command, lifetime: WorkshopPaidInstallLifetime(current: { true }))

        let request = try XCTUnwrap(recorder.requests.first)
        k60AssertPurchasedFormPost(request, path: "api/workshop/v2/purchased/install/status")
        XCTAssertEqual(try k60FormBody(request), ["request_id"])
        XCTAssertEqual(request.httpBody, Data("request_id=00000000-0000-4000-8000-000000000001".utf8))
        XCTAssertEqual(value.state, .reserved)
        XCTAssertFalse(value.state.terminal)
        XCTAssertNil(value.ownedDraftId)
        XCTAssertNil(value.installedAt)
        XCTAssertEqual(value.holdDeadline, "2026-10-05T00:05:00Z")
    }

    func testInstallSubmitIsJSONPostWithFullCommandThroughMutationTransport() async throws {
        let context = try WorkshopOwnedTestData.context()
        let recorder = K60WorkshopRecorder(context)
        let command = try k60InstallCommand()
        recorder.replies = [try k60Envelope(try k60InstallOutcome(command, state: "INSTALLED_PRIVATE_DRAFT"))]
        let service = try k60InstallService(recorder, context: context)
        let confirmation = WorkshopPaidInstallConfirmation(command: command, lifetime: WorkshopPaidInstallLifetime(current: { true }))
        let outcome = try await service.submit(confirmation)

        let request = try XCTUnwrap(recorder.requests.first)
        XCTAssertEqual(recorder.requests.count, 1)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/native/api/workshop/v2/purchased/install/submit")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json; charset=utf-8")
        XCTAssertEqual(request.httpBody, try command.wireData())
        let body = try k60JSONBody(request)
        XCTAssertEqual(Set(body.keys), ["schema", "requestId", "licenseId", "moduleId", "purchasedVersionId", "contentHash", "termsHash",
                                        "targetDraftId", "targetRevision", "businessType", "targetPayloadHash", "planningRegion", "commercialUse"])
        XCTAssertEqual(body["schema"] as? String, "workshop-private-draft-install-command-v2")
        XCTAssertEqual(body["commercialUse"] as? Bool, false)
        XCTAssertEqual(outcome.state, .installed)
        XCTAssertEqual(outcome.ownedDraftId, 101)
    }

    // MARK: legacy v1 api/workshop/purchased/{list,detail,install,installed-text/detail} (catalog pin)

    func testLegacyPurchasedV1PathsAreTrueGapsWithoutAProductionMapping() {
        // G7-routes (a1fc77109): ApiWorkshopController.legacy() answers list/detail/installed-text/detail (409 upgrade
        // required) but maps no bare /purchased/install, so that row is .missing; the other three stay catalog keys.
        // Release route review 12-22 (#823): the three served paths left the gap table, only install is still a true gap.
        let marks: [String: ChinaReviewedRouteMark] = [
            "/api/workshop/purchased/list": .liveInProduction, "/api/workshop/purchased/detail": .liveInProduction,
            "/api/workshop/purchased/install": .missing, "/api/workshop/purchased/installed-text/detail": .liveInProduction
        ]
        for path in ["/api/workshop/purchased/list", "/api/workshop/purchased/detail",
                     "/api/workshop/purchased/install", "/api/workshop/purchased/installed-text/detail"] {
            XCTAssertEqual(ChinaReviewedRouteCapability.mark(for: path), marks[path], path)
            let mapping = RePoint10Routes.mapping(for: path)
            XCTAssertEqual(mapping?.status, path == "/api/workshop/purchased/install" ? .trueGap : nil, path)
            XCTAssertNil(mapping?.productionPath, path)
            XCTAssertNil(mapping?.productionMethod, path)
            XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: path), path)
        }
        // The bare prefix is never a route of its own.
        XCTAssertFalse(ChinaReviewedRouteCapability.admitsChinaProductionCall("/api/workshop/purchased"))
    }
}
