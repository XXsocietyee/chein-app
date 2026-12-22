import XCTest
import CryptoKit
@testable import Questify

#if DEBUG
final class StudioAdaptationTests: XCTestCase {
    private let origin = StudioAdaptationOrigin(projectId: UUID(), source: .init(workId: UUID(), revision: 7, version: 4))
    private var status: StudioAdaptationOffer {
        .init(workId: origin.source.workId, revision: 7, version: 4, enabled: true, mayAdopt: true,
              licenseRevision: 3, credit: origin.source, source: nil)
    }
    private var adoption: StudioAdaptationRoute.Adopt {
        .init(workId: status.workId, revision: 7, region: "CN", licenseRevision: 3, requestId: UUID())
    }

    func testAdaptationRoutesAreExactPOSTsWithNoFreeTextOrURLVariants() throws {
        let base = try XCTUnwrap(URL(string: "https://studio.invalid/test"))
        let change = StudioAdaptationRoute.Change(workId: status.workId, revision: 7, submissionId: UUID(),
            digest: String(repeating: "a", count: 64), expectedRevision: 3, enabled: false, requestId: UUID())
        let routes: [(StudioAdaptationRoute, String, Set<String>)] = [
            (.status(.init(workId: status.workId, revision: 7, region: "CN-310000")), "status", ["workId","revision","region"]),
            (.origin(origin.projectId), "origin", ["projectId"]),
            (.adopt(adoption), "adopt", ["workId","revision","region","licenseRevision","requestId"]),
            (.change(change), "change", ["workId","revision","submissionId","digest","expectedRevision","enabled","requestId"])
        ]
        for (route, name, keys) in routes {
            let request = try route.request(baseURL: base, token: "test")
            XCTAssertEqual(request.url?.path, "/test/api/studio/adaptation/" + name)
            XCTAssertEqual(request.httpMethod, "POST")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Content-Type"), "application/json")
            let fields = try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(request.httpBody)) as? [String: Any])
            XCTAssertEqual(Set(fields.keys), keys)
            XCTAssertTrue(StudioAdaptationRoute.accepts(request, baseURL: base))
            var changed = request
            changed.httpBody = try JSONSerialization.data(withJSONObject: fields.merging(["text": "非法字段"]) { $1 })
            XCTAssertFalse(StudioAdaptationRoute.accepts(changed, baseURL: base))
            changed = request
            changed.url = URL(string: try XCTUnwrap(request.url).absoluteString + "?raw=1")
            XCTAssertFalse(StudioAdaptationRoute.accepts(changed, baseURL: base))
            changed = request
            changed.httpShouldHandleCookies = true
            XCTAssertFalse(StudioAdaptationRoute.accepts(changed, baseURL: base))
        }
        XCTAssertThrowsError(try StudioAdaptationRoute.status(.init(workId: status.workId, revision: 7, region: "CN-x"))
            .request(baseURL: base, token: "test"))
        XCTAssertThrowsError(try StudioAdaptationRoute.adopt(.init(workId: status.workId, revision: 7,
            region: "CN", licenseRevision: 0, requestId: UUID())).request(baseURL: base, token: "test"))
    }

    func testOnlyEmptyStructureIsAdoptedAndEchoLinksAreRebuilt() throws {
        let command = adoption
        let layout = ["both/fork.directed", "first/field.clip", "second/partners", "both/kit.branch/echo@1"]
        let copy = StudioAdaptationCopy(projectId: origin.projectId, requestId: command.requestId,
                                        source: origin.source, style: .cyber, layout: layout)
        let project = try copy.project(adopting: status, request: command, count: 4, origin: origin)
        let fresh = try copy.project(adopting: status, request: command, count: 4, origin: origin)
        XCTAssertNotEqual(project.id, fresh.id)
        XCTAssertEqual(project.adaptation, origin)
        XCTAssertTrue(Set(project.draft.scenes.map(\.id)).isDisjoint(with: fresh.draft.scenes.map(\.id)))
        let scenes = project.draft.scenes
        XCTAssertTrue(project.editions.isEmpty && project.draft.title.isEmpty)
        XCTAssertTrue(scenes.allSatisfy { $0.prompt.isEmpty && $0.payoff.isEmpty && $0.hint.isEmpty && $0.clueB.isEmpty })
        XCTAssertTrue(scenes[0].suggestsRoute)
        XCTAssertTrue(scenes.dropFirst().allSatisfy { $0.clueA.isEmpty })
        XCTAssertEqual(scenes.map(\.items), ["", "clip", "", "branch"])
        XCTAssertEqual(scenes[3].echo, .init(source: scenes[0].id, first: "", second: ""))
        XCTAssertNil(project.draft.routeIssue)
        XCTAssertThrowsError(try project.draft.encodedFile())
        XCTAssertThrowsError(try copy.project(adopting: status, request: adoption, count: 4, origin: origin))
        XCTAssertThrowsError(try copy.project(adopting: status, request: command, count: 3, origin: origin))
        XCTAssertThrowsError(try copy.project(adopting: status, request: command, count: 4,
                                               origin: .init(projectId: UUID(), source: origin.source)))
        for invalid in ["both/kit.unknown", "both/field", "both/quiz/echo@01", "both/quiz/echo@2",
                        "both/quiz/echo@5", "both/kit.qa/echo@1/text", "both/partners/answer", "first/quiz/echo@1"] {
            let bad = StudioAdaptationCopy(projectId: origin.projectId, requestId: command.requestId,
                source: origin.source, style: .paper, layout: Array(layout.prefix(3)) + [invalid])
            XCTAssertThrowsError(try bad.project(adopting: status, request: command, count: 4, origin: origin))
        }
    }

    func testAttributionAndPermissionStayWithOneDirectoryRevision() {
        let before = StudioAdaptationOffer(workId: status.workId, revision: 7, version: 4, enabled: false,
             mayAdopt: false, licenseRevision: 2, credit: status.credit, source: nil)
        let after = StudioAdaptationOffer(workId: status.workId, revision: 7, version: 4, enabled: true,
             mayAdopt: false, licenseRevision: 3, credit: status.credit, source: nil)
        let command = StudioAdaptationRoute.Change(workId: status.workId, revision: 7, submissionId: UUID(),
            digest: String(repeating: "b", count: 64), expectedRevision: 2, enabled: true, requestId: UUID())
        XCTAssertTrue(command.matches(after, prior: before))
        XCTAssertFalse(command.matches(before, prior: before))
        XCTAssertFalse(command.matches(after, prior: after))
        XCTAssertFalse(after.matches(.init(workId: after.workId, revision: 8, version: 4)))
        let derivative = StudioAdaptationOffer(workId: status.workId, revision: 7, version: 4, enabled: true,
            mayAdopt: true, licenseRevision: 3, credit: status.credit,
            source: .init(workId: UUID(), revision: 1, version: 1))
        XCTAssertFalse(derivative.matches(derivative.credit))
        var card = StudioDirectoryPage.Card(workId: UUID(), revision: 1, version: 1, title: "演练", scenes: 4,
                                            region: "CN", topicId: 1, activityId: 2)
        card.source = origin.source
        XCTAssertTrue(StudioDirectoryPage(items: [card], nextBeforeId: nil).matches(region: "CN", before: nil))
        card.source = .init(workId: card.id, revision: 1, version: 1)
        XCTAssertFalse(StudioDirectoryPage(items: [card], nextBeforeId: nil).matches(region: "CN", before: nil))
    }

    func testOriginSurvivesLocalFreezeAndBindsOnlyTheAssignedCloudProject() throws {
        var adapted = StudioProject(draft: .ferry(), adaptation: origin)
        var ordinary = StudioProject(draft: .greenhouse())
        try adapted.freeze()
        try ordinary.freeze()
        var library = StudioArchive()
        library.projects = [adapted, ordinary]
        let archive = try JSONDecoder().decode(StudioArchive.self, from: JSONEncoder().encode(library))
        XCTAssertEqual(archive.projects[0].adaptation, origin)
        XCTAssertNil(archive.projects[1].adaptation)
        let copy = try XCTUnwrap(archive.frozenEditions.first)
        XCTAssertEqual(copy.adaptation, origin)
        let empty = StudioVaultIndex(vaultId: UUID(), expiresAt: 1, projects: [])
        XCTAssertEqual(copy.target(in: empty, appending: nil), origin.projectId)
        let existing = StudioVaultIndex.Project(projectId: origin.projectId, revision: 1, currentVersion: 1,
                                               latestVersion: 1, deleted: false, title: copy.story.title)
        let other = StudioVaultIndex.Project(projectId: UUID(), revision: 1, currentVersion: 1,
                                            latestVersion: 1, deleted: false, title: copy.story.title)
        let index = StudioVaultIndex(vaultId: empty.vaultId, expiresAt: 1, projects: [existing, other])
        XCTAssertNil(copy.target(in: index, appending: nil))
        XCTAssertNil(copy.target(in: index, appending: other))
        XCTAssertEqual(copy.target(in: index, appending: existing), origin.projectId)
        XCTAssertEqual(archive.frozenEditions.last?.target(in: index, appending: other), other.id)
        let raw = try copy.story.encodedFile()
        XCTAssertFalse(String(decoding: raw, as: UTF8.self).contains(origin.projectId.uuidString))
        var change = StudioVaultRoute.Mutation(vaultId: empty.vaultId, projectId: origin.projectId,
            expectedRevision: 0, id: UUID(), action: .save(raw), adoptedProjectId: origin.projectId)
        let path = try StudioVaultRoute.change(change).path()
        XCTAssertTrue(path.hasSuffix("&adoptedProjectId=\(origin.projectId)"))
        let query = try XCTUnwrap(URLComponents(string: path)?.queryItems)
        XCTAssertEqual(try StudioVaultRoute.parse("save", query, raw)?.path(), path)
        var mismatch = query
        mismatch[4].value = other.id.uuidString
        XCTAssertNil(StudioVaultRoute.parse("save", mismatch, raw))
        change.adoptedProjectId = other.id
        XCTAssertThrowsError(try StudioVaultRoute.change(change).path())
        change.adoptedProjectId = nil
        XCTAssertFalse(try StudioVaultRoute.change(change).path().contains("adoptedProjectId"))
        let document = String(decoding: raw, as: UTF8.self)
        let digest = SHA256.hash(data: raw).map { String(format: "%02x", $0) }.joined()
        var body: [String: Any] = ["projectId": existing.id.uuidString, "version": 1, "document": document,
            "digest": digest, "submissionId": UUID().uuidString, "vaultId": empty.vaultId.uuidString,
            "id": 5, "title": copy.story.title, "status": "APPROVED"]
        func bytes() throws -> Data { try JSONSerialization.data(withJSONObject: body) }
        let decoder = JSONDecoder()
        XCTAssertThrowsError(try decoder.decode(StudioVaultIndex.Copy.self, from: bytes()))
        XCTAssertThrowsError(try decoder.decode(StudioManuscript.self, from: bytes()))
        let item = try decoder.decode(StudioReviewHistory.Item.self, from: bytes())
        body["adaptation"] = ["projectId": other.id.uuidString]
        XCTAssertThrowsError(try decoder.decode(StudioVaultIndex.Copy.self, from: bytes()).localDraft(from: existing, version: 1))
        XCTAssertThrowsError(try decoder.decode(StudioManuscript.self, from: bytes()).recover(item))
        body["adaptation"] = try JSONSerialization.jsonObject(with: JSONEncoder().encode(origin))
        XCTAssertEqual(try decoder.decode(StudioVaultIndex.Copy.self, from: bytes()).localDraft(from: existing, version: 1).adaptation, origin)
        XCTAssertEqual(try decoder.decode(StudioManuscript.self, from: bytes()).recover(item).adaptation, origin)
        body["adaptation"] = ["projectId": existing.id.uuidString, "source": NSNull()] as [String: Any]
        XCTAssertNil(try decoder.decode(StudioVaultIndex.Copy.self, from: bytes()).localDraft(from: existing, version: 1).adaptation)
    }
}
#endif

