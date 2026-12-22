import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import QuestifyCore

/// K60-B API contract pins for the external-game play leftovers (receipt `docs/release/receipts/k60-contracts-r3.md`, slice 20):
/// approved catalog detail → signed package download, and the signed session result.
/// Drives `ExternalGameReviewClient` through a recording transport. No paid order is sent (money switch).
final class K60ExternalGamePlayContractTests: XCTestCase {
    private final class PlayRecorder: HTTPTransport {
        var requests: [URLRequest] = []
        var replies: [String] = []
        func send(_ request: URLRequest) async throws -> (Data, Int) {
            requests.append(request)
            let next = replies.isEmpty ? "{\"code\":500}" : replies.removeFirst()
            return (Data(next.utf8), 200)
        }
    }

    private func client(_ t: PlayRecorder) throws -> ExternalGameReviewClient {
        let configuration = try APIConfiguration(baseURL: URL(string: "https://example.test/")!)
        return ExternalGameReviewClient(configuration: configuration, transport: t, nowMillis: { 1_700_000_000_000 }, entropy: { "k60play1" })
    }

    private func queryNames(_ request: URLRequest) -> Set<String> {
        guard let url = request.url, let parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return [] }
        return Set((parts.queryItems ?? []).map(\.name))
    }

    private func jsonBody(_ request: URLRequest) throws -> [String: Any] {
        let body = try XCTUnwrap(request.httpBody)
        return try XCTUnwrap(try JSONSerialization.jsonObject(with: body) as? [String: Any])
    }

    private func envelope(_ data: String) -> String { "{\"code\":200,\"msg\":\"ok\",\"data\":" + data + "}" }

    private let playSha = String(repeating: "c", count: 64)

    private func detailJSON() -> String {
        envelope("{\"submissionId\":\"9\",\"gameId\":\"rpg.one\",\"version\":\"1.2.0\",\"name\":\"Lantern Riddles\",\"author\":\"阿青\","
            + "\"summary\":\"Solve riddles at five lanterns\",\"contentRating\":\"ALL\",\"permissions\":[\"haptic\"],\"allowedDomains\":[],"
            + "\"sha256\":\"" + playSha + "\",\"monetization\":\"NONE\",\"packageBytes\":204800,\"fileCount\":12,"
            + "\"downloadPath\":\"/api/external-game/catalog/rpg.one/package?t=sig1\",\"downloadExpiresAt\":\"2026-11-29 12:00:00\"}")
    }

    func testCatalogDetailDecodesFactThenPackageIsSignedGetOnDownloadPath() async throws {
        let t = PlayRecorder()
        let c = try client(t)
        t.replies = [detailJSON(), #"{"manifest":{"id":"rpg.one","version":"1.2.0"},"files":{"index.html":"PGh0bWw+"}}"#]
        let archive = await c.downloadApproved(gameID: "rpg.one", token: "game-token")
        XCTAssertEqual(t.requests.count, 2)
        let detail = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(detail.httpMethod, "GET")
        XCTAssertEqual(detail.url?.path, "/api/external-game/catalog/rpg.one")
        XCTAssertNil(detail.url?.query)
        XCTAssertNil(detail.httpBody)
        XCTAssertEqual(detail.value(forHTTPHeaderField: "Authorization"), "game-token")
        let package = t.requests[1]
        XCTAssertEqual(package.httpMethod, "GET")
        XCTAssertEqual(package.url?.path, "/api/external-game/catalog/rpg.one/package")
        XCTAssertEqual(queryNames(package), ["t"])
        XCTAssertNil(package.httpBody)
        XCTAssertNotNil(archive)
    }

    func testCatalogDetailFieldsDecodeFromTheSameFixture() throws {
        let fact = try XCTUnwrap(ExternalGameReviewClient.catalogFact(from: Data(detailJSON().utf8)))
        XCTAssertEqual(fact.submissionID, "9")
        XCTAssertEqual(fact.gameID, "rpg.one")
        XCTAssertEqual(fact.version, "1.2.0")
        XCTAssertEqual(fact.name, "Lantern Riddles")
        XCTAssertEqual(fact.author, "阿青")
        XCTAssertEqual(fact.summary, "Solve riddles at five lanterns")
        XCTAssertEqual(fact.contentRating, "ALL")
        XCTAssertEqual(fact.permissions, ["haptic"])
        XCTAssertEqual(fact.allowedDomains, [])
        XCTAssertEqual(fact.sha256, playSha)
        XCTAssertEqual(fact.monetization, "NONE")
        XCTAssertEqual(fact.packageBytes, 204_800)
        XCTAssertEqual(fact.fileCount, 12)
        XCTAssertEqual(fact.downloadPath, "/api/external-game/catalog/rpg.one/package?t=sig1")
        XCTAssertEqual(fact.downloadExpiresAt, "2026-11-29 12:00:00")
    }

    func testCatalogDetailWithInvalidGameIDIsNotSent() async throws {
        let t = PlayRecorder()
        let c = try client(t)
        let archive = await c.downloadApproved(gameID: "../etc", token: "game-token")
        XCTAssertNil(archive)
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testPackageOutsideTheCatalogPrefixIsNotSent() async throws {
        let t = PlayRecorder()
        let c = try client(t)
        let archive = await c.downloadPackage(downloadPath: "https://evil.test/x/package?t=1", token: "game-token")
        XCTAssertNil(archive)
        XCTAssertTrue(t.requests.isEmpty)
    }

    func testSessionResultIsPostJSONOnSessionPathWithSignedFieldsAndDecodesOutcome() async throws {
        let t = PlayRecorder()
        let c = try client(t)
        t.replies = [envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.one","nodeId":501,"passed":true,"score":88,"xpAwarded":20,"medalRank":2,"nodeCompleted":true,"trafficEligible":false,"fraudReason":null,"replayed":false}"#)]
        let ticket = ExternalGameSessionTicket(sessionID: "EGS_abc", gameID: "rpg.one", nodeID: 501, nonce: "n-123",
                                               issuedAtMs: 1_700_000_000_000, sessionSignature: "sig-xyz")
        let outcome = await c.submitSignedResult(ticket: ticket, passed: true, score: 88, durationMs: 42_000, token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        XCTAssertEqual(request.httpMethod, "POST")
        XCTAssertEqual(request.url?.path, "/api/external-game/sessions/EGS_abc/result")
        XCTAssertNil(request.url?.query)
        XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["nonce", "passed", "score", "durationMs", "resultDigest", "resultSignature"])
        XCTAssertEqual(body["nonce"] as? String, "n-123")
        XCTAssertEqual((body["resultDigest"] as? String)?.count, 64)
        let value = try XCTUnwrap(outcome)
        XCTAssertEqual(value.sessionID, "EGS_abc")
        XCTAssertEqual(value.gameID, "rpg.one")
        XCTAssertEqual(value.nodeID, 501)
        XCTAssertTrue(value.passed)
        XCTAssertEqual(value.score, 88)
        XCTAssertEqual(value.xpAwarded, 20)
        XCTAssertEqual(value.medalRank, 2)
        XCTAssertTrue(value.nodeCompleted)
        XCTAssertFalse(value.trafficEligible)
        XCTAssertNil(value.fraudReason)
        XCTAssertFalse(value.replayed)
    }

    func testBoundGameNeedsVisibleUnlockedArrivedStop() throws {
        func game(_ extra: String) throws -> PlayNodeExternalGameBinding? {
            let data = Data((#"{"topicId":71,"playable":true,"nodes":[{"nodeId":501,"done":false,"externalGame":{"gameId":"rpg.one","version":"v1"}"# + extra + #"}],"chapters":[]}"#).utf8)
            let nodes = try JSONDecoder().decode(PlayNodesResult.self, from: data)
            return try PlaySnapshot(scope: .topic(71), result: nodes).playableExternalGame(at: 501)
        }
        XCTAssertEqual(try game("")?.version, "v1")
        XCTAssertNil(try game(#","locked":true"#))
        XCTAssertNil(try game(#","needScan":true"#))
        XCTAssertEqual(try game(#","needScan":true,"arrived":true"#)?.gameID, "rpg.one")
    }

    func testCannotApplyAnotherGameOrSessionsReceipt() async throws {
        let t = PlayRecorder(), c = try client(t)
        let ticket = ExternalGameSessionTicket(sessionID: "EGS_abc", gameID: "rpg.one", nodeID: 501,
                                              nonce: "n-123", issuedAtMs: 1, sessionSignature: "sig")
        t.replies = [
            envelope(#"{"sessionId":"EGS_other","gameId":"rpg.one","nodeId":501,"passed":true}"#),
            envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.two","nodeId":501,"passed":true}"#),
            envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.one","nodeId":502,"passed":true}"#),
            envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.one","nodeId":501,"nodeCompleted":true}"#)
        ]
        for _ in 0..<4 {
            let outcome = await c.submitSignedResult(ticket: ticket, passed: true, score: nil, durationMs: 1000, token: "game-token")
            XCTAssertNil(outcome)
        }
    }

    func testTrialRequiresInstalledReleaseAndNoForeignNode() async throws {
        let t = PlayRecorder(), c = try client(t)
        let digest = String(repeating: "a", count: 64)
        for (extra, accepted) in [("", false), (#","sha256":"old""#, false),
                                  (#","sha256":"\#(digest)","nodeId":"501""#, false),
                                  (#","sha256":"\#(digest)""#, true)] {
            t.replies = [envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.one","nonce":"n-123","issuedAtMs":123,"sessionSignature":"sig"\#(extra)}"#)]
            let ticket = await c.startSession(gameID: "rpg.one", expectedSHA256: digest, token: "game-token")
            XCTAssertEqual(ticket != nil, accepted)
        }
    }

    func testSessionResultWithoutScoreOmitsTheScoreKey() async throws {
        let t = PlayRecorder()
        let c = try client(t)
        t.replies = [envelope(#"{"sessionId":"EGS_abc","gameId":"rpg.one","passed":false}"#)]
        let ticket = ExternalGameSessionTicket(sessionID: "EGS_abc", gameID: "rpg.one", nodeID: nil, nonce: "n-124",
                                               issuedAtMs: 1_700_000_000_000, sessionSignature: "sig-xyz")
        let outcome = await c.submitSignedResult(ticket: ticket, passed: false, score: nil, durationMs: 6_000, token: "game-token")
        let request = try XCTUnwrap(t.requests.first)
        let body = try jsonBody(request)
        XCTAssertEqual(Set(body.keys), ["nonce", "passed", "durationMs", "resultDigest", "resultSignature"])
        let value = try XCTUnwrap(outcome)
        XCTAssertFalse(value.passed)
        XCTAssertEqual(value.xpAwarded, 0)
        XCTAssertNil(value.nodeID)
    }
}
