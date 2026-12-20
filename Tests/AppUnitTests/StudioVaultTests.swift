#if DEBUG
import XCTest
@testable import Questify

final class StudioVaultTests: XCTestCase {
    private let base = URL(string: ReviewedMarketLaunch.chinaProductionBaseURL)!
    private let vault = UUID()
    private let project = UUID()
    private let story = StudioStory.ferry()

    private func head(_ revision: Int, current: Int, latest: Int) -> StudioVaultIndex.Project {
        .init(projectId: project, revision: revision, currentVersion: current, latestVersion: latest,
              deleted: latest == 0, title: latest == 0 ? "" : story.title)
    }

    private func write(_ revision: Int, _ action: StudioVaultRoute.Mutation.Action) -> StudioVaultRoute.Mutation {
        .init(vaultId: vault, projectId: project, expectedRevision: revision, id: UUID(), action: action)
    }

    func testOpenReadSaveRestoreDeleteRequireExactQueryMethodAndBody() throws {
        let data = try story.encodedFile()
        let cases: [(StudioVaultRoute, String, String, Data?)] = [
            (.open, "POST", "open", nil),
            (.read(vault, project, 1), "GET", "read", nil),
            (.change(write(0, .save(data))), "POST", "save", data),
            (.change(write(2, .restore(1))), "POST", "restore", nil),
            (.change(write(3, .delete)), "POST", "delete", nil)
        ]
        for (operation, method, endpoint, body) in cases {
            let route = StudioRemoteRoute.vault(operation)
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url?.path, base.appendingPathComponent("api/studio/vault/" + endpoint).path)
            XCTAssertEqual(request.httpMethod, method)
            XCTAssertEqual(request.httpBody, body)
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"),
                           body == nil ? nil : "application/vnd.chein.studio+json")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            var wrong = request
            wrong.httpMethod = method == "GET" ? "POST" : "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
            wrong = request
            wrong.httpBody = Data("{}".utf8)
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
            wrong = request
            wrong.url = URL(string: try XCTUnwrap(request.url).absoluteString + "&memberId=1")
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
        }
    }

    func testRetryKeepsRequestIDRevisionAndBytesButDoesNotAcceptStaleReceipt() throws {
        let change = write(2, .save(try story.encodedFile()))
        let route = StudioRemoteRoute.vault(.change(change))
        let first = try route.request(baseURL: base, token: "unit")
        let retry = try route.request(baseURL: base, token: "unit")
        XCTAssertEqual(first.url, retry.url)
        XCTAssertEqual(first.httpBody, retry.httpBody)
        XCTAssertEqual(first.url?.query, "vaultId=\(vault)&projectId=\(project)&expectedRevision=2&requestId=\(change.id)")
        let old = StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [head(2, current: 2, latest: 2)])
        let updated = head(3, current: 3, latest: 3)
        XCTAssertTrue(change.accepts(updated, in: old))
        XCTAssertFalse(change.accepts(updated, in: .init(vaultId: UUID(), expiresAt: 1, projects: old.projects)))
        XCTAssertFalse(change.accepts(updated, in: .init(vaultId: vault, expiresAt: 1, projects: [updated])))
        XCTAssertFalse(change.accepts(head(3, current: 1, latest: 3), in: old))
    }

    func testRestorePreservesHistoryAndDeleteRequiresTombstone() throws {
        let old = StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [head(2, current: 2, latest: 2)])
        let restore = write(2, .restore(1))
        let restored = head(3, current: 1, latest: 2)
        XCTAssertTrue(restore.accepts(restored, in: old))
        XCTAssertFalse(restore.accepts(head(3, current: 1, latest: 1), in: old))
        let next = StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [restored])
        XCTAssertTrue(write(3, .save(try story.encodedFile())).accepts(head(4, current: 3, latest: 3), in: next))
        XCTAssertTrue(write(3, .delete).accepts(head(4, current: 0, latest: 0), in: next))
        XCTAssertFalse(write(3, .delete).accepts(head(4, current: 1, latest: 2), in: next))
    }

    func testReadValidatesOwnerProjectAndVersionAndCreatesIndependentDraft() throws {
        let metadata = head(1, current: 1, latest: 1)
        let document = String(decoding: try story.encodedFile(), as: UTF8.self)
        let copy = StudioVaultIndex.Copy(projectId: project, version: 1, document: document)
        let local = try copy.localDraft(from: metadata, version: 1)
        XCTAssertEqual(local.draft.title, story.title)
        XCTAssertEqual(local.draft.scenes.map(\.prompt), story.scenes.map(\.prompt))
        XCTAssertTrue(Set(local.draft.scenes.map(\.id)).isDisjoint(with: story.scenes.map(\.id)))
        XCTAssertTrue(local.editions.isEmpty)
        XCTAssertNil(local.current)
        XCTAssertThrowsError(try copy.localDraft(from: metadata, version: 2))
        XCTAssertThrowsError(try StudioVaultIndex.Copy(projectId: UUID(), version: 1, document: document)
            .localDraft(from: metadata, version: 1))
        let injected = String(document.dropLast()) + #","run":{}}"#
        XCTAssertThrowsError(try StudioVaultIndex.Copy(projectId: project, version: 1, document: injected)
            .localDraft(from: metadata, version: 1))
    }

    func testRejectsDuplicateOrInvalidIndexAndOutOfRangeVersion() {
        let valid = head(4, current: 1, latest: 3)
        XCTAssertTrue(StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [valid]).valid)
        XCTAssertFalse(StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [valid, valid]).valid)
        XCTAssertFalse(StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [head(2, current: 3, latest: 2)]).valid)
        XCTAssertFalse(StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [head(4, current: 0, latest: 0)]).valid)
        XCTAssertThrowsError(try StudioVaultRoute.read(vault, project, 7).path())
        XCTAssertThrowsError(try StudioVaultRoute.change(write(0, .delete)).path())
    }
}
#endif
