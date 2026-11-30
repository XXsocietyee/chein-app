import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

@MainActor private final class K60CreatorApplyRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var replies: [String] = []
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
        return (Data(next.utf8), 200)
    }
}

@MainActor private final class K60CreatorApplyJournal: OperationPendingJournal {
    var records: [String: OperationPendingRecord] = [:]
    func pending(ownerKey: String, targetKey: String) throws -> OperationPendingRecord? { records[ownerKey + targetKey] }
    func write(_ record: OperationPendingRecord) throws { records[record.ownerKey + record.targetKey] = record }
    func clear(_ record: OperationPendingRecord) throws { records.removeValue(forKey: record.ownerKey + record.targetKey) }
}

@MainActor private final class K60CreatorApplyCenterReader: CreatorContentReading {
    let scope = UUID()
    let isConfigured = true
    let isAuthenticated = true
    let isOfflineExample = true
    var centers: [String] = []
    var centerReads = 0
    func center() async throws -> CreatorContentCenter {
        centerReads += 1
        let next = centers.isEmpty ? "{\"applyStatus\":\"not_applied\"}" : centers.removeFirst()
        return try JSONDecoder().decode(CreatorContentCenter.self, from: Data(next.utf8))
    }
    func projects(query: CreatorContentQuery) async throws -> CreatorContentProjectPage { .init(rows: [], total: 0) }
}

/// K60-B API contract pins (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 25):
/// `api/creator/apply` (MP `subpackageMember` creator apply: multipart `creatorName, bio, avatarUrl`, reply
/// `data` = affected rows), `api/community-trust/reports/{id}` (report progress read, `SquareReportService.receipt`),
/// `api/audit/{auditTaskId}/detail` (Core path helper; the sender is App `IMReviewAuditReader`) and
/// `api/external-game/submissions/{id}` (granted path helper with no Core reader). Synthetic hosts and tokens.
@MainActor final class K60CreatorApplyReportAuditContractTests: XCTestCase {
    private func applyClient(_ t: K60CreatorApplyRecorder, granted: Bool = true) throws -> PublisherLifecycleHTTP {
        let config = try APIConfiguration(baseURL: URL(string: "https://creator.example.test/prod-api/")!)
        let session = PublishingSession(namespace: "k60-creator-apply", accountID: 7, epoch: UUID(), role: "member", region: .china)
        let credentials = try PublishingCredentials(session: session, token: "synthetic-creator-token")
        let grant = try OperationEndpointApproval(baseURL: config.baseURL, namespace: "k60-creator-apply", accountID: 7, paths: ["api/creator/apply"])
        return PublisherLifecycleHTTP(configuration: config, transport: t,
                                      grants: granted ? PublisherLifecycleGrants(creatorApplication: grant) : .dormant,
                                      credentials: { credentials })
    }

    private func multipartFields(_ request: URLRequest) -> [String: String] {
        guard let body = request.httpBody, let text = String(data: body, encoding: .utf8) else { return [:] }
        var fields: [String: String] = [:]
        for part in text.components(separatedBy: "Content-Disposition: form-data; name=\"").dropFirst() {
            guard let close = part.range(of: "\"\r\n\r\n") else { continue }
            let key = String(part[part.startIndex..<close.lowerBound])
            let rest = part[close.upperBound...]
            let value = rest.range(of: "\r\n").map { String(rest[rest.startIndex..<$0.lowerBound]) } ?? String(rest)
            fields[key] = value
        }
        return fields
    }

    // MARK: api/creator/apply

    func testCreatorApplyIsMultipartPostWithNameBioAvatarAndRefreshesPendingCenter() async throws {
        let t = K60CreatorApplyRecorder()
        t.replies = ["{\"code\":200,\"msg\":\"申请已提交\",\"data\":1}"]
        let reader = K60CreatorApplyCenterReader()
        reader.centers = ["{\"applyStatus\":\"not_applied\"}", "{\"applyStatus\":\"not_applied\"}",
                          "{\"applyStatus\":\"pending\",\"profile\":{\"creatorName\":\"城隐小队\",\"bio\":\"上海夜游\"}}"]
        let coordinator = CreatorApplicationCoordinator(client: try applyClient(t), reader: reader, journal: K60CreatorApplyJournal())
        let draft = try CreatorApplicationDraft(creatorName: " 城隐小队 ", bio: "上海夜游", avatarURL: "https://cdn.example.test/a.png")
        let review = try await coordinator.prepare(draft)
        let outcome = await coordinator.confirm(review, approved: true)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/prod-api/api/creator/apply")
        XCTAssertNil(request.url?.query)
        XCTAssertTrue(request.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data; boundary=") == true)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-creator-token")
        let fields = multipartFields(request)
        XCTAssertEqual(Set(fields.keys), ["creatorName", "bio", "avatarUrl"])
        XCTAssertEqual(fields["creatorName"], "城隐小队")
        XCTAssertEqual(fields["bio"], "上海夜游")
        XCTAssertEqual(fields["avatarUrl"], "https://cdn.example.test/a.png")
        guard case .submitted(let center?) = outcome else { return XCTFail("expected a refreshed center") }
        XCTAssertEqual(center.status, .pending)
        XCTAssertEqual(center.creatorName, "城隐小队")
        XCTAssertEqual(center.bio, "上海夜游")
    }