final class StudioFieldAssetsTests: XCTestCase {
    private func rejectsExposedClip(_ story: StudioStory, file: StaticString = #filePath, line: UInt = #line) throws {
        // Encode like an outside author. encodedFile() itself must stop invalid drafts.
        struct Input: Encodable { let format: String; let story: StudioStory }
        let bytes = try JSONEncoder().encode(Input(format: story.hasEcho ? "chein.studio/2" : "chein.studio/1", story: story))
        XCTAssertThrowsError(try StudioStory.decodeDocument(bytes), file: file, line: line) {
            XCTAssertEqual($0 as? StudioStory.FileError, .invalid, file: file, line: line)
        }
        XCTAssertThrowsError(try story.encodedFile(), file: file, line: line)
        var project = StudioProject(draft: story)
        XCTAssertThrowsError(try project.freeze(), file: file, line: line)
        XCTAssertTrue(project.editions.isEmpty, file: file, line: line)
        XCTAssertTrue(story.issue?.contains("音视频引用或回执") == true, file: file, line: line)
    }

    func testImportedClipCannotBecomeDirectorCueOrAnyOtherAuthorText() throws {
        let receipt = String(repeating: "ba", count: 32)
        let key = "audio:1:0:" + receipt
        let clip = StudioStory.Scene(game: .field, prompt: "请听", items: "clip", payoff: "收到",
                                     clueA: key, clueB: "门响了两下")
        let original = StudioStory(title: "藏在门后", style: .paper, scenes: [clip])
        var edited = try StudioStory.decodeDocument(original.encodedFile())
        edited.scenes[0].items = "director"
        try rejectsExposedClip(edited)
        edited.scenes[0].game = .partners
        edited.scenes[0].items = "脚步\n敲门"
        try rejectsExposedClip(edited)

        let plain = StudioStory(title: "钟楼", style: .paper, scenes: [
            .init(game: .shake, prompt: "轻摇", payoff: "钟响")
        ])
        for field in [\StudioStory.Scene.prompt, \.items, \.payoff, \.hint, \.clueA, \.clueB] {
            var changed = plain
            changed.scenes[0][keyPath: field] = "前文🔔\(key)后文"
            try rejectsExposedClip(changed)
        }
        for value in [key, key.uppercased(), "ｖｉｄｅｏ：１：０：" + receipt, key + "\u{301}"] {
            var changed = plain
            changed.title = value
            try rejectsExposedClip(changed)
        }
        for field in [\StudioStory.Scene.prompt, \.payoff, \.hint, \.clueB] {
            var changed = original
            changed.scenes[0][keyPath: field] = "旁白" + receipt
            try rejectsExposedClip(changed)
        }
        edited = original
        edited.title = receipt
        try rejectsExposedClip(edited)
    }

