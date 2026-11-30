import Foundation
import XCTest
@testable import QuestifyCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// K60-B slice 28: the original club post/comment operation family, built from the
/// `api/club/post/operation/` and `api/club/post/operation/comment/` prefixes
/// (`ClubPostOriginalService`, `ClubCommentOriginalService`). Request shape only: the
/// shipped services are dormant (`readsEnabled`/`writesEnabled` default false) and are
/// opened only on this test's own instances.
private final class K60ClubOriginalOpRecorder: HTTPTransport {
    var requests: [URLRequest] = []
    var fact: [String: Any]?
    var loseWriteResponse = false
    var rejectWithCode: Int?
    func send(_ request: URLRequest) async throws -> (Data, Int) {
        requests.append(request)
        var body = try JSONSerialization.jsonObject(with: request.httpBody ?? Data()) as? [String: Any] ?? [:]
        if request.url?.lastPathComponent != "receipt" {
            let kind = body["operationKind"] as? String ?? ""
            let version = body["version"] as? Int ?? 0
            body.removeValue(forKey: "content"); body.removeValue(forKey: "images")
            body.removeValue(forKey: "type"); body.removeValue(forKey: "refType"); body.removeValue(forKey: "refId")
            body["sourceSHA256"] = String(repeating: "b", count: 64)
            if let code = rejectWithCode {
                body["status"] = "REJECTED"; body["rejectedCode"] = code
            } else if kind == "comment" {
                body["status"] = "ACKNOWLEDGED"; body["resultPostId"] = body["postId"]
                body["resultVersion"] = version; body["resultCommentId"] = 41
            } else {
                body["status"] = "ACKNOWLEDGED"
                body["resultPostId"] = kind == "create" ? 88 : body["postId"]
                body["resultVersion"] = version + 1
            }
            fact = body
            if loseWriteResponse { throw URLError(.timedOut) }
        }
        let returned = fact ?? body
        return (try JSONSerialization.data(withJSONObject: ["code": 200, "data": returned]), 200)
    }
}

@MainActor final class K60ClubOriginalOperationContractTests: XCTestCase {
    private let base = URL(string: "https://friend.test")!
    private let identityKeys: Set<String> = ["receiptNamespace", "operationId", "requestId", "operationKind",
                                             "clubId", "postId", "commentId", "version"]

    private func session() throws -> ClubCommunitySession {
        try ClubCommunitySession(identity: .init(accountID: 5, epoch: 1), token: "k60-dummy-token")
    }
    private func sourcePost() throws -> ClubCommunityPost {
        try ClubCommunityPost(json: ["id": 20, "clubId": 10, "authorMemberId": 5, "version": 2, "content": "Night ride recap"])
    }
    private func body(_ request: URLRequest) throws -> [String: Any] {
        let data = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
    }
    private func flow(_ t: K60ClubOriginalOpRecorder, journal: ClubCommunityInMemoryPendingJournal,
                      post: ClubPostOriginalService?, comment: ClubCommentOriginalService?) throws -> ClubCommunityCoordinator {
        let s = try session()
        return ClubCommunityCoordinator(service: .init(baseURL: base, transport: t), currentSession: { s },
                                        refreshEvidence: { $0 }, journal: journal, namespace: { "k60" },
                                        originalPublication: post, originalComment: comment)
    }

    // MARK: api/club/post/operation/create

    func testOriginalPostCreateIsJSONPostWithIdentityContentImagesNoticeAndRef() async throws {
        let t = K60ClubOriginalOpRecorder(), journal = ClubCommunityInMemoryPendingJournal()
        let s = try session()
        let evidence = ClubCommunityEvidence(identity: s.identity, clubID: 10, joined: true, owner: true, administrator: false, post: nil)
        let original = ClubPostOriginalService(baseURL: base, transport: t, readsEnabled: true, writesEnabled: true)
        let c = try flow(t, journal: journal, post: original, comment: nil)
        let ref = ClubPostRefOption(refType: 1, refID: 7701, title: "West Lake Night Walk")
        let review = try await c.prepare(.create(content: "Sunday ride", images: ["a.jpg", "b.jpg"], notice: true, ref: ref), evidence: evidence)
        try await c.confirm(review)
        XCTAssertEqual(c.outcome, .acknowledgedRefreshRequired)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/operation/create")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "k60-dummy-token")
        let fields = try body(request)
        XCTAssertEqual(Set(fields.keys), identityKeys.union(["content", "images", "type", "refType", "refId"]))
        XCTAssertEqual(fields["receiptNamespace"] as? String, "club-post-v1")
        XCTAssertEqual(fields["operationKind"] as? String, "create")
        XCTAssertEqual(fields["operationId"] as? String, review.id.uuidString)
        XCTAssertEqual(fields["clubId"] as? Int, 10)
        XCTAssertEqual(fields["postId"] as? Int, 0)
        XCTAssertEqual(fields["commentId"] as? Int, 0)
        XCTAssertEqual(fields["version"] as? Int, 0)
        XCTAssertEqual(fields["content"] as? String, "Sunday ride")
        XCTAssertEqual(fields["images"] as? String, "a.jpg;b.jpg")
        XCTAssertEqual(fields["type"] as? Int, 2)
        XCTAssertEqual(fields["refType"] as? Int, 1)
        XCTAssertEqual(fields["refId"] as? Int, 7701)
    }

