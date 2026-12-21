#if DEBUG
import XCTest
import CryptoKit
@testable import Questify

final class StudioDirectoryTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let id = UUID(), nonce = UUID(), work = UUID()
    private let digest = String(repeating: "a", count: 64)

    private func launch(_ capabilities: [String] = StudioDirectoryRoute.supported,
                        revision: Int = 2, team: Int = 90) -> StudioDirectoryRoute.Launch {
        .init(workId: work, revision: revision, teamId: team, requestId: nonce, capabilities: capabilities)
    }

    @MainActor func testSigningPreflightPassesTheInnerTransportOnlyForExactApprovedTestRequest() throws {
        let request = try StudioDirectoryRoute.signing.request(baseURL: base, token: "unit")
        let prior = TestHostOnlyRouteAdmission.testHostActive
        defer { TestHostOnlyRouteAdmission.testHostActive = prior }
        TestHostOnlyRouteAdmission.testHostActive = true
        XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        try TestHostOnlyRouteAdmission.$studioRequest.withValue(request) {
            try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request)
            var altered = request
            altered.httpMethod = "POST"
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(altered))
            TestHostOnlyRouteAdmission.testHostActive = false
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
        }
    }

    func testReadRoutesAreCanonicalAndTrialCannotAliasOtherStatuses() throws {
        let reads: [(StudioDirectoryRoute, String)] = [
            (.trial(id), "trial/status?submissionId=\(id)"),
            (.review(id), "public-review/status?submissionId=\(id)"),
            (.pointer(id), "directory/status?submissionId=\(id)"),
            (.catalog, "catalog"),
            (.signing, "directory/signing"),
            (.browse("CN", nil), "directory/list?region=CN"),
            (.browse("CN-310000", 78), "directory/list?region=CN-310000&beforeId=78"),
            (.history(id, nil), "directory/history?submissionId=\(id)"),
            (.history(id, 12), "directory/history?submissionId=\(id)&beforeRevision=12")
        ]
        let prefix = base.appendingPathComponent("api/studio/").absoluteString
        for (route, path) in reads {
            var request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url?.absoluteString, prefix + path)
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertNil(request.httpBody)
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            request.httpMethod = "POST"
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        var request = try StudioDirectoryRoute.trial(id).request(baseURL: base, token: "unit")
        for wrong in ["directory/signing?teamId=1", "releases/signing", "trial/status?workId=\(id)", "trial/status?submissionId=\(id)&submissionId=\(id)",
                      "trial/status?submissionId=\(id)#", "trial/status?submissionId=\(id)&owner=1",
                      "trial/status?submissionId=bad", "trial/list?region=CN",
                      "directory/list?region=CN&beforeId=01", "directory/history?beforeRevision=2&submissionId=\(id)"] {
            request.url = URL(string: prefix + wrong)
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base), wrong)
        }
        for bad in [StudioDirectoryRoute.history(id, Int.max), .history(id, 0), .browse("CN", -1),
                    .browse("CN-１２３４５６", nil), .browse("CN&owner=1", nil)] {
            XCTAssertThrowsError(try bad.request(baseURL: base, token: "unit"))
        }
    }

    func testSignerPreflightAllowsUnsignedInvitesOnlyWhenNeitherSideConfigured() throws {
        let key = Curve25519.Signing.PrivateKey()
        let pin = key.publicKey.rawRepresentation.base64EncodedString()
        let wrong = Curve25519.Signing.PrivateKey().publicKey.rawRepresentation.base64EncodedString()
        let unsigned = StudioSigningReadiness(proof: "unsigned")
        XCTAssertTrue(unsigned.accepts(pin: nil, publicLaunch: false))
        XCTAssertFalse(unsigned.accepts(pin: nil, publicLaunch: true))
        XCTAssertFalse(unsigned.accepts(pin: pin, publicLaunch: false))
        XCTAssertFalse(unsigned.accepts(pin: "", publicLaunch: false))
        let result = try key.signature(for: Data("chein.studio.test.signer.v1".utf8)).base64EncodedString()
        let proof = StudioSigningReadiness(proof: result)
        for isPublic in [true, false] {
            XCTAssertTrue(proof.accepts(pin: pin, publicLaunch: isPublic))
            XCTAssertFalse(proof.accepts(pin: wrong, publicLaunch: isPublic))
            XCTAssertFalse(proof.accepts(pin: nil, publicLaunch: isPublic))
            XCTAssertFalse(StudioSigningReadiness(proof: "").accepts(pin: nil, publicLaunch: isPublic))
            let other = try key.signature(for: Data("different".utf8)).base64EncodedString()
            XCTAssertFalse(StudioSigningReadiness(proof: other).accepts(pin: pin, publicLaunch: isPublic))
        }
    }

    func testOnlyExactTestMutationsAndNoPrivateSubmissionInPublicLaunch() throws {
        let writes: [(StudioDirectoryRoute, String, Set<String>)] = [
            (.apply(.init(submissionId: id, digest: digest, grantId: 5, expectedReviewId: 0,
                          materialsAuthorized: true, privacyAuthorized: true, requestId: nonce)),
             "public-review/apply", ["submissionId", "digest", "grantId", "expectedReviewId",
                                      "materialsAuthorized", "privacyAuthorized", "requestId"]),
            (.withdraw(.init(submissionId: id, reviewId: 7, expectedStatus: .approved, requestId: nonce)),
             "public-review/withdraw", ["submissionId", "reviewId", "expectedStatus", "requestId"]),
            (.change(.init(submissionId: id, digest: digest, expectedRevision: 0, reviewId: 7, rollout: 10,
                           region: "CN", reason: "初次上架", requestId: nonce)),
             "directory/change", ["submissionId", "digest", "expectedRevision", "reviewId", "rollout",
                                  "region", "reason", "requestId"]),
            (.launch(launch()), "directory/launch", ["workId", "revision", "teamId", "requestId", "capabilities"])
        ]
        for (route, path, keys) in writes {
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/" + path))
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            let bytes = try XCTUnwrap(request.httpBody)
            let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
            XCTAssertEqual(Set(fields.keys), keys)
            XCTAssertEqual(fields["requestId"] as? String, nonce.uuidString)
            var altered = request
            altered.httpBody = Data(bytes.dropLast()) + Data(#","owner":7}"#.utf8)
            XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: base))
            altered = request
            altered.httpShouldHandleCookies = true
            XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: base))
            altered = request
            altered.setValue(nil, forHTTPHeaderField: "Authorization")
            XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: base))
            altered = request
            altered.setValue("text/plain", forHTTPHeaderField: "Content-Type")
            XCTAssertFalse(StudioRemoteRoute.accepts(altered, baseURL: base))
        }
        let request = try StudioRemoteRoute.launchPublic(launch()).request(baseURL: base, token: "unit")
        XCTAssertEqual(request.httpBody, try StudioDirectoryRoute.launch(launch()).request(baseURL: base, token: "unit").httpBody)
        XCTAssertEqual(request.url, base.appendingPathComponent("api/studio/directory/launch"))
        var mixed = request
        mixed.httpBody = try StudioRemoteRoute.launch(id, 90, nonce).request(baseURL: base, token: "unit").httpBody
        XCTAssertFalse(StudioRemoteRoute.accepts(mixed, baseURL: base))
    }

    func testCapabilitiesAndOwnerConsentsCannotBeInvented() {
        let supported = StudioDirectoryRoute.supported
        XCTAssertEqual(supported.count, 58)
        XCTAssertEqual(supported, Set(supported).sorted())
        let bad: [StudioDirectoryRoute] = [
            .launch(launch(Array(supported.reversed()))), .launch(launch([])),
            .launch(launch(supported + ["remote.script@1"])), .launch(launch(revision: Int.max)),
            .launch(launch(team: 0)), .launch(launch(revision: 0)),
            .apply(.init(submissionId: id, digest: digest, grantId: 5, expectedReviewId: 0,
                         materialsAuthorized: true, privacyAuthorized: false, requestId: nonce)),
            .withdraw(.init(submissionId: id, reviewId: 7, expectedStatus: .rejected, requestId: nonce)),
            .change(.init(submissionId: id, digest: digest, expectedRevision: 0, reviewId: 7, rollout: 10,
                          region: "CN", reason: "版本\n说明", requestId: nonce))
        ]
        for route in bad { XCTAssertThrowsError(try route.request(baseURL: base, token: "unit")) }
    }

    func testCatalogOnlyShowsValidScopedCardsAndAllowsEmptyFilteredPages() {
        let card = StudioDirectoryPage.Card(workId: work, revision: 11, version: 2, title: "电台", scenes: 4,
                                            region: "CN-310000", topicId: 33, activityId: 5)
        let page = StudioDirectoryPage(items: [card], nextBeforeId: 77)
        XCTAssertTrue(page.matches(region: "CN-310000", before: 78))
        XCTAssertFalse(page.matches(region: "CN-310000", before: 77))
        XCTAssertFalse(page.matches(region: "CN-110000", before: nil))
        XCTAssertFalse(page.matches(region: "CN", before: nil))
        XCTAssertFalse(StudioDirectoryPage(items: [card, card], nextBeforeId: nil).matches(region: "CN-310000", before: nil))
        XCTAssertTrue(StudioDirectoryPage(items: [], nextBeforeId: 77).matches(region: "CN", before: 78))
    }
}
#endif