    func testClipAndEchoRemainDistinctAcrossAnImportedFork() throws {
        let receipt = String(repeating: "ab", count: 32)
        let key = "video:\(Int64.max):\(Int64.max):" + receipt
        let fork = StudioStory.Scene(game: .fork, prompt: "选择路口", items: "左\n右", payoff: "出发")
        let story = StudioStory(title: "岔路", style: .paper, scenes: [
            fork,
            .init(game: .shake, prompt: "轻摇", payoff: "左门打开", route: .first),
            .init(game: .shake, prompt: "轻摇", payoff: "右门打开", route: .second),
            .init(game: .field, prompt: "看窗外", items: "clip", payoff: "雨停了", hint: String(repeating: "d", count: 64),
                  clueA: key, clueB: "窗边有两只鸟", echo: .init(source: fork.id, first: "左侧的树", second: "右侧的灯"))
        ])
        var copy = try StudioStory.decodeDocument(story.encodedFile())
        XCTAssertEqual(copy, story)
        copy.reidentify()
        XCTAssertEqual(copy.scenes[3].echo?.source, copy.scenes[0].id)
        XCTAssertEqual(copy.scenes[3].clueA, key)
        XCTAssertEqual(copy.scenes[3].clueB, "窗边有两只鸟")
        var run = StudioRun()
        for (index, answer) in [(0, StudioRun.Answer.pick("右")), (2, .pulses(3)), (3, .field)] {
            XCTAssertTrue(run.submit(answer, for: copy.scenes[index].id, in: copy))
            if index == 3 { XCTAssertEqual(run.echoText(in: copy), "右侧的灯") }
            run.advance(from: copy.scenes[index].id, in: copy)
        }
        XCTAssertEqual(run.recap(in: copy)?.decisions.first?.text, "右")
        var changed = story
        changed.scenes[0].hint = receipt.uppercased()
        try rejectsExposedClip(changed)
        for field in [\StudioStory.Scene.Echo.first, \.second] {
            for value in [key, receipt] {
                changed = story
                changed.scenes[3].echo?[keyPath: field] = "选择回应 " + value
                try rejectsExposedClip(changed)
            }
        }
    }

