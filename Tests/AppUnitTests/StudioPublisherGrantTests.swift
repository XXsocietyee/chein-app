#if DEBUG
import XCTest
@testable import Questify

final class StudioPublisherGrantTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let applied: Int64 = 1_800_000_000_000
    private let deadline: Int64 = 1_802_592_000_000

    private func grant(_ status: StudioPublisherGrant.Status, id: Int = 17,
                       registered: Bool = true, reason: String = "") -> StudioPublisherGrant {
        .init(grantId: status == .none ? 0 : id, status: status, identityRegistered: registered, reason: reason,
              appliedAt: status == .none ? nil : applied,
              expiresAt: [.active, .expired, .revoked].contains(status) ? deadline : nil)
    }

    func testOnlyCanonicalMemberRoutesNeverAcceptIdentityClaimsOrSubmissionWithdrawals() throws {
        let id = UUID()
        let cases: [(StudioPublisherGrantRoute, String, Set<String>)] = [
            (.status, "status", []),
            (.apply(.init(requestId: id, accepted: true, expectedGrantId: 0)), "apply",
             ["requestId", "accepted", "expectedGrantId"]),
            (.withdraw(.init(requestId: id, grantId: 17, expectedStatus: .pending)), "withdraw",
             ["requestId", "grantId", "expectedStatus"])
        ]
        for (route, path, keys) in cases {
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/publisher/" + path))
            XCTAssertEqual(request.httpMethod, path == "status" ? "GET" : "POST")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            var invalid = request
            invalid.url = URL(string: try XCTUnwrap(request.url).absoluteString + "?owner=17")
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            invalid = request
            invalid.httpMethod = path == "status" ? "POST" : "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            invalid = request
            invalid.setValue(nil, forHTTPHeaderField: "Authorization")
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            invalid = request
            invalid.url = base.appendingPathComponent("api/studio/submissions/" + path)
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            invalid = request
            if path == "status" {
                XCTAssertNil(request.httpBody)
                invalid.httpBody = Data("{}".utf8)
            } else {
                let body = try XCTUnwrap(request.httpBody)
                XCTAssertEqual(try route.request(baseURL: base, token: "unit").httpBody, body)
                let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
                XCTAssertEqual(Set(fields.keys), keys)
                XCTAssertEqual(fields["requestId"] as? String, id.uuidString)
                if path == "withdraw" { XCTAssertEqual(fields["expectedStatus"] as? String, "PENDING") }
                invalid.httpBody = Data(body.dropLast()) + Data(#","identityRegistered":true}"#.utf8)
            }
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
        }
    }

    func testRegistrationAndExplicitConsentAreRequiredAndReapplicationUsesLatestGrant() throws {
        let fresh = grant(.none), rejected = grant(.rejected)
        let first = StudioPublisherGrantRoute.apply(.init(requestId: UUID(), accepted: true, expectedGrantId: 0))
        let redo = StudioPublisherGrantRoute.apply(.init(requestId: UUID(), accepted: true, expectedGrantId: 17))
        XCTAssertFalse(first.allowed(after: nil))
        XCTAssertFalse(first.allowed(after: grant(.none, registered: false)))
        XCTAssertTrue(first.accepts(grant(.pending), after: fresh))
        XCTAssertFalse(first.accepts(fresh, after: fresh))
        XCTAssertFalse(first.allowed(after: rejected))
        XCTAssertFalse(redo.allowed(after: grant(.active)))
        XCTAssertFalse(redo.allowed(after: grant(.pending)))
        for prior in [rejected, grant(.revoked), grant(.withdrawn), grant(.expired)] {
            XCTAssertTrue(redo.allowed(after: prior))
            XCTAssertFalse(redo.accepts(grant(.pending), after: prior))
            XCTAssertTrue(redo.accepts(grant(.pending, id: 18), after: prior))
        }
        for invalid in [StudioPublisherGrantRoute.apply(.init(requestId: UUID(), accepted: false, expectedGrantId: 0)),
                        .apply(.init(requestId: UUID(), accepted: true, expectedGrantId: -1)),
                        .withdraw(.init(requestId: UUID(), grantId: 0, expectedStatus: .pending)),
                        .withdraw(.init(requestId: UUID(), grantId: 17, expectedStatus: .expired))] {
            XCTAssertThrowsError(try invalid.request(baseURL: base, token: "unit"))
        }
    }

    func testPendingWithdrawalCannotBeReinterpretedAsRevokingActiveGrant() {
        let cancel = StudioPublisherGrantRoute.withdraw(.init(requestId: UUID(), grantId: 17, expectedStatus: .pending))
        let revoke = StudioPublisherGrantRoute.withdraw(.init(requestId: UUID(), grantId: 17, expectedStatus: .active))
        XCTAssertTrue(cancel.accepts(grant(.withdrawn), after: grant(.pending)))
        XCTAssertFalse(cancel.allowed(after: grant(.active)))
        XCTAssertFalse(cancel.accepts(grant(.revoked), after: grant(.pending)))
        XCTAssertFalse(revoke.allowed(after: grant(.pending)))
        XCTAssertTrue(revoke.accepts(grant(.revoked), after: grant(.active)))
        XCTAssertFalse(revoke.accepts(grant(.active), after: grant(.active)))
        XCTAssertFalse(revoke.allowed(after: grant(.active, id: 18)))
        XCTAssertFalse(grant(.active).follows(grant(.revoked)))
        XCTAssertFalse(grant(.pending).follows(grant(.active)))
        XCTAssertFalse(grant(.active, id: 16).follows(grant(.pending)))
        XCTAssertTrue(grant(.expired).follows(grant(.active)))
    }

    func testExpiryUsesMillisecondsAndLossOfRegistrationDoesNotDisplayAnActiveGrant() throws {
        let before = StudioPublisherGrant.date(deadline - 1)
        let cutoff = Date(timeIntervalSince1970: 1_802_592_000)
        XCTAssertTrue(grant(.active).active(at: before))
        XCTAssertFalse(grant(.active).active(at: cutoff))
        XCTAssertFalse(grant(.active, registered: false).active(at: before))
        XCTAssertTrue(grant(.active).description(at: cutoff).contains("期限"))
        XCTAssertTrue(grant(.revoked).description(at: before).contains("撤销"))
        XCTAssertTrue(grant(.expired).description(at: cutoff).contains("到期"))
        XCTAssertFalse(grant(.pending, id: 0).valid)
        XCTAssertFalse(grant(.none, reason: "unexpected").valid)
        XCTAssertFalse(grant(.rejected, reason: String(repeating: "🌈", count: 201)).valid)
        let malformed = StudioPublisherGrant(grantId: 17, status: .active, identityRegistered: true,
                                            reason: "", appliedAt: applied, expiresAt: nil)
        XCTAssertFalse(malformed.valid)
        XCTAssertFalse(malformed.active(at: before))
        let unsupported = Data(#"{"grantId":17,"status":"PUBLIC","identityRegistered":true,"reason":""}"#.utf8)
        XCTAssertThrowsError(try JSONDecoder().decode(StudioPublisherGrant.self, from: unsupported))
    }
}
#endif
