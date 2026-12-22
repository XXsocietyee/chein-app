#if DEBUG
import XCTest
import CryptoKit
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

    private func reviewVersion(_ document: String) throws -> StudioReviewVersion {
        let saved = head(2, current: 1, latest: 2)
        let index = StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [saved])
        return try StudioReviewVersion(index: index, project: saved, version: 1,
            copy: .init(projectId: project, version: 1, document: document))
    }

    func testSubmissionRequestsSendOnlyImmutableReferencesAndRetryExactly() throws {
        let version = try reviewVersion(String(decoding: story.encodedFile(), as: UTF8.self))
        let id = UUID(), withdrawal = UUID()
        let cases: [(StudioRemoteRoute, String, String, Set<String>)] = [
            (version.statusRoute, "GET", "status", []),
            (version.submit(requestId: id), "POST", "submit", ["vaultId", "projectId", "version", "requestId"]),
            (.withdraw(.init(submissionId: withdrawal, requestId: id)), "POST", "withdraw", ["submissionId", "requestId"])
        ]
        for (route, method, endpoint, fields) in cases {
            let request = try route.request(baseURL: base, token: "unit")
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            XCTAssertEqual(request.httpMethod, method)
            XCTAssertEqual(request.url?.path, base.appendingPathComponent("api/studio/submissions/" + endpoint).path)
            XCTAssertFalse(request.httpShouldHandleCookies)
            let retry = try route.request(baseURL: base, token: "unit")
            XCTAssertEqual(request.url, retry.url)
            XCTAssertEqual(request.httpBody, retry.httpBody)
            var invalid = request
            invalid.httpMethod = method == "GET" ? "POST" : "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            invalid = request
            invalid.url = URL(string: try XCTUnwrap(request.url).absoluteString + (method == "GET" ? "&" : "?") + "memberId=8")
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            if method == "GET" {
                XCTAssertNil(request.httpBody)
                XCTAssertEqual(request.url?.query, "projectId=\(project)&version=1&vaultId=\(vault)")
            } else {
                XCTAssertNil(request.url?.query)
                XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
                let bytes = try XCTUnwrap(request.httpBody)
                var value = try XCTUnwrap(JSONSerialization.jsonObject(with: bytes) as? [String: Any])
                XCTAssertEqual(Set(value.keys), fields)
                XCTAssertEqual(value["requestId"] as? String, id.uuidString)
                if endpoint == "submit" {
                    XCTAssertEqual(value["vaultId"] as? String, vault.uuidString)
                    XCTAssertEqual(value["projectId"] as? String, project.uuidString)
                    XCTAssertEqual(value["version"] as? Int, 1)
                } else { XCTAssertEqual(value["submissionId"] as? String, withdrawal.uuidString) }
                value["memberId"] = 8
                invalid = request
                invalid.httpBody = try JSONSerialization.data(withJSONObject: value, options: .sortedKeys)
                XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            }
        }
        XCTAssertThrowsError(try StudioRemoteRoute.submissionStatus(vault, project, 0).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.submit(.init(vaultId: vault, projectId: project, version: 7,
            requestId: id)).request(baseURL: base, token: "unit"))
    }

    func testOnlySavedVersionsCanBeReviewedAndDigestUsesTheExactDownloadedBytes() throws {
        let document = String(decoding: try story.encodedFile(), as: UTF8.self) + "\n"
        let target = try reviewVersion(document)
        let hash = SHA256.hash(data: Data(document.utf8)).map { String(format: "%02x", $0) }.joined()
        XCTAssertEqual(target.digest, hash)
        let saved = head(2, current: 1, latest: 2)
        let index = StudioVaultIndex(vaultId: vault, expiresAt: 1, projects: [saved])
        let copy = StudioVaultIndex.Copy(projectId: project, version: 1, document: document)
        XCTAssertThrowsError(try StudioReviewVersion(index: index, project: saved, version: 2, copy: copy))
        XCTAssertThrowsError(try StudioReviewVersion(index: index, project: saved, version: 3,
            copy: .init(projectId: project, version: 3, document: document)))
        XCTAssertThrowsError(try StudioReviewVersion(index: index, project: saved, version: 1,
            copy: .init(projectId: UUID(), version: 1, document: document)))
        XCTAssertThrowsError(try StudioReviewVersion(index: .init(vaultId: vault, expiresAt: 1, projects: []),
            project: saved, version: 1, copy: copy))
        XCTAssertThrowsError(try reviewVersion("{}"))
    }

    func testReviewRejectsForeignVaultProjectVersionDigestAndRegressingStatus() throws {
        let target = try reviewVersion(String(decoding: story.encodedFile(), as: UTF8.self))
        let id = UUID()
        func receipt(_ status: StudioReviewReceipt.Status, submission: UUID? = nil, accountVault: UUID? = nil,
                     item: UUID? = nil, version: Int = 1, digest: String? = nil) -> StudioReviewReceipt {
            .init(submissionId: submission ?? id, vaultId: accountVault ?? vault, projectId: item ?? project,
                  version: version, status: status, digest: digest ?? target.digest, feedback: nil)
        }
        let pending = receipt(.pending)
        XCTAssertTrue(pending.matches(target))
        XCTAssertFalse(receipt(.pending, accountVault: UUID()).matches(target))
        XCTAssertFalse(receipt(.pending, item: UUID()).matches(target))
        XCTAssertFalse(receipt(.pending, version: 2).matches(target))
        XCTAssertFalse(receipt(.pending, digest: String(repeating: "a", count: 64)).matches(target))
        XCTAssertFalse(receipt(.approved, submission: UUID()).matches(target, previous: pending))
        for decision in [receipt(.approved), receipt(.rejected), receipt(.withdrawn)] {
            XCTAssertTrue(decision.matches(target, previous: pending))
            XCTAssertTrue(decision.matches(target, previous: decision))
            XCTAssertFalse(pending.matches(target, previous: decision))
        }
        let json = """
        {"submissionId":"\(id)","vaultId":"\(vault)","projectId":"\(project)","version":1,
         "status":"REJECTED","digest":"\(target.digest)","feedback":"请补充提示"}
        """
        let result = try JSONDecoder().decode(StudioReviewReceipt.self, from: Data(json.utf8))
        XCTAssertTrue(result.matches(target, previous: pending))
        XCTAssertEqual(result.feedback, "请补充提示")
        let bad = json.replacingOccurrences(of: "REJECTED", with: "PUBLISHED")
        XCTAssertThrowsError(try JSONDecoder().decode(StudioReviewReceipt.self, from: Data(bad.utf8)))
    }

    func testReleaseRoutesRejectSubstituteAuthorsDocumentsTeamsAndMethods() throws {
        let submission = UUID(), requestID = UUID()
        let cases: [(StudioRemoteRoute, String)] = [
            (.releaseMine(before: nil), "mine"),
            (.releaseMine(before: 70), "mine?beforeId=70"),
            (.releaseInfo(submission), "info?submissionId=\(submission)"),
            (.listing(submission, 3, true), "listing"),
            (.launch(submission, 27, requestID), "launch")
        ]
        for (route, endpoint) in cases {
            let request = try route.request(baseURL: base, token: "unit")
            let post = endpoint == "listing" || endpoint == "launch"
            XCTAssertEqual(request.httpMethod, post ? "POST" : "GET")
            XCTAssertTrue(request.url?.absoluteString.hasSuffix("/api/studio/releases/" + endpoint) == true)
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(request))
            var wrong = request
            wrong.httpMethod = post ? "GET" : "POST"
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
            wrong = request
            wrong.url = URL(string: try XCTUnwrap(request.url).absoluteString + (endpoint.contains("?") ? "&" : "?") + "owner=1")
            XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
            if post {
                let data = try XCTUnwrap(request.httpBody)
                XCTAssertEqual(try route.request(baseURL: base, token: "unit").httpBody, data)
                var fields = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
                XCTAssertEqual(fields["submissionId"] as? String, submission.uuidString)
                XCTAssertEqual(fields.count, 3)
                if endpoint == "listing" {
                    XCTAssertEqual(fields["expectedRevision"] as? Int, 3)
                    XCTAssertEqual(fields["listed"] as? Bool, true)
                } else {
                    XCTAssertEqual(fields["teamId"] as? Int, 27)
                    XCTAssertEqual(fields["requestId"] as? String, requestID.uuidString)
                }
                fields["document"] = "forged"
                wrong = request
                wrong.httpBody = try JSONSerialization.data(withJSONObject: fields, options: .sortedKeys)
                XCTAssertFalse(StudioRemoteRoute.accepts(wrong, baseURL: base))
            } else { XCTAssertNil(request.httpBody) }
        }
        XCTAssertThrowsError(try StudioRemoteRoute.releaseMine(before: 0).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.listing(submission, -1, false).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.launch(submission, 0, requestID).request(baseURL: base, token: "unit"))
    }

    func testDefaultInvitationUsesExplicitPrefixAndNeverFallsBackToFixedLaunch() throws {
        let id = UUID(), request = UUID()
        let fixed = try XCTUnwrap(StudioReleaseInvitation(" \(id.uuidString)\n"))
        let project = try XCTUnwrap(StudioReleaseInvitation(" default:\(id.uuidString)\n"))
        XCTAssertEqual(fixed, .fixed(id))
        XCTAssertEqual(project, .project(id))
        XCTAssertEqual(project.code, "default:\(id.uuidString)")
        for bad in ["", "default:", "default: \(id)", "other:\(id)", "default:default:\(id)", "\(id)?teamId=1"] {
            XCTAssertNil(StudioReleaseInvitation(bad))
        }
        let start = project.launch(teamId: 12, requestId: request)
        let launch = try start.request(baseURL: base, token: "unit")
        XCTAssertEqual(launch.url, base.appendingPathComponent("api/studio/releases/launch-default"))
        let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(launch.httpBody)) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["inviteId", "teamId", "requestId"])
        XCTAssertEqual(fields["inviteId"] as? String, id.uuidString)
        XCTAssertEqual(fields["teamId"] as? Int, 12)
        XCTAssertEqual(fields["requestId"] as? String, request.uuidString)
        let single = try fixed.launch(teamId: 12, requestId: request).request(baseURL: base, token: "unit")
        XCTAssertEqual(single.url, base.appendingPathComponent("api/studio/releases/launch"))
        var substituted = launch
        substituted.url = single.url
        XCTAssertFalse(StudioRemoteRoute.accepts(substituted, baseURL: base))
        substituted = single
        substituted.url = launch.url
        XCTAssertFalse(StudioRemoteRoute.accepts(substituted, baseURL: base))
        XCTAssertThrowsError(try project.launch(teamId: 0).request(baseURL: base, token: "unit"))
        let room = StudioChannelState(roomId: UUID(), revision: 0, scene: 1, game: "shake", prompt: "摇一摇",
                                      options: nil, clue: nil, waiting: false, finished: false, feedback: nil, field: nil,
                                      releaseId: UUID())
        XCTAssertTrue(room.follows(nil, for: start))
        XCTAssertFalse(room.follows(nil, for: .launch(id, 12, request)))
        XCTAssertFalse(room.follows(nil, for: .releaseDefault(id)))
    }

    func testDefaultInviteRoutesRequireCanonicalRequestsAndRejectInjectedIdentity() throws {
        let id = UUID(), request = UUID()
        let change = StudioReleasePointer.Change(submissionId: id, expectedRevision: 2,
                                                 requestId: request, reason: "恢复原提示")
        let cases: [(StudioRemoteRoute, String, String)] = [
            (.releaseDefault(id), "default?submissionId=\(id)", "GET"),
            (.setDefault(change), "default", "POST"),
            (.launchDefault(id, 4, request), "launch-default", "POST")
        ]
        for (route, endpoint, method) in cases {
            let real = try route.request(baseURL: base, token: "unit")
            XCTAssertTrue(real.url?.absoluteString.hasSuffix("/api/studio/releases/" + endpoint) == true)
            XCTAssertEqual(real.httpMethod, method)
            XCTAssertTrue(StudioRemoteRoute.accepts(real, baseURL: base))
            XCTAssertThrowsError(try ChinaReviewedRouteCapability.refuseUnwiredChinaProduction(real))
            var invalid = real
            invalid.httpMethod = method == "GET" ? "POST" : "GET"
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
            invalid = real
            if method == "GET" {
                XCTAssertNil(real.httpBody)
                invalid.url = URL(string: try XCTUnwrap(real.url).absoluteString + "&owner=9")
            } else {
                let body = try XCTUnwrap(real.httpBody)
                XCTAssertEqual(body, try route.request(baseURL: base, token: "unit").httpBody)
                invalid.httpBody = Data(body.dropLast()) + Data(#","owner":9}"#.utf8)
                if endpoint == "default" {
                    let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: body) as? [String: Any])
                    XCTAssertEqual(Set(fields.keys), ["submissionId", "expectedRevision", "requestId", "reason"])
                    XCTAssertEqual(fields["expectedRevision"] as? Int, 2)
                }
            }
            XCTAssertFalse(StudioRemoteRoute.accepts(invalid, baseURL: base))
        }
        XCTAssertTrue(StudioReleasePointer.validReason(String(repeating: "🌈", count: 200)))
        for reason in ["", " ", "a\nb", "a\0b", String(repeating: "🌈", count: 201)] {
            let invalid = StudioReleasePointer.Change(submissionId: id, expectedRevision: 2, requestId: request, reason: reason)
            XCTAssertThrowsError(try StudioRemoteRoute.setDefault(invalid).request(baseURL: base, token: "unit"))
        }
    }

    func testRollbackKeepsInviteIdentityAndRequiresIndependentRevisionAndTarget() throws {
        let a = UUID(), b = UUID(), invite = UUID()
        let blank = Data(#"{"version":0,"revision":0,"listed":false,"reason":""}"#.utf8)
        let empty = try JSONDecoder().decode(StudioReleasePointer.self, from: blank)
        XCTAssertTrue(empty.valid)
        func change(_ target: UUID, _ revision: Int) -> StudioReleasePointer.Change {
            .init(submissionId: target, expectedRevision: revision, requestId: UUID(), reason: "调整提示")
        }
        func version(_ target: UUID, _ revision: Int, listed: Bool = true, code: UUID? = nil) -> StudioReleasePointer {
            .init(inviteId: code ?? invite, submissionId: target, version: target == a ? 1 : 2,
                  revision: revision, listed: listed, reason: "调整提示")
        }
        let first = version(a, 1), second = version(b, 2), rollback = version(a, 3)
        XCTAssertTrue(first.confirms(change(a, 0), from: empty, version: 1))
        XCTAssertTrue(second.confirms(change(b, 1), from: first, version: 2))
        let command = change(a, 2)
        XCTAssertTrue(rollback.confirms(command, from: second, version: 1))
        XCTAssertFalse(rollback.confirms(command, from: second, version: 2))
        XCTAssertFalse(rollback.confirms(change(a, 1), from: second, version: 1))
        XCTAssertFalse(version(a, 4).confirms(command, from: second, version: 1))
        XCTAssertFalse(version(a, 3, code: UUID()).confirms(command, from: second, version: 1))
        XCTAssertFalse(version(b, 3).confirms(change(b, 2), from: second, version: 2))
        XCTAssertFalse(version(a, 3, listed: false).confirms(command, from: second, version: 1))
        XCTAssertTrue(version(a, 3, listed: false).follows(rollback))
        XCTAssertFalse(version(b, 3).follows(rollback))
        XCTAssertFalse(second.follows(rollback))
        XCTAssertFalse(empty.follows(rollback))
        XCTAssertFalse(change(a, Int.max).valid)
        XCTAssertFalse(change(a, -1).valid)
    }

    func testReleaseDirectoryRequiresUniqueDescendingPagesAndBoundedRunCounts() {
        let hash = String(repeating: "a", count: 64)
        func item(_ id: Int, submission: UUID = UUID(), completed: Int = 4) -> StudioReleasePage.Item {
            .init(id: id, submissionId: submission, title: "已审版", version: 2, digest: hash,
                  revision: 3, listed: true, runs: 5, completed: completed)
        }
        let page = StudioReleasePage(items: (10..<30).reversed().map { item($0) }, hasMore: true)
        XCTAssertTrue(page.valid(after: []))
        XCTAssertTrue(StudioReleasePage(items: [item(9)], hasMore: false).valid(after: page.items))
        XCTAssertFalse(StudioReleasePage(items: [item(10)], hasMore: false).valid(after: page.items))
        XCTAssertFalse(StudioReleasePage(items: [item(9, submission: page.items[0].submissionId)],
                                         hasMore: false).valid(after: page.items))
        XCTAssertFalse(StudioReleasePage(items: [item(4), item(8)], hasMore: false).valid(after: []))
        XCTAssertFalse(StudioReleasePage(items: [], hasMore: true).valid(after: []))
        XCTAssertFalse(item(1, completed: -1).info.valid)
        XCTAssertFalse(item(1, completed: 6).info.valid)
    }

    func testOnlyMatchingFreshListingMayEnableCopyOrDelisting() {
        let hash = String(repeating: "0", count: 64)
        let id = UUID()
        func snapshot(_ revision: Int, _ listed: Bool) -> StudioReleaseInfo {
            .init(submissionId: id, digest: hash, revision: revision, listed: listed, runs: 0, completed: 0)
        }
        let inactive = snapshot(0, false), listed = snapshot(1, true)
        XCTAssertTrue(inactive.matches(id: id, digest: hash))
        XCTAssertFalse(listed.matches(id: UUID(), digest: hash))
        XCTAssertFalse(listed.matches(id: id, digest: hash + "1"))
        XCTAssertFalse(snapshot(0, true).matches(id: id, digest: hash, after: inactive))
        XCTAssertTrue(listed.matches(id: id, digest: hash, after: inactive))
        XCTAssertFalse(inactive.matches(id: id, digest: hash, after: listed))
        XCTAssertTrue(snapshot(2, false).matches(id: id, digest: hash, after: listed))
        let room = StudioChannelState(roomId: UUID(), revision: 0, scene: 1, game: "shake", prompt: "摇一摇",
                                      options: nil, clue: nil, waiting: false, finished: false, feedback: nil, field: nil,
                                      releaseId: id)
        XCTAssertTrue(room.follows(nil, for: .launch(id, 5, UUID())))
        XCTAssertFalse(room.follows(nil, for: .launch(UUID(), 5, UUID())))
        XCTAssertFalse(room.follows(nil, for: .listing(id, 1, false)))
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

#if DEBUG
extension StudioVaultTests {
    func testPublisherPagesUseDescendingExclusiveCursor() throws {
        let rows = (1...20).reversed().map { StudioPublisherPage.Topic(topicId: $0, title: "发布作品") }
        let page = StudioPublisherPage(topics: rows, hasMore: true)
        XCTAssertTrue(page.valid(before: nil))
        XCTAssertTrue(page.valid(before: 21))
        XCTAssertFalse(page.valid(before: 20))
        XCTAssertFalse(StudioPublisherPage(topics: [rows[0], rows[0]], hasMore: false).valid(before: nil))
        XCTAssertFalse(StudioPublisherPage(topics: [rows[1], rows[0]], hasMore: false).valid(before: nil))
        XCTAssertFalse(StudioPublisherPage(topics: [], hasMore: true).valid(before: nil))
        XCTAssertTrue(StudioPublisherPage(topics: [], hasMore: false).valid(before: nil))
        let cases: [(StudioRemoteRoute, String)] = [
            (.topics(before: nil), "topics"), (.topics(before: 13), "topics?beforeTopicId=13"),
            (.metrics(29), "metrics?topicId=29")
        ]
        for (route, path) in cases {
            var request = try route.request(baseURL: base, token: "unit")
            XCTAssertTrue(request.url?.absoluteString.hasSuffix("/api/studio/publisher/" + path) == true)
            XCTAssertEqual(request.httpMethod, "GET")
            XCTAssertNil(request.httpBody)
            XCTAssertTrue(StudioRemoteRoute.accepts(request, baseURL: base))
            request.httpMethod = "POST"
            XCTAssertFalse(StudioRemoteRoute.accepts(request, baseURL: base))
        }
        XCTAssertThrowsError(try StudioRemoteRoute.metrics(0).request(baseURL: base, token: "unit"))
        XCTAssertThrowsError(try StudioRemoteRoute.topics(before: -1).request(baseURL: base, token: "unit"))
    }

    func testPublisherWeeklyReportsAreBoundedAndNeverMixExactValues() throws {
        let dates = ["2026-12-14", "2026-12-07", "2026-11-30", "2026-11-23"]
        XCTAssertTrue(StudioWeekly.valid(dates))
        XCTAssertFalse(StudioWeekly.valid(Array(dates.reversed())))
        XCTAssertFalse(StudioWeekly.valid(Array(repeating: dates[0], count: 4)))
        let rows = dates.map { date in
            #"{"weekStart":"\#(date)","participants":"TEN","players":"PENDING","completion":"PENDING","reviewers":"NONE","rating":"NONE","nodes":[{"nodeId":7,"wrong":"PENDING","hints":"NONE"}]}"#
        }.joined(separator: ",")
        let reports = #"{"topicId":8,"title":"灯","nodes":[{"nodeId":7,"title":"门"}],"weeks":[\#(rows)]}"#
        func valid(_ text: String) throws -> Bool {
            try JSONDecoder().decode(StudioPublisherMetrics.self, from: Data(text.utf8)).valid(for: 8)
        }
        XCTAssertTrue(try valid(reports))
        func expanded(_ count: Int) -> String {
            let nodes = (1...count).map { #"{"nodeId":\#($0),"title":"门"}"# }.joined(separator: ",")
            return reports.replacingOccurrences(of: #"{"nodeId":7,"title":"门"}"#, with: nodes)
        }
        // Older weeks may contain only the original ten nodes. Never synthesize the missing rows.
        XCTAssertTrue(try valid(expanded(300)))
        XCTAssertFalse(try valid(expanded(301)))
        XCTAssertFalse(try valid(reports.replacingOccurrences(of: #""title":"灯""#, with: #""playerCount":1,"title":"灯""#)))
        XCTAssertFalse(try valid(reports.replacingOccurrences(of: #""completion":"PENDING""#, with: #""completion":"ZERO""#)))
        XCTAssertThrowsError(try valid(reports.replacingOccurrences(of: "TEN", with: "SIX")))
        XCTAssertNotEqual(StudioWeekly.Share.pending.label, StudioWeekly.Share.none.label)
        XCTAssertNotEqual(StudioWeekly.Share.zero.label, StudioWeekly.Share.pending.label)
    }

    func testReleaseMetadataHasNoLiveCountsAndWeeklyJourneyRequiresEveryScene() throws {
        let id = UUID()
        let digest = String(repeating: "a", count: 64)
        let identity = #""submissionId":"\#(id)","digest":"\#(digest)""#
        let metadata = #"{\#(identity),"revision":1,"listed":true}"#
        let info = try JSONDecoder().decode(StudioReleaseInfo.self, from: Data(metadata.utf8))
        XCTAssertTrue(info.valid)
        XCTAssertNil(info.runs)
        XCTAssertNil(info.completed)
        let rows = ["2026-12-14", "2026-12-07", "2026-11-30", "2026-11-23"].map { date in
            #"{"weekStart":"\#(date)","rooms":"TEN","completion":"MEDIUM","stages":[{"scene":1,"pass":"ZERO"},{"scene":2,"pass":"PENDING"}]}"#
        }.joined(separator: ",")
        let payload = #"{\#(identity),"weeks":[\#(rows)]}"#
        func valid(_ text: String) throws -> Bool {
            try JSONDecoder().decode(StudioJourney.self, from: Data(text.utf8)).matches(id, digest)
        }
        XCTAssertTrue(try valid(payload))
        XCTAssertFalse(try valid(payload.replacingOccurrences(of: #""scene":2"#, with: #""scene":3"#)))
        XCTAssertFalse(try valid(payload.replacingOccurrences(of: "TEN", with: "NONE")))
    }

    func testPublisherMetricsRejectMismatchedScopeAndInvalidDenominators() throws {
        typealias M = StudioPublisherMetrics
        func snapshot(_ completed: Int, count: Int = 0, rating: Double? = nil, nodes: [M.Node] = []) -> M {
            M(topicId: 7, title: "线路", participantCount: 4, playerCount: 2, runCount: 3,
              completedRunCount: completed, ratingCount: count, averageRating: rating, nodes: nodes)
        }
        let hint = M.Node(nodeId: 8, title: "灯", answerCount: 0, wrongCount: 0, hintCount: 1)
        XCTAssertTrue(snapshot(1, count: 2, rating: 4.5, nodes: [hint]).valid(for: 7))
        XCTAssertFalse(snapshot(1).valid(for: 8))
        XCTAssertFalse(snapshot(4).valid(for: 7))
        XCTAssertFalse(snapshot(1, count: 1).valid(for: 7))
        XCTAssertFalse(snapshot(1, rating: 4).valid(for: 7))
        XCTAssertFalse(snapshot(1, count: 3, rating: .nan).valid(for: 7))
        XCTAssertFalse(snapshot(1, nodes: [hint, hint]).valid(for: 7))
        XCTAssertFalse(snapshot(1, nodes: [
            .init(nodeId: 1, title: "门", answerCount: 1, wrongCount: 2, hintCount: 0)
        ]).valid(for: 7))
        let data = Data(#"{"topicId":7,"title":"空","participantCount":0,"playerCount":0,"runCount":0,"completedRunCount":0,"ratingCount":0,"averageRating":null,"nodes":[]}"#.utf8)
        XCTAssertTrue(try JSONDecoder().decode(M.self, from: data).valid(for: 7))
    }
}
#endif