    func testApprovedClipNeedsATranscriptAndCannotTurnIntoPublicCluesOnGameChange() throws {
        let ref = "video:12:0:" + String(repeating: "f", count: 64)
        var scene = StudioStory.Scene(game: .field, prompt: "请听", items: "clip", payoff: "收到",
                                      clueA: ref, clueB: "门响了两下")
        XCTAssertNil(scene.issue)
        let story = StudioStory(title: "藏在门后", style: .paper, scenes: [scene])
        XCTAssertEqual(try StudioStory.decodeDocument(story.encodedFile()), story)
        for next in [scene.replacingInteraction(with: .partners), scene.replacingInteraction(with: .field, field: "director")] {
            XCTAssertTrue(next.clueA.isEmpty && next.clueB.isEmpty)
        }
        scene.clueB = " "
        XCTAssertNotNil(scene.issue)
        scene.clueB = String(repeating: "a", count: 4094)
        XCTAssertNotNil(scene.issue)
        scene.clueB = "再听一声"
        scene.clueA = "https://invalid.invalid/other.mp4"
        XCTAssertNotNil(scene.issue)
    }

    func testStudioClipCanonicalKeysRoundTripWithoutNumericAliases() throws {
        let receipt = String(repeating: "0a", count: 32)
        for key in ["audio:1:0:\(receipt)", "video:\(Int64.max):\(Int64.max):\(receipt)"] {
            let clip = try XCTUnwrap(StudioClipReference(key: key))
            XCTAssertEqual(clip.key, key)
            let data = try JSONSerialization.data(withJSONObject: [
                "type": clip.type, "id": clip.id, "version": clip.version, "receipt": receipt
            ])
            XCTAssertEqual(try JSONDecoder().decode(StudioClipReference.self, from: data), clip)
        }
        for prefix in ["audio:0:1", "audio:-1:0", "audio:01:0", "video:1:-1", "video:1:00",
                       "video:+1:0", "video:1:+1", "video:1:", "VIDEO:1:0", "image:1:0",
                       "video:9223372036854775808:1", "audio:1:9223372036854775808"] {
            XCTAssertNil(StudioClipReference(key: "\(prefix):\(receipt)"))
        }
        for value in [receipt.uppercased(), String(receipt.dropFirst()), receipt + "0", receipt + ":",
                      String(repeating: "g", count: 64)] {
            XCTAssertNil(StudioClipReference(key: "video:1:0:\(value)"))
        }
    }