    // MARK: api/club/post/operation/update

    func testOriginalPostEditSendsUpdatePathWithEditKindPostVersionAndOwnRequestID() async throws {
        let t = K60ClubOriginalOpRecorder(), journal = ClubCommunityInMemoryPendingJournal()
        let s = try session()
        let post = try sourcePost()
        let evidence = ClubCommunityEvidence(identity: s.identity, clubID: 10, joined: true, owner: true, administrator: false, post: post)
        let original = ClubPostOriginalService(baseURL: base, transport: t, readsEnabled: true, writesEnabled: true)
        let c = try flow(t, journal: journal, post: original, comment: nil)
        let review = try await c.prepare(.update(content: "Night ride recap, edited", images: [], requestID: "k60-edit-1"), evidence: evidence)
        try await c.confirm(review)
        XCTAssertEqual(c.outcome, .acknowledgedRefreshRequired)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/operation/update")
        let fields = try body(request)
        XCTAssertEqual(Set(fields.keys), identityKeys.union(["content", "images"]))
        XCTAssertEqual(fields["operationKind"] as? String, "edit")
        XCTAssertEqual(fields["requestId"] as? String, "k60-edit-1")
        XCTAssertEqual(fields["postId"] as? Int, 20)
        XCTAssertEqual(fields["version"] as? Int, 2)
        XCTAssertEqual(fields["images"] as? String, "")
        XCTAssertEqual(t.requests.count, 1)
    }

    func testShippedOriginalServicesAreDormant() throws {
        let t = K60ClubOriginalOpRecorder()
        let post = ClubPostOriginalService(baseURL: base, transport: t)
        let comment = ClubCommentOriginalService(baseURL: base, transport: t)
        XCTAssertFalse(post.allowsWrites); XCTAssertFalse(post.allowsAuthoritativeQueries)
        XCTAssertFalse(comment.allowsWrites); XCTAssertFalse(comment.allowsAuthoritativeQueries)
        let readOnly = ClubCommentOriginalService(baseURL: base, transport: t, readsEnabled: false, writesEnabled: true)
        XCTAssertFalse(readOnly.allowsWrites)
        XCTAssertTrue(t.requests.isEmpty)
    }

    // MARK: api/club/post/operation/comment/create

    func testOriginalCommentCreateIsJSONPostWithIdentityAndContentOnly() async throws {
        let t = K60ClubOriginalOpRecorder(), journal = ClubCommunityInMemoryPendingJournal()
        let s = try session()
        let evidence = ClubCommunityEvidence(identity: s.identity, clubID: 10, joined: true, owner: true, administrator: false, post: try sourcePost())
        let original = ClubCommentOriginalService(baseURL: base, transport: t, readsEnabled: true, writesEnabled: true)
        let c = try flow(t, journal: journal, post: nil, comment: original)
        let review = try await c.prepare(.comment("See you at the gate"), evidence: evidence)
        try await c.confirm(review)
        XCTAssertEqual(c.outcome, .acknowledgedRefreshRequired)
        XCTAssertEqual(t.requests.count, 1)
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/club/post/operation/comment/create")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let fields = try body(request)
        XCTAssertEqual(Set(fields.keys), identityKeys.union(["content"]))
        XCTAssertEqual(fields["receiptNamespace"] as? String, "club-post-v1")
        XCTAssertEqual(fields["operationKind"] as? String, "comment")
        XCTAssertEqual(fields["operationId"] as? String, review.id.uuidString)
        XCTAssertEqual(fields["clubId"] as? Int, 10)
        XCTAssertEqual(fields["postId"] as? Int, 20)
        XCTAssertEqual(fields["commentId"] as? Int, 0)
        XCTAssertEqual(fields["version"] as? Int, 2)
        XCTAssertEqual(fields["content"] as? String, "See you at the gate")
        XCTAssertNil(c.pendingRecord(for: evidence))
    }

