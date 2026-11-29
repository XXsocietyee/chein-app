import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the invite landing reads `api/referral/landing/referral` and
/// `api/referral/landing/gift` (`PWaveReader`, catalog row in `JourneyLoopSource.journey`).
/// Receipt `docs/release/receipts/k60-contracts-d-r3.md`, slice 13. Both are reads: neither claims anything.
final class K60ReferralContractTests: XCTestCase {
    private final class ReferralK60Recorder: HTTPTransport, @unchecked Sendable {
        var requests: [URLRequest] = []
        var body = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            return (body, 200)
        }
    }

    private func referralK60Reader(_ recorder: ReferralK60Recorder) throws -> PWaveReader {
        try PWaveReader(configuration: APIConfiguration(baseURL: URL(string: "https://referral.test")!), transport: recorder,
                        endpointClass: .nonProduction, capabilities: PWaveCapability(granted: [.inviteLanding]))
    }

    private func referralK60Envelope(_ data: String) -> Data {
        Data(#"{"code":200,"msg":"ok","data":\#(data)}"#.utf8)
    }

    private func referralK60AssertLandingPost(_ request: URLRequest, path: String, credential: String) throws {
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, path)
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Accept"), "application/json")
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "session-token")
        let data = try XCTUnwrap(request.httpBody)
        let body = try JSONSerialization.jsonObject(with: data) as? [String: String]
        XCTAssertEqual(body, ["token": credential])
    }

    func testReferralLandingIsJSONPostWithTokenOnlyAndDecodesInviterExpiryAndRegistration() async throws {
        let recorder = ReferralK60Recorder()
        recorder.body = referralK60Envelope(#"{"state":"VALID","inviter":{"nickname":"小鹿","avatar":"https://cdn.test/a/7.png"},"target":{"type":"ACTIVITY","id":"88"},"expiresAt":"2026-12-06 23:59:59","registrationState":"NOT_REGISTERED","freeSelfPlay":true,"nextAction":"OPEN_ACTIVITY"}"#)
        let scope = try PWaveSessionScope(accountID: 7, epoch: 1, namespace: "cn")
        let seen = try await referralK60Reader(recorder).referralLanding(credential: "landing-credential", token: "session-token",
                                                                         scope: scope, currentScope: { scope })
        XCTAssertEqual(recorder.requests.count, 1)
        try referralK60AssertLandingPost(recorder.requests[0], path: "/api/referral/landing/referral", credential: "landing-credential")
        guard case .ready(let fact)? = seen.phase else { return XCTFail("expected a ready referral landing") }
        XCTAssertEqual(fact.state, "VALID")
        XCTAssertEqual(fact.inviterNickname, "小鹿")
        XCTAssertEqual(fact.inviterAvatar, "https://cdn.test/a/7.png")
        XCTAssertTrue(fact.targetPresent)
        XCTAssertEqual(fact.expiresAt, "2026-12-06 23:59:59")
        XCTAssertFalse(fact.expiresAtIsUnknown)
        XCTAssertEqual(fact.registrationState, "NOT_REGISTERED")
        XCTAssertFalse(fact.registrationStateIsUnknown)
        XCTAssertEqual(fact.freeSelfPlay, true)
        XCTAssertTrue(fact.freeEntryOpen)
        XCTAssertEqual(fact.nextAction, "OPEN_ACTIVITY")
        XCTAssertEqual(fact.headline, PWaveReferralFact.ordinaryHeadline)
        XCTAssertFalse(fact.performsClaim)
        XCTAssertFalse(fact.drawsGuaranteedSignup)
    }

    func testGiftLandingIsJSONPostWithTokenOnlyAndDecodesStateProductExpiryAndRecipient() async throws {
        let recorder = ReferralK60Recorder()
        recorder.body = referralK60Envelope(#"{"state":"PENDING","product":{"name":"西湖夜游 单人票","cover":"https://cdn.test/p/3.png"},"claimExpiresAt":"2026-12-02 12:00:00","recipientBound":true}"#)
        let scope = try PWaveSessionScope(accountID: 7, epoch: 1, namespace: "cn")
        let seen = try await referralK60Reader(recorder).giftLanding(credential: "gift-credential", token: "session-token",
                                                                     scope: scope, currentScope: { scope })
        XCTAssertEqual(recorder.requests.count, 1)
        try referralK60AssertLandingPost(recorder.requests[0], path: "/api/referral/landing/gift", credential: "gift-credential")
        guard case .ready(let fact)? = seen.phase else { return XCTFail("expected a ready gift landing") }
        XCTAssertEqual(fact.state, "PENDING")
        XCTAssertTrue(fact.productPresent)
        XCTAssertEqual(fact.claimExpiresAt, "2026-12-02 12:00:00")
        XCTAssertFalse(fact.claimExpiresAtIsUnknown)
        XCTAssertEqual(fact.recipientBound, true)
        XCTAssertFalse(fact.reclaimOffered)
        XCTAssertFalse(fact.performsClaim)
    }

    func testLandingCatalogRowsAreJSONPostsOutsideTheMoneySwitch() {
        let referral = JourneyLoopSource.journey(.referral)
        XCTAssertEqual(referral.method, "POST")
        XCTAssertEqual(referral.path, "/api/referral/landing/referral")
        XCTAssertTrue(referral.json)
        XCTAssertFalse(referral.form)
        XCTAssertFalse(referral.money)
        let gift = JourneyLoopSource.journey(.gift)
        XCTAssertEqual(gift.method, "POST")
        XCTAssertEqual(gift.path, "/api/referral/landing/gift")
        XCTAssertTrue(gift.json)
        XCTAssertFalse(gift.money)
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/referral/landing/referral"))
        XCTAssertNil(ReleaseMoneyWriteSwitch.kind(for: "/api/referral/landing/gift"))
    }

    func testLandingWithoutTheInviteGrantSendsNothing() async throws {
        let recorder = ReferralK60Recorder()
        let reader = try PWaveReader(configuration: APIConfiguration(baseURL: URL(string: "https://referral.test")!), transport: recorder,
                                     endpointClass: .nonProduction, capabilities: PWaveCapability(granted: []))
        let scope = try PWaveSessionScope(accountID: 7, epoch: 1, namespace: "cn")
        let seen = try await reader.giftLanding(credential: "gift-credential", token: "session-token", scope: scope, currentScope: { scope })
        XCTAssertNil(seen.phase)
        XCTAssertTrue(recorder.requests.isEmpty)
    }
}
