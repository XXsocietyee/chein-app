#if DEBUG
import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for `api/us/auth/*` (receipt `docs/release/receipts/k60-contracts-d-r3.md`).
/// Uses the DEBUG offline-deployment seam and the synthetic `USAppleFixtures`; production stays gated.
@MainActor final class K60USAuthContractTests: XCTestCase {
    private final class USRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var reply = Data()
        func send(_ request: URLRequest) async throws -> (Data, Int) { requests.append(request); return (reply, 200) }
    }

    private func usService(_ t: USRecorder) throws -> USAppleService {
        USAppleService(offlineDeployment: try USAppleFixtures.deployment(), transport: t)
    }

    func testAppleChallengeIsPostWithEmptyObjectAndDecodesChallenge() async throws {
        let t = USRecorder()
        t.reply = Data(USAppleFixtures.challengeJSON.utf8)
        let challenge = try await usService(t).challenge()
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/us/auth/apple/challenges")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.httpBody, Data("{}".utf8))
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        XCTAssertEqual(challenge.challengeId, USAppleFixtures.challengeID)
        XCTAssertEqual(challenge.rawNonce, USAppleFixtures.rawNonce)
        XCTAssertEqual(challenge.state, USAppleFixtures.state)
        XCTAssertEqual(challenge.expiresIn, 300)
        XCTAssertEqual(challenge.market, "US")
        XCTAssertEqual(challenge.provider, "apple")
    }

    func testAppleExchangeIsPostWithChallengeStateTokenAndDecodesAccount() async throws {
        let t = USRecorder()
        t.reply = Data(USAppleFixtures.successJSON.utf8)
        let result = try await usService(t).exchange(challengeId: USAppleFixtures.challengeID, state: USAppleFixtures.state,
                                                     identityToken: "fixture.jwt.token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/us/auth/apple/exchange")
        let body = try XCTUnwrap(request.httpBody)
        let object = try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        XCTAssertEqual(Set(object.keys), ["challengeId", "state", "identityToken"])
        XCTAssertEqual(result.token, "synthetic-session")
        XCTAssertEqual(result.account.id, 7)
        XCTAssertEqual(result.account.nickname, "Fixture")
        XCTAssertEqual(result.account.role, "player")
        XCTAssertEqual(result.account.userType, 1)
    }

    func testSessionIsBearerGetWithoutQueryAndDecodesRealmAccount() async throws {
        let t = USRecorder()
        t.reply = Data(USAppleFixtures.sessionJSON.utf8)
        let proof = try await usService(t).currentAccount(token: "synthetic-session")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "GET")
        XCTAssertEqual(request.url?.path, "/api/us/auth/session")
        XCTAssertNil(request.url?.query)
        XCTAssertNil(request.httpBody)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer synthetic-session")
        XCTAssertEqual(proof.market, .unitedStates)
        XCTAssertEqual(proof.realm, "fixture-US")
        XCTAssertEqual(proof.account.id, 7)
        XCTAssertEqual(proof.account.nickname, "Protected")
        XCTAssertEqual(proof.account.avatar, "")
    }
}
#endif