    func testCreatorApplyNameOnlySendsOneFieldAndZeroRowsIsNotSaved() async throws {
        let t = K60CreatorApplyRecorder()
        t.replies = ["{\"code\":200,\"data\":0}"]
        let coordinator = CreatorApplicationCoordinator(client: try applyClient(t), reader: K60CreatorApplyCenterReader(), journal: K60CreatorApplyJournal())
        let review = try await coordinator.prepare(try CreatorApplicationDraft(creatorName: "城隐小队", bio: "", avatarURL: nil))
        let outcome = await coordinator.confirm(review, approved: true)
        XCTAssertEqual(outcome, .notSaved)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(Set(multipartFields(request).keys), ["creatorName"])
    }

    func testCreatorApplyRefusalKeepsServerSentence() async throws {
        let t = K60CreatorApplyRecorder()
        t.replies = ["{\"code\":400,\"msg\":\"创作者名称已被使用\"}"]
        let coordinator = CreatorApplicationCoordinator(client: try applyClient(t), reader: K60CreatorApplyCenterReader(), journal: K60CreatorApplyJournal())
        let review = try await coordinator.prepare(try CreatorApplicationDraft(creatorName: "城隐小队"))
        let outcome = await coordinator.confirm(review, approved: true)
        XCTAssertEqual(outcome, .rejected("创作者名称已被使用"))
    }

    func testCreatorApplyWithoutGrantSendsNothing() async throws {
        let t = K60CreatorApplyRecorder()
        let coordinator = CreatorApplicationCoordinator(client: try applyClient(t, granted: false), reader: K60CreatorApplyCenterReader(), journal: K60CreatorApplyJournal())
        let review = try await coordinator.prepare(try CreatorApplicationDraft(creatorName: "城隐小队"))
        let outcome = await coordinator.confirm(review, approved: true)
        XCTAssertEqual(outcome, .notSent)
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/community-trust/reports/{id}

    func testReportDetailIsBareGetOnReportIDAndDecodesStageAndDecision() async throws {
        let t = K60CreatorApplyRecorder()
        t.replies = [#"{"code":200,"data":{"id":9901,"targetType":"CONTENT","targetId":3301,"reasonCode":"SPAM","policyVersion":"2026-10","description":"重复刷屏","stage":"RESOLVED","publicStage":"已处理","decisionSummary":"内容已下架"}}"#]
        let service = SquareReportService(configuration: try APIConfiguration(baseURL: URL(string: "https://trust.example.test/")!),
                                          transport: t, readsEnabled: true)
        let receipt = try await service.receipt(id: 9901, token: "synthetic-trust-token", check: {})
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/community-trust/reports/9901")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "synthetic-trust-token")
        XCTAssertEqual(receipt.id, 9901)
        XCTAssertEqual(receipt.targetType, "CONTENT")
        XCTAssertEqual(receipt.targetID, 3301)
        XCTAssertEqual(receipt.reasonCode, "SPAM")
        XCTAssertEqual(receipt.policyVersion, "2026-10")
        XCTAssertEqual(receipt.stage, "RESOLVED")
        XCTAssertEqual(receipt.publicStage, "已处理")
        XCTAssertEqual(receipt.decisionSummary, "内容已下架")
    }

    func testReportDetailWhileReadsAreOffOrIDIsZeroSendsNothing() async throws {
        let t = K60CreatorApplyRecorder()
        let configuration = try APIConfiguration(baseURL: URL(string: "https://trust.example.test/")!)
        let off = SquareReportService(configuration: configuration, transport: t)
        do {
            _ = try await off.receipt(id: 9901, token: "synthetic-trust-token", check: {})
            XCTFail("reads are off by default")
        } catch {
            XCTAssertEqual(error as? SquareReportFailure, .disabled)
        }
        let on = SquareReportService(configuration: configuration, transport: t, readsEnabled: true)
        do {
            _ = try await on.receipt(id: 0, token: "synthetic-trust-token", check: {})
            XCTFail("id 0 must not be read")
        } catch {
            XCTAssertEqual(error as? SquareReportFailure, .invalid)
        }
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testReportDetailWithoutRequiredStageIsMalformed() async throws {
        let t = K60CreatorApplyRecorder()
        t.replies = [#"{"code":200,"data":{"id":9901,"targetType":"CONTENT","targetId":3301,"reasonCode":"SPAM","policyVersion":"2026-10","description":"重复刷屏"}}"#]
        let service = SquareReportService(configuration: try APIConfiguration(baseURL: URL(string: "https://trust.example.test/")!),
                                          transport: t, readsEnabled: true)
        do {
            _ = try await service.receipt(id: 9901, token: "synthetic-trust-token", check: {})
            XCTFail("a receipt without stage must not decode")
        } catch {
            XCTAssertEqual(error as? SquareReportFailure, .malformed)
        }
    }

    // MARK: api/audit/{auditTaskId}/detail, api/external-game/submissions/{id}

    func testAuditTaskDetailPathIsOneSegmentWithoutQuery() {
        XCTAssertEqual(PlayerContentMPContract.auditTaskDetailPath(auditTaskID: "7781"), "api/audit/7781/detail")
        let url = URL(string: "https://audit.example.test/")!.appendingPathComponent(PlayerContentMPContract.auditTaskDetailPath(auditTaskID: "7781"))
        XCTAssertEqual(url.path, "/api/audit/7781/detail")
        XCTAssertNil(url.query)
    }

    func testExternalGameSubmissionDetailHasAPathHelperOnly() {
        XCTAssertEqual(ExternalGameReviewPaths.detail("4410"), "/api/external-game/submissions/4410")
        XCTAssertEqual(ExternalGameReviewPaths.cancel("4410"), "/api/external-game/submissions/4410/cancel")
        XCTAssertNotEqual(ExternalGameReviewPaths.detail("4410"), ExternalGameReviewPaths.mine)
    }
}
