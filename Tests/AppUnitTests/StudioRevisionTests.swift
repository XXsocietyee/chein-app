#if DEBUG
import CryptoKit
import XCTest
@testable import Questify

final class StudioRevisionTests: XCTestCase {
    private let baseURL = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let vault = UUID(), project = UUID(), parent = UUID()
    private let old = String(repeating: "d", count: 64)
    private let fresh = String(repeating: "a", count: 64)

    private func candidate(version: Int = 1) -> StudioRevisionDraft {
        .init(baseId: parent, baseDigest: old, vaultId: UUID(), projectId: UUID(),
              version: version, digest: fresh, requestId: UUID())
    }

    func testOnlyTemporarySourcesUseSixVersionLimit() throws {
        let requests: [StudioRemoteRoute] = [.manuscript(parent), .revise(candidate()),
                                              .submissionStatus(vault, project, 7)]
        for route in requests {
            let canonical = try route.request(baseURL: baseURL, token: "unit")
            XCTAssertTrue(StudioRemoteRoute.accepts(canonical, baseURL: baseURL))
            var request = canonical
            request.httpShouldHandleCookies = true
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: baseURL))
            request = canonical
            let url = try XCTUnwrap(request.url)
            request.url = url.appending(queryItems: [.init(name: "memberId", value: "1")])
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: baseURL))
            request = canonical
            request.httpMethod = canonical.httpMethod == "GET" ? "POST" : "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: baseURL))
        }
        XCTAssertThrowsError(try StudioRemoteRoute.revise(candidate(version: 7)).request(baseURL: baseURL, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.submissionStatus(vault, project, 0).request(baseURL: baseURL, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.submissionStatus(vault, project, Int.max).request(baseURL: baseURL, token: "unit"))
    }

    func testReceiptKeepsPersistentLineageWithoutReusingSourceVersion() {
        let source = candidate()
        let base = StudioReviewReceipt(submissionId: parent, vaultId: vault, projectId: project,
                                       version: 6, status: .approved, digest: old, feedback: nil)
        let id = UUID()
        func returned(_ version: Int, _ sourceIDs: Bool = false, _ status: StudioReviewReceipt.Status = .pending) -> StudioReviewReceipt {
            .init(submissionId: id, vaultId: sourceIDs ? source.vaultId : vault,
                  projectId: sourceIDs ? source.projectId : project, version: version,
                  status: status, digest: fresh, feedback: nil)
        }
        XCTAssertTrue(source.confirms(returned(7), base: base))
        XCTAssertTrue(source.confirms(returned(7, false, .approved), base: base, prior: returned(7)))
        XCTAssertFalse(source.confirms(returned(7), base: base, prior: returned(7, false, .withdrawn)))
        XCTAssertFalse(source.confirms(returned(7, true), base: base))
        XCTAssertFalse(source.confirms(returned(6), base: base))
    }

    func testManuscriptBindsExactBytesAndCreatesAnIndependentDraft() throws {
        let original = StudioStory.ferry()
        let data = try original.encodedFile()
        let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
        let raw: [String: Any] = ["id": 31, "submissionId": parent.uuidString, "vaultId": vault.uuidString,
                                  "projectId": project.uuidString, "version": 7, "status": "WITHDRAWN",
                                  "title": original.title, "digest": digest]
        let item = try JSONDecoder().decode(StudioReviewHistory.Item.self, from: JSONSerialization.data(withJSONObject: raw))
        XCTAssertTrue(StudioReviewHistory(items: [item], hasMore: false).valid(after: []))
        let document = String(decoding: data, as: UTF8.self)
        func copy(_ text: String, _ number: Int) -> StudioManuscript {
            .init(submissionId: parent, vaultId: vault, projectId: project,
                  version: number, digest: digest, document: text)
        }
        let local = try copy(document, 7).recover(item)
        XCTAssertEqual(local.draft.title, original.title)
        XCTAssertTrue(Set(local.draft.scenes.map(\.id)).isDisjoint(with: original.scenes.map(\.id)))
        XCTAssertThrowsError(try copy(document + "\n", 7).recover(item))
        XCTAssertThrowsError(try copy(document, 6).recover(item))
    }
}
#endif