    func testStudioClipWireRejectsInvalidOrUnrequestedValues() throws {
        let row: [String: Any] = ["type": "AUDIO", "id": 12, "version": 0, "receipt": String(repeating: "f", count: 64)]
        let invalid: [(String, Any)] = [("type", "audio"), ("id", 0), ("id", true), ("id", "12"),
                                         ("version", -1), ("version", 1.5), ("receipt", NSNull()),
                                         ("receipt", String(repeating: "A", count: 64)), ("url", "external")]
        for (field, value) in invalid {
            var changed = row
            changed[field] = value
            let data = try JSONSerialization.data(withJSONObject: changed)
            XCTAssertThrowsError(try JSONDecoder().decode(StudioClipReference.self, from: data))
        }
    }

    private func theme(_ records: [StudioFieldAsset.Metadata]) throws -> Data {
        try JSONEncoder().encode(["fieldAssets": records])
    }

    func testCatalogContainsOnlyRequestedAssetsInCanonicalOrder() throws {
        let dial = StudioFieldAsset.dial.metadata
        let tape = StudioFieldAsset.tape.metadata
        let fields: Set<String> = ["tape", "beacon", "dial"]
        XCTAssertEqual(StudioFieldAsset.catalog(for: fields), [dial, tape])
        XCTAssertEqual(dial.size, 1983)
        XCTAssertEqual(dial.language, "zh-Hans")
        XCTAssertEqual(dial.durationMs, 0)
        XCTAssertEqual(tape.size, 15543)
        XCTAssertEqual(tape.language, "zxx")
        XCTAssertEqual(tape.durationMs, 5000)
        XCTAssertTrue(StudioFieldAsset.validate([dial, tape], fields: fields))
        XCTAssertTrue(StudioFieldAsset.validate(theme: try theme([dial, tape]), fields: fields))
        XCTAssertTrue(StudioFieldAsset.validate(theme: try theme([]), fields: ["site", "filter"]))
        for invalid in [[tape, dial], [dial, dial], [dial], [tape], []] {
            XCTAssertFalse(StudioFieldAsset.validate(theme: try theme(invalid), fields: fields))
        }
        XCTAssertFalse(StudioFieldAsset.validate(theme: try theme([dial]), fields: ["walk"]))
    }