    func testOriginalCommentRejectionSendsOneWriteAndDoesNotAcknowledge() async throws {
        let t = K60ClubOriginalOpRecorder(), journal = ClubCommunityInMemoryPendingJournal()
        t.rejectWithCode = 4031
        let s = try session()
        let evidence = ClubCommunityEvidence(identity: s.identity, clubID: 10, joined: true, owner: true, administrator: false, post: try sourcePost())
        let original = ClubCommentOriginalService(baseURL: base, transport: t, readsEnabled: true, writesEnabled: true)
        let c = try flow(t, journal: journal, post: nil, comment: original)
        let review = try await c.prepare(.comment("Too late?"), evidence: evidence)
        do { try await c.confirm(review); XCTFail("a REJECTED receipt must not acknowledge") } catch {}
        XCTAssertNotEqual(c.outcome, .acknowledgedRefreshRequired)
        XCTAssertEqual(t.requests.count, 1)
        XCTAssertEqual(t.requests.first?.url?.path, "/api/club/post/operation/comment/create")
    }

    // MARK: api/club/post/operation/comment/receipt

    func testLostCommentWriteRecoversThroughBodyOnlyReceiptWithIdentityKeys() async throws {
        let t = K60ClubOriginalOpRecorder(), journal = ClubCommunityInMemoryPendingJournal()
        t.loseWriteResponse = true
        let s = try session()
        let evidence = ClubCommunityEvidence(identity: s.identity, clubID: 10, joined: true, owner: true, administrator: false, post: try sourcePost())
        let original = ClubCommentOriginalService(baseURL: base, transport: t, readsEnabled: true, writesEnabled: true)
        let first = try flow(t, journal: journal, post: nil, comment: original)
        let review = try await first.prepare(.comment("Lost on the subway"), evidence: evidence)
        do { try await first.confirm(review); XCTFail("lost response must stay unknown") } catch {
            XCTAssertEqual(error as? ClubCommunityFailure, .unknown)
        }
        let pending = try XCTUnwrap(first.pendingRecord(for: evidence))
        XCTAssertEqual(pending.receiptNamespace, "club-post-v1")
        XCTAssertEqual(pending.operationKind, "comment")
        let restarted = try flow(t, journal: journal, post: nil, comment: original)
        let outcome = try await restarted.reconcilePendingOperation(for: evidence)
        XCTAssertEqual(outcome, .acknowledgedRefreshRequired)
        XCTAssertNil(restarted.pendingRecord(for: evidence))
        let receipt = try XCTUnwrap(t.requests.last)
        XCTAssertEqual(receipt.httpMethod, "POST")
        XCTAssertEqual(receipt.url?.path, "/api/club/post/operation/comment/receipt")
        XCTAssertNil(receipt.url?.query)
        let fields = try body(receipt)
        XCTAssertEqual(Set(fields.keys), identityKeys)
        XCTAssertEqual(fields["operationId"] as? String, review.id.uuidString)
        XCTAssertEqual(fields["operationKind"] as? String, "comment")
        XCTAssertNil(fields["content"])
        XCTAssertEqual(t.requests.filter { $0.url?.lastPathComponent == "create" }.count, 1)
    }

    func testCommentReceiptFromAnotherOperationIsStale() async throws {
        let t = K60ClubOriginalOpRecorder()
        let s = try session()
        let evidence = ClubCommunityEvidence(identity: s.identity, clubID: 10, joined: true, owner: true, administrator: false, post: try sourcePost())
        let journal = ClubCommunityInMemoryPendingJournal()
        t.loseWriteResponse = true
        let original = ClubCommentOriginalService(baseURL: base, transport: t, readsEnabled: true, writesEnabled: true)
        let first = try flow(t, journal: journal, post: nil, comment: original)
        let review = try await first.prepare(.comment("Wrong receipt"), evidence: evidence)
        do { try await first.confirm(review); XCTFail("lost response must stay unknown") } catch {}
        let record = try XCTUnwrap(first.pendingRecord(for: evidence))
        var forged = t.fact ?? [:]
        forged["operationId"] = UUID().uuidString
        t.fact = forged
        do {
            _ = try await original.queryOutcome(for: record, session: s, check: {})
            XCTFail("a receipt for another operation must not settle")
        } catch {
            XCTAssertEqual(error as? ClubCommunityFailure, .stale)
        }
    }
}