    func testSignedThemeRequiresEveryMetadataValueAndRejectsAdditionalKeys() throws {
        let source = try JSONEncoder().encode(StudioFieldAsset.tape.metadata)
        let record = try XCTUnwrap(JSONSerialization.jsonObject(with: source) as? [String: Any])
        let changes: [String: Any] = [
            "id": "dial", "sha256": String(repeating: "0", count: 64), "size": 1,
            "durationMs": 5001, "language": "zh-Hans", "source": "unknown",
            "mediaType": "text/html", "accessibility": "", "url": "file:///outside"
        ]
        for (key, value) in changes {
            var modified = record
            modified[key] = value
            let altered = try JSONSerialization.data(withJSONObject: ["fieldAssets": [modified]])
            XCTAssertFalse(StudioFieldAsset.validate(theme: altered, fields: ["tape"]), key)
        }
        let invalid = ["{}", "[]", "{\"fieldAssets\":null}", "{\"fieldAssets\":[],\"fieldAssets\":[]}"]
        for raw in invalid {
            XCTAssertFalse(StudioFieldAsset.validate(theme: Data(raw.utf8), fields: []))
        }
    }

    func testActualBundleDecodesSilentVideoAndAllowsOnlyReviewedDial() async {
        for asset in StudioFieldAsset.allCases {
            let loaded = await asset.load()
            XCTAssertNotNil(loaded, asset.rawValue)
            XCTAssertEqual(loaded, asset.verifiedURL())
            XCTAssertFalse(asset.metadata.accessibility.isEmpty)
            XCTAssertEqual(asset.metadata.source, "chein-original-bundled-v1")
        }
    }

    func testOnlyRequestedFileIsReadAndForgedOrTruncatedBytesFailClosed() async throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? files.removeItem(at: root) }
        let asset = StudioFieldAsset.dial
        let file = root.appendingPathComponent(asset.path)
        try files.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        let missing = await StudioFieldAsset.tape.load(in: root)
        XCTAssertNil(missing)
        var data = try Data(contentsOf: XCTUnwrap(asset.verifiedURL()))
        try data.write(to: file)
        let valid = await asset.load(in: root)
        XCTAssertNotNil(valid)
        data[0] ^= 1
        try data.write(to: file)
        let changed = await asset.load(in: root)
        XCTAssertNil(changed)
        try data.dropLast().write(to: file)
        let truncated = await asset.load(in: root)
        XCTAssertNil(truncated)
    }
}
